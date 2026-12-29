package services

import (
	"log/slog"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
)

type MovieResult struct {
	TMDBMovie
	IsFavorite bool `json:"favorite"`
}

func SearchMovies(userID *uint, query string) ([]MovieResult, error) {
	movies, err := SearchTMDBMovies(query)
	if err != nil {
		return nil, err
	}
	return withFavorites(userID, movies), nil
}

func TrendingMovies(userID *uint) ([]MovieResult, error) {
	movies, err := GetTrendingTMDBMovies()
	if err != nil {
		return nil, err
	}
	return withFavorites(userID, movies), nil
}

func withFavorites(userID *uint, movies []TMDBMovie) []MovieResult {
	favorites := make(map[int]bool)
	if userID != nil {
		favorites = favoriteTMDBIDs(*userID, movies)
	}
	response := make([]MovieResult, len(movies))
	for i, m := range movies {
		response[i] = MovieResult{TMDBMovie: m, IsFavorite: favorites[m.ID]}
	}
	return response
}

// favoriteTMDBIDs indica cuáles de esas películas son favoritas, con una sola consulta.
func favoriteTMDBIDs(userID uint, movies []TMDBMovie) map[int]bool {
	favorites := make(map[int]bool)
	db := config.GetDB()
	if db == nil {
		return favorites
	}
	ids := make([]int, len(movies))
	for i, m := range movies {
		ids[i] = m.ID
	}
	var saved []int
	if err := db.Model(&models.Favorite{}).
		Joins("JOIN movies ON movies.id = favorites.movie_id").
		Where("favorites.user_id = ? AND movies.tmdb_id IN ?", userID, ids).
		Pluck("movies.tmdb_id", &saved).Error; err != nil {
		slog.Error("error consultando favoritos", "user_id", userID, "error", err)
	}
	for _, id := range saved {
		favorites[id] = true
	}
	return favorites
}

func GetMovieDetails(userID *uint, id int) (*MovieDetails, error) {
	return GetTMDBMovieByID(id)
}

func CheckIfFavoriteInDB(userID uint, tmdbID int) bool {
	db := config.GetDB()
	if db == nil {
		return false
	}
	var count int64
	db.Model(&models.Favorite{}).
		Joins("JOIN movies ON movies.id = favorites.movie_id").
		Where("favorites.user_id = ? AND movies.tmdb_id = ?", userID, tmdbID).
		Count(&count)
	return count > 0
}
