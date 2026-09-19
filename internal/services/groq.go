package services

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"os"
	"strings"
	"time"
)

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

func (s *GroqService) GenerateRecommendation(movies []string, customPrompt string) (string, error) {
	if s.apiKey == "" {
		return "", nil
	}
	ctx := context.Background()

	prompt := customPrompt
	if prompt == "" {
		prompt = "Genera una recomendación de películas basada en estas favoritas del usuario:\n"
		for _, m := range movies {
			prompt += "- " + m + "\n"
		}
		prompt += "\nNo recomiendes ninguna película que ya esté en la lista de excluidas/recomendadas previamente. "
		prompt += "Devuelve únicamente un JSON con la formato: {\"movies\": [\"Title1\", \"Title2\"]}. No incluyas explicaciones ni razones."
	}

	body := map[string]interface{}{
		"model": "openai/gpt-oss-20b",
		"messages": []map[string]string{
			{"role": "user", "content": prompt},
		},
		"temperature": 0.7,
	}
	bodyBytes, _ := json.Marshal(body)

	url := "https://api.groq.com/openai/v1/chat/completions"
	req, err := http.NewRequest("POST", url, strings.NewReader(string(bodyBytes)))
	if err != nil {
		log.Printf("error creando request groq: %v", err)
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := s.client.Do(req)
	if err != nil {
		select {
		case <-ctx.Done():
			log.Printf("groq request timed out or context cancelled: %v", ctx.Err())
			return "", ctx.Err()
		default:
			log.Printf("error calling groq: %v", err)
			return "", err
		}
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
		select {
		case <-ctx.Done():
			log.Printf("groq response decode timed out or context cancelled: %v", ctx.Err())
			return "", ctx.Err()
		default:
			log.Printf("error decodificando respuesta groq: %v", err)
			return "", err
		}
	}

	if len(groqResp.Choices) > 0 {
		return groqResp.Choices[0].Message.Content, nil
	}

	return "No hay recomendación disponible", nil
}

func (s *GroqService) GenerateGeneralRecommendation() (string, error) {
	if s.apiKey == "" {
		return `{"movies":[]}`, nil
	}
	ctx := context.Background()

	prompt := "Recomienda 3 películas populares, clásicas o aclamadas por la crítica que existan seguro en TMDB. Devuelve únicamente un JSON con el formato: {\"movies\": [\"Titulo1\", \"Titulo2\", \"Titulo3\"]}. No incluyas explicaciones ni texto adicional."

	body := map[string]interface{}{
		"model": "openai/gpt-oss-20b",
		"messages": []map[string]string{
			{"role": "user", "content": prompt},
		},
		"temperature": 0.7,
	}
	bodyBytes, _ := json.Marshal(body)

	url := "https://api.groq.com/openai/v1/chat/completions"
	req, err := http.NewRequest("POST", url, strings.NewReader(string(bodyBytes)))
	if err != nil {
		log.Printf("error creando request groq: %v", err)
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := s.client.Do(req)
	if err != nil {
		select {
		case <-ctx.Done():
			log.Printf("groq request timed out or context cancelled: %v", ctx.Err())
			return "", ctx.Err()
		default:
			log.Printf("error calling groq: %v", err)
			return "", err
		}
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
		select {
		case <-ctx.Done():
			log.Printf("groq response decode timed out or context cancelled: %v", ctx.Err())
			return "", ctx.Err()
		default:
			log.Printf("error decodificando respuesta groq: %v", err)
			return "", err
		}
	}

	if len(groqResp.Choices) > 0 {
		return groqResp.Choices[0].Message.Content, nil
	}

	return `{"movies":[]}`, nil
}
