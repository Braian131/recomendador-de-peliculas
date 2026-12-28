import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/widgets/poster_image.dart';

/// Portada a todo el ancho: la imagen de una película, fundida con el fondo, y su información.
/// En pantallas anchas la imagen va detrás del texto, contra la derecha; en angostas, arriba.
class MovieHero extends StatelessWidget {
  final String? imageUrl;
  final double margin;
  final Widget child;
  final bool _loading;

  const MovieHero({super.key, required this.imageUrl, required this.margin, required this.child})
      : _loading = false;

  const MovieHero.loading({super.key, required this.margin, required this.child})
      : imageUrl = null,
        _loading = true;

  static double titleSize(BuildContext context) => MediaQuery.sizeOf(context).width < kWideLayout ? 30 : 44;

  @override
  Widget build(BuildContext context) {
    final image = _loading ? const ColoredBox(color: AppColors.superficie) : PosterImage(url: imageUrl);
    final width = MediaQuery.sizeOf(context).width;

    if (width < kWideLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 16 / 9, child: _fade(image, Alignment.bottomCenter, Alignment.center)),
          Padding(padding: EdgeInsets.symmetric(horizontal: margin), child: child),
        ],
      );
    }

    // Crece con la pantalla: con un alto fijo, la imagen quedaría chica en monitores grandes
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
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: child),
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
        padding: EdgeInsets.only(left: from.x < 0 ? 1 : 0, bottom: from.y > 0 ? 1 : 0),
        child: child,
      ),
    );
  }
}
