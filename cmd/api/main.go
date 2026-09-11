package main

import (
	"github.com/gin-gonic/gin"
	"microservicio-peliculas/internal/handlers"
	"microservicio-peliculas/internal/models"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"os"
)

func main() {
	// Configurar base de datos simple
	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		dbURL = "postgres://user:password@localhost:5432/movies?sslmode=disable"
	}

	db, err := gorm.Open(postgres.Open(dbURL), &gorm.Config{})
	if err != nil {
		panic("fallo al conectar a la base de datos")
	}

	// AutoMigrate modelos
	db.AutoMigrate(&models.User{}, &models.Favorite{})

	// Router Gin
	r := gin.Default()

	// Rutas de usuario
	r.POST("/users/register", handlers.Register)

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