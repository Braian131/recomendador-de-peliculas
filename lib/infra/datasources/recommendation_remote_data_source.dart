import 'package:dio/dio.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';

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