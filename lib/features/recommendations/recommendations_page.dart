import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/recommendations/recommendations_provider.dart';
import 'package:movie_app/widgets/movie_grid.dart';

class RecommendationsPage extends ConsumerStatefulWidget {
  const RecommendationsPage({super.key});

  @override
  ConsumerState<RecommendationsPage> createState() => _RecommendationsPageState();
}

class _RecommendationsPageState extends ConsumerState<RecommendationsPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<int> _togglingIds = {};
  String? _lastLocation;
  List<MovieEntity> _localMovies = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final location = GoRouterState.of(context).matchedLocation;
    if (_lastLocation != null && _lastLocation != location && location == '/recommendations') {
      ref.invalidate(recommendationsProvider);
      _localMovies = [];
    }
    _lastLocation = location;
  }

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query);
  }

  Future<void> _onFavoriteTap(MovieEntity movie) async {
    setState(() => _togglingIds.add(movie.id));
    final favoriteRepository = ref.read(favoriteRepositoryProvider);
    final currentFavorites = ref.read(favoritesProvider).value ?? [];
    final isFavorite = currentFavorites.any((m) => m.id == movie.id);

    final updatedMovie = movie.copyWith(isFavorite: !isFavorite);
    _updateLocalMovie(updatedMovie);

    try {
      if (isFavorite) {
        await favoriteRepository.removeFavorite(movie.id);
      } else {
        await favoriteRepository.addFavorite(movie);
      }
    } catch (e) {
      _updateLocalMovie(movie);
      rethrow;
    } finally {
      if (mounted) setState(() => _togglingIds.remove(movie.id));
    }
  }

  void _updateLocalMovie(MovieEntity updatedMovie) {
    final index = _localMovies.indexWhere((m) => m.id == updatedMovie.id);
    if (index != -1) {
      _localMovies[index] = updatedMovie;
      setState(() {});
    }
  }

  Future<void> _refreshRecommendations() async {
    _localMovies = [];
    ref.invalidate(recommendationsProvider);
    if (mounted) setState(() => _togglingIds.clear());
  }

  @override
  Widget build(BuildContext context) {
    final recommendations = ref.watch(recommendationsProvider);

    final providerMovies = recommendations.when(
      data: (list) => list,
      loading: () => <MovieEntity>[],
      error: (_, __) => <MovieEntity>[],
    );

    // Merge provider data with local optimistic updates
    final mergedMovies = _localMovies.isNotEmpty
        ? _localMovies
        : providerMovies;

    if (mergedMovies.isNotEmpty && _localMovies.isEmpty) {
      _localMovies = List.from(mergedMovies);
    }

    final filteredMovies = _searchQuery.isEmpty
        ? mergedMovies
        : mergedMovies.where((m) => m.title.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

    final isSearching = _searchQuery.isNotEmpty;
    final showEmptyState = filteredMovies.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Recomendaciones')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Buscar películas...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          Expanded(
            child: recommendations.when(
              data: (allMovies) {
                if (showEmptyState) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.search_off, size: 64, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          isSearching
                              ? 'No se encontraron resultados con esa búsqueda'
                              : 'No hay recomendaciones disponibles',
                          style: const TextStyle(fontSize: 16, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _refreshRecommendations,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Actualizar'),
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: _refreshRecommendations,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: MovieGrid(
                      movies: filteredMovies,
                      onFavoriteTap: _onFavoriteTap,
                      showFavoriteButton: true,
                      togglingIds: _togglingIds,
                    ),
                  ),
                );
              },
              loading: () => RefreshIndicator(
                onRefresh: _refreshRecommendations,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: const MovieGridSkeleton(),
                ),
              ),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Error: $error', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _refreshRecommendations,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}