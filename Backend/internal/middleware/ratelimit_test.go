package middleware

import (
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/stretchr/testify/assert"
)

func TestGlobalRateLimit_CountsAllUsersTogether(t *testing.T) {
	const window = 200 * time.Millisecond
	r := gin.New()
	r.POST("/", GlobalRateLimit(2, window), func(c *gin.Context) { c.Status(http.StatusOK) })

	post := func(ip string) *httptest.ResponseRecorder {
		req := httptest.NewRequest(http.MethodPost, "/", nil)
		req.RemoteAddr = ip + ":1234"
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		return w
	}

	assert.Equal(t, http.StatusOK, post("10.0.0.1").Code)
	assert.Equal(t, http.StatusOK, post("10.0.0.2").Code)
	w := post("10.0.0.3")
	assert.Equal(t, http.StatusTooManyRequests, w.Code)
	assert.Contains(t, w.Body.String(), "hay muchos pedidos")

	time.Sleep(window)
	assert.Equal(t, http.StatusOK, post("10.0.0.3").Code, "al pasar la ventana vuelve a haber lugar")
}
