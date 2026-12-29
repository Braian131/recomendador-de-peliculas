import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/network/dio_client.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/domain/repositories/movie_detail_repository_interface.dart';
import 'package:movie_app/infra/datasources/auth_remote_data_source.dart';
import 'package:movie_app/infra/datasources/favorite_remote_data_source.dart';
import 'package:movie_app/infra/repositories/auth_repository_impl.dart';
import 'package:movie_app/infra/repositories/favorite_repository_impl.dart';
import 'package:movie_app/main.dart';
import 'package:movie_app/router.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt() {
  String part(Object value) => base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256'})}.${part({'username': 'Ana', 'exp': exp})}.firma';
}

ResponseBody _error(String message, int status) =>
    ResponseBody.fromString(jsonEncode({'error': message}), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });

class _Adapter implements HttpClientAdapter {
  final FutureOr<ResponseBody> Function(RequestOptions) respond;
  int requests = 0;

  _Adapter(this.respond);

  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests++;
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

class _Auth implements AuthRepository {
  bool saved = false;

  @override
  Future<List<MovieEntity>> getTrendingMovies() async =>
      [MovieEntity(id: 1, title: 'Contacto'), MovieEntity(id: 2, title: 'Parásitos', isFavorite: saved)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Detail implements MovieDetailRepository {
  @override
  Future<MovieDetailEntity> getMovieDetail(int movieId) async => MovieDetailEntity.fromJson({
        'id': movieId,
        'title': 'Parásitos',
        'original_title': 'Parásitos',
        'overview': '',
        'release_date': '2019-05-30',
        'runtime': 132,
        'favorite': false,
        'vote_average': 8.5,
        'genres': [],
      });
}

void main() {
  Future<void> pumpHome(WidgetTester tester, _Adapter adapter, {_Auth? auth}) async {
    SharedPreferences.setMockInitialValues({'auth_token': _jwt()});
    final helper = SharedPreferencesHelper();
    await helper.init();
    final dio = createDioClient(tokenGetter: helper.getToken)..httpClientAdapter = adapter;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 1400);
    addTearDown(tester.view.reset);
    router.go('/home');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(helper),
        authRepositoryProvider.overrideWithValue(auth ?? _Auth()),
        movieDetailRepositoryProvider.overrideWithValue(_Detail()),
        favoriteRepositoryProvider.overrideWithValue(
            FavoriteRepositoryImpl(dataSource: FavoriteRemoteDataSourceImpl(dio: dio))),
      ],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
  }

  final save = find.byTooltip('Guardar Parásitos en favoritos');

  testWidgets('dos toques seguidos en el corazón mandan un solo pedido', (tester) async {
    final response = Completer<ResponseBody>();
    final adapter = _Adapter((_) => response.future);
    await pumpHome(tester, adapter);

    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 100));
    response.complete(ResponseBody.fromString('', 201));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(adapter.requests, 1);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('si se vuelve del detalle antes de la respuesta, el inicio muestra el favorito', (tester) async {
    final response = Completer<ResponseBody>();
    final auth = _Auth();
    await pumpHome(tester, _Adapter((_) => response.future), auth: auth);
    router.go('/movie/2');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Guardar en favoritos'));
    await tester.pump(const Duration(milliseconds: 100));
    router.go('/home');
    await tester.pumpAndSettle();
    expect(save, findsOneWidget);

    auth.saved = true;
    response.complete(ResponseBody.fromString('', 201));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(save, findsNothing);
  });

  testWidgets('si venció la sesión, ese es el aviso que queda', (tester) async {
    await pumpHome(tester, _Adapter((_) => _error('token inválido o expirado', 401)));

    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Tu sesión venció. Volvé a iniciar sesión.'), findsOneWidget);
    expect(find.textContaining('No se pudo actualizar'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  test('guardar lo guardado o quitar lo quitado no es un error', () async {
    final dio = Dio()
      ..httpClientAdapter = _Adapter((o) => _error('sin cambios', o.method == 'POST' ? 409 : 404));
    final favorites = FavoriteRemoteDataSourceImpl(dio: dio);
    await favorites.addFavorite(MovieEntity(id: 1, title: 'Contacto'));
    await favorites.removeFavorite(1);
  });

  for (final (name, respond, message) in <(String, ResponseBody Function(RequestOptions), String)>[
    (
      'una respuesta que no es JSON',
      (_) => ResponseBody.fromString('<html>', 502, headers: {
            Headers.contentTypeHeader: ['text/html'],
          }),
      'el servidor respondió con un error (502)',
    ),
    (
      'el backend apagado',
      (o) => throw DioException.connectionError(requestOptions: o, reason: 'Connection refused'),
      'no se pudo conectar con el servidor',
    ),
    (
      'una espera agotada',
      (o) => throw DioException.receiveTimeout(timeout: const Duration(seconds: 30), requestOptions: o),
      'el servidor tardó demasiado en responder',
    ),
  ]) {
    test('$name da un mensaje claro', () async {
      final dio = Dio()..httpClientAdapter = _Adapter(respond);
      final repository = AuthRepositoryImpl(dataSource: AuthRemoteDataSourceImpl(dio: dio));
      await expectLater(
        repository.getTrendingMovies(),
        throwsA(predicate((e) => '$e' == message, message)),
      );
    });
  }
}
