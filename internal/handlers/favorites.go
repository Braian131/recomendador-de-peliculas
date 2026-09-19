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

// favoriteToResponse convierte un Favorite con Movie precargado a FavoriteResponse
func favoriteToResponse(f models.Favorite) FavoriteResponse {
	return FavoriteResponse{
		ID:         f.ID,
		MovieTitle: f.Movie.Title,
		TMDBID:     f.Movie.TMDBID,
		PosterPath: f.Movie.PosterPath,
	}
}

// GET /favorites: Listar favoritos de un usuario (user_id obtenido del token JWT)
func ListFavorites(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	var favorites []models.Favorite
	db := config.GetDB()
	if db != nil {
		db.Preload("Movie").Where("user_id = ?", userIDUint).Find(&favorites)
	}

	var response []FavoriteResponse
	for _, f := range favorites {
		response = append(response, favoriteToResponse(f))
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
		TMDBID int `json:"tmdb_id" binding:"required"`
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

	// Buscar la película en TMDB para obtener título y poster
	tmdbMovie, err := services.GetTMDBMovieByID(input.TMDBID)
	if err != nil || tmdbMovie == nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "película no encontrada en TMDB"})
		return
	}

	// Upsert Movie
	var movie models.Movie
	if result := db.Where("tmdb_id = ?", input.TMDBID).First(&movie); result.Error != nil {
		movie = models.Movie{
			TMDBID:     tmdbMovie.ID,
			Title:      tmdbMovie.Title,
			PosterPath: tmdbMovie.PosterPath,
		}
		if result := db.Create(&movie); result.Error != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error guardando película"})
			return
		}
	} else if movie.PosterPath == "" && tmdbMovie.PosterPath != "" {
		db.Model(&movie).Update("poster_path", tmdbMovie.PosterPath)
	}

	// Verificar si ya es favorito
	var existingFavorite models.Favorite
	if err := db.First(&existingFavorite, "user_id = ? AND movie_id = ?", userIDUint, movie.ID).Error; err == nil {
		c.JSON(http.StatusConflict, gin.H{"error": "esta película ya está en favoritos"})
		return
	}

	favorite := models.Favorite{
		UserID:  userIDUint,
		MovieID: movie.ID,
	}

	db.Create(&favorite)
	c.JSON(http.StatusCreated, favoriteToResponse(favorite))
}

// CheckIfFavorite verifica si una película está en favoritos de un usuario
func CheckIfFavorite(userID uint, tmdbID int) bool {
	db := config.GetDB()
	if db == nil {
		return false
	}
	var count int64
	db.Model(&models.Favorite{}).
		Joins("JOIN movies ON movies.id = favorites.movie_id").
		Where("favorites.user_id = ? AND movies.tmdb_id = ?", userID, tmdbID).
		Count(&count)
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

	// Buscar Movie por TMDBID
	var movie models.Movie
	if err := db.First(&movie, "tmdb_id = ?", tmdbID).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada"})
		return
	}

	// Buscar y eliminar favorito
	var favorite models.Favorite
	if err := db.First(&favorite, "user_id = ? AND movie_id = ?", userIDUint, movie.ID).Error; err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada en favoritos"})
		return
	}

	db.Delete(&favorite)
	c.JSON(http.StatusOK, gin.H{"message": "película eliminada de favoritos"})
}
