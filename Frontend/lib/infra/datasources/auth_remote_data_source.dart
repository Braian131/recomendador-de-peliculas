import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class AuthRemoteDataSource {
  Future<UserEntity> login(String username, String password);
  Future<UserEntity> register(String username, String password);
  Future<List<MovieEntity>> searchMovies(String query);
  Future<List<MovieEntity>> getTrendingMovies();
  Future<void> toggleFavoriteMovie(MovieEntity movie);
  Future<List<MovieEntity>> getFavoriteMovies();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final Dio _dio;

  AuthRemoteDataSourceImpl({Dio? dio, String? Function()? tokenGetter})
      : _dio = dio ?? createDioClient(tokenGetter: tokenGetter);

  @override
  Future<UserEntity> login(String username, String password) async {
    try {
      final response = await _dio.post(
        ApiConstants.loginEndpoint,
        data: {'username': username, 'password': password},
      );
      return UserEntity.fromJson(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<UserEntity> register(String username, String password) async {
    try {
      final response = await _dio.post(
        ApiConstants.registerEndpoint,
        data: {'username': username, 'password': password},
      );
      return UserEntity.fromJson(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<List<MovieEntity>> searchMovies(String query) =>
      _getMovies(ApiConstants.searchEndpoint, {'q': query});

  @override
  Future<List<MovieEntity>> getTrendingMovies() => _getMovies(ApiConstants.trendingEndpoint);

  Future<List<MovieEntity>> _getMovies(String path, [Map<String, dynamic>? queryParameters]) async {
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      if (response.data is List) {
        return (response.data as List).map((json) => MovieEntity.fromJson(json)).toList();
      }
      return [];
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<void> toggleFavoriteMovie(MovieEntity movie) async {
    try {
      await _dio.post(
        ApiConstants.favoritesPostEndpoint,
        data: {
          'tmdb_id': movie.id,
        },
      );
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<List<MovieEntity>> getFavoriteMovies() async {
    try {
      final response = await _dio.get(
        ApiConstants.favoritesGetEndpoint,
      );
      if (response.data is List) {
        return (response.data as List).map((json) => MovieEntity.fromJson(json)).toList();
      }
      return [];
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Exception _mapDioException(DioException e) {
    final statusCode = e.response?.statusCode;
    final message = e.response?.data?['message'] ?? e.response?.data?['error'] ?? e.message ?? 'Error desconocido';
    
    switch (statusCode) {
      case 401:
        return AuthException(message);
      case 400:
      case 404:
      case 409:
      case 422:
      case 500:
      case 502:
      case 503:
        return ServerException(message, e, statusCode);
      default:
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.connectionError) {
          return NetworkException(message, e);
        }
        return ServerException(message, e, statusCode);
    }
  }
}