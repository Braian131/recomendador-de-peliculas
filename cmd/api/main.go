package main

import (
	"github.com/gin-gonic/gin"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/handlers"
)

func main() {
	// Inicializar configuración y DB
	config.Init()

	// Router Gin
	r := gin.Default()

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