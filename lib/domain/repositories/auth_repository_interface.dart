abstract class AuthRepository {
  Future<UserEntity> login(String username, String password);
  Future<UserEntity> register(String username, String password);
  Future<void> logout();
  bool get isLoggedIn;
  Future<List<MovieEntity>> searchMovies(String query);
  Future<void> toggleFavoriteMovie(MovieEntity movie);
  Future<List<MovieEntity>> getFavoriteMovies();
}