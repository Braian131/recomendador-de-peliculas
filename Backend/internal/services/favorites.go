package services

import (
	"errors"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"

	"gorm.io/gorm"
)

var (
	ErrUserNotFound     = errors.New("usuario no encontrado")
	ErrMovieNotFound    = errors.New("película no encontrada en TMDB")
	ErrAlreadyFavorite  = errors.New("esta película ya está en favoritos")
	ErrFavoriteNotFound = errors.New("película no encontrada en favoritos")
)

type FavoriteResponse struct {
	ID         uint   `json:"id"`
	MovieTitle string `json:"movie_title"`
	TMDBID     int    `json:"tmdb_id"`
	PosterPath string `json:"poster_path"`
}

func favoriteToResponse(f models.Favorite) FavoriteResponse {
	return FavoriteResponse{
		ID:         f.ID,
		MovieTitle: f.Movie.Title,
		TMDBID:     f.Movie.TMDBID,
		PosterPath: f.Movie.PosterPath,
	}
}

func ListFavorites(userID uint) ([]FavoriteResponse, error) {
	db := config.GetDB()
	if db == nil {
		return nil, errors.New("base de datos no disponible")
	}

	var favorites []models.Favorite
	if err := db.Preload("Movie").Where("user_id = ?", userID).Find(&favorites).Error; err != nil {
		return nil, err
	}

	var response []FavoriteResponse
	for _, f := range favorites {
		response = append(response, favoriteToResponse(f))
	}

	return response, nil
}

func AddFavorite(userID uint, tmdbID int) error {
	db := config.GetDB()
	if db == nil {
		return errors.New("base de datos no disponible")
	}

	var user models.User
	if err := db.First(&user, "id = ?", userID).Error; err != nil {
		return ErrUserNotFound
	}

	tmdbMovie, err := GetTMDBMovieByID(tmdbID)
	if err != nil || tmdbMovie == nil {
		return ErrMovieNotFound
	}

	return db.Transaction(func(tx *gorm.DB) error {
		var movie models.Movie
		if result := tx.Where("tmdb_id = ?", tmdbID).First(&movie); result.Error != nil {
			movie = models.Movie{
				TMDBID:     tmdbMovie.ID,
				Title:      tmdbMovie.Title,
				PosterPath: tmdbMovie.PosterPath,
			}
			if err := tx.Create(&movie).Error; err != nil {
				return errors.New("error guardando película")
			}
		} else if movie.PosterPath == "" && tmdbMovie.PosterPath != "" {
			if err := tx.Model(&movie).Update("poster_path", tmdbMovie.PosterPath).Error; err != nil {
				return err
			}
		}

		var existingFavorite models.Favorite
		if err := tx.First(&existingFavorite, "user_id = ? AND movie_id = ?", userID, movie.ID).Error; err == nil {
			return ErrAlreadyFavorite
		}

		favorite := models.Favorite{
			UserID:  userID,
			MovieID: movie.ID,
		}
		return tx.Create(&favorite).Error
	})
}

func DeleteFavorite(userID uint, tmdbID int) error {
	db := config.GetDB()
	if db == nil {
		return errors.New("base de datos no disponible")
	}

	var movie models.Movie
	if err := db.First(&movie, "tmdb_id = ?", tmdbID).Error; err != nil {
		return ErrMovieNotFound
	}

	var favorite models.Favorite
	if err := db.First(&favorite, "user_id = ? AND movie_id = ?", userID, movie.ID).Error; err != nil {
		return ErrFavoriteNotFound
	}

	return db.Delete(&favorite).Error
}

func CheckIfFavorite(userID uint, tmdbID int) bool {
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