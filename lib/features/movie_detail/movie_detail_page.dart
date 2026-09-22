import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/utils/image_utils.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';

class MovieDetailPage extends ConsumerWidget {
  final int movieId;

  const MovieDetailPage({super.key, required this.movieId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final loggedIn = authState.isAuthenticated;
    final detailAsync = ref.watch(_movieDetailProvider(movieId));
    final toggleFavoriteUsecase = ref.watch(toggleFavoriteUsecaseProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle de Película'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (loggedIn)
            Consumer(
              builder: (context, ref, child) {
                return detailAsync.when(
                  data: (movie) => IconButton(
                    icon: Icon(
                      movie.favorite ? Icons.favorite : Icons.favorite_border,
                      color: movie.favorite ? Colors.red : null,
                    ),
                    onPressed: () async {
                      try {
                        await toggleFavoriteUsecase(movie.id, movie.favorite);
                        ref.invalidate(_movieDetailProvider(movieId));
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      }
                    },
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                );
              },
            ),
        ],
      ),
      body: detailAsync.when(
        data: (movie) => _MovieDetailContent(movie: movie),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error: $error', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.invalidate(_movieDetailProvider(movieId)),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _movieDetailProvider = FutureProvider.family<MovieDetailEntity, int>((ref, movieId) {
  final usecase = ref.watch(getMovieDetailUsecaseProvider);
  return usecase(movieId);
});

class _MovieDetailContent extends StatelessWidget {
  final MovieDetailEntity movie;

  const _MovieDetailContent({required this.movie});

  @override
  Widget build(BuildContext context) {
    final hasPoster = movie.posterPath != null && movie.posterPath!.isNotEmpty;
    final posterUrl = ImageUtils.getPosterUrl(movie.posterPath);

    return DefaultTabController(
      length: 3,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  hasPoster
                      ? Image.network(
                          posterUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.grey[200],
                            child: const Center(
                              child: Icon(Icons.movie, size: 64, color: Colors.grey),
                            ),
                          ),
                        )
                      : Container(
                          color: Colors.grey[200],
                          child: const Center(
                            child: Icon(Icons.movie, size: 64, color: Colors.grey),
                          ),
                        ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.7)],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            movie.title,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (movie.originalTitle != movie.title)
                            Text(
                              movie.originalTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white70,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (movie.releaseDate.isNotEmpty) ...[
                                const Icon(Icons.calendar_today, size: 16, color: Colors.white70),
                                const SizedBox(width: 4),
                                Text(
                                  movie.releaseDate,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                              const SizedBox(width: 16),
                              if (movie.runtime > 0) ...[
                                const Icon(Icons.access_time, size: 16, color: Colors.white70),
                                const SizedBox(width: 4),
                                Text(
                                  '${movie.runtime} min',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Resumen'),
                Tab(text: 'Detalles'),
                Tab(text: 'Géneros'),
              ],
              labelColor: Colors.blue,
              unselectedLabelColor: Colors.grey,
              indicatorColor: Colors.blue,
            ),
          ),
        ],
        body: TabBarView(
          children: [
            _OverviewTab(movie: movie),
            _DetailsTab(movie: movie),
            _GenresTab(movie: movie),
          ],
        ),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  final MovieDetailEntity movie;

  const _OverviewTab({required this.movie});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sinopsis',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            movie.overview.isNotEmpty ? movie.overview : 'No hay sinopsis disponible.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsTab extends StatelessWidget {
  final MovieDetailEntity movie;

  const _DetailsTab({required this.movie});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailRow(label: 'Título original', value: movie.originalTitle),
          _DetailRow(label: 'Fecha de estreno', value: movie.releaseDate),
          _DetailRow(label: 'Duración', value: movie.runtime > 0 ? '${movie.runtime} min' : 'N/A'),
          _DetailRow(
            label: 'Favorito',
            value: movie.favorite ? 'Sí' : 'No',
            valueStyle: TextStyle(
              color: movie.favorite ? Colors.red : Colors.grey,
              fontWeight: movie.favorite ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          _DetailRow(label: 'ID', value: movie.id.toString()),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final TextStyle? valueStyle;

  const _DetailRow({
    required this.label,
    required this.value,
    this.valueStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: valueStyle ?? Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _GenresTab extends StatelessWidget {
  final MovieDetailEntity movie;

  const _GenresTab({required this.movie});

  @override
  Widget build(BuildContext context) {
    if (movie.genres.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.category_outlined, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No hay géneros disponibles', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Géneros',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: movie.genres.map((genre) => Chip(
              label: Text(genre.name),
              backgroundColor: Colors.blue[50],
              labelStyle: const TextStyle(color: Colors.blue),
              side: BorderSide(color: Colors.blue[200]!),
            )).toList(),
          ),
        ],
      ),
    );
  }
}