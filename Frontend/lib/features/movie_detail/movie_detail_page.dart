import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/core/utils/app_utils.dart';
import 'package:movie_app/core/utils/image_utils.dart';
import 'package:movie_app/domain/entities/movie_detail_entity.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/movie_detail/movie_detail_providers.dart';
import 'package:movie_app/widgets/back_link.dart';
import 'package:movie_app/widgets/movie_hero.dart';
import 'package:movie_app/widgets/movie_meta.dart';
import 'package:movie_app/widgets/page_frame.dart';
import 'package:movie_app/widgets/page_slivers.dart';

class MovieDetailPage extends ConsumerWidget {
  final int movieId;

  const MovieDetailPage({super.key, required this.movieId});

  Future<void> _toggleFavorite(BuildContext context, WidgetRef ref, MovieDetailEntity movie) async {
    if (!ref.read(authProvider).isAuthenticated) {
      context.push('/auth/login', extra: {'returnTo': 'movieDetail', 'movieId': movieId});
      return;
    }
    try {
      await ref.read(toggleFavoriteUsecaseProvider)(movieId, movie.favorite);
    } catch (e) {
      SnackbarService.showError('No se pudo actualizar “${movie.title}”: $e. Probá de nuevo.');
      return;
    }
    if (context.mounted) refreshFavorites(ref, movieId);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final margin = pageMargin(MediaQuery.sizeOf(context).width);

    return PageFrame(
      bar: const BackLink(),
      child: CustomScrollView(
        slivers: [
          ref.watch(movieDetailProvider(movieId)).when(
                data: (movie) => SliverToBoxAdapter(
                  child: MovieHero(
                    imageUrl: _imageUrl(movie),
                    margin: margin,
                    child: _MovieInfo(
                      movie: movie,
                      onFavoriteTap: () => _toggleFavorite(context, ref, movie),
                    ),
                  ),
                ),
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator(semanticsLabel: 'Cargando película…')),
                ),
                error: (error, _) => SliverMessage.error(
                  'No se pudo cargar la película',
                  error,
                  onRetry: () => ref.invalidate(movieDetailProvider(movieId)),
                ),
              ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  /// Sin imagen ancha se usa el afiche, aunque se recorte.
  String? _imageUrl(MovieDetailEntity movie) {
    if ((movie.backdropPath ?? '').isNotEmpty) return ImageUtils.getBackdropUrl(movie.backdropPath!);
    if ((movie.posterPath ?? '').isNotEmpty) return ImageUtils.getPosterUrl(movie.posterPath);
    return null;
  }
}

class _MovieInfo extends StatelessWidget {
  final MovieDetailEntity movie;
  final VoidCallback onFavoriteTap;

  const _MovieInfo({required this.movie, required this.onFavoriteTap});

  @override
  Widget build(BuildContext context) {
    const secondary = TextStyle(fontSize: 14, color: AppColors.textoSecundario);
    final releaseDate = DateTime.tryParse(movie.releaseDate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            movie.title,
            style: TextStyle(
              fontSize: MovieHero.titleSize(context),
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 12),
        MovieMeta(
          voteAverage: movie.voteAverage,
          releaseDate: movie.releaseDate,
          runtime: movie.runtime,
          fontSize: 15,
        ),
        if (movie.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            movie.genres.map((g) => g.name).join(', '),
            style: const TextStyle(fontSize: 15, color: AppColors.resaltado),
          ),
        ],
        const SizedBox(height: 20),
        movie.favorite
            ? OutlinedButton.icon(
                onPressed: onFavoriteTap,
                icon: const Icon(Icons.favorite, size: 20, color: AppColors.resaltado),
                label: const Text('Quitar de favoritos'),
              )
            : FilledButton.icon(
                onPressed: onFavoriteTap,
                icon: const Icon(Icons.favorite_border, size: 20),
                label: const Text('Guardar en favoritos'),
              ),
        const SizedBox(height: 20),
        Text(
          movie.overview.isNotEmpty ? movie.overview : 'No hay sinopsis disponible.',
          style: const TextStyle(fontSize: 16, height: 1.5),
        ),
        const SizedBox(height: 16),
        if (movie.originalTitle != movie.title)
          Text('Título original: ${movie.originalTitle}', style: secondary),
        if (releaseDate != null) Text('Estreno: ${formatDateTime(releaseDate)}', style: secondary),
      ],
    );
  }
}
