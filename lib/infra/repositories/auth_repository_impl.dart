import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/infra/datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _dataSource;
  SharedPreferencesHelper? _sharedPreferences;

  AuthRepositoryImpl({AuthRemoteDataSource? dataSource})
      : _dataSource = dataSource ?? AuthRemoteDataSourceImpl();

  SharedPreferencesHelper get sharedPreferences {
    _sharedPreferences ??= SharedPreferencesHelper();
    return _sharedPreferences;
  }

  @override
  Future<UserEntity> login(String username, String password) async {
    final user = await _dataSource.login(username, password);
    await sharedPreferences.saveToken(user.token ?? '');
    return user;
  }

  @override
  Future<UserEntity> register(String username, String password) async {
    final user = await _dataSource.register(username, password);
    await sharedPreferences.saveToken(user.token ?? '');
    return user;
  }

  @override
  Future<void> logout() async {
    await sharedPreferences.clearToken();
  }

  @override
  bool get isLoggedIn {
    final token = sharedPreferences.getToken();
    return token.isNotEmpty;
  }

  @override
  Future<List<MovieEntity>> searchMovies(String query) async {
    return await _dataSource.searchMovies(query);
  }

  @override
  Future<void> toggleFavoriteMovie(MovieEntity movie) async {
    await _dataSource.toggleFavoriteMovie(movie);
  }

  @override
  Future<List<MovieEntity>> getFavoriteMovies() async {
    return await _dataSource.getFavoriteMovies();
  }
}