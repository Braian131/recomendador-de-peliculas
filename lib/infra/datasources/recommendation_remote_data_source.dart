import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';

abstract class RecommendationRemoteDataSource {
  Future<RecommendationEntity> generateRecommendations(String userId);
  Future<RecommendationEntity> getRecommendations(String id);
}

class RecommendationRemoteDataSourceImpl
    implements RecommendationRemoteDataSource {
  final Dio _dio;

  RecommendationRemoteDataSourceImpl({Dio? dio}) : _dio = dio ?? Dio();

  @override
  Future<RecommendationEntity> generateRecommendations(String userId) async {
    final response = await _dio.post(
      '/recommendations',
      data: {'user_id': userId},
    );
    return RecommendationEntity.fromJson(response.data);
  }

  @override
  Future<RecommendationEntity> getRecommendations(String id) async {
    final response = await _dio.get(
      '/recommendations/$id',
    );
    return RecommendationEntity.fromJson(response.data);
  }
}