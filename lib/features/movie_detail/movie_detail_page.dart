import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/utils/image_utils.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/home/home_provider.dart';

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
                        ref.invalidate(homeProvider);
                        ref.invalidate(favoritesProvider);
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
        data: (movie) => _MovieDetailContent(movie: movie, movieId: movieId),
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
  final int movieId;

  const _MovieDetailContent({required this.movie, required this.movieId});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 600;
          final isVeryWide = constraints.maxWidth >= 1000;
          final posterWidth = isWide ? (constraints.maxWidth * 0.3).clamp(0.0, 350.0) : constraints.maxWidth;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PosterImage(movie: movie, width: posterWidth, movieId: movieId),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DetailsColumn(movie: movie),
                          if (isVeryWide) ...[
                            const SizedBox(height: 24),
                            _OverviewSection(movie: movie),
                          ],
                        ],
                      ),
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PosterImage(movie: movie, width: posterWidth, movieId: movieId),
                    const SizedBox(height: 16),
                    _DetailsColumn(movie: movie),
                  ],
                ),

              if (!isVeryWide) ...[
                const SizedBox(height: 24),
                _OverviewSection(movie: movie),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PosterImage extends ConsumerWidget {
  final MovieDetailEntity movie;
  final double width;
  final int movieId;

  const _PosterImage({
    required this.movie,
    required this.width,
    required this.movieId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasPoster = movie.posterPath != null && movie.posterPath!.isNotEmpty;
    final posterUrl = ImageUtils.getPosterUrl(movie.posterPath);
    final authState = ref.watch(authProvider);
    final loggedIn = authState.isAuthenticated;
    final toggleFavoriteUsecase = ref.watch(toggleFavoriteUsecaseProvider);

    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              hasPoster
                  ? Image.network(
                      posterUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _PlaceholderPoster(),
                    )
                  : _PlaceholderPoster(),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                  child: IconButton(
                    icon: Icon(
                      movie.favorite ? Icons.favorite : Icons.favorite_border,
                      color: movie.favorite ? Colors.red : Colors.white,
                      size: 20,
                    ),
                    onPressed: () async {
                      if (!loggedIn) {
                        if (context.mounted) {
                          context.push('/auth/login', extra: {
                            'returnTo': 'movieDetail',
                            'movieId': movieId,
                          });
                        }
                        return;
                      }
                      try {
                        await toggleFavoriteUsecase(movieId, movie.favorite);
                        ref.invalidate(_movieDetailProvider(movieId));
                        ref.invalidate(homeProvider);
                        ref.invalidate(favoritesProvider);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceholderPoster extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[200],
      child: const Center(
        child: Icon(Icons.movie, size: 64, color: Colors.grey),
      ),
    );
  }
}

class _DetailsColumn extends StatelessWidget {
  final MovieDetailEntity movie;

  const _DetailsColumn({required this.movie});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          movie.title,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        if (movie.originalTitle != movie.title) ...[
          const SizedBox(height: 4),
          Text(
            movie.originalTitle,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.grey[600],
              fontStyle: FontStyle.italic,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        const SizedBox(height: 12),
        _MetadataRow(movie: movie),
        if (movie.genres.isNotEmpty) ...[
          const SizedBox(height: 12),
          _GenresChips(movie: movie),
        ],
        
      ],
    );
  }
}

class _MetadataRow extends StatelessWidget {
  final MovieDetailEntity movie;

  const _MetadataRow({required this.movie});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];

    if (movie.releaseDate.isNotEmpty) {
      items.add(
        _MetadataItem(
          icon: Icons.calendar_today,
          text: movie.releaseDate,
        ),
      );
    }

    if (movie.runtime > 0) {
      if (items.isNotEmpty) items.add(const SizedBox(width: 16));
      items.add(
        _MetadataItem(
          icon: Icons.access_time,
          text: '${movie.runtime} min',
        ),
      );
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return Row(
      children: items,
    );
  }
}

class _MetadataItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MetadataItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(color: Colors.grey[600])),
      ],
    );
  }
}

class _GenresChips extends StatelessWidget {
  final MovieDetailEntity movie;

  const _GenresChips({required this.movie});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: movie.genres.map((genre) => Chip(
        label: Text(genre.name),
        backgroundColor: Colors.blue[50],
        labelStyle: const TextStyle(color: Colors.blue),
        side: BorderSide(color: Colors.blue[200]!),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      )).toList(),
    );
  }
}

class _OverviewSection extends StatelessWidget {
  final MovieDetailEntity movie;

  const _OverviewSection({required this.movie});

  @override
  Widget build(BuildContext context) {
    return Column(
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
    );
  }
}