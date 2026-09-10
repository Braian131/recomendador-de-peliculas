package main

import (
	"context"
	"encoding/json"
	"io"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"
	"gorm.io/driver/postgres"
	"errors"
)

var db *gorm.DB
var rdb *redis.Client
var ctx = context.Background()

type Recommendation struct {
	ID        uint   `gorm:"primaryKey"`
	Query     string `gorm:"not null"`
	Status    string `gorm:"default:'pending'"`
	Result    string
	CreatedAt time.Time
}

func initDB() {
	var err error
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "postgres://user:password@db:5432/movies?sslmode=disable"
	}
	db, err = gorm.Open(postgres.Open(dsn), &gorm.Config{})
	if err != nil {
		log.Fatal("fallo al conectar a la base de datos:", err)
	}
	db.AutoMigrate(&Recommendation{})
}

func initRedis() {
	rdb = redis.NewClient(&redis.Options{
		Addr: "redis:6379",
	})
	// Verificar conexión
	if err := rdb.Ping(ctx).Err(); err != nil {
		log.Printf("advertencia: no se pudo conectar a Redis: %v", err)
		rdb = nil
	} else {
		log.Println("Conexión exitosa a Redis")
	}
}

func startRedisWorker() {
	go func() {
		for {
			// BRPOP con timeout 2 segundos, clave: "recommendations-queue"
			if rdb == nil {
				time.Sleep(5 * time.Second)
				continue
			}
			res, err := rdb.BRPop(ctx, 2*time.Second, "recommendations-queue").Result()
			if err != nil {
				// Silenciar timeout normal cuando cola está vacía (redis.Nil)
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

			processRecommendation(id)
		}
	}()
}

func processRecommendation(idStr string) {
	// 1. Buscar registro en Postgres por ID
	var rec Recommendation
	result := db.First(&rec, idStr)
	if result.Error != nil {
		log.Printf("recomendación %s no encontrada en Postgres", idStr)
		return
	}

	// 2. El query se guarda como texto plano, intentar hacer unmarshal simple
	var query string
	if err := json.Unmarshal([]byte(rec.Query), &query); err != nil {
		// Si no es JSON válido, usarlo directamente como query
		query = rec.Query
	}

	// 3. Llamar a TMDB API usando variable de entorno
	apiKey := os.Getenv("TMDB_API_KEY")
	if apiKey == "" {
		log.Println("TMDB_API_KEY no configurada")
		return
	}

	url := "https://api.themoviedb.org/3/search/movie?api_key=" + apiKey + "&query=" + query
	movieResp, err := http.Get(url)
	if err != nil {
		log.Printf("error llamando TMDB: %v", err)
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
		return
	}

	// 4. Actualizar Postgres a "completed" con títulos
	var titles []string
	for _, m := range tmdbResult.Results {
		titles = append(titles, m.Title)
	}
	resultString, _ := json.Marshal(titles)

	db.Model(&rec).Updates(map[string]interface{}{
		"status": "completed",
		"result": string(resultString),
	})

	log.Printf("recomendación %s actualizada a 'completed' con %d títulos", idStr, len(titles))
}

func main() {
	initDB()
	initRedis()

	r := gin.Default()

	r.GET("/ping", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"message": "pong"})
	})

	r.POST("/recommendations", func(c *gin.Context) {
		query := c.Query("query")
		if query == "" {
			body, err := io.ReadAll(c.Request.Body)
			if err != nil {
				c.JSON(http.StatusBadRequest, gin.H{"error": "no se pudo leer el cuerpo"})
				return
			}
			log.Printf("Cuerpo crudo: %s", string(body))

			var input struct {
				Query string `json:"query"`
			}
			if err := json.Unmarshal(body, &input); err != nil {
				c.JSON(http.StatusBadRequest, gin.H{"error": "formato JSON inválido: " + err.Error()})
				return
			}
			if input.Query != "" {
				query = input.Query
			}
		}

		if query == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": "el campo 'query' es requerido"})
			return
		}

		// Limpiar query: quitar comillas y espacios extra
		cleanQuery := strings.Trim(query, "\" ")

		rec := Recommendation{
			Query: cleanQuery,
			Status: "pending",
		}
		result := db.Create(&rec)
		if result.Error != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "no se pudo crear la recomendacion"})
			return
		}

		// Publicar mensaje en Redis con el ID creado
		if rdb != nil {
			rdb.LPush(ctx, "recommendations-queue", rec.ID)
		}

		c.JSON(http.StatusAccepted, gin.H{
			"id":    rec.ID,
			"status": "pending",
		})
	})

	// Iniciar worker de Redis en goroutine
	startRedisWorker()

	r.Run(":8080")
}