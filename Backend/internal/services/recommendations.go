package services

import (
	"context"
	"errors"
	"fmt"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"time"

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"
)

var ErrRecommendationInProgress = errors.New("ya hay una recomendación en curso")

type RecommendationResponse struct {
	ID         uint   `json:"id"`
	Title      string `json:"title"`
	TMDBID     int    `json:"tmdb_id"`
	PosterPath string `json:"poster_path"`
	Favorite   bool   `json:"favorite"`
}

// RequestNewRecommendation encola el trabajo y devuelve la suscripción a su resultado, que debe cerrar quien llama.
func RequestNewRecommendation(userID uint) (string, *redis.PubSub, error) {
	db := config.GetDB()
	if db == nil {
		return "", nil, errors.New("base de datos no disponible")
	}

	var user models.User
	if err := db.First(&user, userID).Error; err != nil {
		return "", nil, errors.New("usuario no encontrado")
	}

	id := uuid.NewString()
	statusKey := "reco_status:" + id

	rdb := config.GetRedis()
	if rdb == nil {
		return "", nil, errors.New("redis no disponible")
	}

	if err := rdb.Set(context.Background(), statusKey, "pending", 1*time.Hour).Err(); err != nil {
		return "", nil, errors.New("error guardando estado")
	}

	// Pub/Sub no guarda mensajes: hay que estar suscripto antes de encolar para no perder el aviso.
	pubsub := rdb.Subscribe(context.Background(), "reco_done:"+id)
	if _, err := pubsub.ReceiveTimeout(context.Background(), 2*time.Second); err != nil {
		pubsub.Close()
		return "", nil, errors.New("error suscribiendo al resultado")
	}

	if err := rdb.LPush(context.Background(), "recommendations-queue", fmt.Sprintf("%d:%s", userID, id)).Err(); err != nil {
		pubsub.Close()
		return "", nil, errors.New("error encolando trabajo")
	}

	return id, pubsub, nil
}

func GetRecommendationHistory(userID uint) ([]RecommendationResponse, error) {
	db := config.GetDB()
	if db == nil {
		return nil, errors.New("base de datos no disponible")
	}

	var recommendations []models.Recommendation
	if err := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").Find(&recommendations).Error; err != nil {
		return nil, err
	}

	var favoriteMovieIDs []uint
	db.Model(&models.Favorite{}).Where("user_id = ?", userID).Pluck("movie_id", &favoriteMovieIDs)
	favoriteSet := make(map[uint]bool)
	for _, id := range favoriteMovieIDs {
		favoriteSet[id] = true
	}

	response := make([]RecommendationResponse, 0, len(recommendations))
	for _, r := range recommendations {
		response = append(response, RecommendationResponse{
			ID:         r.ID,
			Title:      r.Movie.Title,
			TMDBID:     r.Movie.TMDBID,
			PosterPath: r.Movie.PosterPath,
			Favorite:   favoriteSet[r.MovieID],
		})
	}

	return response, nil
}

func GetRecommendationByJobID(jobID string, userID uint) (*RecommendationResponse, error) {
	db := config.GetDB()
	if db == nil {
		return nil, errors.New("base de datos no disponible")
	}

	rdb := config.GetRedis()
	if rdb == nil {
		return nil, errors.New("redis no disponible")
	}

	status, err := rdb.Get(context.Background(), "reco_status:"+jobID).Result()
	if err != nil {
		return nil, err
	}

	if status == "completed" {
		var rec models.Recommendation
		if err := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").First(&rec).Error; err != nil {
			return nil, err
		}

		return &RecommendationResponse{
			ID:         rec.ID,
			Title:      rec.Movie.Title,
			TMDBID:     rec.Movie.TMDBID,
			PosterPath: rec.Movie.PosterPath,
			Favorite:   false,
		}, nil
	}

	return nil, nil
}
