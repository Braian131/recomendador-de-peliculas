import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/infra/repositories/recommendation_repository_impl.dart';

final recommendationsProvider = StateNotifierProvider<RecommendationStateNotifier, RecommendationState>((ref) {
  final repository = ref.watch(recommendationRepositoryProvider);
  return RecommendationStateNotifier(
    repository: repository,
    sharedPreferences: ref.watch(sharedPreferencesProvider),
  );
});

final recommendationRepositoryProvider = Provider<RecommendationRepository>((ref) {
  return RecommendationRepositoryImpl();
});

final userIdProvider = StateProvider<String>((ref) => '1');

class RecommendationStateNotifier extends StateNotifier<RecommendationState> {
  final RecommendationRepository _repository;
  final SharedPreferencesHelper _sharedPreferences;
  Timer? _pollingTimer;

  RecommendationStateNotifier({
    required RecommendationRepository repository,
    required SharedPreferencesHelper sharedPreferences,
  })  : _repository = repository,
        _sharedPreferences = sharedPreferences,
        super(const RecommendationState.initial());

  void startPolling(String id) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      final currentState = state;
      final currentId = currentState.maybeWhen(
        loaded: (rec) => rec.id,
        loading: () => '',
        error: (_) => '',
        orElse: () => '',
      );
      if (currentId.isNotEmpty && currentId == id) {
        await fetchRecommendations(id);
      }
    });
    // Initial fetch
    fetchRecommendations(id);
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> fetchRecommendations(String id) async {
    state = const RecommendationState.loading();
    try {
      final result = await _repository.getRecommendations(id);
      state = RecommendationState.loaded(result);
    } catch (e) {
      state = RecommendationState.error(e.toString());
    }
  }

  Future<void> triggerGenerate(String userId) async {
    state = const RecommendationState.loading();
    try {
      final result = await _repository.generateRecommendations(userId);
      state = RecommendationState.loaded(result);
      startPolling(result.id);
    } catch (e) {
      state = RecommendationState.error(e.toString());
    }
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}

class RecommendationState {
  final RecommendationStateStatus status;
  final RecommendationEntity? recommendation;
  final String? error;

  const RecommendationState({
    required this.status,
    this.recommendation,
    this.error,
  });

  const RecommendationState.initial()
      : status = RecommendationStateStatus.initial,
        recommendation = null,
        error = null;

  const RecommendationState.loading()
      : status = RecommendationStateStatus.loading,
        recommendation = null,
        error = null;

  const RecommendationState.loaded(this.recommendation)
      : status = RecommendationStateStatus.loaded,
        error = null;

  const RecommendationState.error(this.error)
      : status = RecommendationStateStatus.error,
        recommendation = null;

  T maybeWhen<T>({
    required T Function(RecommendationEntity recommendation) loaded,
    required T Function() loading,
    required T Function(String error) error,
    required T Function() orElse,
  }) {
    switch (status) {
      case RecommendationStateStatus.loaded:
        return loaded(recommendation!);
      case RecommendationStateStatus.loading:
        return loading();
      case RecommendationStateStatus.error:
        return error(this.error!);
      default:
        return orElse();
    }
  }
}

enum RecommendationStateStatus { initial, loading, loaded, error }