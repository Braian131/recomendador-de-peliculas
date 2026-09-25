package services

import (
	"microservicio-peliculas/internal/config"
	"github.com/redis/go-redis/v9"
)

func GetRedisClient() *redis.Client {
	return config.GetRedis()
}