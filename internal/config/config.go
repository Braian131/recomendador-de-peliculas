package config

import (
	"microservicio-peliculas/internal/models"
	"os"
	"time"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"

	"log"

	"github.com/redis/go-redis/v9"
)

var DB *gorm.DB
var Rdb *redis.Client

func Init() {
	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		dbURL = "postgres://user:password@localhost:5432/movies?sslmode=disable"
	}

	var err error
	maxRetries := 5
	retryDelay := 3 * time.Second

	for attempt := 1; attempt <= maxRetries; attempt++ {
		DB, err = gorm.Open(postgres.Open(dbURL), &gorm.Config{})
		if err == nil {
			log.Printf("Conexión a PostgreSQL exitosa en intento %d", attempt)
			break
		}
		log.Printf("Intento %d fallido al conectar a PostgreSQL: %v", attempt, err)
		if attempt < maxRetries {
			log.Printf("Esperando %s antes del siguiente intento...", retryDelay)
			time.Sleep(retryDelay)
		}
	}

	if err != nil {
		panic("fallo al conectar a la base de datos después de " + string(rune('0'+maxRetries)) + " intentos: " + err.Error())
	}

	// Solo migrar tablas de negocio
	DB.AutoMigrate(&models.User{}, &models.Movie{}, &models.Favorite{}, &models.Recommendation{})

	redisAddr := os.Getenv("REDIS_HOST") + ":" + os.Getenv("REDIS_PORT")
	Rdb = redis.NewClient(&redis.Options{
		Addr: redisAddr,
	})
}

func GetDB() *gorm.DB {
	return DB
}

func GetRedis() *redis.Client {
	return Rdb
}
