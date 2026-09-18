import 'package:flutter/material.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/movie_card_row.dart';
import 'package:movie_app/widgets/movie_card.dart';

class MovieGrid extends StatelessWidget {
  final List<MovieEntity> movies;
  final void Function(MovieEntity)? onFavoriteTap;
  final bool showFavoriteButton;
  final double maxCardWidth;
  final Set<int>? togglingIds;

  const MovieGrid({
    super.key,
    required this.movies,
    this.onFavoriteTap,
    this.showFavoriteButton = true,
    this.maxCardWidth = MovieCard.maxCardWidth,
    this.togglingIds,
  });

  static const double _minCardWidth = 200.0;
  static const double _spacing = 16.0;
  static const int _maxColumns = 8;

  @override
  Widget build(BuildContext context) {
    if (movies.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final effectiveMinWidth = _minCardWidth.clamp(_minCardWidth, maxCardWidth);
        final crossAxisCount = ((availableWidth - _spacing) / (effectiveMinWidth + _spacing))
            .floor()
            .clamp(1, _maxColumns);

        final totalSpacing = (crossAxisCount + 1) * _spacing;
        final availableForCards = availableWidth - totalSpacing;
        final rawCardWidth = availableForCards / crossAxisCount;
        final cardWidth = rawCardWidth.clamp(_minCardWidth, maxCardWidth);

        final usedWidth = cardWidth * crossAxisCount + totalSpacing;
        final extraSpace = availableWidth - usedWidth;
        final gap = _spacing + extraSpace / (crossAxisCount + 1);

        final rows = <List<MovieEntity>>[];
        for (var i = 0; i < movies.length; i += crossAxisCount) {
          rows.add(movies.skip(i).take(crossAxisCount).toList());
        }

        return Column(
          children: rows.asMap().entries.map((entry) {
            final index = entry.key;
            final rowMovies = entry.value;
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == rows.length - 1 ? 0 : _spacing,
              ),
              child: MovieCardRow(
                movies: rowMovies,
                onFavoriteTap: onFavoriteTap,
                showFavoriteButton: showFavoriteButton,
                cardWidth: cardWidth,
                gap: gap,
                togglingIds: togglingIds,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class MovieGridSkeleton extends StatelessWidget {
  final double maxCardWidth;

  const MovieGridSkeleton({
    super.key,
    this.maxCardWidth = MovieCard.maxCardWidth,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final effectiveMinWidth = MovieGrid._minCardWidth.clamp(MovieGrid._minCardWidth, maxCardWidth);
        final crossAxisCount = ((availableWidth - MovieGrid._spacing) / (effectiveMinWidth + MovieGrid._spacing))
            .floor()
            .clamp(1, MovieGrid._maxColumns);

        final totalSpacing = (crossAxisCount + 1) * MovieGrid._spacing;
        final availableForCards = availableWidth - totalSpacing;
        final rawCardWidth = availableForCards / crossAxisCount;
        final cardWidth = rawCardWidth.clamp(MovieGrid._minCardWidth, maxCardWidth);

        final usedWidth = cardWidth * crossAxisCount + totalSpacing;
        final extraSpace = availableWidth - usedWidth;
        final gap = MovieGrid._spacing + extraSpace / (crossAxisCount + 1);

        final rows = 2; // Show 2 rows of skeletons

        return Column(
          children: List.generate(rows, (rowIndex) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex == rows - 1 ? 0 : MovieGrid._spacing,
              ),
              child: IntrinsicHeight(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gap),
                  child: Row(
                    children: List.generate(crossAxisCount, (colIndex) {
                      return Padding(
                        padding: EdgeInsets.only(
                          left: colIndex > 0 ? gap : 0,
                        ),
                        child: SizedBox(
                          width: cardWidth,
                          child: const MovieCardSkeleton(),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}