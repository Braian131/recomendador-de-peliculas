import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';

abstract class AuthRemoteDataSource {
  Future<UserEntity> login(String username, String password);
  Future<UserEntity> register(String username, String password);
  Future<List<MovieEntity>> searchMovies(String query);
  Future<void> toggleFavoriteMovie(MovieEntity movie);
  Future<List<MovieEntity>> getFavoriteMovies();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final Dio _dio;

  AuthRemoteDataSourceImpl({Dio? dio}) : _dio = dio ?? Dio();

  @override
  Future<UserEntity> login(String username, String password) async {
    final response = await _dio.post(
      ApiConstants.loginEndpoint,
      data: {'username': username, 'password': password},
    );
    return UserEntity.fromJson(response.data);
  }

  @override
  Future<UserEntity> register(String username, String password) async {
    final response = await _dio.post(
      ApiConstants.registerEndpoint,
      data: {'username': username, 'password': password},
    );
    return UserEntity.fromJson(response.data);
  }

  @override
  Future<List<MovieEntity>> searchMovies(String query) async {
    final response = await _dio.get(
      '${ApiConstants.searchEndpoint}${query}',
    );
    if (response.data is List) {
      return (response.data as List).map((json) => MovieEntity.fromJson(json)).toList();
    }
    return [];
  }

  @override
  Future<void> toggleFavoriteMovie(MovieEntity movie) async {
    // TODO: Implement POST/DELETE /favorites endpoint
    // For now, just mark as processed
  }

  @override
  Future<List<MovieEntity>> getFavoriteMovies() async {
    // TODO: Implement GET /favorites?user_id= endpoint
    return [];
  }
}