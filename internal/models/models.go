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
type Favorite struct {
	gorm.Model
	UserID  uint `gorm:"index"`
	MovieID uint `gorm:"index;not null"`
	Movie   Movie `gorm:"foreignKey:MovieID"`
}

// Recommendation - películas recomendadas por LLM, persistidas en PostgreSQL
type Recommendation struct {
	gorm.Model
	UserID  uint `gorm:"index"`
	MovieID uint `gorm:"index;not null"`
	Movie   Movie `gorm:"foreignKey:MovieID"`
}