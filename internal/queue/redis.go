package queue

import (
	"context"
	"encoding/json"
	"errors"
	"log"
	"strconv"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/services"
)

const (
	maxRetries      = 3
	retryBackoff    = 2 * time.Second
	groqTimeout     = 30 * time.Second
)

type WorkerMetrics struct {
	TotalProcessed  int
	TotalFailed     int
	TotalGroqErrors int
	TotalDbErrors   int
	PanicRecoveries int
}

var metrics WorkerMetrics

func StartWorker() {
	go func() {
		rdb := config.GetRedis()
		if rdb == nil {
			log.Println("Redis no disponible, intentando reconectar...")
			for rdb == nil {
				time.Sleep(5 * time.Second)
				rdb = config.GetRedis()
			}
			log.Println("Redis reconectado exitosamente")
		}

		groqSvc := services.NewGroqService()
		db := config.GetDB()

		loopCtx, loopCancel := context.WithCancel(context.Background())
		defer loopCancel()

		go func() {
			<-loopCtx.Done()
			log.Println("Worker receiving shutdown signal, stopping...")
		}()

		for {
			select {
			case <-time.After(3 * time.Second):
				res, err := rdb.BRPop(loopCtx, 3*time.Second, "recommendations-queue").Result()
				if err != nil {
					if errors.Is(err, redis.Nil) {
						continue
					}
					log.Printf("error en BRPop: %v", err)
					time.Sleep(retryBackoff)
					continue
				}
				if len(res) < 2 {
					continue
				}

				// Message format: "user_id:rec_uuid" - extract user_id
				id := res[1]
				userID := id
				if idx := strings.Index(id, ":"); idx >= 0 {
					userID = id[:idx]
					id = id[idx+1:]
				}
				processRecommendation(id, userID, rdb, groqSvc, db)
			case <-time.After(60 * time.Second):
				log.Println("Health check: verifying DB and Redis connectivity...")
				if db != nil {
					var count int
					result := db.Raw("SELECT COUNT(*) FROM favorites").Scan(&count)
					if result.Error != nil {
						log.Printf("DB health check failed: %v, attempting reconnect...", result.Error)
						db = config.GetDB()
					} else {
						log.Printf("DB health check OK - %d favorites tables accessible", count)
					}
				}
				if rdb != nil {
					if err := rdb.Ping(context.Background()).Err(); err != nil {
						log.Printf("Redis health check failed: %v, reconnecting...", err)
						rdb = config.GetRedis()
					} else {
						log.Println("Redis health check OK")
					}
				}
			}
		}
	}()
}

