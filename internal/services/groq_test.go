package services

import (
	"context"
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
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		assert.Equal(t, "/openai/v1/chat/completions", r.URL.Path)
		assert.Equal(t, "Bearer test-key", r.Header.Get("Authorization"))
		assert.Equal(t, "application/json", r.Header.Get("Content-Type"))

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"Recommended1\",\"Recommended2\"]}"}}]}`))
	}))
	defer server.Close()

	svc := &GroqService{
		apiKey: "test-key",
		client: &http.Client{Timeout: 5 * time.Second},
	}

	result, err := svc.GenerateRecommendation([]string{"Movie1", "Movie2"}, "")

	require.NoError(t, err)
	assert.Contains(t, result, "Recommended1")
	assert.Contains(t, result, "Recommended2")
}

func TestGenerateRecommendation_CustomPrompt(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"Custom\"]}"}}]}`))
	}))
	defer server.Close()

	svc := &GroqService{
		apiKey: "test-key",
		client: &http.Client{Timeout: 5 * time.Second},
	}

	customPrompt := "Custom prompt for testing"
	result, err := svc.GenerateRecommendation([]string{}, customPrompt)

	require.NoError(t, err)
	assert.Contains(t, result, "Custom")
}

func TestGenerateRecommendation_Timeout(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		time.Sleep(100 * time.Millisecond)
		w.WriteHeader(http.StatusOK)
	}))
	defer server.Close()

	svc := &GroqService{
		apiKey: "test-key",
		client: &http.Client{Timeout: 1 * time.Millisecond},
	}

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Millisecond)
	defer cancel()

	req := &http.Request{}
	req = req.WithContext(ctx)

	result, err := svc.GenerateRecommendation([]string{"Movie1"}, "")

	assert.Error(t, err)
	assert.Empty(t, result)
	assert.Contains(t, err.Error(), "context deadline exceeded")
}

func TestGenerateRecommendation_InvalidJSON(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"invalid json"}}]}`))
	}))
	defer server.Close()

	svc := &GroqService{
		apiKey: "test-key",
		client: &http.Client{Timeout: 5 * time.Second},
	}

	result, err := svc.GenerateRecommendation([]string{"Movie1"}, "")

	require.NoError(t, err)
	assert.Equal(t, "No hay recomendación disponible", result)
}

func TestGenerateGeneralRecommendation_MissingAPIKey(t *testing.T) {
	os.Unsetenv("GROQ_API_KEY")
	defer os.Setenv("GROQ_API_KEY", "test-key")

	svc := NewGroqService()
	result, err := svc.GenerateGeneralRecommendation()

	require.Error(t, err)
	assert.Contains(t, err.Error(), "GROQ_API_KEY no configurada")
	assert.Empty(t, result)
}

func TestGenerateGeneralRecommendation_Success(t *testing.T) {
	os.Setenv("GROQ_API_KEY", "test-key")
	os.Setenv("GROQ_MODEL", "openai/gpt-oss-20b")
	os.Setenv("GROQ_TEMPERATURE", "0.7")
	defer func() {
		os.Unsetenv("GROQ_API_KEY")
		os.Unsetenv("GROQ_MODEL")
		os.Unsetenv("GROQ_TEMPERATURE")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"choices":[{"message":{"content":"{\"movies\":[\"General1\",\"General2\",\"General3\"]}"}}]}`))
	}))
	defer server.Close()

	svc := &GroqService{
		apiKey: "test-key",
		client: &http.Client{Timeout: 5 * time.Second},
	}

	result, err := svc.GenerateGeneralRecommendation()

	require.NoError(t, err)
	assert.Contains(t, result, "General1")
	assert.Contains(t, result, "General2")
	assert.Contains(t, result, "General3")
}