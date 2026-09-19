package handlers

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

type PubSubMessage struct {
	JobID   string `json:"job_id"`
	MovieID uint   `json:"movie_id,omitempty"`
	Status  string `json:"status,omitempty"`
	Error   string `json:"error,omitempty"`
}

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

// GET /recommendations/new - Genera nueva recomendación y espera resultado (long-polling)
func RecommendationsNew(c *gin.Context) {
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
	if rdb == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "redis no disponible"})
		return
	}

	// Guardar estado inicial en Redis
	if err := rdb.Set(context.Background(), statusKey, "pending", 1*time.Hour).Err(); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error guardando estado"})
		return
	}

	// Encolar trabajo
	if err := rdb.LPush(context.Background(), "recommendations-queue", fmt.Sprintf("%d:%s", userIDUint, id)).Err(); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error encolando trabajo"})
		return
	}

	// Suscribirse al canal de notificación
	pubsub := rdb.Subscribe(context.Background(), "reco_done:"+id)
	defer pubsub.Close()

	// Esperar mensaje con timeout de 60 segundos
	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()

	ch := pubsub.Channel()
	for {
		select {
		case <-ctx.Done():
			// Timeout - verificar estado en Redis
			status, _ := rdb.Get(context.Background(), statusKey).Result()
			if status == "completed" {
				// Ya completó pero no recibimos el mensaje, consultar BD
				returnLatestRecommendation(c, userIDUint)
				return
			}
			c.JSON(http.StatusAccepted, gin.H{"status": "pending", "message": "procesando, intente nuevamente"})
			return
		case msg := <-ch:
			// Parsear mensaje JSON del Pub/Sub
			var pubSubMsg PubSubMessage
			if err := json.Unmarshal([]byte(msg.Payload), &pubSubMsg); err != nil {
				log.Printf("Error parseando mensaje Pub/Sub: %v, payload: %s", err, msg.Payload)
				// Fallback: consultar última recomendación
				returnLatestRecommendation(c, userIDUint)
				return
			}

			// Verificar que el mensaje sea para nuestro job_id
			if pubSubMsg.JobID != id {
				// No es nuestro mensaje, seguir esperando
				continue
			}

			switch pubSubMsg.Status {
			case "completed":
				if pubSubMsg.MovieID != 0 {
					// Consultar la película específica por movie_id
					returnRecommendationByMovieID(c, pubSubMsg.MovieID)
					return
				}
				// Fallback si no hay movie_id
				returnLatestRecommendation(c, userIDUint)
				return
			case "failed":
				c.JSON(http.StatusInternalServerError, gin.H{"error": pubSubMsg.Error})
				return
			default:
				// Fallback para mensajes antiguos sin status
				returnLatestRecommendation(c, userIDUint)
				return
			}
		}
	}
}

func returnLatestRecommendation(c *gin.Context, userIDUint uint) {
	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}

	var recommendation models.Recommendation
	if err := db.Preload("Movie").Where("user_id = ?", userIDUint).Order("created_at DESC").First(&recommendation).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "no se encontró recomendación"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"tmdb_id":      recommendation.Movie.TMDBID,
		"movie_title":  recommendation.Movie.Title,
		"poster_path":  recommendation.Movie.PosterPath,
		"favorite":     false,
	})
}

func returnRecommendationByMovieID(c *gin.Context, movieID uint) {
	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}

	var recommendation models.Recommendation
	if err := db.Preload("Movie").Where("movie_id = ?", movieID).First(&recommendation).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "no se encontró recomendación"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"tmdb_id":      recommendation.Movie.TMDBID,
		"movie_title":  recommendation.Movie.Title,
		"poster_path":  recommendation.Movie.PosterPath,
		"favorite":     false,
	})
}
