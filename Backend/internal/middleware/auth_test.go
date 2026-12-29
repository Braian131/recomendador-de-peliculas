package middleware

import (
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"microservicio-peliculas/internal/config"
)

func setupAuthTest() (string, func()) {
	gin.SetMode(gin.TestMode)
	os.Setenv("JWT_SECRET", "test-secret-key-for-testing-only")
	os.Setenv("DATABASE_URL", "file:test.db?cache=shared")
	os.Setenv("REDIS_HOST", "localhost")
	os.Setenv("REDIS_PORT", "6379")
	config.Init()
	return "test-secret-key-for-testing-only", func() {
		os.Unsetenv("JWT_SECRET")
		os.Unsetenv("DATABASE_URL")
		os.Unsetenv("REDIS_HOST")
		os.Unsetenv("REDIS_PORT")
		os.Remove("test.db")
	}
}

func generateToken(claims jwt.MapClaims) (string, error) {
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	return token.SignedString([]byte(os.Getenv("JWT_SECRET")))
}

func TestAuthMiddleware_ValidToken(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"user_id":  float64(42),
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(24 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	AuthMiddleware()(c)

	assert.Equal(t, uint(42), c.GetUint("user_id"))
	assert.Equal(t, http.StatusOK, w.Code)
}

func TestAuthMiddleware_ValidToken_IntClaim(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"user_id":  int(99),
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(24 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	AuthMiddleware()(c)

	assert.Equal(t, uint(99), c.GetUint("user_id"))
}

func TestAuthMiddleware_ValidToken_Int64Claim(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"user_id":  int64(123),
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(24 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	AuthMiddleware()(c)

	assert.Equal(t, uint(123), c.GetUint("user_id"))
}

func TestAuthMiddleware_InvalidClaimType_String(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"user_id":  "not-a-number",
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(24 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	AuthMiddleware()(c)

	assert.Equal(t, http.StatusUnauthorized, w.Code)
	assert.Contains(t, w.Body.String(), "token inválido")
}

func TestAuthMiddleware_MissingUserIDClaim(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(24 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	AuthMiddleware()(c)

	assert.Equal(t, http.StatusUnauthorized, w.Code)
	assert.Contains(t, w.Body.String(), "token inválido")
}

func TestAuthMiddleware_ExpiredToken(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"user_id":  float64(42),
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(-1 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	AuthMiddleware()(c)

	assert.Equal(t, http.StatusUnauthorized, w.Code)
}

func TestAuthMiddleware_NoAuthHeader(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)

	AuthMiddleware()(c)

	assert.Equal(t, http.StatusUnauthorized, w.Code)
	assert.Contains(t, w.Body.String(), "Authorization requerido")
}

func TestAuthMiddleware_InvalidAuthFormat(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/protected", nil)
	c.Request.Header.Set("Authorization", "InvalidFormat")

	AuthMiddleware()(c)

	assert.Equal(t, http.StatusUnauthorized, w.Code)
}

func TestOptionalAuthMiddleware_ValidToken(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	claims := jwt.MapClaims{
		"user_id":  float64(42),
		"username": "testuser",
		"exp":      jwt.NewNumericDate(time.Now().Add(24 * time.Hour)).Unix(),
	}
	tokenString, err := generateToken(claims)
	require.NoError(t, err)

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/public", nil)
	c.Request.Header.Set("Authorization", "Bearer "+tokenString)

	OptionalAuthMiddleware()(c)

	assert.Equal(t, uint(42), c.GetUint("user_id"))
}

func TestOptionalAuthMiddleware_NoToken(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/public", nil)

	OptionalAuthMiddleware()(c)

	_, exists := c.Get("user_id")
	assert.False(t, exists)
	assert.Equal(t, http.StatusOK, w.Code)
}

func TestOptionalAuthMiddleware_InvalidToken_Continues(t *testing.T) {
	_, cleanup := setupAuthTest()
	defer cleanup()

	w := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(w)
	c.Request = httptest.NewRequest(http.MethodGet, "/public", nil)
	c.Request.Header.Set("Authorization", "Bearer invalid.token.here")

	OptionalAuthMiddleware()(c)

	_, exists := c.Get("user_id")
	assert.False(t, exists)
	assert.Equal(t, http.StatusOK, w.Code)
}
