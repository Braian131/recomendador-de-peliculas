package main

import (
	"errors"
	"log/slog"
	"net/http"
	"os"
	"strconv"
	"strings"
	"time"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/handlers"
	"microservicio-peliculas/internal/middleware"
	"microservicio-peliculas/internal/queue"
	"microservicio-peliculas/internal/services"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
)

func main() {
	// Configurar logger JSON para producción
	slog.SetDefault(slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{
		Level: slog.LevelInfo,
	})))

	// Inicializar configuraciòn y DB
	config.Init()

	// Inicializar HTTP client pool
	config.InitHTTPClients()

	// Iniciar worker asíncrono de recomendaciones en cola Redis
	queue.StartWorker()

	// Router Gin
	r := gin.New()

	// Middlewares globales
	r.Use(middleware.RequestID())
	r.Use(middleware.LoggingMiddleware())
	r.Use(middleware.Recovery())
	r.Use(cors.New(cors.Config{
		AllowOrigins:     config.Cfg.CorsAllowedOrigins,
		AllowMethods:     []string{"GET", "POST", "PUT", "DELETE", "PATCH"},
		AllowHeaders:     []string{"Origin", "Content-Type", "Authorization"},
		ExposeHeaders:    []string{"Content-Length"},
		AllowCredentials: true,
		MaxAge:           12 * time.Hour,
	}))

	// Middleware de autenticación JWT
	auth := middleware.AuthMiddleware()
	optionalAuth := middleware.OptionalAuthMiddleware()

	// Configurar proxies de confianza desde variable de entorno
	// Formato: comas separadas (ej. "127.0.0.1,::1"), vacío si ningún proxy
	trusted := strings.FieldsFunc(os.Getenv("GIN_TRUSTED_PROXIES"), func(c rune) bool { return c == ',' || c == ' ' })
	if err := r.SetTrustedProxies(trusted); err != nil {
		slog.Error("GIN_TRUSTED_PROXIES inválido", "error", err)
		os.Exit(1)
	}

	// Rate limiting global para auth endpoints
	r.POST("/users/login", middleware.IPRateLimit(config.Cfg.RateLimitLogin, config.Cfg.RateLimitLoginWindow), handlers.Login)
	r.POST("/users/register", middleware.IPRateLimit(config.Cfg.RateLimitRegister, config.Cfg.RateLimitRegisterWindow), handlers.Register)

	// Ruta de salud
	r.GET("/ping", func(c *gin.Context) {
		c.JSON(200, gin.H{"message": "pong"})
	})

	// Rutas de búsqueda y detalles de películas (públicas, sin auth)
	r.GET("/search", optionalAuth, func(c *gin.Context) {
		query := c.Query("q")
		if query == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": "query requerido"})
			return
		}

		var userID *uint
		if uid, exists := c.Get("user_id"); exists {
			if u, ok := uid.(uint); ok {
				userID = &u
			}
		}

		movies, err := services.SearchMovies(userID, query)
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error buscando en TMDB"})
			return
		}

		c.JSON(http.StatusOK, movies)
	})

	// Películas en tendencia de la semana (público, opcional auth para favorite)
	r.GET("/trending", optionalAuth, handlers.Trending)

	// Detalle de película por ID (público, opcional auth para favorite)
	r.GET("/movies/:id", optionalAuth, func(c *gin.Context) {
		id, err := strconv.Atoi(c.Param("id"))
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "ID inválido"})
			return
		}

		var userID *uint
		if uid, exists := c.Get("user_id"); exists {
			if u, ok := uid.(uint); ok {
				userID = &u
			}
		}

		movie, err := services.GetMovieDetails(userID, id)
		if errors.Is(err, services.ErrMovieNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada"})
			return
		}
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error obteniendo detalles de película"})
			return
		}

		favorite := false
		if userID != nil {
			favorite = services.CheckIfFavoriteInDB(*userID, id)
		}

		response := gin.H{
			"id":             movie.ID,
			"title":          movie.Title,
			"original_title": movie.OriginalTitle,
			"overview":       movie.Overview,
			"release_date":   movie.ReleaseDate,
			"runtime":        movie.Runtime,
			"vote_average":   movie.VoteAverage,
			"vote_count":     movie.VoteCount,
			"popularity":     movie.Popularity,
			"poster_path":    movie.PosterPath,
			"backdrop_path":  movie.BackdropPath,
			"genres":         movie.Genres,
			"favorite":       favorite,
		}

		c.JSON(http.StatusOK, response)
	})

	// Middleware de autenticación JWT - protege las rutas siguientes
	r.Use(auth)

	// Rate limiting para recomendaciones: por usuario y, para no pasar el límite de Groq, en total
	r.POST("/recommendations",
		middleware.UserRateLimit(config.Cfg.RateLimitRecommendations, config.Cfg.RateLimitRecommendationsWindow),
		middleware.GlobalRateLimit(config.Cfg.RateLimitGroq, time.Minute),
		handlers.RecommendationsNew)

	// Rutas de favoritos
	r.GET("/favorites", handlers.ListFavorites)
	r.POST("/favorites", handlers.CreateFavorite)
	r.DELETE("/favorites/:tmdb_id", handlers.DeleteFavorite)

	// Rutas de recomendaciones
	r.GET("/recommendations", handlers.RecommendationsHistory)

	// Arrancar servidor
	if err := r.Run(":" + config.Cfg.Port); err != nil {
		slog.Error("no se pudo iniciar el servidor", "error", err)
		os.Exit(1)
	}
}
