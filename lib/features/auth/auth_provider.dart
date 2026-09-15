import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/usecases/login_usecase.dart';
import 'package:movie_app/domain/usecases/register_usecase.dart';

final authProvider = StateNotifierProvider<AuthStateNotifier, AuthState>((ref) {
  final sharedPreferences = ref.watch(sharedPreferencesProvider);
  return AuthStateNotifier(
    loginUsecase: ref.watch(loginUsecaseProvider),
    registerUsecase: ref.watch(registerUsecaseProvider),
    sharedPreferences: sharedPreferences,
  )..autoLogin();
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
        super(const AuthState.unauthenticated());

  Future<void> autoLogin() async {
    final token = _sharedPreferences.getToken();
    if (token.isNotEmpty) {
      // Reconstruct user from stored token (simplified - in real app you'd call /me endpoint)
      state = AuthState.authenticated(UserEntity(
        id: '1',
        username: 'user',
        token: token,
      ));
    }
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