import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/errors/app_error.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/domain/repositories/favorite_repository_interface.dart';
import 'package:movie_app/features/auth/auth_provider.dart';
import 'package:movie_app/features/home/home_provider.dart';
import 'package:movie_app/features/movie_detail/movie_detail_providers.dart';
import 'package:movie_app/features/recommendations/recommendations_provider.dart';

// Se pide al abrir la pantalla y de nuevo al cambiar de cuenta
final favoritesProvider =
    StateNotifierProvider.autoDispose<FavoritesStateNotifier, AsyncValue<List<MovieEntity>>>((ref) {
  ref.watch(authProvider.select((auth) => auth.isAuthenticated));
  return FavoritesStateNotifier(repository: ref.watch(favoriteRepositoryProvider))..loadFavorites();
});

final _saving = <int>{};

/// Guarda o quita un favorito con [send] y actualiza las demás pantallas.
/// Ignora los toques repetidos mientras el pedido está en curso.
/// [except] es la lista que hizo el cambio, que ya lo muestra.
Future<void> changeFavorite(
  BuildContext context, {
  required int movieId,
  required String title,
  required Future<void> Function() send,
  ProviderOrFamily? except,
}) async {
  if (!_saving.add(movieId)) return;
  // El ref de la pantalla deja de servir si se cierra antes de la respuesta
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await send();
  } catch (e) {
    // Si venció la sesión, ya se avisó al cerrarla
    if (e is! AuthFailure) {
      SnackbarService.showError('No se pudo actualizar “$title”: $e. Probá de nuevo.');
    }
    return;
  } finally {
    _saving.remove(movieId);
  }
  // Si la pantalla se cerró, su lista puede haberse vuelto a pedir antes del cambio
  _refreshFavorites(container, movieId, except: context.mounted ? except : null);
}

void _refreshFavorites(ProviderContainer container, int movieId, {ProviderOrFamily? except}) {
  for (final provider in <ProviderOrFamily>[
    trendingProvider,
    favoritesProvider,
    recommendationsProvider,
    movieDetailProvider(movieId),
  ]) {
    if (provider != except) container.invalidate(provider);
  }
  container.read(homeProvider.notifier).refresh();
}

class FavoritesStateNotifier extends StateNotifier<AsyncValue<List<MovieEntity>>> {
  final FavoriteRepository _repository;

  FavoritesStateNotifier({required FavoriteRepository repository})
      : _repository = repository,
        super(const AsyncValue.loading());

  Future<void> loadFavorites() async {
    state = const AsyncValue.loading();
    final favorites = await AsyncValue.guard(_repository.getFavorites);
    if (mounted) state = favorites;
  }

  /// Al quitarla sigue en la lista, para poder deshacerlo.
  Future<void> toggleFavorite(MovieEntity movie) async {
    _setFavorite(movie.id, !movie.isFavorite);
    try {
      if (movie.isFavorite) {
        await _repository.removeFavorite(movie.id);
      } else {
        await _repository.addFavorite(movie);
      }
    } catch (e) {
      _setFavorite(movie.id, movie.isFavorite);
      rethrow;
    }
  }

  void _setFavorite(int id, bool isFavorite) {
    if (!mounted) return;
    state = state.whenData(
      (movies) => [for (final m in movies) m.id == id ? m.copyWith(isFavorite: isFavorite) : m],
    );
  }
}
