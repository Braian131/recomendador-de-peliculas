package main

import (
	"log"
	"net/http"
	"os"
	"strconv"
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
	// Inicializar configuraciòn y DB
	config.Init()

	// Iniciar worker asíncrono de recomendaciones en cola Redis
	queue.StartWorker()

	// Router Gin
	r := gin.New()
	r.Use(cors.New(cors.Config{
		AllowOrigins:     []string{"http://localhost:3000"},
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
	trusted := os.Getenv("GIN_TRUSTED_PROXIES")
	if trusted == "" {
		r.SetTrustedProxies([]string{})
	} else {
		r.SetTrustedProxies([]string{trusted})
	}

	// Ruta de salud
	r.GET("/ping", func(c *gin.Context) {
		c.JSON(200, gin.H{"message": "pong"})
	})

	// Rutas de búsqueda y detalles de películas (públicas, sin auth)
	// Nota: el handler revisa si hay user_id en el contexto para mostrar favoritos
	r.GET("/search", optionalAuth, func(c *gin.Context) {
		query := c.Query("q")
		if query == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": "query requerido"})
			return
		}
		movies, err := services.SearchTMDBMovies(query)
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error buscando en TMDB"})
			return
		}

		// Obtener user_id del contexto (será nil si no hay token JWT)
		userID, _ := c.Get("user_id")

		// Construir respuesta con poster_path y favorite status
		var response []gin.H
		for _, m := range movies {
			item := gin.H{
				"id":          m.ID,
				"title":       m.Title,
				"poster_path": m.PosterPath,
			}

			// Si hay usuario autenticado, verificar favoritos
			if userID != nil {
				userIDUint := userID.(uint)
				// Verificar si la película está en favoritos
				log.Printf("Verificando si la película %d está en favoritos del usuario %d", m.ID, userIDUint)
				item["favorite"] = handlers.CheckIfFavorite(userIDUint, m.ID)
			} else {
				log.Printf("No hay usuario autenticado, no se verifica favoritos para la película %d", m.ID)
				item["favorite"] = false
			}

			response = append(response, item)
		}

		c.JSON(http.StatusOK, response)
	})

	// Detalle de película por ID (público, opcional auth para favorite)
	r.GET("/movies/:id", optionalAuth, func(c *gin.Context) {
		id, err := strconv.Atoi(c.Param("id"))
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "ID inválido"})
			return
		}
		movie, err := services.GetTMDBMovieByID(id)
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error obteniendo detalles de película"})
			return
		}
		if movie == nil {
			c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada"})
			return
		}

		userID, _ := c.Get("user_id")
		favorite := false
		if userID != nil {
			userIDUint := userID.(uint)
			favorite = handlers.CheckIfFavorite(userIDUint, id)
		}

		response := gin.H{
			"id":            movie.ID,
			"title":         movie.Title,
			"original_title": movie.OriginalTitle,
			"overview":      movie.Overview,
			"release_date":  movie.ReleaseDate,
			"runtime":       movie.Runtime,
			"vote_average":  movie.VoteAverage,
			"vote_count":    movie.VoteCount,
			"popularity":    movie.Popularity,
			"poster_path":   movie.PosterPath,
			"backdrop_path": movie.BackdropPath,
			"genres":        movie.Genres,
			"favorite":      favorite,
		}

		c.JSON(http.StatusOK, response)
	})

	// Rutas protegidas - requieren token JWT
	r.POST("/users/register", handlers.Register)
	r.POST("/users/login", handlers.Login)

	// Middleware de autenticación JWT - protege las rutas siguientes
	r.Use(auth)

	// Rutas de favoritos
	r.GET("/favorites", handlers.ListFavorites)
	r.POST("/favorites", handlers.CreateFavorite)
	r.DELETE("/favorites/:tmdb_id", handlers.DeleteFavorite)

	// Rutas de recomendaciones
	r.GET("/recommendations/new", handlers.RecommendationsNew)
	r.GET("/recommendations", handlers.RecommendationsHistory)

	// Arrancar servidor
	r.Run(":8080")
}
