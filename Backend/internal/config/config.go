package config

import (
	"crypto/rand"
	"microservicio-peliculas/internal/models"
	"os"
	"strconv"
	"strings"
	"time"

	"gorm.io/driver/postgres"
	"gorm.io/driver/sqlite"
	"gorm.io/gorm"

	"log"

	"github.com/redis/go-redis/v9"
)

type AppConfig struct {
	Port                      string
	DatabaseURL               string
	RedisHost                 string
	RedisPort                 string
	JWTSecret                 string
	TMDBAPIKey                string
	GROQAPIKey                string
	GroqModel                 string
	GroqTemperature           float64
	TMDBLanguage              string
	WorkerMaxRetries          int
	WorkerRetryBackoff        time.Duration
	CorsAllowedOrigins        []string
	GinTrustedProxies         string

	// External API URLs (for testing)
	GroqBaseURL string
	TMDBBaseURL string

	// Rate Limits
	RateLimitLogin            int
	RateLimitLoginWindow      time.Duration
	RateLimitRegister         int
	RateLimitRegisterWindow   time.Duration
	RateLimitRecommendations  int
	RateLimitRecommendationsWindow time.Duration
}

var DB *gorm.DB
var Rdb *redis.Client
var Cfg *AppConfig

func Init() {
	// Sin JWT_SECRET se usa una clave aleatoria: un valor fijo sería público y permitiría falsificar tokens.
	if os.Getenv("JWT_SECRET") == "" {
		log.Println("JWT_SECRET no configurada: se usa una clave temporal, las sesiones se pierden al reiniciar")
	}

	Cfg = &AppConfig{
		Port:                       getEnv("PORT", "8080"),
		DatabaseURL:                getEnv("DATABASE_URL", "postgres://user:password@localhost:5432/movies?sslmode=disable"),
		RedisHost:                  getEnv("REDIS_HOST", "localhost"),
		RedisPort:                  getEnv("REDIS_PORT", "6379"),
		JWTSecret:                  getEnv("JWT_SECRET", rand.Text()),
		TMDBAPIKey:                 os.Getenv("TMDB_API_KEY"),
		GROQAPIKey:                 os.Getenv("GROQ_API_KEY"),
		GroqModel:                  getEnv("GROQ_MODEL", "openai/gpt-oss-20b"),
		GroqTemperature:            getEnvFloat("GROQ_TEMPERATURE", 0.7),
		TMDBLanguage:               getEnv("TMDB_LANGUAGE", "es-ES"),
		WorkerMaxRetries:           getEnvInt("WORKER_MAX_RETRIES", 3),
		WorkerRetryBackoff:         getEnvDuration("WORKER_RETRY_BACKOFF", 2*time.Second),
		CorsAllowedOrigins:         parseCSV(getEnv("CORS_ALLOWED_ORIGINS", "http://localhost:3000")),
		GinTrustedProxies:          os.Getenv("GIN_TRUSTED_PROXIES"),

		RateLimitLogin:             getEnvInt("RATE_LIMIT_LOGIN", 10),
		RateLimitLoginWindow:       getEnvDuration("RATE_LIMIT_LOGIN_WINDOW", time.Minute),
		RateLimitRegister:          getEnvInt("RATE_LIMIT_REGISTER", 5),
		RateLimitRegisterWindow:    getEnvDuration("RATE_LIMIT_REGISTER_WINDOW", time.Minute),
		RateLimitRecommendations:   getEnvInt("RATE_LIMIT_RECOMMENDATIONS", 50),
		RateLimitRecommendationsWindow: getEnvDuration("RATE_LIMIT_RECOMMENDATIONS_WINDOW", time.Hour),

		GroqBaseURL:  getEnv("GROQ_BASE_URL", "https://api.groq.com/openai/v1"),
		TMDBBaseURL:  getEnv("TMDB_BASE_URL", "https://api.themoviedb.org/3"),
	}

	dbURL := Cfg.DatabaseURL

	var dialector gorm.Dialector
	if strings.HasPrefix(dbURL, "postgres://") || strings.HasPrefix(dbURL, "postgresql://") {
		dialector = postgres.Open(dbURL)
	} else if strings.HasPrefix(dbURL, "file:") || strings.HasPrefix(dbURL, "sqlite:") {
		dialector = sqlite.Open(dbURL)
	} else {
		dialector = postgres.Open(dbURL)
	}

	var err error
	maxRetries := 5
	retryDelay := 3 * time.Second

	for attempt := 1; attempt <= maxRetries; attempt++ {
		DB, err = gorm.Open(dialector, &gorm.Config{TranslateError: true})
		if err == nil {
			log.Printf("Conexión a base de datos exitosa en intento %d", attempt)
			break
		}
		log.Printf("Intento %d fallido al conectar a base de datos: %v", attempt, err)
		if attempt < maxRetries {
			log.Printf("Esperando %s antes del siguiente intento...", retryDelay)
			time.Sleep(retryDelay)
		}
	}

	if err != nil {
		panic("fallo al conectar a la base de datos después de " + string(rune('0'+maxRetries)) + " intentos: " + err.Error())
	}

	if err := DB.AutoMigrate(&models.User{}, &models.Movie{}, &models.Favorite{}, &models.Recommendation{}); err != nil {
		log.Printf("Error migrando la base de datos: %v", err)
	}

	redisAddr := Cfg.RedisHost + ":" + Cfg.RedisPort
	Rdb = redis.NewClient(&redis.Options{
		Addr:         redisAddr,
		DialTimeout:  2 * time.Second,
		ReadTimeout:  2 * time.Second,
		WriteTimeout: 2 * time.Second,
	})
}

func getEnv(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}

func getEnvInt(key string, defaultValue int) int {
	if value := os.Getenv(key); value != "" {
		if intVal, err := strconv.Atoi(value); err == nil {
			return intVal
		}
	}
	return defaultValue
}

func getEnvFloat(key string, defaultValue float64) float64 {
	if value := os.Getenv(key); value != "" {
		if floatVal, err := strconv.ParseFloat(value, 64); err == nil {
			return floatVal
		}
	}
	return defaultValue
}

func getEnvDuration(key string, defaultValue time.Duration) time.Duration {
	if value := os.Getenv(key); value != "" {
		if dur, err := time.ParseDuration(value); err == nil {
			return dur
		}
	}
	return defaultValue
}

func parseCSV(value string) []string {
	if value == "" {
		return []string{}
	}
	parts := strings.Split(value, ",")
	result := make([]string, 0, len(parts))
	for _, p := range parts {
		trimmed := strings.TrimSpace(p)
		if trimmed != "" {
			result = append(result, trimmed)
		}
	}
	return result
}

func GetDB() *gorm.DB {
	return DB
}

func GetRedis() *redis.Client {
	return Rdb
}
