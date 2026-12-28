package services

import (
	"github.com/redis/go-redis/v9"
	"microservicio-peliculas/internal/config"
)

func GetRedisClient() *redis.Client {
	return config.GetRedis()
}
