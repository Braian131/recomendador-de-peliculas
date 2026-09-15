import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/infra/repositories/recommendation_repository_impl.dart';

final recommendationsProvider =
    StateNotifierProvider<RecommendationStateNotifier, RecommendationState>((ref) {
  final repository = ref.read(recommendationRepositoryProvider);
  return RecommendationStateNotifier(
    repository: repository,
    sharedPreferences: ref.read(sharedPreferencesProvider),
    ref: ref,
  );
});

final recommendationRepositoryProvider = Provider((ref) {
  return RecommendationRepositoryImpl();
});

final userIdProvider = StateProvider<String>((ref) => '1');

class RecommendationStateNotifier extends StateNotifier<RecommendationState> {
  final RecommendationRepository _repository;
  final SharedPreferencesHelper _sharedPreferences;
  final Ref _ref;
  Timer? _pollingTimer;

  RecommendationStateNotifier({
    required RecommendationRepository repository,
    required SharedPreferencesHelper sharedPreferences,
    required Ref ref,
  })  : _repository = repository,
        _sharedPreferences = sharedPreferences,
        _ref = ref,
        const RecommendationState.initial();

  void startPolling(String id) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      final id = state.maybeWhen(
        loaded: (id) => id,
        orElse: () => '',
      );
      if (id.isNotEmpty) {
        await fetchRecommendations(id);
      }
    });
    // Initial fetch
    final initialId = state.maybeWhen(
      loaded: (id) => id,
      orElse: () => '',
    );
    if (initialId.isNotEmpty) {
      fetchRecommendations(initialId);
    }
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> fetchRecommendations(String id) async {
    state = const RecommendationState.loading();
    final result = await _repository.getRecommendations(id);
    state = RecommendationState.loaded(result);
  }

  Future<void> triggerGenerate(String userId) async {
    state = const RecommendationState.loading();
    final result = await _repository.generateRecommendations(userId);
    state = RecommendationState.loaded(result);
    _startPolling(result.id);
  }

  void _startPolling(String id) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      final currentId = state.maybeWhen(
        loaded: (id) => id,
        orElse: () => '',
      );
      if (currentId == id) {
        await fetchRecommendations(id);
      }
    });
  }

  @mustCallMe
  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}

class RecommendationState {
  final AuthStateStatus status;
  final RecommendationEntity? recommendation;
  final String? currentId; // For polling tracking

  const RecommendationState.initial()
      : status = AuthStateStatus.unauthenticated,
        recommendation = null,
        currentId = null;

  const RecommendationState.loading()
      : status = AuthStateStatus.loading,
        recommendation = null,
        currentId = null;

  const RecommendationState.loaded(RecommendationEntity recommendation)
      : status = AuthStateStatus.unauthenticated,
        recommendation = recommendation,
        currentId = recommendation.id;

  const RecommendationState.error(String message)
      : status = AuthStateStatus.unauthenticated,
        recommendation = null,
        currentId = null;

  RecommendationState copyWith({
    AuthStateStatus? status,
    RecommendationEntity? recommendation,
    String? currentId,
  }) {
    return RecommendationState(
      status: status ?? this.status,
      recommendation: recommendation ?? this.recommendation,
      currentId: currentId ?? this.currentId,
    );
  }
}

enum AuthStateStatus { unauthenticated, authenticated, loading }