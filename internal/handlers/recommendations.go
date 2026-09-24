package handlers

import (
	"context"
	"encoding/json"
	"log"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/services"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
)

// GET /recommendations - Listar historial de recomendaciones por user_id
func RecommendationsHistory(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	recommendations, err := services.GetRecommendationHistory(userIDUint)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error obteniendo historial"})
		return
	}

	c.JSON(http.StatusOK, recommendations)
}

// GET /recommendations/new - Genera nueva recomendación y espera resultado (long-polling)
func RecommendationsNew(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	jobID, err := services.RequestNewRecommendation(userIDUint)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	rdb := services.GetRedisClient()
	if rdb == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "redis no disponible"})
		return
	}

	pubsub := rdb.Subscribe(context.Background(), "reco_done:"+jobID)
	defer pubsub.Close()

	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()

	ch := pubsub.Channel()
	for {
		select {
		case <-ctx.Done():
			status, _ := rdb.Get(context.Background(), "reco_status:"+jobID).Result()
			if status == "completed" {
				rec, err := services.GetRecommendationByJobID(jobID, userIDUint)
				if err != nil || rec == nil {
					c.JSON(http.StatusAccepted, gin.H{"status": "pending", "message": "procesando, intente nuevamente"})
					return
				}
				c.JSON(http.StatusOK, rec)
				return
			}
			c.JSON(http.StatusAccepted, gin.H{"status": "pending", "message": "procesando, intente nuevamente"})
			return
		case msg := <-ch:
			var pubSubMsg models.PubSubMessage
			if err := json.Unmarshal([]byte(msg.Payload), &pubSubMsg); err != nil {
				log.Printf("Error parseando mensaje Pub/Sub: %v, payload: %s", err, msg.Payload)
				rec, _ := services.GetRecommendationByJobID(jobID, userIDUint)
				if rec != nil {
					c.JSON(http.StatusOK, rec)
				} else {
					c.JSON(http.StatusAccepted, gin.H{"status": "pending", "message": "procesando, intente nuevamente"})
				}
				return
			}

			if pubSubMsg.JobID != jobID {
				continue
			}

			switch pubSubMsg.Status {
			case "completed":
				rec, err := services.GetRecommendationByJobID(jobID, userIDUint)
				if err != nil || rec == nil {
					c.JSON(http.StatusAccepted, gin.H{"status": "pending", "message": "procesando, intente nuevamente"})
					return
				}
				c.JSON(http.StatusOK, rec)
				return
			case "failed":
				c.JSON(http.StatusInternalServerError, gin.H{"error": pubSubMsg.Error})
				return
			default:
				rec, _ := services.GetRecommendationByJobID(jobID, userIDUint)
				if rec != nil {
					c.JSON(http.StatusOK, rec)
				} else {
					c.JSON(http.StatusAccepted, gin.H{"status": "pending", "message": "procesando, intente nuevamente"})
				}
				return
			}
		}
	}
}
