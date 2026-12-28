import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/home/featured_movie.dart';
import 'package:movie_app/features/home/home_provider.dart';
import 'package:movie_app/features/home/main_shell.dart';
import 'package:movie_app/features/home/poster_grid.dart';
import 'package:movie_app/features/movie_detail/movie_detail_providers.dart';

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
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      ref.read(homeProvider.notifier).searchMovies(query);
    });
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    setState(_searchController.clear);
    ref.read(homeProvider.notifier).searchMovies('');
  }

  Future<void> _reload() => _isSearching
      ? ref.read(homeProvider.notifier).searchMovies(_searchController.text)
      : ref.refresh(trendingProvider.future);

  Future<void> _toggleFavorite(MovieEntity movie) async {
    if (!ref.read(authProvider).isAuthenticated) {
      context.push('/auth/login', extra: {'returnTo': 'home'});
      return;
    }
    try {
      if (_isSearching) {
        await ref.read(homeProvider.notifier).toggleFavorite(movie);
      } else {
        await ref.read(toggleFavoriteUsecaseProvider)(movie.id, movie.isFavorite);
      }
    } catch (e) {
      SnackbarService.showError('No se pudo actualizar “${movie.title}”: $e. Probá de nuevo.');
      return;
    }
    if (!mounted) return;
    ref.invalidate(trendingProvider);
    ref.invalidate(favoritesProvider);
    ref.invalidate(movieDetailProvider(movie.id));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider.select((auth) => auth.isAuthenticated), (_, __) {
      ref.read(homeProvider.notifier).refresh();
    });

    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= kWideLayout;
    final margin = pageMargin(width);

    return Theme(
      data: appTheme,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Container(
                decoration: headerGradient(headerShade(isWide ? 0.15 : 0), headerShade(0.3)),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      if (!isWide)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(16, 8, 4, 0),
                          // Wrap para que no se corte en pantallas angostas o con letra grande
                          child: SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [AppBrand(), AccountActions()],
                            ),
                          ),
                        ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(margin, 12, margin, 0),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: TextField(
                              controller: _searchController,
                              onChanged: _onSearchChanged,
                              textInputAction: TextInputAction.search,
                              decoration: InputDecoration(
                                hintText: 'Buscá una película por título…',
                                // Translúcido, para que tome el azul del encabezado
                                fillColor: AppColors.sobreAcento.withValues(alpha: 0.1),
                                enabledBorder: _searchBorder(const BorderSide(color: AppColors.bordeHeader)),
                                focusedBorder:
                                    _searchBorder(const BorderSide(color: AppColors.resaltado, width: 2)),
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: _searchController.text.isEmpty
                                    ? null
                                    : IconButton(
                                        icon: const Icon(Icons.close),
                                        tooltip: 'Borrar búsqueda',
                                        onPressed: _clearSearch,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 280,
                      child: DecoratedBox(decoration: headerGradient(headerShade(0.3), headerShade(1))),
                    ),
                    RefreshIndicator(
                      onRefresh: _reload,
                      child: CustomScrollView(
                        // Al empezar o borrar una búsqueda se vuelve arriba
                        key: ValueKey(_isSearching),
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          // Baja el título de los resultados para que el degradé no lo tape
                          if (_isSearching) const SliverToBoxAdapter(child: SizedBox(height: 12)),
                          ...(_isSearching ? _buildResults(margin) : _buildTrending(margin)),
                        ],
                      ),
                    ),
                    // Al scrollear, el contenido se difumina bajo el buscador en vez de cortarse
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 44,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: headerGradient(headerShade(0.3), headerShade(0.4).withValues(alpha: 0)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  OutlineInputBorder _searchBorder(BorderSide side) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: side);

  List<Widget> _buildTrending(double margin) {
    return ref.watch(trendingProvider).when(
          data: (movies) {
            if (movies.isEmpty) {
              return [
                _message(Icons.movie_outlined, 'No hay tendencias por ahora. Buscá una película por título.')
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
              _heading('Tendencias de la semana', margin),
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
          loading: () => [PosterGrid.loading(margin: margin)],
          error: (error, _) => [_errorMessage('No se pudieron cargar las tendencias', error)],
        );
  }

  List<Widget> _buildResults(double margin) {
    final query = _searchController.text.trim();
    return ref.watch(homeProvider).when(
          data: (movies) => [
            // La lista vacía también es el estado previo a la primera búsqueda
            if (movies.isEmpty && (_debounceTimer?.isActive ?? false))
              PosterGrid.loading(margin: margin)
            else if (movies.isEmpty)
              _message(Icons.search_off, 'No encontramos nada para “$query”. Probá con otro título.')
            else ...[
              _heading('Resultados para “$query”', margin),
              PosterGrid(movies: movies, margin: margin, onFavoriteTap: _toggleFavorite),
            ],
          ],
          loading: () => [PosterGrid.loading(margin: margin)],
          error: (error, _) => [_errorMessage('No se pudo hacer la búsqueda', error)],
        );
  }

  Widget _heading(String text, double margin) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(margin, 24, margin, 16),
      sliver: SliverToBoxAdapter(
        child: Semantics(
          header: true,
          child: Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  Widget _errorMessage(String title, Object error) {
    return _message(
      Icons.error_outline,
      '$title: $error.',
      color: AppColors.error,
      action: FilledButton(onPressed: _reload, child: const Text('Reintentar')),
    );
  }

  Widget _message(IconData icon, String text, {Color color = AppColors.textoSecundario, Widget? action}) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: color)),
            ),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }
}
