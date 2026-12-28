package middleware

import (
	"log/slog"
	"time"

	"github.com/gin-gonic/gin"
)

func LoggingMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		start := time.Now()
		requestID := c.GetString("request_id")

		c.Next()

		latency := time.Since(start)
		status := c.Writer.Status()

		attrs := []any{
			slog.String("request_id", requestID),
			slog.String("method", c.Request.Method),
			slog.String("path", c.Request.URL.Path),
			slog.Int("status", status),
			slog.Float64("latency_ms", float64(latency.Microseconds())/1000),
			slog.String("client_ip", c.ClientIP()),
		}

		if len(c.Errors) > 0 {
			slog.Error("request_completed_with_errors", attrs...)
		} else if status >= 500 {
			slog.Error("request_failed", attrs...)
		} else if status >= 400 {
			slog.Warn("request_client_error", attrs...)
		} else {
			slog.Info("request_completed", attrs...)
		}
	}
}
