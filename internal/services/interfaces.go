package services

import (
	"context"
	"time"

	"github.com/redis/go-redis/v9"
)

type MovieService interface {
	Search(query string) ([]TMDBMovie, error)
	GetByID(id int) (*MovieDetails, error)
	SearchMovies(userID *uint, query string) ([]MovieResult, error)
	GetMovieDetails(userID *uint, id int) (*MovieDetails, error)
}

type LLMService interface {
	GenerateRecommendation(favorites []string, excluded map[string]bool) ([]string, error)
	GenerateGeneralRecommendation() (string, error)
}

type FavoritesService interface {
	ListFavorites(userID uint) ([]FavoriteResponse, error)
	AddFavorite(userID uint, tmdbID int) error
	DeleteFavorite(userID uint, tmdbID int) error
	CheckIfFavorite(userID uint, tmdbID int) bool
}

type RecommendationService interface {
	RequestNewRecommendation(userID uint) (string, error)
	GetRecommendationHistory(userID uint) ([]RecommendationResponse, error)
	GetRecommendationByJobID(jobID string, userID uint) (*RecommendationResponse, error)
	ProcessRecommendationWorker(jobID string, userID uint)
}

type CacheService interface {
	Set(ctx context.Context, key string, value interface{}, expiration time.Duration) error
	Get(ctx context.Context, key string) (string, error)
	Del(ctx context.Context, keys ...string) error
	SetNX(ctx context.Context, key string, value interface{}, expiration time.Duration) (bool, error)
	BRPop(ctx context.Context, timeout time.Duration, keys ...string) ([]string, error)
	LPush(ctx context.Context, key string, values ...interface{}) error
	Publish(ctx context.Context, channel string, message interface{}) error
	Subscribe(ctx context.Context, channels ...string) *redis.PubSub
	Ping(ctx context.Context) error
}

type DatabaseService interface {
	Transaction(fc func(tx DatabaseService) error) error
	First(dest interface{}, conds ...interface{}) DatabaseService
	Where(query interface{}, args ...interface{}) DatabaseService
	Preload(query string, args ...interface{}) DatabaseService
	Find(dest interface{}, conds ...interface{}) DatabaseService
	Create(value interface{}) DatabaseService
	Update(column string, value interface{}) DatabaseService
	Delete(value interface{}, conds ...interface{}) DatabaseService
	Model(value interface{}) DatabaseService
	Count(dest interface{}) DatabaseService
	Pluck(column string, dest interface{}) DatabaseService
	Order(value interface{}) DatabaseService
	Error() error
}
