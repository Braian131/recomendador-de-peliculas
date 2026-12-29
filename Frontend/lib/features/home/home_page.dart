import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/home/featured_movie.dart';
import 'package:movie_app/features/home/home_provider.dart';
import 'package:movie_app/widgets/page_frame.dart';
import 'package:movie_app/widgets/page_slivers.dart';
import 'package:movie_app/widgets/poster_grid.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _searchController = TextEditingController();
  Timer? _debounceTimer;

  bool get _isSearching => _searchController.text.trim().isNotEmpty;

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    setState(() {});
    _debounceTimer?.cancel();
    _debounceTimer = Timer(Duration(milliseconds: query.isEmpty ? 0 : 300), () {
      ref.read(homeProvider.notifier).searchMovies(query);
    });
  }

  Future<void> _reload() => _isSearching
      ? ref.read(homeProvider.notifier).searchMovies(_searchController.text)
      : ref.refresh(trendingProvider.future);

  Future<void> _toggleFavorite(MovieEntity movie) async {
    if (!ref.read(authProvider).isAuthenticated) {
      context.push('/auth/login', extra: {'returnTo': 'home'});
      return;
    }
    await changeFavorite(
      context,
      movieId: movie.id,
      title: movie.title,
      send: () => _isSearching
          ? ref.read(homeProvider.notifier).toggleFavorite(movie)
          : ref.read(toggleFavoriteUsecaseProvider)(movie.id, movie.isFavorite),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider.select((auth) => auth.isAuthenticated), (_, __) {
      ref.read(homeProvider.notifier).refresh();
    });

    final margin = pageMargin(MediaQuery.sizeOf(context).width);
    final search = ref.watch(homeProvider);
    // Hasta que responda la primera búsqueda se dejan las tendencias
    final waiting = search.valueOrNull == null && !search.hasError;
    final showResults = _isSearching && !waiting;

    return PageFrame(
      bar: SearchPill(
        controller: _searchController,
        hint: 'Buscá una película por título…',
        onChanged: _onSearchChanged,
      ),
      loading: _isSearching && (waiting || search.isRefreshing),
      child: RefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(
          // Al mostrar o quitar los resultados se vuelve arriba
          key: ValueKey(showResults),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Baja el título de los resultados para que el degradé no lo tape
            if (showResults) const SliverToBoxAdapter(child: SizedBox(height: 12)),
            ...(showResults ? _buildResults(margin) : _buildTrending(margin)),
            SliverCredits(margin: margin),
          ],
        ),
      ),
    );
  }

  Widget _trendingHeading(double margin) => SliverHeading('Tendencias de la semana', margin: margin);

  List<Widget> _buildTrending(double margin) {
    return ref.watch(trendingProvider).when(
          data: (movies) {
            if (movies.isEmpty) {
              return [
                const SliverMessage(
                  Icons.movie_outlined,
                  'No hay tendencias por ahora. Buscá una película por título.',
                )
              ];
            }
            final featured = movies.firstWhere(
              (m) => (m.backdropPath ?? '').isNotEmpty && m.overview.isNotEmpty,
              orElse: () => movies.first,
            );
            return [
              SliverToBoxAdapter(
                child: FeaturedMovie(
                  movie: featured,
                  margin: margin,
                  onFavoriteTap: () => _toggleFavorite(featured),
                ),
              ),
              _trendingHeading(margin),
              PosterGrid(
                movies: [
                  for (final m in movies)
                    if (m.id != featured.id) m,
                ],
                margin: margin,
                onFavoriteTap: _toggleFavorite,
              ),
            ];
          },
          loading: () => [
            SliverToBoxAdapter(child: FeaturedMovieLoading(margin: margin)),
            _trendingHeading(margin),
            PosterGrid.loading(margin: margin),
          ],
          error: (error, _) =>
              [SliverMessage.error('No se pudieron cargar las tendencias', error, onRetry: _reload)],
        );
  }

  List<Widget> _buildResults(double margin) {
    final query = ref.read(homeProvider.notifier).shownQuery;
    return ref.watch(homeProvider).when(
          data: (movies) => [
            if (movies == null || movies.isEmpty)
              SliverMessage(Icons.search_off, 'No encontramos nada para “$query”. Probá con otro título.')
            else ...[
              SliverHeading('Resultados para “$query”', margin: margin),
              PosterGrid(movies: movies, margin: margin, onFavoriteTap: _toggleFavorite),
            ],
          ],
          // Mientras tanto se muestran las tendencias
          loading: () => const [],
          error: (error, _) => [SliverMessage.error('No se pudo hacer la búsqueda', error, onRetry: _reload)],
        );
  }
}
