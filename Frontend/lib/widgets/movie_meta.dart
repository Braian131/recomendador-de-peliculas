import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';

/// Puntaje, año y duración. Omite lo que TMDB todavía no tiene.
class MovieMeta extends StatelessWidget {
  final double voteAverage;
  final String releaseDate;

  /// En minutos.
  final int runtime;
  final double fontSize;

  const MovieMeta({
    super.key,
    required this.voteAverage,
    required this.releaseDate,
    this.runtime = 0,
    this.fontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    final rating = voteAverage.toStringAsFixed(1).replaceFirst('.', ',');
    final hours = runtime ~/ 60;
    final facts = [
      if (releaseDate.isNotEmpty) releaseDate.split('-').first,
      if (runtime > 0) hours > 0 ? '$hours h ${runtime % 60} min' : '$runtime min',
    ];

    // Wrap para que no se corte en pantallas angostas o con letra grande
    return Wrap(
      spacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (voteAverage > 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star, size: fontSize + 3, color: AppColors.puntaje),
              const SizedBox(width: 4),
              Text(
                rating,
                semanticsLabel: 'Puntaje $rating',
                style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: AppColors.puntaje),
              ),
            ],
          ),
        for (final fact in facts)
          Text(fact, style: TextStyle(fontSize: fontSize, color: AppColors.textoSecundario)),
      ],
    );
  }
}
