import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt(Duration validity) {
  String part(Object value) => base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final exp = DateTime.now().add(validity).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256'})}.${part({'username': 'Martín', 'exp': exp})}.firma';
}

class _UnauthorizedAdapter implements HttpClientAdapter {
  void Function()? beforeResponse;

  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    beforeResponse?.call();
    return ResponseBody.fromString('{"error":"token inválido o expirado"}', 401);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(ProviderContainer, SharedPreferencesHelper)> start(String token) async {
    SharedPreferences.setMockInitialValues({'auth_token': token});
    final helper = SharedPreferencesHelper();
    await helper.init();
    final container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(helper)]);
    addTearDown(container.dispose);
    return (container, helper);
  }

  test('al volver a abrir la app se conserva la sesión', () async {
    final (container, helper) = await start(_jwt(const Duration(hours: 1)));
    expect(container.read(authProvider).user?.username, 'Martín');
    expect(helper.getToken(), isNotEmpty);
  });

  for (final (name, token) in [
    ('vencida', _jwt(const Duration(hours: -1))),
    ('ilegible', 'cualquier cosa'),
  ]) {
    test('una sesión $name se descarta', () async {
      final (container, helper) = await start(token);
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(helper.getToken(), isEmpty);
    });
  }

  test('si la API rechaza el token, se cierra la sesión', () async {
    final (container, helper) = await start(_jwt(const Duration(hours: 1)));
    expect(container.read(authProvider).isAuthenticated, isTrue);
    final dio = createDioClient(tokenGetter: helper.getToken)..httpClientAdapter = _UnauthorizedAdapter();

    await expectLater(dio.get('/favorites'), throwsA(isA<DioException>()));
    expect(container.read(authProvider).isAuthenticated, isFalse);
    expect(helper.getToken(), isEmpty);
  });

  test('un rechazo de la sesión anterior no cierra la nueva', () async {
    final (container, helper) = await start(_jwt(const Duration(hours: 1)));
    expect(container.read(authProvider).isAuthenticated, isTrue);
    final adapter = _UnauthorizedAdapter()..beforeResponse = () => helper.saveToken('otro');
    final dio = createDioClient(tokenGetter: helper.getToken)..httpClientAdapter = adapter;

    await expectLater(dio.get('/favorites'), throwsA(isA<DioException>()));
    expect(container.read(authProvider).isAuthenticated, isTrue);
  });
}
