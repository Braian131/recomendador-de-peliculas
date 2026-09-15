package main

import (
	"net/http"
	"os"
	"github.com/gin-gonic/gin"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/handlers"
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
	// Configurar proxies de confianza desde variable de entorno
	// Formato: comas separadas (ej. "127.0.0.1,::1"), vacío si ningún proxy
	trusted := os.Getenv("GIN_TRUSTED_PROXIES")
	if trusted == "" {
		r.SetTrustedProxies([]string{})
	} else {
		r.SetTrustedProxies([]string{trusted})
	}

	// Rutas de usuario
	r.POST("/users/register", handlers.Register)
	r.POST("/users/login", handlers.Login)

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

	// Ruta de salud
	r.GET("/ping", func(c *gin.Context) {
		c.JSON(200, gin.H{"message": "pong"})
	})

	// Arrancar servidor
	r.Run(":8080")
}