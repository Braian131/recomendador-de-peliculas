import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';

/// Título de una sección, con una bajada y un botón opcionales.
class SliverHeading extends StatelessWidget {
  final String text;
  final double margin;
  final String? subtitle;
  final Widget? action;

  const SliverHeading(this.text, {super.key, required this.margin, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(margin, 24, margin, 16),
      sliver: SliverToBoxAdapter(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 16,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: const TextStyle(fontSize: 14, color: AppColors.textoSecundario)),
                ],
              ],
            ),
            if (action != null) action!,
          ],
        ),
      ),
    );
  }
}

/// Créditos de TMDB. Sus condiciones piden el logo sin modificar y el aviso con este texto.
class SliverCredits extends StatelessWidget {
  final double margin;

  const SliverCredits({super.key, required this.margin});

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 14, color: AppColors.textoSecundario);
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(margin, 32, margin, 32),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: const Text('Créditos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 12),
            Image.asset('assets/tmdb.png', width: 120, semanticLabel: 'TMDB'),
            const SizedBox(height: 12),
            const Text('Los datos y las imágenes de las películas son de TMDB.', style: style),
            const Text(
              'This product uses the TMDB API but is not endorsed or certified by TMDB.',
              locale: Locale('en'),
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso centrado que ocupa lo que queda de la pantalla.
class SliverMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final Widget? action;

  const SliverMessage(this.icon, this.text, {super.key, this.action}) : color = AppColors.textoSecundario;

  SliverMessage.error(String title, Object error, {super.key, required VoidCallback onRetry})
      : icon = Icons.error_outline,
        text = '$title: $error.',
        color = AppColors.error,
        action = FilledButton(onPressed: onRetry, child: const Text('Reintentar'));

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: color)),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
