package models

import "gorm.io/gorm"

// User - modelo con id auto-incrementable y username único
type User struct {
	gorm.Model
	Username     string `gorm:"uniqueIndex;not null"`
	PasswordHash string `gorm:"not null"`
}

// Movie - tabla normalizada de películas
type Movie struct {
	gorm.Model
	TMDBID     int    `gorm:"uniqueIndex;not null"`
	Title      string `gorm:"not null"`
	PosterPath string `gorm:"type:varchar(255)"`
}

// Favorite - películas favoritas con relación a Movie por MovieID foreign key
// El índice único ignora los borrados (soft delete) para poder volver a guardarlos.
type Favorite struct {
	gorm.Model
	UserID  uint  `gorm:"index;uniqueIndex:idx_favorites_user_movie,where:deleted_at IS NULL"`
	MovieID uint  `gorm:"index;not null;uniqueIndex:idx_favorites_user_movie,where:deleted_at IS NULL"`
	Movie   Movie `gorm:"foreignKey:MovieID"`
}

// Recommendation - películas recomendadas por LLM, persistidas en PostgreSQL
type Recommendation struct {
	gorm.Model
	UserID  uint  `gorm:"index"`
	MovieID uint  `gorm:"index;not null"`
	Movie   Movie `gorm:"foreignKey:MovieID"`
}
