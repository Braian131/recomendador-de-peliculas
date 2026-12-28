package handlers

import (
	"context"
	"encoding/json"
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/middleware"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/queue"
)

var (
	mr         *miniredis.Miniredis
	groqStatus atomic.Int64
	groqMovies atomic.Value // []string
	lockHeld   atomic.Bool

	trendingStatus atomic.Int64

	subscribedBeforeEnqueue atomic.Bool
)

// tmdbIDs es el catálogo que responde el TMDB simulado.
var tmdbIDs = map[string]int{"Favorita": 1, "Nueva": 2, "Otra": 3}

func fakeAPIs(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path == "/search/movie" {
		title := r.URL.Query().Get("query")
		fmt.Fprintf(w, `{"results":[{"id":%d,"title":%q}]}`, tmdbIDs[title], title)
		return
	}
	if r.URL.Path == "/trending/movie/week" {
		w.WriteHeader(int(trendingStatus.Load()))
		fmt.Fprint(w, `{"results":[{"id":10,"title":"Guardada","vote_average":7.5,"backdrop_path":"/f.jpg"},{"id":11,"title":"Sin guardar"}]}`)
		return
	}
	for _, key := range mr.Keys() {
		if strings.HasPrefix(key, "lock:reco:") {
			lockHeld.Store(true)
		}
	}
	w.WriteHeader(int(groqStatus.Load()))
	content, _ := json.Marshal(map[string]any{"movies": groqMovies.Load()})
	json.NewEncoder(w).Encode(map[string]any{
		"choices": []any{map[string]any{"message": map[string]any{"content": string(content)}}},
	})
}

// enqueueHook registra si ya había un suscriptor cuando se encoló el trabajo.
type enqueueHook struct{}

func (enqueueHook) DialHook(next redis.DialHook) redis.DialHook { return next }
func (enqueueHook) ProcessPipelineHook(next redis.ProcessPipelineHook) redis.ProcessPipelineHook {
	return next
}
func (enqueueHook) ProcessHook(next redis.ProcessHook) redis.ProcessHook {
	return func(ctx context.Context, cmd redis.Cmder) error {
		if cmd.Name() == "lpush" {
			subscribedBeforeEnqueue.Store(len(mr.PubSubChannels("reco_done:*")) > 0)
		}
		return next(ctx, cmd)
	}
}

func TestMain(m *testing.M) {
	gin.SetMode(gin.TestMode)

	var err error
	if mr, err = miniredis.Run(); err != nil {
		panic(err)
	}
	apis := httptest.NewServer(http.HandlerFunc(fakeAPIs))
	host, port, _ := net.SplitHostPort(mr.Addr())

	os.Setenv("DATABASE_URL", "file:handlers_test?mode=memory&cache=shared")
	os.Setenv("REDIS_HOST", host)
	os.Setenv("REDIS_PORT", port)
	os.Setenv("GROQ_API_KEY", "test")
	os.Setenv("TMDB_API_KEY", "test")
	os.Setenv("GROQ_BASE_URL", apis.URL)
	os.Setenv("TMDB_BASE_URL", apis.URL)
	os.Unsetenv("JWT_SECRET")

	config.Init()
	config.Rdb.AddHook(enqueueHook{})
	queue.StartWorker()

	os.Exit(m.Run())
}

func newUser(t *testing.T) models.User {
	t.Helper()
	user := models.User{Username: t.Name(), PasswordHash: "x"}
	require.NoError(t, config.DB.Create(&user).Error)
	return user
}

func requestRecommendation(t *testing.T, userID uint, status int, movies ...string) (*httptest.ResponseRecorder, time.Duration) {
	t.Helper()
	groqStatus.Store(int64(status))
	groqMovies.Store(movies)
	lockHeld.Store(false)
	subscribedBeforeEnqueue.Store(false)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/recommendations/new", nil)
	c.Set("user_id", userID)

	start := time.Now()
	RecommendationsNew(c)
	return w, time.Since(start)
}

func TestRecommendationsNew_Completed(t *testing.T) {
	w, elapsed := requestRecommendation(t, newUser(t).ID, http.StatusOK, "Nueva")

	assert.Equal(t, http.StatusOK, w.Code)
	assert.Contains(t, w.Body.String(), `"title":"Nueva"`)
	assert.Less(t, elapsed, 10*time.Second)
	assert.True(t, subscribedBeforeEnqueue.Load(), "debe suscribirse antes de encolar")
	assert.True(t, lockHeld.Load(), "el lock debe seguir tomado mientras se procesa")
}

