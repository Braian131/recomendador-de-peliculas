import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/utils/image_utils.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/movie_hero.dart';
import 'package:movie_app/widgets/movie_meta.dart';

/// Portada del inicio: una película con su imagen de fondo a todo el ancho.
class FeaturedMovie extends StatelessWidget {
  final MovieEntity movie;
  final double margin;
  final VoidCallback onFavoriteTap;

  const FeaturedMovie({super.key, required this.movie, required this.margin, required this.onFavoriteTap});

  @override
  Widget build(BuildContext context) {
    final hasBackdrop = (movie.backdropPath ?? '').isNotEmpty;
    return MovieHero(
      imageUrl: hasBackdrop ? ImageUtils.getBackdropUrl(movie.backdropPath!) : null,
      margin: margin,
      child: _buildInfo(context),
    );
  }

  Widget _buildInfo(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Destacada de la semana', style: TextStyle(fontSize: 14, color: AppColors.resaltado)),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            movie.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style:
                TextStyle(fontSize: MovieHero.titleSize(context), fontWeight: FontWeight.w700, height: 1.1),
          ),
        ),
        const SizedBox(height: 12),
        MovieMeta(voteAverage: movie.voteAverage, releaseDate: movie.releaseDate, fontSize: 15),
        if (movie.overview.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            movie.overview,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, height: 1.5),
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              onPressed: () => context.push('/movie/${movie.id}'),
              child: const Text('Ver película'),
            ),
            OutlinedButton.icon(
              onPressed: onFavoriteTap,
              icon: Icon(
                movie.isFavorite ? Icons.favorite : Icons.favorite_border,
                size: 20,
                color: AppColors.resaltado,
              ),
              label: Text(movie.isFavorite ? 'Quitar de favoritos' : 'Guardar en favoritos'),
            ),
          ],
        ),
      ],
    );
  }
}
