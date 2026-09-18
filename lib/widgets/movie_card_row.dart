import 'package:flutter/material.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/movie_card.dart';

class MovieCardRow extends StatelessWidget {
  final List<MovieEntity> movies;
  final void Function(MovieEntity)? onFavoriteTap;
  final bool showFavoriteButton;
  final double cardWidth;
  final double gap;
  final Set<int>? togglingIds;

  const MovieCardRow({
    super.key,
    required this.movies,
    this.onFavoriteTap,
    this.showFavoriteButton = true,
    required this.cardWidth,
    required this.gap,
    this.togglingIds,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: gap),
        child: Row(
          children: [
            for (int i = 0; i < movies.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              SizedBox(
                width: cardWidth,
                child: MovieCard(
                  key: ValueKey(movies[i].id),
                  movie: movies[i],
                  onFavoriteTap: () => onFavoriteTap?.call(movies[i]),
                  showFavoriteButton: showFavoriteButton,
                  isFavorite: movies[i].isFavorite,
                  isToggling: togglingIds?.contains(movies[i].id) ?? false,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}