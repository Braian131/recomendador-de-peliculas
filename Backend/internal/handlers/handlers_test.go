package handlers

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"gorm.io/gorm"

	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/middleware"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/queue"
	"microservicio-peliculas/internal/services"
)

var (
	mr         *miniredis.Miniredis
	groqStatus atomic.Int64
	groqMovies atomic.Value // []string
	groqPrompt atomic.Value // string: último pedido recibido
	groqWait   atomic.Value // func(): retiene la respuesta si está definida
	lockHeld   atomic.Bool

	trendingStatus atomic.Int64
	detailStatus   atomic.Int64

	subscribedBeforeEnqueue atomic.Bool
	lockHeldOnPublish       atomic.Bool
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
	if strings.HasPrefix(r.URL.Path, "/movie/") {
		w.WriteHeader(int(detailStatus.Load()))
		fmt.Fprintf(w, `{"id":%s,"title":"Detalle"}`, strings.TrimPrefix(r.URL.Path, "/movie/"))
		return
	}
	body, _ := io.ReadAll(r.Body)
	groqPrompt.Store(string(body))
	for _, key := range mr.Keys() {
		if strings.HasPrefix(key, "lock:reco:") {
			lockHeld.Store(true)
		}
	}
	if wait, ok := groqWait.Load().(func()); ok && wait != nil {
		wait()
	}
	w.WriteHeader(int(groqStatus.Load()))
	content, _ := json.Marshal(map[string]any{"movies": groqMovies.Load()})
	json.NewEncoder(w).Encode(map[string]any{
		"choices": []any{map[string]any{"message": map[string]any{"content": string(content)}}},
	})
}

