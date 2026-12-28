import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/infra/datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _dataSource;
  late final SharedPreferencesHelper _sharedPreferences;

  AuthRepositoryImpl({AuthRemoteDataSource? dataSource, SharedPreferencesHelper? sharedPreferences})
      : _dataSource = dataSource ?? AuthRemoteDataSourceImpl(tokenGetter: () => sharedPreferences?.getToken()),
        _sharedPreferences = sharedPreferences ?? SharedPreferencesHelper();

  SharedPreferencesHelper get sharedPreferences => _sharedPreferences;

  @override
  Future<UserEntity> login(String username, String password) async {
    try {
      final user = await _dataSource.login(username, password);
      await sharedPreferences.saveToken(user.token ?? '');
      return user;
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  Future<UserEntity> register(String username, String password) async {
    try {
      final user = await _dataSource.register(username, password);
      await sharedPreferences.saveToken(user.token ?? '');
      return user;
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await sharedPreferences.clearToken();
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  bool get isLoggedIn {
    final token = sharedPreferences.getToken();
    return token.isNotEmpty;
  }

  @override
  Future<List<MovieEntity>> searchMovies(String query) async {
    try {
      return await _dataSource.searchMovies(query);
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  Future<List<MovieEntity>> getTrendingMovies() async {
    try {
      return await _dataSource.getTrendingMovies();
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  Future<void> toggleFavoriteMovie(MovieEntity movie) async {
    try {
      await _dataSource.toggleFavoriteMovie(movie);
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }

  @override
  Future<List<MovieEntity>> getFavoriteMovies() async {
    try {
      return await _dataSource.getFavoriteMovies();
    } on Exception catch (e) {
      throw mapExceptionToFailure(e);
    }
  }
}