import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/infra/repositories/auth_repository_impl.dart';

final authProvider = StateNotifierProvider<AuthStateNotifier, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthStateNotifier(
    repository: repository,
    sharedPreferences: ref.watch(sharedPreferencesProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl();
});

class AuthStateNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repository;
  final SharedPreferencesHelper _sharedPreferences;

  AuthStateNotifier({
    required AuthRepository repository,
    required SharedPreferencesHelper sharedPreferences,
  })  : _repository = repository,
        _sharedPreferences = sharedPreferences,
        super(const AuthState.unauthenticated());

  Future<void> login(String username, String password) async {
    state = const AuthState.loading();
    final result = await _repository.login(username, password);
    await _sharedPreferences.saveToken(result.token ?? '');
    state = AuthState.authenticated(result);
  }

  Future<void> register(String username, String password) async {
    state = const AuthState.loading();
    final result = await _repository.register(username, password);
    await _sharedPreferences.saveToken(result.token ?? '');
    state = AuthState.authenticated(result);
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const AuthState.unauthenticated();
  }

  bool get isLoggedIn => state.isAuthenticated;
}

class AuthState {
  final AuthStateStatus status;
  final UserEntity? user;

  const AuthState.unauthenticated()
      : status = AuthStateStatus.unauthenticated,
        user = null;

  const AuthState.loading()
      : status = AuthStateStatus.loading,
        user = null;

  const AuthState.authenticated(this.user)
      : status = AuthStateStatus.authenticated;

  bool get isAuthenticated => status == AuthStateStatus.authenticated;
}

enum AuthStateStatus { unauthenticated, authenticated, loading }