package services

import (
	"bytes"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"microservicio-peliculas/internal/config"
)

func TestSearchTMDBMovies_MissingAPIKey(t *testing.T) {
	os.Unsetenv("TMDB_API_KEY")
	defer os.Setenv("TMDB_API_KEY", "test-key")

	movies, err := SearchTMDBMovies("test query")

	assert.Error(t, err)
	assert.Nil(t, movies)
	assert.Contains(t, err.Error(), "TMDB_API_KEY no configurada")
}

func TestSearchTMDBMovies_Success(t *testing.T) {
	os.Setenv("TMDB_API_KEY", "test-key")
	os.Setenv("TMDB_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_tmdb_success.db?cache=shared")
	defer func() {
		os.Unsetenv("TMDB_API_KEY")
		os.Unsetenv("TMDB_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_tmdb_success.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		assert.Equal(t, "/search/movie", r.URL.Path)
		assert.Equal(t, "test-key", r.URL.Query().Get("api_key"))
		assert.Equal(t, "Lilo & Stitch #2", r.URL.Query().Get("query"))
		assert.Equal(t, "es-ES", r.URL.Query().Get("language"))

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"results":[{"id":123,"title":"Test Movie","poster_path":"/path.jpg"}]}`))
	}))
	defer server.Close()

	os.Setenv("TMDB_BASE_URL", server.URL)
	config.Init()

	movies, err := SearchTMDBMovies("Lilo & Stitch #2")

	require.NoError(t, err)
	require.Len(t, movies, 1)
	assert.Equal(t, 123, movies[0].ID)
	assert.Equal(t, "Test Movie", movies[0].Title)
	assert.Equal(t, "/path.jpg", movies[0].PosterPath)
}

func TestSearchTMDBMovies_EmptyResults(t *testing.T) {
	os.Setenv("TMDB_API_KEY", "test-key")
	os.Setenv("TMDB_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_tmdb_empty.db?cache=shared")
	defer func() {
		os.Unsetenv("TMDB_API_KEY")
		os.Unsetenv("TMDB_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_tmdb_empty.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"results":[]}`))
	}))
	defer server.Close()

	os.Setenv("TMDB_BASE_URL", server.URL)
	config.Init()

	movies, err := SearchTMDBMovies("nonexistent")

	require.NoError(t, err)
	assert.Empty(t, movies)
}

func TestSearchTMDBMovies_HTTPError(t *testing.T) {
	os.Setenv("TMDB_API_KEY", "test-key")
	os.Setenv("TMDB_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_tmdb_http.db?cache=shared")
	defer func() {
		os.Unsetenv("TMDB_API_KEY")
		os.Unsetenv("TMDB_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_tmdb_http.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
	}))
	defer server.Close()

	os.Setenv("TMDB_BASE_URL", server.URL)
	config.Init()

	movies, err := SearchTMDBMovies("test")

	assert.Error(t, err)
	assert.Nil(t, movies)
}

func TestGetTMDBMovieByID_MissingAPIKey(t *testing.T) {
	os.Unsetenv("TMDB_API_KEY")
	defer os.Setenv("TMDB_API_KEY", "test-key")

	movie, err := GetTMDBMovieByID(123)

	assert.Error(t, err)
	assert.Nil(t, movie)
	assert.Contains(t, err.Error(), "TMDB_API_KEY no configurada")
}

func TestGetTMDBMovieByID_Success(t *testing.T) {
	os.Setenv("TMDB_API_KEY", "test-key")
	os.Setenv("TMDB_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_tmdb_get.db?cache=shared")
	defer func() {
		os.Unsetenv("TMDB_API_KEY")
		os.Unsetenv("TMDB_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_tmdb_get.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		assert.Equal(t, "/movie/123", r.URL.Path)
		assert.Equal(t, "test-key", r.URL.Query().Get("api_key"))
		assert.Equal(t, "es-ES", r.URL.Query().Get("language"))

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"id":123,"title":"Test Movie","original_title":"Original","overview":"Desc","release_date":"2023-01-01","runtime":120,"vote_average":8.5,"vote_count":100,"popularity":50.0,"poster_path":"/poster.jpg","backdrop_path":"/backdrop.jpg","genres":[{"id":28,"name":"Action"}]}`))
	}))
	defer server.Close()

	os.Setenv("TMDB_BASE_URL", server.URL)
	config.Init()

	movie, err := GetTMDBMovieByID(123)

	require.NoError(t, err)
	require.NotNil(t, movie)
	assert.Equal(t, 123, movie.ID)
	assert.Equal(t, "Test Movie", movie.Title)
	assert.Equal(t, "Original", movie.OriginalTitle)
	assert.Equal(t, "Desc", movie.Overview)
	assert.Equal(t, "2023-01-01", movie.ReleaseDate)
	assert.Equal(t, 120, movie.Runtime)
	assert.Equal(t, 8.5, movie.VoteAverage)
	assert.Equal(t, 100, movie.VoteCount)
	assert.Equal(t, 50.0, movie.Popularity)
	assert.Equal(t, "/poster.jpg", movie.PosterPath)
	assert.Equal(t, "/backdrop.jpg", movie.BackdropPath)
	assert.Len(t, movie.Genres, 1)
	assert.Equal(t, 28, movie.Genres[0].ID)
	assert.Equal(t, "Action", movie.Genres[0].Name)
}

func TestGetTMDBMovieByID_NotFound(t *testing.T) {
	os.Setenv("TMDB_API_KEY", "test-key")
	os.Setenv("TMDB_BASE_URL", "http://localhost:0")
	os.Setenv("DATABASE_URL", "file:test_tmdb_notfound.db?cache=shared")
	defer func() {
		os.Unsetenv("TMDB_API_KEY")
		os.Unsetenv("TMDB_BASE_URL")
		os.Unsetenv("DATABASE_URL")
		os.Remove("test_tmdb_notfound.db")
	}()

	config.Init()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusNotFound)
		w.Write([]byte(`{"success":false,"status_code":34,"status_message":"The resource you requested could not be found."}`))
	}))
	defer server.Close()

	os.Setenv("TMDB_BASE_URL", server.URL)
	config.Init()

	movie, err := GetTMDBMovieByID(999)

	assert.ErrorIs(t, err, ErrMovieNotFound)
	assert.Nil(t, movie)
}

func TestTMDBConnectionErrorHidesAPIKey(t *testing.T) {
	t.Setenv("TMDB_API_KEY", "clave-secreta")
	oldCfg, oldLog := config.Cfg, slog.Default()
	defer func() { config.Cfg = oldCfg; slog.SetDefault(oldLog) }()
	config.Cfg = &config.AppConfig{TMDBBaseURL: "http://127.0.0.1:1"}
	var logs bytes.Buffer
	slog.SetDefault(slog.New(slog.NewTextHandler(&logs, nil)))

	_, searchErr := SearchTMDBMovies("test")
	_, detailErr := GetTMDBMovieByID(1)

	require.Error(t, searchErr)
	require.Error(t, detailErr)
	assert.NotEmpty(t, logs.String())
	assert.NotContains(t, logs.String()+searchErr.Error()+detailErr.Error(), "clave-secreta")
}
