import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/usecases/search_usecase.dart';
import 'package:movie_app/features/home/home_provider.dart';
import 'package:movie_app/main.dart';
import 'package:movie_app/widgets/poster_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Se usa en todos: el tema se crea una sola vez, y en computadoras los botones son más compactos
final _computadora = TargetPlatformVariant.only(TargetPlatform.windows);

class _Search implements SearchUsecase {
  @override
  Future<List<MovieEntity>> call(String query) async => [MovieEntity(id: 3, title: 'Matrix')];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpHome(WidgetTester tester, Size size, Future<List<MovieEntity>> Function() trending) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        trendingProvider.overrideWith((ref) => trending()),
        searchUsecaseProvider.overrideWithValue(_Search()),
      ],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
  }

  final movies = [
    MovieEntity(id: 1, title: 'La llegada', overview: 'Una lingüista…', releaseDate: '2016-11-10', voteAverage: 7.6),
    MovieEntity(id: 2, title: 'Sin estrenar'),
  ];

  // Un desborde de texto o de layout también hace fallar estos tests
  for (final size in const [Size(320, 640), Size(768, 1024), Size(1024, 768), Size(1440, 900)]) {
    testWidgets('el inicio muestra la destacada y las tendencias a ${size.width.toInt()}', (tester) async {
      await pumpHome(tester, size, () async => movies);

      expect(find.text('Destacada de la semana'), findsOneWidget);
      expect(find.text('La llegada'), findsOneWidget);
      expect(find.text('7,6'), findsOneWidget);
      expect(find.text('2016'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Sin estrenar'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text('0,0'), findsNothing, reason: 'sin votos no se muestra puntaje');
      await tester.scrollUntilVisible(find.bySemanticsLabel('TMDB'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.textContaining('not endorsed or certified by TMDB', skipOffstage: false), findsOneWidget);
    }, variant: _computadora);
  }

  for (final size in const [Size(320, 640), Size(1440, 900)]) {
    testWidgets('la carga reserva el lugar de la portada a ${size.width.toInt()}', (tester) async {
      final response = Completer<List<MovieEntity>>();
      await pumpHome(tester, size, () => response.future);
      final heading = find.text('Tendencias de la semana', skipOffstage: false);
      final loadingTop = tester.getTopLeft(heading).dy;

      response.complete([
        MovieEntity(
            id: 1,
            title: 'La llegada',
            overview: 'Una lingüista intenta hablar con los visitantes. ' * 8,
            releaseDate: '2016-11-10',
            voteAverage: 7.6)
      ]);
      await tester.pumpAndSettle();
      expect(find.text('La llegada'), findsOneWidget);
      expect(tester.getTopLeft(heading).dy, closeTo(loadingTop, 60));
    }, variant: _computadora);
  }

  testWidgets('en pantalla completa la portada no se recorta y el hover llena la barra', (tester) async {
    await pumpHome(tester, const Size(1920, 1080), () async => movies);

    final image = tester.getSize(find.byType(PosterImage).first);
    expect(image.aspectRatio, closeTo(16 / 9, 0.01));
    for (final label in ['Inicio', 'Favoritos', 'Iniciar sesión']) {
      final button = find.descendant(of: find.widgetWithText(TextButton, label), matching: find.byType(InkWell));
      expect(tester.getSize(button).height, 64, reason: label);
    }
  }, variant: _computadora);

  testWidgets('al buscar después de bajar, la lista vuelve arriba', (tester) async {
    await pumpHome(tester, const Size(1024, 768), () async => movies);
    double offset() => tester
        .state<ScrollableState>(
          find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(offset(), greaterThan(0));

    await tester.enterText(find.byType(TextField), 'matrix');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Resultados para “matrix”'), findsOneWidget);
    expect(offset(), 0);
  }, variant: _computadora);

  testWidgets('si fallan las tendencias, se puede reintentar', (tester) async {
    var fails = true;
    await pumpHome(tester, const Size(1024, 768), () async => fails ? throw 'sin conexión' : movies);
    expect(find.textContaining('No se pudieron cargar las tendencias: sin conexión'), findsOneWidget);

    fails = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('La llegada'), findsOneWidget);
  }, variant: _computadora);
}
