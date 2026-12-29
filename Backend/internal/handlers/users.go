package handlers

import (
	"errors"
	"log/slog"
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"net/http"

	"github.com/golang-jwt/jwt/v5"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"

	"github.com/gin-gonic/gin"
	"time"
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
		c.JSON(http.StatusBadRequest, gin.H{"error": "el usuario debe tener al menos 3 caracteres"})
		return
	}
	if len(input.Password) < 6 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "la contraseña debe tener al menos 6 caracteres"})
		return
	}

	// bcrypt no admite más de 72 bytes
	if len(input.Password) > 72 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "la contraseña es demasiado larga"})
		return
	}

	// Hashear password usando bcrypt (seguridad real)
	hashedBytes, err := bcrypt.GenerateFromPassword([]byte(input.Password), bcrypt.DefaultCost)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error al hashear password"})
		return
	}
	hashedPassword := string(hashedBytes)

	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}

	user := models.User{
		Username:     input.Username,
		PasswordHash: hashedPassword,
	}

	if err := db.Create(&user).Error; err != nil {
		if errors.Is(err, gorm.ErrDuplicatedKey) {
			c.JSON(http.StatusConflict, gin.H{"error": "el usuario ya existe"})
			return
		}
		slog.Error("error creando usuario", "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error creando usuario"})
		return
	}

	token := jwt.New(jwt.SigningMethodHS256)
	claims := token.Claims.(jwt.MapClaims)
	claims["user_id"] = user.ID
	claims["username"] = user.Username
	claims["exp"] = jwt.NewNumericDate(time.Now().Add(24 * time.Hour))

	tokenString, err := token.SignedString([]byte(config.Cfg.JWTSecret))
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error generando token"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"token":    tokenString,
		"username": user.Username,
	})
}

// POST /users/login: Inicio de sesion, verifica credenciales y devuelve token JWT
func Login(c *gin.Context) {
	var input struct {
		Username string `json:"username" binding:"required"`
		Password string `json:"password" binding:"required"`
	}

	if c.ShouldBindJSON(&input) != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "datos inválidos"})
		return
	}

	var user models.User
	db := config.GetDB()
	if err := db.First(&user, "username = ?", input.Username).Error; err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "credenciales inválidas"})
		return
	}

	if err := bcrypt.CompareHashAndPassword([]byte(user.PasswordHash), []byte(input.Password)); err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "credenciales inválidas"})
		return
	}

	token := jwt.New(jwt.SigningMethodHS256)
	claims := token.Claims.(jwt.MapClaims)
	claims["user_id"] = user.ID
	claims["username"] = user.Username
	claims["exp"] = jwt.NewNumericDate(time.Now().Add(24 * time.Hour))

	tokenString, err := token.SignedString([]byte(config.Cfg.JWTSecret))
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error generando token"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"token": tokenString, "username": user.Username})
}
