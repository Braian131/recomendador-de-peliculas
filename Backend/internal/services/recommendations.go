package services

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"time"

	"github.com/google/uuid"
	"github.com/redis/go-redis/v9"
)

type PubSubMessage struct {
	JobID   string `json:"job_id"`
	MovieID uint   `json:"movie_id,omitempty"`
	Status  string `json:"status,omitempty"`
	Error   string `json:"error,omitempty"`
}

type RecommendationResponse struct {
	ID         uint   `json:"id"`
	Title      string `json:"title"`
	TMDBID     int    `json:"tmdb_id"`
	PosterPath string `json:"poster_path"`
	Favorite   bool   `json:"favorite"`
}

func RequestNewRecommendation(userID uint) (string, error) {
	db := config.GetDB()
	if db == nil {
		return "", errors.New("base de datos no disponible")
	}

	var user models.User
	if err := db.First(&user, userID).Error; err != nil {
		return "", errors.New("usuario no encontrado")
	}

	id := uuid.NewString()
	statusKey := "reco_status:" + id

	rdb := config.GetRedis()
	if rdb == nil {
		return "", errors.New("redis no disponible")
	}

	if err := rdb.Set(context.Background(), statusKey, "pending", 1*time.Hour).Err(); err != nil {
		return "", errors.New("error guardando estado")
	}

	if err := rdb.LPush(context.Background(), "recommendations-queue", fmt.Sprintf("%d:%s", userID, id)).Err(); err != nil {
		return "", errors.New("error encolando trabajo")
	}

	return id, nil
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

func ProcessRecommendationWorker(jobID string, userID uint) {
	ctx := context.Background()
	rdb := config.GetRedis()
	db := config.GetDB()
	groqSvc := NewGroqService()

	if rdb == nil || db == nil {
		log.Printf("Worker: DB or Redis not available for job %s", jobID)
		return
	}

	lockKey := "lock:reco:" + fmt.Sprintf("%d", userID)
	lockAcquired, err := rdb.SetNX(ctx, lockKey, jobID, 5*time.Minute).Result()
	if err != nil || !lockAcquired {
		log.Printf("Worker: Could not acquire lock for user %d, job %s", userID, jobID)
		rdb.Set(ctx, "reco_status:"+jobID, "failed", 1*time.Hour)
		return
	}
	defer rdb.Del(ctx, lockKey)

	var favorites []models.Favorite
	if err := db.Preload("Movie").Where("user_id = ?", userID).Find(&favorites).Error; err != nil {
		log.Printf("Worker: DB error getting favorites for user %d: %v", userID, err)
		rdb.Set(ctx, "reco_status:"+jobID, "failed", 1*time.Hour)
		return
	}

	var priorRecs []models.Recommendation
	if err := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").Find(&priorRecs).Error; err != nil {
		log.Printf("Worker: DB error getting prior recs for user %d: %v", userID, err)
		rdb.Set(ctx, "reco_status:"+jobID, "failed", 1*time.Hour)
		return
	}

	excludedTitles := make(map[string]bool)
	for _, f := range favorites {
		excludedTitles[f.Movie.Title] = true
	}
	for _, r := range priorRecs {
		excludedTitles[r.Movie.Title] = true
	}

	var resultStr string
	var groqErr error

	if len(favorites) == 0 {
		log.Printf("Worker: User %d has no favorites, using general recommendation", userID)
		resultStr, groqErr = groqSvc.GenerateGeneralRecommendation()
	} else {
		var titlesForPrompt []string
		for _, f := range favorites {
			titlesForPrompt = append(titlesForPrompt, f.Movie.Title)
		}

		prompt := BuildRecommendationPrompt(titlesForPrompt, excludedTitles)
		resultStr, groqErr = groqSvc.GenerateRecommendation(titlesForPrompt, prompt)
	}

	if groqErr != nil {
		log.Printf("Worker: Groq error for job %s: %v", jobID, groqErr)
		rdb.Set(ctx, "reco_status:"+jobID, "failed", 1*time.Hour)
		publishFailure(rdb, jobID, "groq error")
		return
	}

	var groqResult struct {
		Movies []string `json:"movies"`
	}
	if err := json.Unmarshal([]byte(resultStr), &groqResult); err != nil {
		log.Printf("Worker: Error parsing Groq response for %s: %v", jobID, err)
		rdb.Set(ctx, "reco_status:"+jobID, "failed", 1*time.Hour)
		publishFailure(rdb, jobID, "parse error")
		return
	}

	var createdMovieID uint
	for _, movieTitle := range groqResult.Movies {
		tmdbMovies, err := SearchTMDBMovies(movieTitle)
		if err != nil {
			log.Printf("Worker: Error searching '%s' in TMDB: %v", movieTitle, err)
			continue
		}

		if len(tmdbMovies) == 0 {
			log.Printf("Worker: No TMDB movie found for '%s'", movieTitle)
			continue
		}

		tmdbMovie := tmdbMovies[0]
		tmdbID := tmdbMovie.ID

		var movie models.Movie
		if err := db.Where("tmdb_id = ?", tmdbID).First(&movie).Error; err != nil {
			movie = models.Movie{
				TMDBID:     tmdbID,
				Title:      tmdbMovie.Title,
				PosterPath: tmdbMovie.PosterPath,
			}
			if err := db.Create(&movie).Error; err != nil {
				log.Printf("Worker: Error creating Movie for '%s': %v", movieTitle, err)
				continue
			}
		} else if movie.PosterPath == "" && tmdbMovie.PosterPath != "" {
			db.Model(&movie).Update("poster_path", tmdbMovie.PosterPath)
		}

		var existing models.Recommendation
		if err := db.Where("user_id = ? AND movie_id = ?", userID, movie.ID).First(&existing).Error; err == nil {
			continue
		}

		recommendation := models.Recommendation{
			UserID:  userID,
			MovieID: movie.ID,
		}
		if err := db.Create(&recommendation).Error; err != nil {
			log.Printf("Worker: Error persisting recommendation for user %d: %v", userID, err)
			continue
		}

		createdMovieID = movie.ID
		break
	}

	if createdMovieID != 0 {
		rdb.Set(ctx, "reco_status:"+jobID, "completed", 1*time.Hour)
		msg := PubSubMessage{JobID: jobID, MovieID: createdMovieID, Status: "completed"}
		msgBytes, _ := json.Marshal(msg)
		rdb.Publish(ctx, "reco_done:"+jobID, string(msgBytes))
		log.Printf("Worker: Job %s completed with movie_id %d", jobID, createdMovieID)
	} else {
		rdb.Set(ctx, "reco_status:"+jobID, "failed", 1*time.Hour)
		publishFailure(rdb, jobID, "no se pudo procesar ninguna película")
		log.Printf("Worker: Job %s failed: no movies processed", jobID)
	}
}

func publishFailure(rdb *redis.Client, jobID, errorMsg string) {
	ctx := context.Background()
	msg := PubSubMessage{JobID: jobID, Status: "failed", Error: errorMsg}
	msgBytes, _ := json.Marshal(msg)
	rdb.Publish(ctx, "reco_done:"+jobID, string(msgBytes))
}