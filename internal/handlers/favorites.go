package handlers

import (
	"microservicio-peliculas/internal/config"
	"microservicio-peliculas/internal/models"
	"microservicio-peliculas/internal/services"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
)

// FavoriteResponse - respuesta para endpoints de favoritos (sin user_id)
type FavoriteResponse struct {
	ID         uint   `json:"id"`
	MovieTitle string `json:"movie_title"`
	TMDBID     int    `json:"tmdb_id"`
	PosterPath string `json:"poster_path"`
}

// GET /favorites: Listar favoritos de un usuario (user_id obtenido del token JWT)
func ListFavorites(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	var favorites []models.Favorite
	db := config.GetDB()
	if db != nil {
		db.Where("user_id = ?", userID).Find(&favorites)
	}

	// Fetch poster_path from TMDB for each favorite
	posterMap := make(map[int]string)
	for _, f := range favorites {
		if f.TMDBID > 0 {
			movie, err := services.GetTMDBMovieByID(f.TMDBID)
			if err == nil && movie != nil && movie.PosterPath != "" {
				posterMap[f.TMDBID] = movie.PosterPath
			}
		}
	}

	// Enrich favorites with poster_path
	var response []FavoriteResponse
	for _, f := range favorites {
		poster := ""
		if p, ok := posterMap[f.TMDBID]; ok {
			poster = p
		}
		response = append(response, FavoriteResponse{
			ID:         f.ID,
			MovieTitle: f.MovieTitle,
			TMDBID:     f.TMDBID,
			PosterPath: poster,
		})
	}

	c.JSON(http.StatusOK, response)
}

// POST /favorites: Guardar película favorita asociada al usuario autenticado
func CreateFavorite(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	var input struct {
		MovieTitle string `json:"movie_title" binding:"required"`
		TMDBID     int    `json:"tmdb_id" binding:"required"`
	}

	if c.ShouldBindJSON(&input) != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "datos inválidos"})
		return
	}

	// Validar que usuario existe por UserID
	var user models.User
	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}
	if err := db.First(&user, "id = ?", userIDUint).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "usuario no encontrado"})
		return
	}

	// Verificar si ya es favorito
	var existingFavorite models.Favorite
	if err := db.First(&existingFavorite, "user_id = ? AND movie_title = ?", userIDUint, input.MovieTitle).Error; err == nil {
		c.JSON(http.StatusConflict, gin.H{"error": "esta película ya está en favoritos"})
		return
	}

	favorite := models.Favorite{
		UserID:     userIDUint,
		MovieTitle: input.MovieTitle,
		TMDBID:     input.TMDBID,
	}

	db.Create(&favorite)
	c.JSON(http.StatusCreated, FavoriteResponse{
		ID:         favorite.ID,
		MovieTitle: favorite.MovieTitle,
		TMDBID:     favorite.TMDBID,
		PosterPath: "",
	})
}

// CheckIfFavorite verifica si una película está en favoritos de un usuario
func CheckIfFavorite(userID uint, tmdbID int) bool {
	db := config.GetDB()
	if db == nil {
		return false
	}
	var count int64
	db.Model(&models.Favorite{}).Where("user_id = ? AND tmdb_id = ?", userID, tmdbID).Count(&count)
	return count > 0
}

// DELETE /favorites/:tmdb_id: Eliminar película de favoritos
func DeleteFavorite(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	tmdbID, err := strconv.Atoi(c.Param("tmdb_id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "tmdb_id inválido"})
		return
	}

	db := config.GetDB()
	if db == nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "base de datos no disponible"})
		return
	}

	var favorite models.Favorite
	if err := db.First(&favorite, "user_id = ? AND tmdb_id = ?", userIDUint, tmdbID).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada en favoritos"})
		return
	}

	db.Delete(&favorite)
	c.JSON(http.StatusOK, gin.H{"message": "película eliminada de favoritos"})
}
