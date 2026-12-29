package services

import (
	"errors"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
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

	response := make([]FavoriteResponse, 0, len(favorites))
	for _, f := range favorites {
		response = append(response, favoriteToResponse(f))
	}

	return response, nil
}

// FindOrCreateMovie devuelve la película guardada, o la guarda si todavía no está.
func FindOrCreateMovie(db *gorm.DB, tmdbID int, title, posterPath string) (models.Movie, error) {
	var movie models.Movie
	err := db.Where("tmdb_id = ?", tmdbID).First(&movie).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		movie = models.Movie{TMDBID: tmdbID, Title: title, PosterPath: posterPath}
		// Otro pedido puede haberla creado recién: en ese caso se usa la existente.
		if err := db.Clauses(clause.OnConflict{DoNothing: true}).Create(&movie).Error; err != nil {
			return movie, err
		}
		if movie.ID != 0 {
			return movie, nil
		}
		err = db.Where("tmdb_id = ?", tmdbID).First(&movie).Error
	}
	if err != nil {
		return movie, err
	}
	if movie.PosterPath == "" && posterPath != "" {
		err = db.Model(&movie).Update("poster_path", posterPath).Error
	}
	return movie, err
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
	if err != nil {
		return err
	}

	return db.Transaction(func(tx *gorm.DB) error {
		movie, err := FindOrCreateMovie(tx, tmdbMovie.ID, tmdbMovie.Title, tmdbMovie.PosterPath)
		if err != nil {
			return err
		}

		var existingFavorite models.Favorite
		if err := tx.First(&existingFavorite, "user_id = ? AND movie_id = ?", userID, movie.ID).Error; err == nil {
			return ErrAlreadyFavorite
		}

		favorite := models.Favorite{
			UserID:  userID,
			MovieID: movie.ID,
		}
		if err := tx.Create(&favorite).Error; errors.Is(err, gorm.ErrDuplicatedKey) {
			return ErrAlreadyFavorite
		} else if err != nil {
			return err
		}
		return nil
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
