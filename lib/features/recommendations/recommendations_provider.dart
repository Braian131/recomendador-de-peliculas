import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

final recommendationsProvider = FutureProvider<List<MovieEntity>>((ref) async {
  final repository = ref.watch(recommendationRepositoryProvider);
  return repository.getRecommendations();
});