func processRecommendation(idStr string, userID string, rdb *redis.Client, groqSvc *services.GroqService, db *gorm.DB) {
	func() {
		defer func() {
			if r := recover(); r != nil {
				log.Printf("PANIC recovered in processRecommendation %s: %v", idStr, r)
				metrics.PanicRecoveries++
				rdb.Set(context.Background(), "reco_status:"+idStr, "failed", 1*time.Hour).Err()
			}
		}()

		// 1. Obtener favoritos del usuario
		var favorites []models.Favorite
		if db != nil {
			if result := db.Preload("Movie").Where("user_id = ?", userID).Find(&favorites); result.Error != nil {
				log.Printf("DB error getting favorites for user %s: %v", userID, result.Error)
				metrics.TotalDbErrors++
				rdb.Set(context.Background(), "reco_status:"+idStr, "failed", 1*time.Hour).Err()
				return
			}
		} else {
			log.Printf("DB is nil for user %s", userID)
			metrics.TotalDbErrors++
			rdb.Set(context.Background(), "reco_status:"+idStr, "failed", 1*time.Hour).Err()
			return
		}

		// 2. Obtener recomendaciones previas para esta lista de excluidas
		var priorRecs []models.Recommendation
		if db != nil {
			if result := db.Preload("Movie").Where("user_id = ?", userID).Order("created_at DESC").Find(&priorRecs); result.Error != nil {
				log.Printf("DB error getting prior recommendations for user %s: %v", userID, result.Error)
				metrics.TotalDbErrors++
				rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db error"}`, 1*time.Hour).Err()
				return
			}
		}

		// Construir lista de títulos excluidos (favoritos + previously recommended)
		excludedTitles := make(map[string]bool)
		for _, f := range favorites {
			excludedTitles[f.Movie.Title] = true
		}
		for _, r := range priorRecs {
			excludedTitles[r.Movie.Title] = true
		}

		// 3. Build prompt and call Groq
		var resultStr string
		var err error

		if len(favorites) == 0 {
			// Sin favoritos: usar recomendación general
			log.Printf("Usuario %s sin favoritos, usando recomendación general", userID)
			resultStr, err = groqSvc.GenerateGeneralRecommendation()
		} else {
			// Con favoritos: usar recomendación personalizada
			var titlesForPrompt []string
			for _, f := range favorites {
				titlesForPrompt = append(titlesForPrompt, f.Movie.Title)
			}

			prompt := "Genera recomendaciones basadas en estas películas favoritas del usuario:\n"
			for _, t := range titlesForPrompt {
				prompt += "- " + t + "\n"
			}
			prompt += "\nPelículas ya recomendadas/excluidas (no deben aparecer en los resultados):\n"
			for t := range excludedTitles {
				prompt += "- " + t + "\n"
			}
			prompt += "\nInstrucción importante: No recomiendes ninguna película que aparezca en la lista de excluidas anterior. "
			prompt += "Devuelve UNICAMENTE un JSON con un solo título: {\"movies\": [\"Title1\"]}. "
			prompt += "No incluyas texto adicional, explicaciones o razones, solo el JSON."

			resultStr, err = groqSvc.GenerateRecommendation(titlesForPrompt, prompt)
		}
		if err != nil {
			log.Printf("Groq error for %s: %v", idStr, err)
			metrics.TotalGroqErrors++
			rdb.Set(context.Background(), "reco_status:"+idStr, "failed", 1*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			return
		}

		// 5. Parsear respuesta JSON de Groq: {"movies": ["title1", "title2"]}
		var groqResult struct {
			Movies []string `json:"movies"`
		}
		if err := json.Unmarshal([]byte(resultStr), &groqResult); err != nil {
			log.Printf("Error parseando respuesta Groq para %s: %v, resultado: %s", idStr, err, resultStr)
			metrics.TotalGroqErrors++
			rdb.Set(context.Background(), "reco_status:"+idStr, "failed", 1*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			return
		}

		// 6. Buscar cada título en TMDB y persistir en PostgreSQL
		var lastMovieTitle string
		for _, movieTitle := range groqResult.Movies {
			// Buscar en TMDB
			tmdbMovies, err := services.SearchTMDBMovies(movieTitle)
			if err != nil {
				log.Printf("Error buscando '%s' en TMDB: %v", movieTitle, err)
				continue
			}

			if len(tmdbMovies) == 0 {
				log.Printf("No se encontró TMDB movie para '%s'", movieTitle)
				continue
			}

			// Usar el primer resultado
			tmdbMovie := tmdbMovies[0]
			tmdbID := tmdbMovie.ID

			// Upsert Movie
			var movie models.Movie
			if db != nil {
				if result := db.Where("tmdb_id = ?", tmdbID).First(&movie); result.Error != nil {
					// Crear nueva Movie
					movie = models.Movie{
						TMDBID:     tmdbID,
						Title:      tmdbMovie.Title,
						PosterPath: tmdbMovie.PosterPath,
					}
					if result := db.Create(&movie); result.Error != nil {
						log.Printf("Error creando Movie para '%s': %v", movieTitle, result.Error)
						metrics.TotalDbErrors++
						continue
					}
				} else {
					// Actualizar PosterPath si no tiene
					if movie.PosterPath == "" && tmdbMovie.PosterPath != "" {
						db.Model(&movie).Update("poster_path", tmdbMovie.PosterPath)
					}
				}
			}

			// Verificar si ya existe Recommendation para este user + movie
			var existing models.Recommendation
			if db != nil {
				if result := db.Where("user_id = ? AND movie_id = ?", userID, movie.ID).First(&existing); result.Error == nil {
					// Ya existe, saltar
					continue
				}
			}

			recommendation := models.Recommendation{
				UserID:  stringToUint(userID),
				MovieID: movie.ID,
			}
			if db != nil {
				if result := db.Create(&recommendation); result.Error != nil {
					log.Printf("Error persistiend recommendation para user %s: %v", userID, result.Error)
					metrics.TotalDbErrors++
					continue
				}
			}

			lastMovieTitle = movieTitle
		}

		// Actualizar Redis con el estado completado y publicar en Pub/Sub
		if lastMovieTitle != "" {
			rdb.Set(context.Background(), "reco_status:"+idStr, "completed", 1*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			// Publicar en Pub/Sub para notificar al handler que espera
			rdb.Publish(context.Background(), "reco_done:"+idStr, idStr).Err()
			log.Printf("recomendación %s actualizada a 'completed' con título: %s", idStr, lastMovieTitle)
		} else {
			rdb.Set(context.Background(), "reco_status:"+idStr, "failed", 1*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			rdb.Publish(context.Background(), "reco_done:"+idStr, idStr).Err()
			log.Printf("recomendación %s falló: no se pudo procesar ninguna película", idStr)
		}

		metrics.TotalProcessed++
	}()
}

// helper para convertir string a uint
func stringToUint(s string) uint {
	i, err := strconv.ParseUint(s, 10, 32)
	if err != nil {
		return 0
	}
	return uint(i)
}
