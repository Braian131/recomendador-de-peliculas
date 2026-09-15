abstract class RecommendationRepository {
  Future<RecommendationEntity> generateRecommendations(String userId);
  Future<RecommendationEntity> getRecommendations(String id);
}