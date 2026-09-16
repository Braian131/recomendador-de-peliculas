import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/home/home_provider.dart';
import 'package:movie_app/widgets/movie_card.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _searchController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  int _getCrossAxisCount(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width >= 1200) return 5; // Pantalla completa PC
    if (width >= 600) return 4; // Tablet
    return 2; // Celular
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      ref.read(homeProvider.notifier).searchMovies(query);
    });
  }

  void _handleFavoriteTap(MovieEntity movie) {
    final loggedIn = ref.read(authProvider).isAuthenticated;
    if (!loggedIn) {
      context.push('/auth/login', extra: {'returnTo': 'home', 'movie': movie});
      return;
    }
    ref.read(homeProvider.notifier).toggleFavorite(movie);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final homeState = ref.watch(homeProvider);
    final loggedIn = authState.isAuthenticated;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MovieApp'),
        actions: [
          if (!loggedIn) ...[
            TextButton(
              onPressed: () => context.push('/auth/login'),
              child: const Text('Iniciar sesión'),
            ),
            TextButton(
              onPressed: () => context.push('/auth/register'),
              child: const Text('Registrarse'),
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authProvider.notifier).logout(),
              tooltip: 'Cerrar sesión',
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(homeProvider.notifier).searchMovies(_searchController.text),
        child: Column(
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
                            ref.read(homeProvider.notifier).searchMovies('');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
                onChanged: _onSearchChanged,
              ),
            ),
            Expanded(
              child: homeState.when(
                data: (movies) {
                  if (_searchController.text.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'Busca una película para empezar',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }
                  if (movies.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.movie_outlined, size: 64, color: Colors.grey),
                          const SizedBox(height: 16),
                          Text(
                            'Sin resultados para "${_searchController.text}"',
                            style: const TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }
                  return GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _getCrossAxisCount(context),
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 0.60,
                    ),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: movies.length,
                    itemBuilder: (context, index) {
                      final movie = movies[index];
                      return MovieCard(
                        key: ValueKey(movie.id),
                        movie: movie,
                        isFavorite: movie.isFavorite,
                        showFavoriteButton: true,
                        onFavoriteTap: () => _handleFavoriteTap(movie),
                      );
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: 6,
                  itemBuilder: (_, __) => const MovieCardSkeleton(),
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
                        onPressed: () => ref.read(homeProvider.notifier)
                            .searchMovies(_searchController.text),
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}