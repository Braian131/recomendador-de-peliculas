package queue

import (
	"context"
	"errors"
	"log"
	"encoding/json"
	"time"

	"github.com/redis/go-redis/v9"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/services"
)

type Recommendation struct {
	ID        string
	UserID    uint
	CreatedAt time.Time
}

func StartWorker() {
	go func() {
		rdb := config.GetRedis()
		if rdb == nil {
			log.Println("Redis no disponible, intentando reconectar...")
			time.Sleep(5 * time.Second)
			return
		}

		groqSvc := services.NewGroqService()

		for {
			res, err := rdb.BRPop(context.Background(), 3*time.Second, "recommendations-queue").Result()
			if err != nil {
				if errors.Is(err, redis.Nil) {
					continue
				}
				log.Printf("error en BRPop: %v", err)
				time.Sleep(5 * time.Second)
				continue
			}
			if len(res) < 2 {
				continue
			}

			id := res[1]
			processRecommendation(id, rdb, groqSvc)
		}
	}()
}

func processRecommendation(idStr string, rdb *redis.Client, groqSvc *services.GroqService) {
	var favorites []models.Favorite
	db := config.GetDB()
	if db != nil {
		result := db.Where("user_id = ?", idStr).Find(&favorites)
		if result.Error != nil {
			log.Printf("favoritos %s no encontrados", idStr)
			rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed"}`, 24*time.Hour).Err()
			return
		}
	} else {
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"db not available"}`, 24*time.Hour).Err()
		return
	}

	var titles []string
	for _, f := range favorites {
		titles = append(titles, f.MovieTitle)
	}

	if len(titles) == 0 {
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"completed","result":"No hay películas favoritas"}`, 24*time.Hour).Err()
		return
	}

	resultStr, err := groqSvc.GenerateRecommendation(titles)
	if err != nil {
		log.Printf("error generando recomendacion groq: %v", err)
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"groq error"}`, 24*time.Hour).Err()
		return
	}

	result := map[string]string{
		"status": "completed",
		"result": resultStr,
	}
	resultJSON, _ := json.Marshal(result)
	rdb.Set(context.Background(), "reco_status:"+idStr, string(resultJSON), 24*time.Hour).Err()
	log.Printf("recomendación %s actualizada a 'completed'", idStr)
}