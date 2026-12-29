package handlers

import (
	"microservicio-peliculas/internal/services"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
)

// GET /favorites: Listar favoritos de un usuario (user_id obtenido del token JWT)
func ListFavorites(c *gin.Context) {
	userID, _ := c.Get("user_id")
	if userID == nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "usuario no autenticado"})
		return
	}

	userIDUint := userID.(uint)

	favorites, err := services.ListFavorites(userIDUint)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "error obteniendo favoritos"})
		return
	}

	c.JSON(http.StatusOK, favorites)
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

	err := services.AddFavorite(userIDUint, input.TMDBID)
	if err != nil {
		switch err {
		case services.ErrUserNotFound:
			c.JSON(http.StatusNotFound, gin.H{"error": "usuario no encontrado"})
		case services.ErrMovieNotFound:
			c.JSON(http.StatusBadRequest, gin.H{"error": "película no encontrada en TMDB"})
		case services.ErrAlreadyFavorite:
			c.JSON(http.StatusConflict, gin.H{"error": "esta película ya está en favoritos"})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error guardando favorito"})
		}
		return
	}

	c.Status(http.StatusCreated)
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

	delErr := services.DeleteFavorite(userIDUint, tmdbID)
	if delErr != nil {
		switch delErr {
		case services.ErrMovieNotFound:
			c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada"})
		case services.ErrFavoriteNotFound:
			c.JSON(http.StatusNotFound, gin.H{"error": "película no encontrada en favoritos"})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"error": "error eliminando favorito"})
		}
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "película eliminada de favoritos"})
}
