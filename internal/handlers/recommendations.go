package handlers

import (
	"context"
	"fmt"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

func RecommendationsCreate(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}

	var user models.User
	if err := db.First(&user, userIDUint).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "usuario no encontrado"})
		return
	}

	id := uuid.NewString()
	statusKey := "reco_status:" + id

	rdb := config.GetRedis()
	if rdb != nil {
		rdb.Set(context.Background(), statusKey, "pending", 1*time.Hour)
		rdb.SAdd(context.Background(), "reco_pending", id).Err()
		rdb.LPush(context.Background(), "recommendations-queue", fmt.Sprintf("%d:%s", userIDUint, id)).Err()
	}

	c.JSON(http.StatusAccepted, gin.H{"id": id})
}

func RecommendationsGet(c *gin.Context) {
	id := c.Param("id")
	rdb := config.GetRedis()
	if rdb == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "redis no disponible"})
		return
	}

	// Obtener status directo de Redis
	result, err := rdb.Get(context.Background(), "reco_status:"+id).Result()
	if err == nil {
		c.JSON(http.StatusOK, gin.H{"id": id, "status": result})
		return
	}

	// Si la key no existe, está finalizada o no fue procesada
	c.JSON(http.StatusNotFound, gin.H{"error": "recomendación no encontrada"})
}

// GET /recommendations - Listar historial de recomendaciones por user_id
func RecommendationsHistory(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	var recommendations []models.Recommendation
	db := config.GetDB()
	if db != nil {
		db.Preload("Movie").Where("user_id = ?", userIDUint).Order("created_at DESC").Find(&recommendations)
	}

	// Fetch user's favorite MovieIDs for checking favorite status
	var favoriteMovieIDs []uint
	if db != nil {
		db.Model(&models.Favorite{}).Where("user_id = ?", userIDUint).Pluck("movie_id", &favoriteMovieIDs)
	}
	favoriteSet := make(map[uint]bool)
	for _, id := range favoriteMovieIDs {
		favoriteSet[id] = true
	}

	// Enrich recommendations with favorite status
	type RecommendationResponse struct {
		ID         uint   `json:"id"`
		Title      string `json:"title"`
		TMDBID     int    `json:"tmdb_id"`
		PosterPath string `json:"poster_path"`
		Favorite   bool   `json:"favorite"`
	}
	var response []RecommendationResponse
	for _, r := range recommendations {
		response = append(response, RecommendationResponse{
			ID:         r.ID,
			Title:      r.Movie.Title,
			TMDBID:     r.Movie.TMDBID,
			PosterPath: r.Movie.PosterPath,
			Favorite:   favoriteSet[r.MovieID],
		})
	}

	c.JSON(http.StatusOK, response)
}
