package handlers

import (
	"net/http"

	"microservicio-peliculas/internal/services"

	"github.com/gin-gonic/gin"
)

// GET /trending: películas en tendencia; marca favoritos si hay usuario
func Trending(c *gin.Context) {
	var userID *uint
	if uid, ok := c.Get("user_id"); ok {
		if u, ok := uid.(uint); ok {
			userID = &u
		}
	}

	movies, err := services.TrendingMovies(userID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "no se pudieron obtener las tendencias"})
		return
	}
	c.JSON(http.StatusOK, movies)
}
