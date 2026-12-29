package queue

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"strconv"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/services"
)

// workers es la cantidad de recomendaciones que se procesan a la vez.
const workers = 4

func StartWorker() {
	rdb := config.GetRedis()
	db := config.GetDB()
	groqSvc := services.NewGroqService()

	for range workers {
		go func() {
			for {
				processQueue(context.Background(), rdb, groqSvc, db)
			}
		}()
	}

	go func() {
		for range time.Tick(60 * time.Second) {
			performHealthCheck(rdb, db)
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
		} else {
			slog.Info("DB health check OK", "count", count)
		}
	}
	if rdb != nil {
		if err := rdb.Ping(context.Background()).Err(); err != nil {
			slog.Error("Redis health check failed", "error", err)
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
	lockKey := "lock:reco:" + strconv.FormatUint(uint64(userID), 10)
	lockAcquired, lockErr := rdb.SetNX(context.Background(), lockKey, jobID, 5*time.Minute).Result()
	if lockErr != nil {
		slog.Error("Error adquiriendo lock", "user_id", userID, "job_id", jobID, "error", lockErr)
		failJob(rdb, jobID, "error generando recomendación")
		return
	}
	if !lockAcquired {
		slog.Warn("Ya hay una recomendación en curso", "user_id", userID, "job_id", jobID)
		failJob(rdb, jobID, services.ErrRecommendationInProgress.Error())
		return
	}

	movieID, reason := generateRecommendation(jobID, userID, groqSvc, db)

	// Antes de avisar: si no, un pedido inmediato del mismo usuario encontraría el bloqueo
	rdb.Del(context.Background(), lockKey)

	if reason != "" {
		failJob(rdb, jobID, reason)
		return
	}
	rdb.Set(context.Background(), "reco_status:"+jobID, "completed", 1*time.Hour)
	msgBytes, _ := json.Marshal(models.PubSubMessage{JobID: jobID, MovieID: movieID, Status: "completed"})
	rdb.Publish(context.Background(), "reco_done:"+jobID, string(msgBytes))
	slog.Info("recomendación completada", "job_id", jobID, "movie_id", movieID)
}

// generateRecommendation guarda una recomendación nueva y devuelve su película, o el motivo si no pudo.
func generateRecommendation(jobID string, userID uint, groqSvc *services.GroqService, db *gorm.DB) (movieID uint, reason string) {
	defer func() {
		if r := recover(); r != nil {
			slog.Error("PANIC recovered in generateRecommendation", "job_id", jobID, "error", r)
			movieID, reason = 0, "error generando recomendación"
		}
	}()

	var favorites []models.Favorite
	if db != nil {
		if result := db.Preload("Movie").Where("user_id = ?", userID).Find(&favorites); result.Error != nil {
			slog.Error("DB error getting favorites", "user_id", userID, "error", result.Error)
			return 0, "error consultando la base de datos"
		}
	} else {
		slog.Warn("DB is nil", "user_id", userID)
		return 0, "base de datos no disponible"
	}

	var priorRecs []models.Recommendation
	if db != nil {
		if result := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").Find(&priorRecs); result.Error != nil {
			slog.Error("DB error getting prior recommendations", "user_id", userID, "error", result.Error)
			return 0, "error consultando la base de datos"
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
		reason := "error consultando el modelo de IA"
		if errors.Is(err, services.ErrGroqRateLimited) {
			reason = err.Error()
		}
		return 0, reason
	}

	var groqResult struct {
		Movies []string `json:"movies"`
	}
	if err := json.Unmarshal([]byte(resultStr), &groqResult); err != nil {
		slog.Error("Error parseando respuesta Groq", "job_id", jobID, "error", err, "result", resultStr)
		return 0, "respuesta inválida del modelo de IA"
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

		movie, err := services.FindOrCreateMovie(db, tmdbID, tmdbMovie.Title, tmdbMovie.PosterPath)
		if err != nil {
			slog.Error("Error guardando Movie", "movie_title", movieTitle, "error", err)
			continue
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
				continue
			}
		}

		createdMovieID = movie.ID
		break
	}

	if createdMovieID == 0 {
		slog.Error("recomendación falló", "job_id", jobID, "error", "no se pudo procesar ninguna película")
		return 0, "no se pudo procesar ninguna película"
	}
	return createdMovieID, ""
}
