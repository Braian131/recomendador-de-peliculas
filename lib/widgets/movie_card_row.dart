import 'package:flutter/material.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/movie_card.dart';

class MovieCardRow extends StatelessWidget {
  final List<MovieEntity> movies;
  final void Function(MovieEntity)? onFavoriteTap;
  final bool showFavoriteButton;
  final double maxCardWidth;

  const MovieCardRow({
    super.key,
    required this.movies,
    this.onFavoriteTap,
    this.showFavoriteButton = true,
    required this.maxCardWidth,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < movies.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxCardWidth),
              child: MovieCard(
                key: ValueKey(movies[i].id),
                movie: movies[i],
                onFavoriteTap: () => onFavoriteTap?.call(movies[i]),
                showFavoriteButton: showFavoriteButton,
                isFavorite: movies[i].isFavorite,
              ),
            ),
          ],
        ],
      ),
    );
  }
}