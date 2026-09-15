import 'package:dio/dio.dart';
import 'package:movie_app/core/constants/api_constants.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';

abstract class RecommendationRemoteDataSource {
  Future<RecommendationEntity> generateRecommendations(String userId);
  Future<RecommendationEntity> getRecommendations(String id);
}

class RecommendationRemoteDataSourceImpl
    implements RecommendationRemoteDataSource {
  final Dio _dio;

  RecommendationRemoteDataSourceImpl({Dio? dio, String? Function()? tokenGetter})
      : _dio = dio ?? createDioClient(tokenGetter: tokenGetter);

  @override
  Future<RecommendationEntity> generateRecommendations(String userId) async {
    final response = await _dio.post(
      ApiConstants.recommendationsPostEndpoint,
      data: {'user_id': userId},
    );
    return RecommendationEntity.fromJson(response.data);
  }

  @override
  Future<RecommendationEntity> getRecommendations(String id) async {
    final response = await _dio.get(
      '${ApiConstants.recommendationsGetEndpoint}',
    );
    return RecommendationEntity.fromJson(response.data);
  }
}