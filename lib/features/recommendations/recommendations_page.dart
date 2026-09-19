import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/recommendations/recommendations_provider.dart';
import 'package:movie_app/widgets/movie_grid.dart';

class RecommendationsPage extends ConsumerStatefulWidget {
  const RecommendationsPage({super.key});

  @override
  ConsumerState<RecommendationsPage> createState() => _RecommendationsPageState();
}

class _RecommendationsPageState extends ConsumerState<RecommendationsPage> {
  bool _hasLoaded = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<int> _togglingIds = {};
  bool _isGettingNewRecommendation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (!_hasLoaded) {
          _hasLoaded = true;
          ref.read(recommendationsProvider.notifier).loadRecommendations();
        }
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query);
  }

  void _onFavoriteTap(MovieEntity movie) {
    setState(() => _togglingIds.add(movie.id));
    ref.read(recommendationsProvider.notifier).toggleFavorite(movie);
    setState(() => _togglingIds.remove(movie.id));
  }

  Future<void> _onGetNewRecommendation() async {
    if (_isGettingNewRecommendation) return;
    setState(() => _isGettingNewRecommendation = true);
    try {
      await ref.read(recommendationsProvider.notifier).getNewRecommendation();
    } finally {
      if (mounted) setState(() => _isGettingNewRecommendation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final movies = ref.watch(recommendationsProvider);

    final filteredMovies = movies.when(
      data: (list) => _searchQuery.isEmpty
          ? list
          : list.where((m) => m.title.toLowerCase().contains(_searchQuery.toLowerCase())).toList(),
      loading: () => <MovieEntity>[],
      error: (_, __) => <MovieEntity>[],
    );

    final isSearching = _searchQuery.isNotEmpty;
    final showEmptyState = filteredMovies.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Recomendaciones')),
      floatingActionButton: FloatingActionButton(
        onPressed: _isGettingNewRecommendation ? null : _onGetNewRecommendation,
        tooltip: 'Nueva recomendación',
        child: _isGettingNewRecommendation
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.auto_awesome),
      ),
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
            child: movies.when(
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
                          onPressed: () => ref.read(recommendationsProvider.notifier).loadRecommendations(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Actualizar'),
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.read(recommendationsProvider.notifier).loadRecommendations(),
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
                onRefresh: () => ref.read(recommendationsProvider.notifier).loadRecommendations(),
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
                      onPressed: () => ref.read(recommendationsProvider.notifier).loadRecommendations(),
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