package services

import (
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
)

type MovieResult struct {
	ID          int
	Title       string
	PosterPath  string
	IsFavorite  bool
}

func SearchMovies(userID *uint, query string) ([]MovieResult, error) {
	movies, err := SearchTMDBMovies(query)
	if err != nil {
		return nil, err
	}

	var response []MovieResult
	for _, m := range movies {
		item := MovieResult{
			ID:          m.ID,
			Title:       m.Title,
			PosterPath:  m.PosterPath,
			IsFavorite:  false,
		}

		if userID != nil {
			item.IsFavorite = CheckIfFavoriteInDB(*userID, m.ID)
		}

		response = append(response, item)
	}

	return response, nil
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