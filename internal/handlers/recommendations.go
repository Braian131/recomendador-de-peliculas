package handlers

import (
	"context"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

type RecommendationRequest struct {
	UserID string `json:"user_id" binding:"required"`
}

func RecommendationsCreate(c *gin.Context) {
	var req RecommendationRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "user_id requerido"})
		return
	}

	userID := req.UserID

	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}

	var user models.User
	if err := db.First(&user, userID).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "usuario no encontrado"})
		return
	}

	id := uuid.NewString()
	statusKey := "reco_status:" + id

	rdb := config.GetRedis()
	if rdb != nil {
		rdb.Set(context.Background(), statusKey, `{"status":"pending"}`, 1*time.Hour)
		rdb.SAdd(context.Background(), "reco_pending", id).Err()
		rdb.LPush(context.Background(), "recommendations-queue", userID + ":" + id).Err()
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

	// 1. Intentar obtener status directo (recomendación completada o pending guardada)
	result, err := rdb.Get(context.Background(), "reco_status:"+id).Result()
	if err == nil {
		c.JSON(http.StatusOK, gin.H{"id": id, "status": result})
		return
	}

	// 2. Si la key no existe, verificar si está en el set de pending (aún procesando)
	isPending, err := rdb.SIsMember(context.Background(), "reco_pending", id).Result()
	if err != nil || !isPending {
		c.JSON(http.StatusNotFound, gin.H{"error": "recomendación no encontrada"})
		return
	}

	// 3. Está en pending set pero no tiene status directo → aún procesándose
	c.JSON(http.StatusOK, gin.H{"id": id, "status": "pending"})
}

// GET /recommendations - Listar historial de recomendaciones por user_id
func RecommendationsHistory(c *gin.Context) {
	userID := c.Query("user_id")
	if userID == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "user_id requerido"})
		return
	}

	var recommendations []models.Recommendation
	db := config.GetDB()
	if db != nil {
		db.Where("user_id = ?", userID).Order("created_at DESC").Find(&recommendations)
	}

	c.JSON(http.StatusOK, recommendations)
}
