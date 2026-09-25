import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/repositories/movie_detail_repository_interface.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/domain/usecases/get_movie_detail_usecase.dart';
import 'package:movie_app/domain/usecases/login_usecase.dart';
import 'package:movie_app/domain/usecases/register_usecase.dart';
import 'package:movie_app/domain/usecases/search_usecase.dart';
import 'package:movie_app/domain/usecases/toggle_favorite_usecase.dart';
import 'package:movie_app/infra/repositories/auth_repository_impl.dart';
import 'package:movie_app/infra/repositories/favorite_repository_impl.dart';
import 'package:movie_app/infra/repositories/movie_detail_repository_impl.dart';
import 'package:movie_app/infra/repositories/recommendation_repository_impl.dart';

final sharedPreferencesProvider = Provider<SharedPreferencesHelper>((ref) {
  final helper = SharedPreferencesHelper();
  helper.init();
  return helper;
});

final snackbarServiceProvider = Provider<SnackbarService>((ref) {
  return SnackbarService();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(sharedPreferences: ref.watch(sharedPreferencesProvider));
});

final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) {
  return FavoriteRepositoryImpl(sharedPreferences: ref.watch(sharedPreferencesProvider));
});

final recommendationRepositoryProvider = Provider<RecommendationRepository>((ref) {
  return RecommendationRepositoryImpl(sharedPreferences: ref.watch(sharedPreferencesProvider));
});

final movieDetailRepositoryProvider = Provider<MovieDetailRepository>((ref) {
  return MovieDetailRepositoryImpl(sharedPreferences: ref.watch(sharedPreferencesProvider));
});

final loginUsecaseProvider = Provider<LoginUsecase>((ref) {
  return LoginUsecase(repository: ref.watch(authRepositoryProvider));
});

final registerUsecaseProvider = Provider<RegisterUsecase>((ref) {
  return RegisterUsecase(repository: ref.watch(authRepositoryProvider));
});

final searchUsecaseProvider = Provider<SearchUsecase>((ref) {
  return SearchUsecase(repository: ref.watch(authRepositoryProvider));
});

final getMovieDetailUsecaseProvider = Provider<GetMovieDetailUsecase>((ref) {
  return GetMovieDetailUsecase(repository: ref.watch(movieDetailRepositoryProvider));
});

final toggleFavoriteUsecaseProvider = Provider<ToggleFavoriteUsecase>((ref) {
  return ToggleFavoriteUsecase(repository: ref.watch(favoriteRepositoryProvider));
});