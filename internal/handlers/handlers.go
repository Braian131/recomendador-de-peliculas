package handlers

import (
	"net/http"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/config"
)

func getDB() *gorm.DB {
	if config.GetDB() != nil {
		return config.GetDB()
	}
	return nil
}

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

	// Verificar username único
	db := getDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}
	if err := db.First(&models.User{}, "username = ?", input.Username).Error; err == nil {
		c.JSON(http.StatusConflict, gin.H{"error": "username ya existe"})
		return
	}

	// Hashear password (placeholder)
	hashedPassword := "hashed_" + input.Password

	user := models.User{
		Username:       input.Username,
		PasswordHash:   hashedPassword,
	}

	db.Create(&user)

	c.JSON(http.StatusCreated, gin.H{
		"username": user.Username,
		"message":  "usuario creado exitosamente",
	})
}

// GET /favorites: Listar favoritos de un usuario POR UserID
func ListFavorites(c *gin.Context) {
	userID := c.Query("user_id")
	if userID == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "user_id requerido"})
		return
	}

	var favorites []models.Favorite
	db := getDB()
	if db != nil {
		db.Where("user_id = ?", userID).Find(&favorites)
	}

	c.JSON(http.StatusOK, favorites)
}

// POST /favorites: Guardar película favorita asociada a un usuario POR UserID
func CreateFavorite(c *gin.Context) {
	var input struct {
		UserID     uint   `json:"user_id" binding:"required"`
		MovieTitle string `json:"movie_title" binding:"required"`
		TMDBID     int    `json:"tmdb_id" binding:"required"`
	}

	if c.ShouldBindJSON(&input) != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "datos inválidos"})
		return
	}

	// Validar que usuario existe por UserID
	var user models.User
	db := getDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}
	if err := db.First(&user, "id = ?", input.UserID).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "usuario no encontrado"})
		return
	}

	// Verificar si ya es favorito
	var existingFavorite models.Favorite
	if err := db.First(&existingFavorite, "user_id = ? AND movie_title = ?", input.UserID, input.MovieTitle).Error; err == nil {
		c.JSON(http.StatusConflict, gin.H{"error": "esta película ya está en favoritos"})
		return
	}

	favorite := models.Favorite{
		UserID:     input.UserID,
		MovieTitle: input.MovieTitle,
		TMDBID:     input.TMDBID,
	}

	db.Create(&favorite)
	c.JSON(http.StatusCreated, favorite)
}