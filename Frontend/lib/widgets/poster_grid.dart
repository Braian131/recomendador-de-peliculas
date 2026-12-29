import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/utils/image_utils.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/movie_meta.dart';
import 'package:movie_app/widgets/poster_image.dart';

/// Grilla de afiches para usar dentro de un CustomScrollView.
class PosterGrid extends StatelessWidget {
  /// Null mientras carga.
  final List<MovieEntity>? movies;
  final double margin;
  final void Function(MovieEntity)? onFavoriteTap;

  const PosterGrid(
      {super.key, required List<MovieEntity> this.movies, required this.margin, this.onFavoriteTap});

  const PosterGrid.loading({super.key, required this.margin})
      : movies = null,
        onFavoriteTap = null;

  @override
  Widget build(BuildContext context) {
    final movies = this.movies;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(margin, 0, margin, 32),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: 24,
          crossAxisSpacing: 16,
          childAspectRatio: 0.56,
        ),
        itemCount: movies?.length ?? 12,
        itemBuilder: (context, i) => movies == null
            ? Semantics(
                label: i == 0 ? 'Cargando películas…' : null,
                child: const _LoadingTile(),
              )
            : _PosterTile(
                key: ValueKey(movies[i].id),
                movie: movies[i],
                onFavoriteTap: () => onFavoriteTap?.call(movies[i]),
              ),
      ),
    );
  }
}

class _PosterFrame extends StatelessWidget {
  final Widget child;

  const _PosterFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox.expand(child: child),
    );
  }
}

/// Ocupa lo mismo que [_PosterTile]: el afiche, el título y el puntaje.
class _LoadingTile extends StatelessWidget {
  const _LoadingTile();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(child: _PosterFrame(child: ColoredBox(color: AppColors.superficie))),
        const SizedBox(height: 11),
        _bar(0.8, 14),
        const SizedBox(height: 10),
        _bar(0.5, 12),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _bar(double widthFactor, double height) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(color: AppColors.superficie, borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}

class _PosterTile extends StatelessWidget {
  final MovieEntity movie;
  final VoidCallback onFavoriteTap;

  const _PosterTile({super.key, required this.movie, required this.onFavoriteTap});

  @override
  Widget build(BuildContext context) {
    final hasPoster = (movie.posterPath ?? '').isNotEmpty;

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _PosterFrame(
                child: PosterImage(
                  url: hasPoster ? ImageUtils.getPosterUrl(movie.posterPath!) : null,
                  cacheWidth: 400,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // El enlace de abajo ya anuncia el título
            ExcludeSemantics(
              child: Text(
                movie.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 4),
            MovieMeta(voteAverage: movie.voteAverage, releaseDate: movie.releaseDate),
          ],
        ),
        // Va encima del afiche para que se vean el foco y el mouse
        Positioned.fill(
          child: Semantics(
            link: true,
            label: movie.title,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => context.push('/movie/${movie.id}'),
              ),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: IconButton(
            onPressed: onFavoriteTap,
            tooltip: movie.isFavorite
                ? 'Quitar ${movie.title} de favoritos'
                : 'Guardar ${movie.title} en favoritos',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.fondo.withValues(alpha: 0.8),
              foregroundColor: movie.isFavorite ? AppColors.resaltado : AppColors.texto,
            ),
            icon: Icon(movie.isFavorite ? Icons.favorite : Icons.favorite_border, size: 20),
          ),
        ),
      ],
    );
  }
}
