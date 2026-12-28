package services

import (
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"net/url"
	"os"

	"microservicio-peliculas/internal/config"
)

var ErrMissingTMDBKey = errors.New("TMDB_API_KEY no configurada")

type TMDBMovie struct {
	ID           int     `json:"id"`
	Title        string  `json:"title"`
	PosterPath   string  `json:"poster_path"`
	BackdropPath string  `json:"backdrop_path"`
	Overview     string  `json:"overview"`
	ReleaseDate  string  `json:"release_date"`
	VoteAverage  float64 `json:"vote_average"`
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
	return listTMDBMovies("/search/movie", url.Values{"query": {query}})
}

// GetTrendingTMDBMovies devuelve las películas en tendencia de la semana.
func GetTrendingTMDBMovies() ([]TMDBMovie, error) {
	return listTMDBMovies("/trending/movie/week", url.Values{})
}

func listTMDBMovies(path string, params url.Values) ([]TMDBMovie, error) {
	var tmdbResult struct {
		Results []TMDBMovie `json:"results"`
	}
	if err := getTMDB(path, params, &tmdbResult); err != nil {
		return nil, err
	}
	return tmdbResult.Results, nil
}

// GetTMDBMovieByID devuelve ErrMovieNotFound si la película no existe en TMDB.
func GetTMDBMovieByID(id int) (*MovieDetails, error) {
	var movie MovieDetails
	if err := getTMDB(fmt.Sprintf("/movie/%d", id), url.Values{}, &movie); err != nil {
		return nil, err
	}
	return &movie, nil
}

func getTMDB(path string, params url.Values, out any) error {
	apiKey := os.Getenv("TMDB_API_KEY")
	if apiKey == "" {
		return ErrMissingTMDBKey
	}
	query := params.Get("query")
	params.Set("api_key", apiKey)
	params.Set("language", "es-ES")

	resp, err := getClient().Get(config.Cfg.TMDBBaseURL + path + "?" + params.Encode())
	if err != nil {
		// url.Error incluye la URL completa, con la api_key.
		var urlErr *url.Error
		if errors.As(err, &urlErr) {
			err = urlErr.Err
		}
		slog.Error("tmdb_http_error", "path", path, "query", query, "error", err)
		return err
	}
	defer resp.Body.Close()

	if resp.StatusCode == http.StatusNotFound {
		return ErrMovieNotFound
	}
	if resp.StatusCode != http.StatusOK {
		slog.Error("tmdb_status_error", "path", path, "query", query, "status", resp.StatusCode)
		return fmt.Errorf("TMDB respondió %d", resp.StatusCode)
	}

	if err := json.NewDecoder(resp.Body).Decode(out); err != nil {
		slog.Error("tmdb_decode_error", "path", path, "query", query, "error", err)
		return err
	}

	slog.Info("tmdb_request_completed", "path", path, "query", query)
	return nil
}
