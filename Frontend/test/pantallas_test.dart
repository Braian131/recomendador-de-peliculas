import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/genre_entity.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/entities/user_entity.dart';
import 'package:movie_app/domain/repositories/auth_repository_interface.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/domain/repositories/recommendation_repository_interface.dart';
import 'package:movie_app/features/movie_detail/movie_detail_providers.dart';
import 'package:movie_app/main.dart';
import 'package:movie_app/router.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _computadora = TargetPlatformVariant.only(TargetPlatform.windows);

class _Auth implements AuthRepository {
  final searches = <String, Completer<List<MovieEntity>>>{};
  List<MovieEntity> trending = [];

  @override
  Future<List<MovieEntity>> searchMovies(String query) => (searches[query] = Completer()).future;

  @override
  Future<UserEntity> login(String username, String password) async =>
      UserEntity(username: username, token: 't');

  @override
  Future<List<MovieEntity>> getTrendingMovies() async => trending;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Favorites implements FavoriteRepository {
  List<MovieEntity> movies = [
    MovieEntity(id: 1, title: 'La llegada', isFavorite: true),
    MovieEntity(id: 2, title: 'Parásitos', isFavorite: true),
  ];

  @override
  Future<List<MovieEntity>> getFavorites() async => movies;

  @override
  Future<void> removeFavorite(int movieId) async => throw 'sin conexión';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Recommendations implements RecommendationRepository {
  @override
  Future<List<MovieEntity>> getRecommendations() async => [MovieEntity(id: 3, title: 'Contacto')];

  @override
  Future<MovieEntity> getNewRecommendation() async => throw 'sin conexión';
}

final _detail = MovieDetailEntity(
  id: 1,
  title: 'La llegada',
  originalTitle: 'Arrival',
  overview: 'Una lingüista intenta comunicarse con los visitantes. ' * 8,
  releaseDate: '2016-11-10',
  runtime: 116,
  favorite: false,
  voteAverage: 7.6,
  genres: [GenreEntity(id: 1, name: 'Drama'), GenreEntity(id: 2, name: 'Ciencia ficción')],
);

void main() {
  late _Favorites favorites;
  late _Auth auth;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    favorites = _Favorites();
    auth = _Auth();
    router.go('/home');
  });

  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        favoriteRepositoryProvider.overrideWithValue(favorites),
        recommendationRepositoryProvider.overrideWithValue(_Recommendations()),
        movieDetailProvider.overrideWith((ref, id) async => _detail),
      ],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('al buscar, lo que está en pantalla queda hasta que llegan los resultados',
      (tester) async {
    auth.trending = [MovieEntity(id: 9, title: 'Contacto')];
    await pumpApp(tester, const Size(1024, 768));
    Future<void> type(String query) async {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
    }

    final bar = find.byType(LinearProgressIndicator);

    await type('lle');
    expect(find.text('Contacto'), findsOneWidget);
    expect(find.textContaining('Resultados para'), findsNothing);
    expect(bar, findsOneWidget);
    auth.searches['lle']!.complete([
      MovieEntity(id: 1, title: 'La llegada', releaseDate: '2016-11-10', voteAverage: 7.6),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Resultados para “lle”'), findsOneWidget);
    expect(find.text('La llegada'), findsOneWidget);
    expect(find.text('Contacto'), findsNothing);
    expect(bar, findsNothing);

    await type('llega');
    expect(find.text('La llegada'), findsOneWidget);
    expect(bar, findsOneWidget);
    auth.searches['llega']!.complete([MovieEntity(id: 2, title: 'Llegaron de noche')]);
    await tester.pumpAndSettle();
    expect(find.text('La llegada'), findsNothing);
    expect(find.text('Llegaron de noche'), findsOneWidget);
    expect(bar, findsNothing);

    await type('llegaz');
    auth.searches['llegaz']!.complete([]);
    await tester.pumpAndSettle();
    final nothing = find.textContaining('No encontramos nada para “llegaz”');
    expect(nothing, findsOneWidget);
    expect(bar, findsNothing);

    // El mensaje queda, sin volver a las tendencias, hasta que responde la búsqueda siguiente
    await type('llegar');
    expect(nothing, findsOneWidget);
    expect(find.text('Contacto'), findsNothing);
    expect(bar, findsOneWidget);
    auth.searches['llegar']!.completeError('sin conexión');
    await tester.pumpAndSettle();
    expect(nothing, findsNothing);
    final error = find.textContaining('No se pudo hacer la búsqueda');
    expect(error, findsOneWidget);

    await type('llegad');
    expect(error, findsOneWidget);
    expect(bar, findsOneWidget);
    auth.searches['llegad']!.complete([MovieEntity(id: 1, title: 'La llegada')]);
    await tester.pumpAndSettle();
    expect(find.text('Resultados para “llegad”'), findsOneWidget);
    expect(error, findsNothing);

    // Al borrar la búsqueda vuelven las tendencias
    await type('');
    await tester.pumpAndSettle();
    expect(find.text('Contacto'), findsOneWidget);
    expect(bar, findsNothing);
  }, variant: _computadora);

  Future<void> login(WidgetTester tester) async {
    router.go('/auth/login');
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Usuario'), 'vera');
    await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), 'secreto1');
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    // El aviso de bienvenida se cierra solo
    await tester.pumpAndSettle(const Duration(seconds: 4));
  }

  Future<void> open(WidgetTester tester, String route) async {
    router.go(route);
    await tester.pumpAndSettle();
  }

  // Un desborde de texto o de layout también hace fallar estos tests
  for (final size in const [Size(320, 640), Size(900, 700), Size(1440, 900)]) {
    testWidgets('todas las pantallas entran a ${size.width.toInt()}', (tester) async {
      await pumpApp(tester, size);
      await open(tester, '/auth/register');
      expect(find.text('Creá tu cuenta'), findsOneWidget);
      await login(tester);

      await open(tester, '/favorites');
      expect(find.text('vera'), findsOneWidget);
      expect(find.text('Parásitos'), findsOneWidget);
      await open(tester, '/recommendations');
      expect(find.text('Contacto'), findsOneWidget);
      await open(tester, '/movie/1');
      for (final text in [
        '7,6',
        '2016',
        '1 h 56 min',
        'Drama, Ciencia ficción',
        'Título original: Arrival'
      ]) {
        expect(find.text(text), findsOneWidget);
      }
    }, variant: _computadora);
  }

  testWidgets('si no se puede quitar un favorito, avisa y lo deja como estaba', (tester) async {
    await pumpApp(tester, const Size(1024, 768));
    await login(tester);
    await open(tester, '/favorites');

    await tester.tap(find.byTooltip('Quitar La llegada de favoritos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo actualizar “La llegada”: sin conexión'), findsOneWidget);
    expect(find.byTooltip('Quitar La llegada de favoritos'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(seconds: 7));
    expect(find.textContaining('No se pudo actualizar'), findsNothing, reason: 'el aviso se cierra solo');
  }, variant: _computadora);

  testWidgets('si falla una recomendación nueva, avisa y conserva la lista', (tester) async {
    await pumpApp(tester, const Size(375, 812));
    await login(tester);
    await open(tester, '/recommendations');

    await tester.tap(find.text('Pedir una recomendación'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo generar la recomendación: sin conexión'), findsOneWidget);
    expect(find.text('Contacto'), findsOneWidget);

    // Cerrar el aviso no debe bloquear la navegación
    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.tap(find.text('Favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('Tus favoritos'), findsOneWidget);
  }, variant: _computadora);

  testWidgets('el filtro distingue entre lista vacía y sin coincidencias', (tester) async {
    await pumpApp(tester, const Size(1024, 768));
    await login(tester);
    await open(tester, '/favorites');
    await tester.enterText(find.byType(TextField), 'par');
    await tester.pumpAndSettle();
    expect(find.text('Parásitos'), findsOneWidget);
    expect(find.text('La llegada'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('coincide con “zzz”'), findsOneWidget);

    favorites.movies = [];
    await open(tester, '/home');
    await open(tester, '/favorites');
    expect(find.textContaining('Todavía no guardaste ninguna película'), findsOneWidget);
  }, variant: _computadora);

  testWidgets('una dirección de película inválida vuelve al inicio', (tester) async {
    await pumpApp(tester, const Size(1024, 768));
    await open(tester, '/movie/abc');
    expect(router.state.matchedLocation, '/home');
  }, variant: _computadora);
}
