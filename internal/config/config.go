package config

import (
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"os"
)

func godotenvLoad() {
	// Intento simple de cargar .env
}

func GetDB() *gorm.DB {
	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		dbURL = "postgres://user:password@localhost:5432/movies?sslmode=disable"
	}
	
	db, err := gorm.Open(postgres.Open(dbURL), &gorm.Config{})
	if err != nil {
		return nil
	}
	return db
}