package services

import (
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"strings"

	"microservicio-peliculas/internal/config"
)

var ErrMissingTMDBKey = errors.New("TMDB_API_KEY no configurada")

type TMDBMovie struct {
	ID     int    `json:"id"`
	Title  string `json:"title"`
	PosterPath string `json:"poster_path,omitempty"`
}

type MovieDetails struct {
	ID            int     `json:"id"`
	Title         string  `json:"title"`
	OriginalTitle string  `json:"original_title"`
	Overview      string  `json:"overview"`
	ReleaseDate   string  `json:"release_date"`
	Runtime       int     `json:"runtime"`
	VoteAverage   float64 `json:"vote_average"`
	VoteCount     int     `json:"vote_count"`
	Popularity    float64 `json:"popularity"`
	PosterPath    string  `json:"poster_path"`
	BackdropPath  string  `json:"backdrop_path"`
	Genres        []struct {
		ID   int    `json:"id"`
		Name string `json:"name"`
	} `json:"genres"`
}

func getClient() *http.Client {
	return config.GetHTTPClient()
}

func SearchTMDBMovies(query string) ([]TMDBMovie, error) {
	apiKey := os.Getenv("TMDB_API_KEY")
	if apiKey == "" {
		return nil, ErrMissingTMDBKey
	}

	formattedQuery := strings.ReplaceAll(query, " ", "+")
	url := fmt.Sprintf("%s/search/movie?api_key=%s&query=%s&language=es-ES", config.Cfg.TMDBBaseURL, apiKey, formattedQuery)

	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		slog.Error("search_tmdb_movies_request_error", "query", query, "error", err)
		return nil, err
	}

	client := getClient()
	resp, err := client.Do(req)
	if err != nil {
		slog.Error("search_tmdb_movies_http_error", "query", query, "error", err)
		return nil, err
	}
	defer resp.Body.Close()

	var tmdbResult struct {
		Results []TMDBMovie `json:"results"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&tmdbResult); err != nil {
		slog.Error("search_tmdb_movies_decode_error", "query", query, "error", err)
		return nil, err
	}

	slog.Info("search_tmdb_movies_completed", "query", query, "results_count", len(tmdbResult.Results))
	return tmdbResult.Results, nil
}

func GetTMDBMovieByID(id int) (*MovieDetails, error) {
	apiKey := os.Getenv("TMDB_API_KEY")
	if apiKey == "" {
		return nil, ErrMissingTMDBKey
	}

	url := fmt.Sprintf("%s/movie/%d?api_key=%s&language=es-ES", config.Cfg.TMDBBaseURL, id, apiKey)

	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		slog.Error("get_tmdb_movie_by_id_request_error", "id", id, "error", err)
		return nil, err
	}

	client := getClient()
	resp, err := client.Do(req)
	if err != nil {
		slog.Error("get_tmdb_movie_by_id_http_error", "id", id, "error", err)
		return nil, err
	}
	defer resp.Body.Close()

	var tmdbResult MovieDetails
	if err := json.NewDecoder(resp.Body).Decode(&tmdbResult); err != nil {
		slog.Error("get_tmdb_movie_by_id_decode_error", "id", id, "error", err)
		return nil, err
	}

	slog.Info("get_tmdb_movie_by_id_completed", "id", id, "title", tmdbResult.Title)
	return &tmdbResult, nil
}