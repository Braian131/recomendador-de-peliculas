import 'package:cached_network_image/cached_network_image.dart';
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';

/// Imagen de TMDB. Es decorativa: el título siempre va como texto al lado.
class PosterImage extends StatelessWidget {
  /// Null cuando la película no tiene imagen.
  final String? url;
  final int? cacheWidth;

  const PosterImage({super.key, required this.url, this.cacheWidth});

  @override
  Widget build(BuildContext context) {
    const empty = ColoredBox(
      color: AppColors.superficie,
      child: Center(child: Icon(Icons.movie_outlined, size: 40, color: AppColors.textoSecundario)),
    );

    return ExcludeSemantics(
      child: url == null
          ? empty
          : CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              memCacheWidth: cacheWidth,
              imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet,
              placeholder: (_, __) => const ColoredBox(color: AppColors.superficie),
              errorWidget: (_, __, ___) => empty,
            ),
    );
  }
}
