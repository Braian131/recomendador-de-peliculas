package config

import (
	"os"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestInit_LoadsDefaults(t *testing.T) {
	os.Setenv("DATABASE_URL", "file:test_defaults.db?cache=shared")
	os.Unsetenv("PORT")
	os.Unsetenv("REDIS_HOST")
	os.Unsetenv("REDIS_PORT")
	os.Unsetenv("JWT_SECRET")
	os.Unsetenv("TMDB_API_KEY")
	os.Unsetenv("GROQ_API_KEY")
	os.Unsetenv("GROQ_MODEL")
	os.Unsetenv("GROQ_TEMPERATURE")
	os.Unsetenv("TMDB_LANGUAGE")
	os.Unsetenv("WORKER_MAX_RETRIES")
	os.Unsetenv("WORKER_RETRY_BACKOFF")
	os.Unsetenv("CORS_ALLOWED_ORIGINS")
	os.Unsetenv("GIN_TRUSTED_PROXIES")
	defer func() {
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_defaults.db")
	}()

	Init()

	require.NotNil(t, DB)
	require.NotNil(t, Rdb)
	assert.Equal(t, "8080", Cfg.Port)
	assert.NotEmpty(t, Cfg.JWTSecret)
	firstSecret := Cfg.JWTSecret
	Init()
	assert.NotEqual(t, firstSecret, Cfg.JWTSecret, "sin JWT_SECRET la clave no debe ser fija")
	assert.Equal(t, "es-ES", Cfg.TMDBLanguage)
	assert.Equal(t, "openai/gpt-oss-20b", Cfg.GroqModel)
	assert.Equal(t, 0.7, Cfg.GroqTemperature)
	assert.Equal(t, 3, Cfg.WorkerMaxRetries)
	assert.Equal(t, 2*time.Second, Cfg.WorkerRetryBackoff)
	assert.Equal(t, []string{"http://localhost:3000"}, Cfg.CorsAllowedOrigins)

	DB = nil
	Rdb = nil
	Cfg = nil
}

func TestInit_LoadsFromEnv(t *testing.T) {
	os.Setenv("DATABASE_URL", "file:test_env.db?cache=shared")
	os.Setenv("REDIS_HOST", "redis-host")
	os.Setenv("REDIS_PORT", "6380")
	os.Setenv("JWT_SECRET", "custom-secret")
	os.Setenv("PORT", "9090")
	defer os.Unsetenv("PORT")
	os.Setenv("TMDB_API_KEY", "tmdb-key")
	os.Setenv("GROQ_API_KEY", "groq-key")
	os.Setenv("GROQ_MODEL", "custom-model")
	os.Setenv("GROQ_TEMPERATURE", "0.5")
	os.Setenv("TMDB_LANGUAGE", "en-US")
	os.Setenv("WORKER_MAX_RETRIES", "5")
	os.Setenv("WORKER_RETRY_BACKOFF", "5s")
	os.Setenv("CORS_ALLOWED_ORIGINS", "http://localhost:3000,https://prod.example.com")
	os.Setenv("GIN_TRUSTED_PROXIES", "127.0.0.1")
	defer func() {
		os.Unsetenv("DATABASE_URL")
		os.Unsetenv("REDIS_HOST")
		os.Unsetenv("REDIS_PORT")
		os.Unsetenv("JWT_SECRET")
		os.Unsetenv("TMDB_API_KEY")
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
		os.Unsetenv("TMDB_LANGUAGE")
		os.Unsetenv("WORKER_MAX_RETRIES")
		os.Unsetenv("WORKER_RETRY_BACKOFF")
		os.Unsetenv("CORS_ALLOWED_ORIGINS")
		os.Unsetenv("GIN_TRUSTED_PROXIES")
		os.Remove("test_env.db")
	}()

	Init()

	require.NotNil(t, DB)
	require.NotNil(t, Rdb)
	assert.Equal(t, "custom-secret", Cfg.JWTSecret)
	assert.Equal(t, "9090", Cfg.Port)
	assert.Equal(t, "en-US", Cfg.TMDBLanguage)
	assert.Equal(t, "custom-model", Cfg.GroqModel)
	assert.Equal(t, 0.5, Cfg.GroqTemperature)
	assert.Equal(t, 5, Cfg.WorkerMaxRetries)
	assert.Equal(t, 5*time.Second, Cfg.WorkerRetryBackoff)
	assert.Equal(t, []string{"http://localhost:3000", "https://prod.example.com"}, Cfg.CorsAllowedOrigins)

	DB = nil
	Rdb = nil
	Cfg = nil
}

func TestGetDB_ReturnsInitializedDB(t *testing.T) {
	os.Setenv("DATABASE_URL", "file:test_getdb.db?cache=shared")
	defer func() {
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_getdb.db")
	}()

	Init()

	db := GetDB()
	assert.NotNil(t, db)
	assert.Equal(t, DB, db)

	DB = nil
	Rdb = nil
	Cfg = nil
}

func TestGetRedis_ReturnsInitializedRedis(t *testing.T) {
	os.Setenv("DATABASE_URL", "file:test_getredis.db?cache=shared")
	os.Setenv("REDIS_HOST", "localhost")
	os.Setenv("REDIS_PORT", "6379")
	defer func() {
		os.Unsetenv("DATABASE_URL")
		os.Unsetenv("REDIS_HOST")
		os.Unsetenv("REDIS_PORT")
		os.Remove("test_getredis.db")
	}()

	Init()

	rdb := GetRedis()
	assert.NotNil(t, rdb)
	assert.Equal(t, Rdb, rdb)

	DB = nil
	Rdb = nil
	Cfg = nil
}