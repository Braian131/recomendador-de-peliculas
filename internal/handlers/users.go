package handlers

import (
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"net/http"

	"github.com/gin-gonic/gin"
	"golang.org/x/crypto/bcrypt"
)

// POST /users/register: Recibe username y password, hashea y guarda usuario
func Register(c *gin.Context) {
	var input struct {
		Username string `json:"username" binding:"required"`
		Password string `json:"password" binding:"required"`
	}

	if c.ShouldBindJSON(&input) != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "datos inválidos"})
		return
	}

	if len(input.Username) < 3 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "username debe tener mínimo 3 caracteres"})
		return
	}
	if len(input.Password) < 6 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "password debe tener mínimo 6 caracteres"})
		return
	}

	// Hashear password usando bcrypt (seguridad real)
	hashedBytes, err := bcrypt.GenerateFromPassword([]byte(input.Password), bcrypt.DefaultCost)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error al hashear password"})
		return
	}
	hashedPassword := string(hashedBytes)

	// Verificar username único
	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}
	if err := db.Unscoped().First(&models.User{}, "username = ?", input.Username).Error; err == nil {
		c.JSON(http.StatusConflict, gin.H{"error": "username ya existe"})
		return
	}

	user := models.User{
		Username:     input.Username,
		PasswordHash: hashedPassword,
	}

	db.Create(&user)

	c.JSON(http.StatusCreated, gin.H{
		"username": user.Username,
		"message":  "usuario creado exitosamente",
	})
}
