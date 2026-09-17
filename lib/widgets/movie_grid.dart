import 'package:flutter/material.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/movie_card_row.dart';
import 'package:movie_app/widgets/movie_card.dart';

class MovieGrid extends StatelessWidget {
  final List<MovieEntity> movies;
  final void Function(MovieEntity)? onFavoriteTap;
  final bool showFavoriteButton;
  final Widget Function(BuildContext)? skeletonBuilder;

  const MovieGrid({
    super.key,
    required this.movies,
    this.onFavoriteTap,
    this.showFavoriteButton = true,
    this.skeletonBuilder,
  });

  static const double _minCardWidth = 200.0;
  static const double _spacing = 16.0;

  @override
  Widget build(BuildContext context) {
    if (movies.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final crossAxisCount = ((availableWidth + _spacing) / (_minCardWidth + _spacing))
            .floor()
            .clamp(1, 5);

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
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class MovieGridSkeleton extends StatelessWidget {
  const MovieGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final crossAxisCount = ((availableWidth + MovieGrid._spacing) / (MovieGrid._minCardWidth + MovieGrid._spacing))
            .floor()
            .clamp(1, 5);

        final rows = 2; // Show 2 rows of skeletons

        return Column(
          children: List.generate(rows, (rowIndex) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex == rows - 1 ? 0 : MovieGrid._spacing,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(crossAxisCount, (colIndex) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: colIndex > 0 ? MovieGrid._spacing : 0,
                        ),
                        child: const MovieCardSkeleton(),
                      ),
                    );
                  }),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}