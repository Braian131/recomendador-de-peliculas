import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/usecases/login_usecase.dart';
import 'package:movie_app/domain/usecases/register_usecase.dart';

final authProvider = StateNotifierProvider<AuthStateNotifier, AuthState>((ref) {
  final sharedPreferences = ref.watch(sharedPreferencesProvider);
  final notifier = AuthStateNotifier(
    loginUsecase: ref.watch(loginUsecaseProvider),
    registerUsecase: ref.watch(registerUsecaseProvider),
    sharedPreferences: sharedPreferences,
  );
  void expire() {
    notifier.logout();
    SnackbarService.showError('Tu sesión venció. Volvé a iniciar sesión.');
  }

  onSessionExpired = expire;
  ref.onDispose(() {
    if (onSessionExpired == expire) onSessionExpired = null;
  });
  return notifier;
});

class AuthStateNotifier extends StateNotifier<AuthState> {
  final LoginUsecase _loginUsecase;
  final RegisterUsecase _registerUsecase;
  final SharedPreferencesHelper _sharedPreferences;

  AuthStateNotifier({
    required LoginUsecase loginUsecase,
    required RegisterUsecase registerUsecase,
    required SharedPreferencesHelper sharedPreferences,
  })  : _loginUsecase = loginUsecase,
        _registerUsecase = registerUsecase,
        _sharedPreferences = sharedPreferences,
        super(_restore(sharedPreferences));

  static AuthState _restore(SharedPreferencesHelper sharedPreferences) {
    final token = sharedPreferences.getToken();
    if (token.isEmpty) return const AuthState.unauthenticated();
    final user = UserEntity.fromToken(token);
    if (user != null) return AuthState.authenticated(user);
    sharedPreferences.clearToken();
    return const AuthState.unauthenticated();
  }

  Future<void> login(String username, String password) async {
    state = const AuthState.loading();
    try {
      final user = await _loginUsecase(username, password);
      await _sharedPreferences.saveToken(user.token ?? '');
      state = AuthState.authenticated(user);
    } catch (e) {
      state = const AuthState.unauthenticated();
      rethrow;
    }
  }

  Future<void> register(String username, String password) async {
    state = const AuthState.loading();
    try {
      final user = await _registerUsecase(username, password);
      await _sharedPreferences.saveToken(user.token ?? '');
      state = AuthState.authenticated(user);
    } catch (e) {
      state = const AuthState.unauthenticated();
      rethrow;
    }
  }

  Future<void> logout() async {
    await _sharedPreferences.clearToken();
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