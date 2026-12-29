import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class AuthRemoteDataSource {
  Future<UserEntity> login(String username, String password);
  Future<UserEntity> register(String username, String password);
  Future<List<MovieEntity>> searchMovies(String query);
  Future<List<MovieEntity>> getTrendingMovies();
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
      throw mapDioException(e);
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
      throw mapDioException(e);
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
      throw mapDioException(e);
    }
  }
}
