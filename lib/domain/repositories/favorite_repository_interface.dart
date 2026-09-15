abstract class FavoriteRepository {
  Future<List<FavoriteEntity>> getFavorites();
  Future<void> addFavorite(MovieEntity movie);
  Future<void> removeFavorite(String movieId);
}