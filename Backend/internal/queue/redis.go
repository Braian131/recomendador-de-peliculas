package queue

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"strconv"
	"strings"
	"sync/atomic"
	"time"

	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/services"
)

type PubSubMessage struct {
	JobID   string `json:"job_id"`
	MovieID uint   `json:"movie_id,omitempty"`
	Status  string `json:"status,omitempty"`
	Error   string `json:"error,omitempty"`
}

type WorkerMetrics struct {
	TotalProcessed  int64
	TotalFailed     int64
	TotalGroqErrors int64
	TotalDbErrors   int64
	PanicRecoveries int64
}

var metrics WorkerMetrics

func StartWorker() {
	go func() {
		rdb := config.GetRedis()
		if rdb == nil {
			slog.Info("Redis no disponible, intentando reconectar...")
			for rdb == nil {
				time.Sleep(5 * time.Second)
				rdb = config.GetRedis()
			}
			slog.Info("Redis reconectado exitosamente")
		}

		groqSvc := services.NewGroqService()
		db := config.GetDB()

		ctx, cancel := context.WithCancel(context.Background())
		defer cancel()

		healthTicker := time.NewTicker(60 * time.Second)
		defer healthTicker.Stop()

		for {
			select {
case <-ctx.Done():
			slog.Info("Worker shutdown signal received, stopping...")
			return
			case <-healthTicker.C:
				performHealthCheck(rdb, db)
			default:
				processQueue(ctx, rdb, groqSvc, db)
			}
		}
	}()
}

func performHealthCheck(rdb *redis.Client, db *gorm.DB) {
	slog.Info("Health check: verifying DB and Redis connectivity...")
	if db != nil {
		var count int64
		result := db.Model(&models.Favorite{}).Count(&count)
		if result.Error != nil {
			slog.Error("DB health check failed", "error", result.Error)
			newDB := config.GetDB()
			if newDB != nil {
				*db = *newDB
			}
		} else {
			slog.Info("DB health check OK", "count", count)
		}
	}
	if rdb != nil {
		if err := rdb.Ping(context.Background()).Err(); err != nil {
			slog.Error("Redis health check failed", "error", err)
			newRdb := config.GetRedis()
			if newRdb != nil {
				*rdb = *newRdb
			}
		} else {
			slog.Info("Redis health check OK")
		}
	}
}

func processQueue(ctx context.Context, rdb *redis.Client, groqSvc *services.GroqService, db *gorm.DB) {
	brpopCtx, cancel := context.WithTimeout(ctx, 3*time.Second)
	defer cancel()

	res, err := rdb.BRPop(brpopCtx, 3*time.Second, "recommendations-queue").Result()
	if err != nil {
		if errors.Is(err, redis.Nil) || errors.Is(err, context.DeadlineExceeded) {
			return
		}
		slog.Error("error en BRPop", "error", err)
		time.Sleep(2 * time.Second)
		return
	}
	if len(res) < 2 {
		return
	}

	id := res[1]
	parts := strings.SplitN(id, ":", 2)
	if len(parts) != 2 {
		slog.Warn("Formato mensaje inválido", "message", id)
		return
	}

	userIDUint, err := strconv.ParseUint(parts[0], 10, 32)
	if err != nil || userIDUint == 0 {
		slog.Warn("user_id inválido", "value", parts[0])
		return
	}

	processRecommendation(parts[1], uint(userIDUint), rdb, groqSvc, db)
}

