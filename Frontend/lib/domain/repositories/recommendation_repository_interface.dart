import 'package:movie_app/domain/entities/movie_entity.dart';

abstract class RecommendationRepository {
  Future<List<MovieEntity>> getRecommendations();
  Future<MovieEntity> getNewRecommendation();
}