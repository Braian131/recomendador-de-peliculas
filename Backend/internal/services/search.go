package services

import (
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
	response := make([]MovieResult, len(movies))
	for i, m := range movies {
		response[i] = MovieResult{
			TMDBMovie:  m,
			IsFavorite: userID != nil && CheckIfFavoriteInDB(*userID, m.ID),
		}
	}
	return response
}

func GetMovieDetails(userID *uint, id int) (*MovieDetails, error) {
	movie, err := GetTMDBMovieByID(id)
	if err != nil {
		return nil, err
	}
	if movie == nil {
		return nil, nil
	}

	return movie, nil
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