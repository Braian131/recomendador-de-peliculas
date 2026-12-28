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

// failJob marca el trabajo como fallido y avisa a quien lo espera.
func failJob(rdb *redis.Client, jobID, reason string) {
	rdb.Set(context.Background(), "reco_status:"+jobID, "failed", 1*time.Hour)
	msgBytes, _ := json.Marshal(models.PubSubMessage{JobID: jobID, Status: "failed", Error: reason})
	rdb.Publish(context.Background(), "reco_done:"+jobID, string(msgBytes))
}

func processRecommendation(jobID string, userID uint, rdb *redis.Client, groqSvc *services.GroqService, db *gorm.DB) {
	defer func() {
		if r := recover(); r != nil {
			slog.Error("PANIC recovered in processRecommendation", "job_id", jobID, "error", r)
			atomic.AddInt64(&metrics.PanicRecoveries, 1)
			failJob(rdb, jobID, "error generando recomendación")
		}
	}()

	lockKey := "lock:reco:" + strconv.FormatUint(uint64(userID), 10)
	lockAcquired, lockErr := rdb.SetNX(context.Background(), lockKey, jobID, 5*time.Minute).Result()
	if lockErr != nil || !lockAcquired {
		slog.Warn("No se pudo adquirir lock", "user_id", userID, "job_id", jobID)
		failJob(rdb, jobID, "ya hay una recomendación en curso")
		return
	}
	defer rdb.Del(context.Background(), lockKey)

	var favorites []models.Favorite
	if db != nil {
		if result := db.Preload("Movie").Where("user_id = ?", userID).Find(&favorites); result.Error != nil {
			slog.Error("DB error getting favorites", "user_id", userID, "error", result.Error)
			atomic.AddInt64(&metrics.TotalDbErrors, 1)
			failJob(rdb, jobID, "error consultando la base de datos")
			return
		}
	} else {
		slog.Warn("DB is nil", "user_id", userID)
		atomic.AddInt64(&metrics.TotalDbErrors, 1)
		failJob(rdb, jobID, "base de datos no disponible")
		return
	}

	var priorRecs []models.Recommendation
	if db != nil {
		if result := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").Find(&priorRecs); result.Error != nil {
			slog.Error("DB error getting prior recommendations", "user_id", userID, "error", result.Error)
			atomic.AddInt64(&metrics.TotalDbErrors, 1)
			failJob(rdb, jobID, "error consultando la base de datos")
			return
		}
	}

	excludedTitles := make(map[string]bool)
	favoriteTMDBIDs := make(map[int]bool)
	for _, f := range favorites {
		favoriteTMDBIDs[f.Movie.TMDBID] = true
		excludedTitles[f.Movie.Title] = true
	}
	for _, r := range priorRecs {
		excludedTitles[r.Movie.Title] = true
	}

	var resultStr string
	var err error

	if len(favorites) == 0 {
		slog.Info("Usuario sin favoritos, usando recomendación general", "user_id", userID)
		resultStr, err = groqSvc.GenerateGeneralRecommendation(excludedTitles)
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
		failJob(rdb, jobID, "error consultando el modelo de IA")
		return
	}

	var groqResult struct {
		Movies []string `json:"movies"`
	}
	if err := json.Unmarshal([]byte(resultStr), &groqResult); err != nil {
		slog.Error("Error parseando respuesta Groq", "job_id", jobID, "error", err, "result", resultStr)
		atomic.AddInt64(&metrics.TotalGroqErrors, 1)
		failJob(rdb, jobID, "respuesta inválida del modelo de IA")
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
		if favoriteTMDBIDs[tmdbID] {
			continue
		}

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
		msg := models.PubSubMessage{JobID: jobID, MovieID: createdMovieID, Status: "completed"}
		msgBytes, _ := json.Marshal(msg)
		rdb.Publish(context.Background(), "reco_done:"+jobID, string(msgBytes)).Err()
		slog.Info("recomendación completada", "job_id", jobID, "movie_id", createdMovieID)
	} else {
		failJob(rdb, jobID, "no se pudo procesar ninguna película")
		slog.Error("recomendación falló", "job_id", jobID, "error", "no se pudo procesar ninguna película")
	}

	atomic.AddInt64(&metrics.TotalProcessed, 1)
}