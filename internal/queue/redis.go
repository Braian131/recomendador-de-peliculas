package queue

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"log"
	"time"

	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/services"
)

type Recommendation struct {
	ID        uint   `json:"id"`
	Query     string `json:"query"`
	Status    string `json:"status"`
	Result    string `json:"result"`
	CreatedAt int64  `json:"created_at"`
}

func StartWorker() {
	go func() {
		rdb := config.GetRedis()
		if rdb == nil {
			log.Println("Redis no disponible, intentando reconectar...")
			time.Sleep(5 * time.Second)
			return
		}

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
			processRecommendation(id, rdb, config.GetDB())
		}
	}()
}

func processRecommendation(idStr string, rdb *redis.Client, db *gorm.DB) {
var rec Recommendation
result := db.First(&rec, idStr)
	if result.Error != nil {
		log.Printf("recomendación %s no encontrada en Postgres", idStr)
		// Marcar como fallida en Redis
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed"}`, 24*time.Hour).Err()
		return
	}

	// Llamar a TMDB API
	apiKey := os.Getenv("TMDB_API_KEY")
	if apiKey == "" {
		log.Println("TMDB_API_KEY no configurada")
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"TMDB_API_KEY no configurada"}`, 24*time.Hour).Err()
		return
	}

	url := "https://api.themoviedb.org/3/search/movie?api_key=" + apiKey + "&query=" + rec.Query
	movieResp, err := http.Get(url)
	if err != nil {
		log.Printf("error llamando TMDB: %v", err)
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"TMDB error"}`, 24*time.Hour).Err()
		movieResp.Body.Close()
		return
	}
	defer movieResp.Body.Close()

	var tmdbResult struct {
		Results []struct {
			ID   int    `json:"id"`
			Title string `json:"title"`
		} `json:"results"`
	}
	if err := json.NewDecoder(movieResp.Body).Decode(&tmdbResult); err != nil {
		log.Printf("error decodificando respuesta TMDB: %v", err)
		rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"failed","error":"TMDB decode error"}`, 24*time.Hour).Err()
		return
	}

	var titles []string
	for _, m := range tmdbResult.Results {
		titles = append(titles, m.Title)
	}
	resultString, _ := json.Marshal(titles)

	// Actualizar Postgres y Redis
	db.Model(&rec).Updates(map[string]interface{}{
		"status": "completed",
		"result": string(resultString),
	})

	rdb.Set(context.Background(), "reco_status:"+idStr, `{"status":"completed","result":`+string(resultString)+`}`, 24*time.Hour).Err()

	log.Printf("recomendación %s actualizada a 'completed' con %d títulos", idStr, len(titles))
}