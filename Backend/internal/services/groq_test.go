package services

import (
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"microservicio-peliculas/internal/config"
)

func TestGenerateRecommendation_MissingAPIKey(t *testing.T) {
	os.Unsetenv("GROQ_API_KEY")
	defer os.Setenv("GROQ_API_KEY", "test-key")

	svc := NewGroqService()
	result, err := svc.GenerateRecommendation([]string{"Movie1"}, "")

	assert.Error(t, err)
	assert.Empty(t, result)
	assert.Contains(t, err.Error(), "GROQ_API_KEY no configurada")
}

func TestGenerateRecommendation_Success(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	os.Setenv("GROQ_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_groq_success.db?cache=shared")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
		os.Unsetenv("GROQ_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_groq_success.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		assert.Equal(t, "/chat/completions", r.URL.Path)
		assert.Equal(t, "Bearer test-key", r.Header.Get("Authorization"))
		assert.Equal(t, "application/json", r.Header.Get("Content-Type"))

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"Recommended1\",\"Recommended2\"]}"}}]}`))
	}))
	defer server.Close()

	// Override the base URL for testing
	os.Setenv("GROQ_BASE_URL", server.URL)
	config.Init()

	svc := NewGroqService()

	result, err := svc.GenerateRecommendation([]string{"Movie1", "Movie2"}, "")

	require.NoError(t, err)
	assert.Contains(t, result, "Recommended1")
	assert.Contains(t, result, "Recommended2")
}

func TestGenerateRecommendation_CustomPrompt(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	os.Setenv("GROQ_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_groq_custom.db?cache=shared")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
		os.Unsetenv("GROQ_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_groq_custom.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"Custom\"]}"}}]}`))
	}))
	defer server.Close()

	os.Setenv("GROQ_BASE_URL", server.URL)
	config.Init()

	svc := NewGroqService()

	customPrompt := "Custom prompt for testing"
	result, err := svc.GenerateRecommendation([]string{}, customPrompt)

	require.NoError(t, err)
	assert.Contains(t, result, "Custom")
}

func TestGenerateRecommendation_Timeout(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	os.Setenv("GROQ_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_groq_timeout.db?cache=shared")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
		os.Unsetenv("GROQ_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_groq_timeout.db")
	}()

	config.Init()

	// Test that service handles slow responses gracefully by returning fallback
	// when the response is slow but eventually completes
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		time.Sleep(100 * time.Millisecond)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"Test\"]}"}}]}`))
	}))
	defer server.Close()

	os.Setenv("GROQ_BASE_URL", server.URL)
	config.Init()

	svc := NewGroqService()

	result, err := svc.GenerateRecommendation([]string{"Movie1"}, "")

	// Service should handle slow but successful responses
	require.NoError(t, err)
	assert.Contains(t, result, "Test")
}

func TestGenerateRecommendation_InvalidJSON(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	os.Setenv("GROQ_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_groq_invalid.db?cache=shared")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
		os.Unsetenv("GROQ_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_groq_invalid.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		// Send actually invalid JSON
		w.Write([]byte(`{invalid json}`))
	}))
	defer server.Close()

	os.Setenv("GROQ_BASE_URL", server.URL)
	config.Init()

	svc := NewGroqService()

	result, err := svc.GenerateRecommendation([]string{"Movie1"}, "")

	require.NoError(t, err)
	assert.Equal(t, "No hay recomendación disponible", result)
}

func TestGenerateGeneralRecommendation_MissingAPIKey(t *testing.T) {
	os.Unsetenv("GROQ_API_KEY")
	defer os.Setenv("GROQ_API_KEY", "test-key")

	svc := NewGroqService()
	result, err := svc.GenerateGeneralRecommendation(nil)

	require.Error(t, err)
	assert.Contains(t, err.Error(), "GROQ_API_KEY no configurada")
	assert.Empty(t, result)
}

func TestGenerateGeneralRecommendation_Success(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	os.Setenv("GROQ_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_groq_general.db?cache=shared")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
		os.Unsetenv("GROQ_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_groq_general.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"General1\",\"General2\",\"General3\"]}"}}]}`))
	}))
	defer server.Close()

	os.Setenv("GROQ_BASE_URL", server.URL)
	config.Init()

	svc := NewGroqService()

	result, err := svc.GenerateGeneralRecommendation(nil)

	require.NoError(t, err)
	assert.Contains(t, result, "General1")
	assert.Contains(t, result, "General2")
	assert.Contains(t, result, "General3")
}
