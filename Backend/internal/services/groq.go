package services

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"strings"
	"time"

	"microservicio-peliculas/internal/config"
)

var ErrMissingAPIKey = errors.New("GROQ_API_KEY no configurada")

type GroqService struct {
	apiKey string
}

func NewGroqService() *GroqService {
	apiKey := os.Getenv("GROQ_API_KEY")
	if apiKey == "" {
		slog.Warn("GROQ_API_KEY no configurada")
	}
	return &GroqService{
		apiKey: apiKey,
	}
}

func (s *GroqService) GenerateRecommendation(favorites []string, customPrompt string) (string, error) {
	if s.apiKey == "" {
		return "", ErrMissingAPIKey
	}

	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	prompt := customPrompt
	if prompt == "" {
		prompt = BuildRecommendationPrompt(favorites, make(map[string]bool))
	}

	body := map[string]interface{}{
		"model": config.Cfg.GroqModel,
		"messages": []map[string]string{
			{"role": "user", "content": prompt},
		},
		"temperature": config.Cfg.GroqTemperature,
	}
	bodyBytes, _ := json.Marshal(body)

	url := config.Cfg.GroqBaseURL + "/chat/completions"
	req, err := http.NewRequestWithContext(ctx, "POST", url, strings.NewReader(string(bodyBytes)))
	if err != nil {
		slog.Error("groq_request_creation_error", "error", err)
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	client := config.GetHTTPClient()
	resp, err := client.Do(req)
	if err != nil {
		if errors.Is(err, context.DeadlineExceeded) {
			slog.Warn("groq_request_timeout", "error", err)
			return "", err
		}
		slog.Error("groq_request_error", "error", err)
		return "", err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		slog.Error("groq_bad_status", "status", resp.StatusCode)
		return "", fmt.Errorf("groq API returned status %d", resp.StatusCode)
	}

	var groqResp struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&groqResp); err != nil {
		slog.Error("groq_decode_error", "error", err)
		return "No hay recomendación disponible", nil
	}

	if len(groqResp.Choices) > 0 {
		return groqResp.Choices[0].Message.Content, nil
	}

	return "No hay recomendación disponible", nil
}

func (s *GroqService) GenerateGeneralRecommendation() (string, error) {
	if s.apiKey == "" {
		return "", ErrMissingAPIKey
	}

	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	prompt := BuildGeneralRecommendationPrompt()

	body := map[string]interface{}{
		"model": config.Cfg.GroqModel,
		"messages": []map[string]string{
			{"role": "user", "content": prompt},
		},
		"temperature": config.Cfg.GroqTemperature,
	}
	bodyBytes, _ := json.Marshal(body)

	url := config.Cfg.GroqBaseURL + "/chat/completions"
	req, err := http.NewRequestWithContext(ctx, "POST", url, strings.NewReader(string(bodyBytes)))
	if err != nil {
		slog.Error("groq_request_creation_error", "error", err)
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	client := config.GetHTTPClient()
	resp, err := client.Do(req)
	if err != nil {
		if errors.Is(err, context.DeadlineExceeded) {
			slog.Warn("groq_request_timeout", "error", err)
			return "", err
		}
		slog.Error("groq_request_error", "error", err)
		return "", err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		slog.Error("groq_bad_status", "status", resp.StatusCode)
		return "", fmt.Errorf("groq API returned status %d", resp.StatusCode)
	}

	var groqResp struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&groqResp); err != nil {
		slog.Error("groq_decode_error", "error", err)
		return "No hay recomendación disponible", nil
	}

	if len(groqResp.Choices) > 0 {
		return groqResp.Choices[0].Message.Content, nil
	}

	return `{"movies":[]}`, nil
}