package main

import (
	"net/http"
	"os"
	"strconv"
	"time"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/handlers"
	"microservicio-peliculas/internal/middleware"
	"microservicio-peliculas/internal/queue"
	"microservicio-peliculas/internal/services"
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

	// Configurar proxies de confianza desde variable de entorno
	// Formato: comas separadas (ej. "127.0.0.1,::1"), vacío si ningún proxy
	trusted := os.Getenv("GIN_TRUSTED_PROXIES")
	if trusted == "" {
		r.SetTrustedProxies([]string{})
	} else {
		r.SetTrustedProxies([]string{trusted})
	}

	// Rutas de usuario (públicas)
	r.POST("/users/register", handlers.Register)
	r.POST("/users/login", handlers.Login)

	// Rutas protegidas - requieren token JWT
	r.Use(auth)

	// Rutas de recomendaciones
	r.POST("/recommendations", handlers.RecommendationsCreate)
	r.GET("/recommendations/:id", handlers.RecommendationsGet)

	// Rutas de favoritos
	r.GET("/favorites", handlers.ListFavorites)
	r.POST("/favorites", handlers.CreateFavorite)

	// Ruta de historial de recomendaciones
	r.GET("/recommendations", handlers.RecommendationsHistory)

// Ruta de búsqueda de películas en TMDB
	r.GET("/search", func(c *gin.Context) {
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
		c.JSON(http.StatusOK, movies)
	})

	// Ruta para obtener detalles de una película por ID
	r.GET("/movies/:id", func(c *gin.Context) {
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
		c.JSON(http.StatusOK, movie)
	})

	// Ruta de salud
	r.GET("/ping", func(c *gin.Context) {
		c.JSON(200, gin.H{"message": "pong"})
	})

	// Arrancar servidor
	r.Run(":8080")
}