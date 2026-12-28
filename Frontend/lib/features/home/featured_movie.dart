import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/core/utils/image_utils.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/home/movie_meta.dart';
import 'package:movie_app/widgets/poster_image.dart';

/// Portada del inicio: una película con su imagen de fondo a todo el ancho.
class FeaturedMovie extends StatelessWidget {
  final MovieEntity movie;
  final double margin;
  final VoidCallback onFavoriteTap;

  const FeaturedMovie({super.key, required this.movie, required this.margin, required this.onFavoriteTap});

  @override
  Widget build(BuildContext context) {
    final hasBackdrop = (movie.backdropPath ?? '').isNotEmpty;
    final image = PosterImage(url: hasBackdrop ? ImageUtils.getBackdropUrl(movie.backdropPath!) : null);

    if (MediaQuery.sizeOf(context).width < kWideLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 16 / 9, child: _fade(image, Alignment.bottomCenter, Alignment.center)),
          Padding(
              padding: EdgeInsets.symmetric(horizontal: margin), child: _buildInfo(context, titleSize: 30)),
        ],
      );
    }

    // Crece con la pantalla: con un alto fijo, la imagen quedaría chica en monitores grandes
    final width = MediaQuery.sizeOf(context).width;
    final height = (width * 0.3).clamp(440.0, 640.0);

    return Stack(
      children: [
        // Con su proporción original, para que no se recorte
        Positioned.fill(
          child: Align(
            alignment: Alignment.topRight,
            child: ConstrainedBox(
              // Deja lugar para el texto
              constraints: BoxConstraints(maxWidth: width * 0.7),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _fade(
                  _fade(image, Alignment.centerLeft, Alignment.center),
                  Alignment.bottomCenter,
                  Alignment.center,
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: EdgeInsets.fromLTRB(margin, 32, margin, 32),
            child: Align(
              alignment: Alignment.bottomLeft,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _buildInfo(context, titleSize: 44),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Vuelve transparente un borde de la imagen, para que se funda con lo que tenga detrás.
  Widget _fade(Widget child, Alignment from, Alignment to) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: LinearGradient(
        begin: from,
        end: to,
        colors: const [Colors.transparent, Colors.black],
      ).createShader,
      // La máscara sobra un píxel: si no, asoma una línea en el borde de la imagen
      child: Padding(
          padding: EdgeInsets.only(left: from.x < 0 ? 1 : 0, bottom: from.y > 0 ? 1 : 0), child: child),
    );
  }

  Widget _buildInfo(BuildContext context, {required double titleSize}) {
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
            style: TextStyle(fontSize: titleSize, fontWeight: FontWeight.w700, height: 1.1),
          ),
        ),
        const SizedBox(height: 12),
        MovieMeta(movie: movie, fontSize: 15),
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
