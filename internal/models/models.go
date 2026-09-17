package models

import "gorm.io/gorm"

// User - modelo con id auto-incrementable y username único
type User struct {
	gorm.Model
	Username  string `gorm:"uniqueIndex;not null"`
	PasswordHash string `gorm:"not null"`
}

// Favorite - películas favoritas con relación a User por UserID foreign key
type Favorite struct {
	gorm.Model
	UserID   uint `gorm:"index"`
	MovieTitle string `gorm:"not null"`
	TMDBID   int    `gorm:"not null"`
	PosterPath string `gorm:"type:varchar(255)" json:"poster_path"`
}

// Recommendation - películas recomendadas por LLM, persistidas en PostgreSQL
type Recommendation struct {
	gorm.Model
	UserID   uint `gorm:"index"`
	TMDBID   int    `gorm:"not null"`
	Title    string `gorm:"not null"`
	PosterPath string `gorm:"type:varchar(255)" json:"poster_path"`
}