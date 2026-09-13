package queue

import (
	"context"
	"errors"
	"log"
	"encoding/json"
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
			// Simple verification: try to count records from favorites to check DB alive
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

		var favorites []models.Favorite
		var dbErr error
		for attempt := 0; attempt <= maxRetries; attempt++ {
			if db != nil {
				result := db.Where("user_id = ?", userID).Find(&favorites)
				if result.Error != nil {
					dbErr = result.Error
					if attempt < maxRetries {
						log.Printf("DB query attempt %d failed for user %s: %v, retrying...", attempt+1, userID, dbErr)
						time.Sleep(retryBackoff)
						continue
					}
					log.Printf("DB query permanently failed for user %s: %v", userID, dbErr)
					metrics.TotalDbErrors++
					rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db error"}`, 24*time.Hour).Err()
					return
				}
			} else {
				dbErr = errors.New("db is nil")
				if attempt < maxRetries {
					time.Sleep(retryBackoff)
					continue
				}
				rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db not available"}`, 24*time.Hour).Err()
				metrics.TotalDbErrors++
				return
			}
			break
		}

		var titles []string
		for _, f := range favorites {
			titles = append(titles, f.MovieTitle)
		}

		if len(titles) == 0 {
			resultStr, err := groqSvc.GenerateGeneralRecommendation()
			if err != nil {
				resultStr = "Servicio de recomendaciones temporalmente no disponible - inténtalo de nuevo más tarde"
			}
			result := map[string]string{
				"status": "completed",
				"result": resultStr,
			}
			resultJSON, _ := json.Marshal(result)
			rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			return
		}

		resultStr, err := groqSvc.GenerateRecommendation(titles)
		if err != nil {
			log.Printf("Groq error for %s: %v", idStr, err)
			metrics.TotalGroqErrors++
			// Fallback: marcar como completed con mensaje en lugar de failed eternamente
			result := map[string]string{
				"status": "completed",
				"result": "Servicio de recomendaciones temporalmente no disponible - inténtalo de nuevo más tarde",
			}
			resultJSON, _ := json.Marshal(result)
			rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
			rdb.SRem(context.Background(), "reco_pending", idStr).Err()
			return
		}

		result := map[string]string{
			"status": "completed",
			"result": resultStr,
		}
		resultJSON, _ := json.Marshal(result)
		rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
		rdb.SRem(context.Background(), "reco_pending", idStr).Err()
		log.Printf("recomendación %s actualizada a 'completed'", idStr)
		metrics.TotalProcessed++
	}()
}