import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/features/favorites/favorites_provider.dart';
import 'package:movie_app/features/recommendations/recommendations_provider.dart';
import 'package:movie_app/widgets/movie_list_page.dart';
import 'package:movie_app/widgets/page_slivers.dart';

class RecommendationsPage extends ConsumerStatefulWidget {
  const RecommendationsPage({super.key});

  @override
  ConsumerState<RecommendationsPage> createState() => _RecommendationsPageState();
}

class _RecommendationsPageState extends ConsumerState<RecommendationsPage> {
  bool _isRequesting = false;

  Future<void> _requestNew() async {
    setState(() => _isRequesting = true);
    try {
      final movie = await ref.read(recommendationsProvider.notifier).getNewRecommendation();
      if (!mounted) return;
      SnackbarService.showSuccess(
        movie == null
            ? 'La recomendación ya estaba en tu lista. Pedí otra.'
            : 'Te recomendamos “${movie.title}”.',
      );
    } catch (e) {
      // Si venció la sesión, ya se avisó al cerrarla
      if (mounted && e is! AuthFailure) SnackbarService.showError('No se pudo generar la recomendación: $e.');
    } finally {
      if (mounted) setState(() => _isRequesting = false);
    }
  }

  Future<void> _toggleFavorite(MovieEntity movie) => changeFavorite(
        context,
        ref,
        movieId: movie.id,
        title: movie.title,
        send: () => ref.read(recommendationsProvider.notifier).toggleFavorite(movie),
        except: recommendationsProvider,
      );

  @override
  Widget build(BuildContext context) {
    final requestButton = FilledButton.icon(
      onPressed: _isRequesting ? null : _requestNew,
      icon: _isRequesting
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.sobreAcento),
            )
          : const Icon(Icons.local_movies_outlined, size: 20),
      label: Text(_isRequesting ? 'Buscando una para vos…' : 'Pedir una recomendación'),
    );

    return MovieListPage(
      movies: ref.watch(recommendationsProvider),
      title: 'Para vos',
      subtitle: 'Recomendaciones según tus favoritos.',
      action: requestButton,
      searchHint: 'Buscá en tus recomendaciones…',
      empty: SliverMessage(
        Icons.local_movies_outlined,
        'Todavía no tenés recomendaciones. Guardá algunas películas en favoritos y pedí la primera.',
        action: requestButton,
      ),
      onReload: () => ref.read(recommendationsProvider.notifier).loadRecommendations(),
      onFavoriteTap: _toggleFavorite,
    );
  }
}
