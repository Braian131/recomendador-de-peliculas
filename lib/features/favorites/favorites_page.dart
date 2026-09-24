import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/movie_detail/movie_detail_providers.dart';
import 'package:movie_app/widgets/movie_grid.dart';

class FavoritesPage extends ConsumerStatefulWidget {
  const FavoritesPage({super.key});

  @override
  ConsumerState<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends ConsumerState<FavoritesPage> {
  bool _hasLoaded = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<int> _togglingIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (!_hasLoaded) {
          _hasLoaded = true;
          ref.read(favoritesProvider.notifier).loadFavorites();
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
    ref.read(favoritesProvider.notifier).toggleFavorite(movie);
    ref.invalidate(movieDetailProvider(movie.id));
    setState(() => _togglingIds.remove(movie.id));
  }

  @override
  Widget build(BuildContext context) {
    final movies = ref.watch(favoritesProvider);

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
      appBar: AppBar(title: const Text('Favoritos')),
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
                              : 'No tienes favoritos aún',
                          style: const TextStyle(fontSize: 16, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => context.go('/home'),
                          icon: const Icon(Icons.explore),
                          label: const Text('Explorar películas'),
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    await ref.read(favoritesProvider.notifier).loadFavorites();
                    if (mounted) setState(() => _togglingIds.clear());
                  },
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
                onRefresh: () => ref.read(favoritesProvider.notifier).loadFavorites(),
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
                      onPressed: () => ref.read(favoritesProvider.notifier).loadFavorites(),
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