package config

import (
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"os"

	"github.com/redis/go-redis/v9"
)

var DB *gorm.DB
var Rdb *redis.Client

func Init() {
	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		dbURL = "postgres://user:password@localhost:5432/movies?sslmode=disable"
	}

	var err error
	DB, err = gorm.Open(postgres.Open(dbURL), &gorm.Config{})
	if err != nil {
		panic("fallo al conectar a la base de datos: " + err.Error())
	}

	Rdb = redis.NewClient(&redis.Options{
		Addr: "localhost:6379",
	})
}

func GetDB() *gorm.DB {
	return DB
}

func GetRedis() *redis.Client {
	return Rdb
}