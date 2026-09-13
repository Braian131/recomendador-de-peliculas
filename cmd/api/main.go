package main

import (
	"os"
	"github.com/gin-gonic/gin"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/handlers"
	"microservicio-peliculas/internal/queue"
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

	// Rutas de recomendaciones
	r.POST("/recommendations", handlers.RecommendationsCreate)
	r.GET("/recommendations/:id", handlers.RecommendationsGet)

	// Rutas de favoritos
	r.GET("/favorites", handlers.ListFavorites)
	r.POST("/favorites", handlers.CreateFavorite)

	// Ruta de salud
	r.GET("/ping", func(c *gin.Context) {
		c.JSON(200, gin.H{"message": "pong"})
	})

	// Arrancar servidor
	r.Run(":8080")
}