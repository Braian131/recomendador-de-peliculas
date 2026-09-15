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
				rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"internal server error"}`, 24*time.Hour).Err()
			}
		}()

		// 1. Obtener favoritos del usuario
		var favorites []models.Favorite
		if db != nil {
			if result := db.Where("user_id = ?", userID).Find(&favorites); result.Error != nil {
				log.Printf("DB error getting favorites for user %s: %v", userID, result.Error)
				metrics.TotalDbErrors++
				rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db error"}`, 24*time.Hour).Err()
				return
			}
		} else {
			log.Printf("DB is nil for user %s", userID)
			metrics.TotalDbErrors++
			rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db not available"}`, 24*time.Hour).Err()
			return
		}

		// 2. Obtener recomendaciones previas para esta lista de excluidas
		var priorRecs []models.Recommendation
		if db != nil {
			if result := db.Where("user_id = ?", userID).Order("created_at DESC").Find(&priorRecs); result.Error != nil {
				log.Printf("DB error getting prior recommendations for user %s: %v", userID, result.Error)
				metrics.TotalDbErrors++
				rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db error"}`, 24*time.Hour).Err()
				return
			}
		}

		// Construir lista de títulos excluidos (favoritos + previously recommended)
		excludedTitles := make(map[string]bool)
		for _, f := range favorites {
			excludedTitles[f.MovieTitle] = true
		}
		for _, r := range priorRecs {
			excludedTitles[r.Title] = true
		}

		// 3. Build custom prompt for Groq
		var titlesForPrompt []string
		for _, f := range favorites {
			titlesForPrompt = append(titlesForPrompt, f.MovieTitle)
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
		prompt += "Devuelve UNICAMENTE un JSON con el formato exacto: {\"movies\": [\"Title1\", \"Title2\"]}. "
		prompt +="No incluyas texto adicional, explicaciones o razones, solo el JSON."

		// 4. Llamar a Groq con prompt personalizado
		resultStr, err := groqSvc.GenerateRecommendation(titlesForPrompt, prompt)
		if err != nil {
			log.Printf("Groq error for %s: %v", idStr, err)
			metrics.TotalGroqErrors++
			result := map[string]string{
				"status": "failed",
				"error": "error en el servicio de IA",
			}
			resultJSON, _ := json.Marshal(result)
			rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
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
			result := map[string]string{
				"status": "failed",
				"error": "formato de respuesta inválido de IA",
			}
			resultJSON, _ := json.Marshal(result)
			rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			return
		}

		// 6. Buscar cada título en TMDB y persistir en PostgreSQL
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

			// Persistir en PostgreSQL (solo title y tmdb_id, sin poster_path)
			var existing models.Recommendation
			if db != nil {
				if result := db.Where("user_id = ? AND tmdb_id = ?", userID, tmdbID).First(&existing); result.Error == nil {
					// Ya existe, saltar
					continue
				}
			}

			recommendation := models.Recommendation{
				UserID:   stringToUint(userID),
				TMDBID:   tmdbID,
				Title:    movieTitle,
			}
			if db != nil {
				if result := db.Create(&recommendation); result.Error != nil {
					log.Printf("Error persistiend recommendation para user %s: %v", userID, result.Error)
					metrics.TotalDbErrors++
					continue
				}
			}

			// Actualizar Redis con el estado completado incluyendo el título
			result := map[string]string{
				"status": "completed",
				"result": movieTitle,
			}
			resultJSON, _ := json.Marshal(result)
			rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			log.Printf("recomendación %s actualizada a 'completed' con título: %s", idStr, movieTitle)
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