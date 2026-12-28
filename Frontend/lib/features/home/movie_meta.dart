import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';

/// Puntaje y año. Omite lo que TMDB todavía no tiene.
class MovieMeta extends StatelessWidget {
  final MovieEntity movie;
  final double fontSize;

  const MovieMeta({super.key, required this.movie, this.fontSize = 13});

  @override
  Widget build(BuildContext context) {
    final rating = movie.voteAverage.toStringAsFixed(1).replaceFirst('.', ',');
    final year = movie.releaseDate.split('-').first;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (movie.voteAverage > 0) ...[
          Icon(Icons.star, size: fontSize + 3, color: AppColors.puntaje),
          const SizedBox(width: 4),
          Text(
            rating,
            semanticsLabel: 'Puntaje $rating',
            style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: AppColors.puntaje),
          ),
          const SizedBox(width: 10),
        ],
        Text(year, style: TextStyle(fontSize: fontSize, color: AppColors.textoSecundario)),
      ],
    );
  }
}
