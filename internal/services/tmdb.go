package services

import (
	"encoding/json"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"strings"
	"time"
)

type TMDBMovie struct {
	ID   int    `json:"id"`
	Title string `json:"title"`
	PosterPath string `json:"poster_path"`
}

func newHTTPClient() *http.Client {
	transport := &http.Transport{
		DialContext: (&net.Dialer{
			Timeout:   30 * time.Second,
			KeepAlive: 30 * time.Second,
			DualStack: false,
		}).DialContext,
		MaxIdleConns:    100,
		IdleConnTimeout: 90 * time.Second,
		TLSHandshakeTimeout: 10 * time.Second,
		ExpectContinueTimeout: 1 * time.Second,
	}
	return &http.Client{Transport: transport, Timeout: 30 * time.Second}
}

func SearchTMDBMovies(query string) ([]TMDBMovie, error) {
	apiKey := os.Getenv("TMDB_API_KEY")
	if apiKey == "" {
		log.Println("TMDB_API_KEY no configurada")
		return nil, nil
	}

	// Formatear query para URL: reemplazar espacios por "+"
	formattedQuery := strings.ReplaceAll(query, " ", "+")

	// Construir URL con language=es-ES
	url := fmt.Sprintf("https://api.themoviedb.org/3/search/movie?api_key=%s&query=%s&language=es-ES", apiKey, formattedQuery)

	// LOG: URL formateada (key parcialmente ocultada para seguridad)
	maskedKey := apiKey[:4] + "..." + apiKey[len(apiKey)-4:]
	log.Printf("SearchTMDBMovies - URL formateada: https://api.themoviedb.org/3/search/movie?api_key=...&query=%s&language=es-ES", formattedQuery)
	log.Printf("SearchTMDBMovies - Usando key masked: %s", maskedKey)

	client := newHTTPClient()
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		log.Printf("SearchTMDBMovies - Error creando request: %v", err)
		return nil, err
	}
	resp, err := client.Do(req)
	if err != nil {
		log.Printf("SearchTMDBMovies - Error http.Get: %v", err)
		return nil, err
	}
	defer resp.Body.Close()

	// LOG: StatusCode de la respuesta
	log.Printf("SearchTMDBMovies - StatusCode respuesta: %d", resp.StatusCode)

	var tmdbResult struct {
		Results []TMDBMovie `json:"results"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&tmdbResult); err != nil {
		log.Printf("SearchTMDBMovies - Error decodificando JSON: %v", err)
		return nil, err
	}

	// LOG: Cantidad de resultados devueltos
	log.Printf("SearchTMDBMovies - Resultados devueltos: %d", len(tmdbResult.Results))

	return tmdbResult.Results, nil
}