func TestRecommendationsNew_GroqErrorIsReportedWithoutWaiting(t *testing.T) {
	w, elapsed := requestRecommendation(t, newUser(t).ID, http.StatusInternalServerError)

	assert.Equal(t, http.StatusInternalServerError, w.Code)
	assert.Contains(t, w.Body.String(), "error consultando el modelo de IA")
	assert.Less(t, elapsed, 10*time.Second)
}

func TestRecommendationsNew_LockedUserIsReported(t *testing.T) {
	user := newUser(t)
	lock := fmt.Sprintf("lock:reco:%d", user.ID)
	require.NoError(t, mr.Set(lock, "otro-job"))
	defer mr.Del(lock)

	w, elapsed := requestRecommendation(t, user.ID, http.StatusOK, "Nueva")

	assert.Equal(t, http.StatusInternalServerError, w.Code)
	assert.Contains(t, w.Body.String(), "ya hay una recomendación en curso")
	assert.Less(t, elapsed, 10*time.Second)
}

func TestRecommendationsNew_SkipsFavorites(t *testing.T) {
	user := newUser(t)
	movie := models.Movie{TMDBID: tmdbIDs["Favorita"], Title: "Favorita"}
	require.NoError(t, config.DB.Create(&movie).Error)
	require.NoError(t, config.DB.Create(&models.Favorite{UserID: user.ID, MovieID: movie.ID}).Error)

	w, _ := requestRecommendation(t, user.ID, http.StatusOK, "Favorita", "Otra")

	assert.Equal(t, http.StatusOK, w.Code)
	assert.Contains(t, w.Body.String(), `"title":"Otra"`)
}

// Sin JWT_SECRET, los tokens emitidos deben ser aceptados por el middleware.
func TestTokensAreAcceptedWithoutJWTSecret(t *testing.T) {
	r := gin.New()
	r.POST("/users/register", Register)
	r.POST("/users/login", Login)
	r.GET("/privado", middleware.AuthMiddleware(), func(c *gin.Context) { c.Status(http.StatusOK) })

	for _, path := range []string{"/users/register", "/users/login"} {
		w := httptest.NewRecorder()
		r.ServeHTTP(w, httptest.NewRequest(http.MethodPost, path, strings.NewReader(`{"username":"jwt-user","password":"secreto1"}`)))
		require.Equal(t, http.StatusOK, w.Code, path)

		var body struct{ Token string }
		require.NoError(t, json.Unmarshal(w.Body.Bytes(), &body))

		req := httptest.NewRequest(http.MethodGet, "/privado", nil)
		req.Header.Set("Authorization", "Bearer "+body.Token)
		w = httptest.NewRecorder()
		r.ServeHTTP(w, req)
		assert.Equal(t, http.StatusOK, w.Code, path)
	}
}

func TestTrending(t *testing.T) {
	user := newUser(t)
	movie := models.Movie{TMDBID: 10, Title: "Guardada"}
	require.NoError(t, config.DB.Create(&movie).Error)
	require.NoError(t, config.DB.Create(&models.Favorite{UserID: user.ID, MovieID: movie.ID}).Error)

	get := func(status int, userID any) *httptest.ResponseRecorder {
		trendingStatus.Store(int64(status))
		w := httptest.NewRecorder()
		c, _ := gin.CreateTestContext(w)
		c.Request = httptest.NewRequest(http.MethodGet, "/trending", nil)
		if userID != nil {
			c.Set("user_id", userID)
		}
		Trending(c)
		return w
	}

	w := get(http.StatusOK, user.ID)
	assert.Equal(t, http.StatusOK, w.Code)
	assert.JSONEq(t, `[
		{"id":10,"title":"Guardada","poster_path":"","backdrop_path":"/f.jpg","overview":"","release_date":"","vote_average":7.5,"favorite":true},
		{"id":11,"title":"Sin guardar","poster_path":"","backdrop_path":"","overview":"","release_date":"","vote_average":0,"favorite":false}
	]`, w.Body.String())

	assert.NotContains(t, get(http.StatusOK, nil).Body.String(), `"favorite":true`, "sin usuario no hay favoritos")
	assert.Equal(t, http.StatusInternalServerError, get(http.StatusUnauthorized, nil).Code, "un error de TMDB no es una lista vacía")
}
