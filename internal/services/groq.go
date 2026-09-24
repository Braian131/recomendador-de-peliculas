package services

import (
	"context"
	"encoding/json"
	"errors"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"microservicio-peliculas/internal/config"
)

var ErrMissingAPIKey = errors.New("GROQ_API_KEY no configurada")

type GroqService struct {
	apiKey string
	client *http.Client
}

func NewGroqService() *GroqService {
	apiKey := os.Getenv("GROQ_API_KEY")
	if apiKey == "" {
		log.Println("GROQ_API_KEY no configurada")
	}
	return &GroqService{
		apiKey: apiKey,
		client: &http.Client{Timeout: 30 * time.Second},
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

	url := "https://api.groq.com/openai/v1/chat/completions"
	req, err := http.NewRequestWithContext(ctx, "POST", url, strings.NewReader(string(bodyBytes)))
	if err != nil {
		log.Printf("error creando request groq: %v", err)
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := s.client.Do(req)
	if err != nil {
		if errors.Is(err, context.DeadlineExceeded) {
			return "", ErrMissingAPIKey
		}
		log.Printf("error calling groq: %v", err)
		return "", err
	}
	defer resp.Body.Close()

	var groqResp struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&groqResp); err != nil {
		log.Printf("error decodificando respuesta groq: %v", err)
		return "", err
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

	url := "https://api.groq.com/openai/v1/chat/completions"
	req, err := http.NewRequestWithContext(ctx, "POST", url, strings.NewReader(string(bodyBytes)))
	if err != nil {
		log.Printf("error creando request groq: %v", err)
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := s.client.Do(req)
	if err != nil {
		if errors.Is(err, context.DeadlineExceeded) {
			return "", ErrMissingAPIKey
		}
		log.Printf("error calling groq: %v", err)
		return "", err
	}
	defer resp.Body.Close()

	var groqResp struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&groqResp); err != nil {
		log.Printf("error decodificando respuesta groq: %v", err)
		return "", err
	}

	if len(groqResp.Choices) > 0 {
		return groqResp.Choices[0].Message.Content, nil
	}

	return `{"movies":[]}`, nil
}