// enqueueHook registra si ya había un suscriptor al encolar el trabajo y si seguía el bloqueo al avisar que terminó.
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
		if cmd.Name() == "publish" {
			for _, key := range mr.Keys() {
				if strings.HasPrefix(key, "lock:reco:") {
					lockHeldOnPublish.Store(true)
				}
			}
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
	c.Request = httptest.NewRequest(http.MethodPost, "/recommendations", nil)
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

func TestRecommendationsNew_GroqRateLimitIsReported(t *testing.T) {
	w, _ := requestRecommendation(t, newUser(t).ID, http.StatusTooManyRequests)

	assert.Equal(t, http.StatusTooManyRequests, w.Code)
	assert.Contains(t, w.Body.String(), services.ErrGroqRateLimited.Error())
}

func TestRecommendationsNew_LockedUserIsReported(t *testing.T) {
	user := newUser(t)
	lock := fmt.Sprintf("lock:reco:%d", user.ID)
	require.NoError(t, mr.Set(lock, "otro-job"))
	defer mr.Del(lock)

	w, elapsed := requestRecommendation(t, user.ID, http.StatusOK, "Nueva")

	assert.Equal(t, http.StatusConflict, w.Code)
	assert.Contains(t, w.Body.String(), "ya hay una recomendación en curso")
	assert.Less(t, elapsed, 10*time.Second)
}

func TestRecommendationsNew_UsersDoNotWaitForEachOther(t *testing.T) {
	arrived := make(chan struct{}, 2)
	together := make(chan struct{})
	groqWait.Store(func() {
		arrived <- struct{}{}
		select {
		case <-together:
		case <-time.After(5 * time.Second):
		}
	})
	defer groqWait.Store((func())(nil))
	groqStatus.Store(http.StatusInternalServerError)
	groqMovies.Store([]string{})

	var users []uint
	for _, name := range []string{"simultaneo-1", "simultaneo-2"} {
		user := models.User{Username: name, PasswordHash: "x"}
		require.NoError(t, config.DB.Create(&user).Error)
		users = append(users, user.ID)
	}

	var wg sync.WaitGroup
	for _, id := range users {
		wg.Go(func() {
			c, _ := gin.CreateTestContext(httptest.NewRecorder())
			c.Request = httptest.NewRequest(http.MethodPost, "/recommendations", nil)
			c.Set("user_id", id)
			RecommendationsNew(c)
		})
	}

	<-arrived
	select {
	case <-arrived:
	case <-time.After(3 * time.Second):
		t.Error("el segundo pedido esperó a que terminara el primero")
	}
	close(together)
	wg.Wait()
}

// Si se avisa antes de sacar el bloqueo, un pedido inmediato del mismo usuario recibe un 409.
func TestRecommendationsNew_UnlocksBeforeNotifying(t *testing.T) {
	user := newUser(t)
	lockHeldOnPublish.Store(false)

	w, _ := requestRecommendation(t, user.ID, http.StatusOK, "Nueva")
	require.Equal(t, http.StatusOK, w.Code)
	assert.False(t, lockHeldOnPublish.Load(), "al terminar bien")

	lockHeldOnPublish.Store(false)
	w, _ = requestRecommendation(t, user.ID, http.StatusInternalServerError)
	require.Equal(t, http.StatusInternalServerError, w.Code)
	assert.False(t, lockHeldOnPublish.Load(), "al fallar")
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

func TestRecommendationsNew_GeneralExcludesPriorRecommendations(t *testing.T) {
	user := newUser(t)
	w, _ := requestRecommendation(t, user.ID, http.StatusOK, "Nueva")
	require.Equal(t, http.StatusOK, w.Code)
	assert.NotContains(t, groqPrompt.Load(), "Nueva")

	w, _ = requestRecommendation(t, user.ID, http.StatusOK, "Otra")
	require.Equal(t, http.StatusOK, w.Code)
	assert.Contains(t, groqPrompt.Load(), "Nueva")
}

func TestCreateFavorite_TMDBErrorSavesNothing(t *testing.T) {
	user := newUser(t)
	for tmdbStatus, want := range map[int]int{
		http.StatusNotFound:           http.StatusBadRequest,
		http.StatusServiceUnavailable: http.StatusInternalServerError,
	} {
		detailStatus.Store(int64(tmdbStatus))
		w := httptest.NewRecorder()
		c, _ := gin.CreateTestContext(w)
		c.Request = httptest.NewRequest(http.MethodPost, "/favorites", strings.NewReader(`{"tmdb_id":999}`))
		c.Set("user_id", user.ID)
		CreateFavorite(c)
		assert.Equal(t, want, w.Code, "TMDB respondió %d", tmdbStatus)
	}

	var favorites, movies int64
	config.DB.Model(&models.Favorite{}).Where("user_id = ?", user.ID).Count(&favorites)
	config.DB.Model(&models.Movie{}).Where("tmdb_id IN ?", []int{0, 999}).Count(&movies)
	assert.Zero(t, favorites)
	assert.Zero(t, movies)
}

func TestEmptyListsAreArrays(t *testing.T) {
	user := newUser(t)
	for name, handler := range map[string]gin.HandlerFunc{"favoritos": ListFavorites, "historial": RecommendationsHistory} {
		w := httptest.NewRecorder()
		c, _ := gin.CreateTestContext(w)
		c.Set("user_id", user.ID)
		handler(c)
		assert.Equal(t, http.StatusOK, w.Code, name)
		assert.Equal(t, "[]", w.Body.String(), name)
	}
}

func TestFavoriteIsUniqueButCanBeAddedAgain(t *testing.T) {
	user := newUser(t)
	detailStatus.Store(http.StatusOK)
	require.NoError(t, services.AddFavorite(user.ID, 500))
	assert.ErrorIs(t, services.AddFavorite(user.ID, 500), services.ErrAlreadyFavorite)

	var saved models.Favorite
	require.NoError(t, config.DB.First(&saved, "user_id = ?", user.ID).Error)
	duplicate := models.Favorite{UserID: user.ID, MovieID: saved.MovieID}
	assert.ErrorIs(t, config.DB.Create(&duplicate).Error, gorm.ErrDuplicatedKey)

	require.NoError(t, services.DeleteFavorite(user.ID, 500))
	assert.NoError(t, services.AddFavorite(user.ID, 500), "un favorito borrado se puede volver a guardar")
}

func register(username, password string) *httptest.ResponseRecorder {
	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	body, _ := json.Marshal(map[string]string{"username": username, "password": password})
	c.Request = httptest.NewRequest(http.MethodPost, "/users/register", strings.NewReader(string(body)))
	Register(c)
	return w
}

func TestRegister_DuplicateUsername(t *testing.T) {
	require.Equal(t, http.StatusOK, register("repetido", "secreto1").Code)

	w := register("repetido", "secreto1")
	assert.Equal(t, http.StatusConflict, w.Code)
	assert.NotContains(t, w.Body.String(), "token")
}

func TestRegister_DBErrorReturnsNoToken(t *testing.T) {
	require.NoError(t, config.DB.Exec("CREATE TRIGGER falla_alta BEFORE INSERT ON users WHEN NEW.username = 'falla' BEGIN SELECT RAISE(FAIL, 'falla simulada'); END").Error)
	defer config.DB.Exec("DROP TRIGGER falla_alta")

	w := register("falla", "secreto1")
	assert.Equal(t, http.StatusInternalServerError, w.Code)
	assert.NotContains(t, w.Body.String(), "token")
}

func TestRegister_PasswordByteLimit(t *testing.T) {
	assert.Equal(t, http.StatusOK, register("limite-72", strings.Repeat("a", 72)).Code)
	assert.Equal(t, http.StatusBadRequest, register("limite-73", strings.Repeat("a", 73)).Code)
	assert.Equal(t, http.StatusBadRequest, register("limite-bytes", strings.Repeat("ñ", 37)).Code)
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