func processRecommendation(jobID string, userID uint, rdb *redis.Client, groqSvc *services.GroqService, db *gorm.DB) {
	defer func() {
		if r := recover(); r != nil {
			slog.Error("PANIC recovered in processRecommendation", "job_id", jobID, "error", r)
			atomic.AddInt64(&metrics.PanicRecoveries, 1)
			rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
		}
	}()

	lockKey := "lock:reco:" + strconv.FormatUint(uint64(userID), 10)
	lockAcquired, lockErr := rdb.SetNX(context.Background(), lockKey, jobID, 5*time.Minute).Result()
	if lockErr != nil || !lockAcquired {
		slog.Warn("No se pudo adquirir lock", "user_id", userID, "job_id", jobID)
		rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
		return
	}
	defer rdb.Del(context.Background(), lockKey).Err()

	var favorites []models.Favorite
	if db != nil {
		if result := db.Preload("Movie").Where("user_id = ?", userID).Find(&favorites); result.Error != nil {
			slog.Error("DB error getting favorites", "user_id", userID, "error", result.Error)
			atomic.AddInt64(&metrics.TotalDbErrors, 1)
			rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
			return
		}
	} else {
		slog.Warn("DB is nil", "user_id", userID)
		atomic.AddInt64(&metrics.TotalDbErrors, 1)
		rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
		return
	}

	var priorRecs []models.Recommendation
	if db != nil {
		if result := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").Find(&priorRecs); result.Error != nil {
			slog.Error("DB error getting prior recommendations", "user_id", userID, "error", result.Error)
			atomic.AddInt64(&metrics.TotalDbErrors, 1)
			rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
			return
		}
	}

	excludedTitles := make(map[string]bool)
	for _, f := range favorites {
		excludedTitles[f.Movie.Title] = true
	}
	for _, r := range priorRecs {
		excludedTitles[r.Movie.Title] = true
	}

	var resultStr string
	var err error

	if len(favorites) == 0 {
		slog.Info("Usuario sin favoritos, usando recomendación general", "user_id", userID)
		resultStr, err = groqSvc.GenerateGeneralRecommendation()
	} else {
		var titlesForPrompt []string
		for _, f := range favorites {
			titlesForPrompt = append(titlesForPrompt, f.Movie.Title)
		}

		prompt := services.BuildRecommendationPrompt(titlesForPrompt, excludedTitles)
		resultStr, err = groqSvc.GenerateRecommendation(titlesForPrompt, prompt)
	}
	if err != nil {
		slog.Error("Groq error", "job_id", jobID, "error", err)
		atomic.AddInt64(&metrics.TotalGroqErrors, 1)
		rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
		return
	}

	var groqResult struct {
		Movies []string `json:"movies"`
	}
	if err := json.Unmarshal([]byte(resultStr), &groqResult); err != nil {
		slog.Error("Error parseando respuesta Groq", "job_id", jobID, "error", err, "result", resultStr)
		atomic.AddInt64(&metrics.TotalGroqErrors, 1)
		rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
		return
	}

	var createdMovieID uint
	for _, movieTitle := range groqResult.Movies {
		tmdbMovies, err := services.SearchTMDBMovies(movieTitle)
		if err != nil {
			slog.Warn("Error buscando en TMDB", "movie_title", movieTitle, "error", err)
			continue
		}

		if len(tmdbMovies) == 0 {
			slog.Info("No se encontró TMDB movie", "movie_title", movieTitle)
			continue
		}

		tmdbMovie := tmdbMovies[0]
		tmdbID := tmdbMovie.ID

		var movie models.Movie
		if db != nil {
			if result := db.Where("tmdb_id = ?", tmdbID).First(&movie); result.Error != nil {
				movie = models.Movie{
					TMDBID:     tmdbID,
					Title:      tmdbMovie.Title,
					PosterPath: tmdbMovie.PosterPath,
				}
				if result := db.Create(&movie); result.Error != nil {
					slog.Error("Error creando Movie", "movie_title", movieTitle, "error", result.Error)
					atomic.AddInt64(&metrics.TotalDbErrors, 1)
					continue
				}
			} else {
				if movie.PosterPath == "" && tmdbMovie.PosterPath != "" {
					db.Model(&movie).Update("poster_path", tmdbMovie.PosterPath)
				}
			}
		}

		var existing models.Recommendation
		if db != nil {
			if result := db.Where("user_id = ? AND movie_id = ?", userID, movie.ID).First(&existing); result.Error == nil {
				continue
			}
		}

		recommendation := models.Recommendation{
			UserID:  userID,
			MovieID: movie.ID,
		}
		if db != nil {
			if result := db.Create(&recommendation); result.Error != nil {
				slog.Error("Error persistiendo recommendation", "user_id", userID, "error", result.Error)
				atomic.AddInt64(&metrics.TotalDbErrors, 1)
				continue
			}
		}

		createdMovieID = movie.ID
		break
	}

	if createdMovieID != 0 {
		rdb.Set(context.Background(), "reco_status:"+jobID, "completed", 1*time.Hour).Err()
		msg := PubSubMessage{JobID: jobID, MovieID: createdMovieID, Status: "completed"}
		msgBytes, _ := json.Marshal(msg)
		rdb.Publish(context.Background(), "reco_done:"+jobID, string(msgBytes)).Err()
		slog.Info("recomendación completada", "job_id", jobID, "movie_id", createdMovieID)
	} else {
		rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour).Err()
		msg := PubSubMessage{JobID: jobID, Status: "failed", Error: "no se pudo procesar ninguna película"}
		msgBytes, _ := json.Marshal(msg)
		rdb.Publish(context.Background(), "reco_done:"+jobID, string(msgBytes)).Err()
		slog.Error("recomendación falló", "job_id", jobID, "error", "no se pudo procesar ninguna película")
	}

	atomic.AddInt64(&metrics.TotalProcessed, 1)
}