package handlers

import (
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

// getDB returns a gorm DB instance (placeholder - connect real DB in production)
var dbInstance *gorm.DB

func getDB() *gorm.DB {
	if dbInstance != nil {
		return dbInstance
	}
	// Connect to PostgreSQL
	dbURL := "postgres://user:password@localhost:5432/movies?sslmode=disable"
	dialect := postgres.Open(dbURL)
	db, err := gorm.Open(dialect, &gorm.Config{})
	if err != nil {
		return nil
	}
	dbInstance = db
	return db
}