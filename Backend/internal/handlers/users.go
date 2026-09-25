package handlers

import (
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"net/http"

	"github.com/golang-jwt/jwt/v5"
	"golang.org/x/crypto/bcrypt"

	"github.com/gin-gonic/gin"
	"os"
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

	token := jwt.New(jwt.SigningMethodHS256)
	claims := token.Claims.(jwt.MapClaims)
	claims["user_id"] = user.ID
	claims["username"] = user.Username
	claims["exp"] = jwt.NewNumericDate(time.Now().Add(24 * time.Hour))

	tokenString, err := token.SignedString([]byte(os.Getenv("JWT_SECRET")))
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error generando token"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"token": tokenString,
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

	tokenString, err := token.SignedString([]byte(os.Getenv("JWT_SECRET")))
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error generando token"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"token": tokenString, "username": user.Username})
}
