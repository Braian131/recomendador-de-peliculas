import 'package:movie_app/domain/entities/recommendation_entity.dart';

abstract class RecommendationRepository {
  Future<RecommendationEntity> generateRecommendations(String userId);
  Future<RecommendationEntity> getRecommendations(String id);
}