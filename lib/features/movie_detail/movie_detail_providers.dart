import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

final movieDetailProvider = FutureProvider.family<MovieDetailEntity, int>((ref, movieId) {
  ref.watch(authProvider);
  final usecase = ref.watch(getMovieDetailUsecaseProvider);
  return usecase(movieId);
});