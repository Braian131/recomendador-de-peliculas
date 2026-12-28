package middleware

import (
	"net/http"

	"github.com/gin-gonic/gin"
)

// Recovery responde 500 en JSON ante un panic, como el resto de los errores de la API.
func Recovery() gin.HandlerFunc {
	return gin.CustomRecovery(func(c *gin.Context, _ any) {
		c.AbortWithStatusJSON(http.StatusInternalServerError, gin.H{"error": "error interno del servidor"})
	})
}
