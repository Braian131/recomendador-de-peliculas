import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/domain/entities/movie_entity.dart';
import 'package:movie_app/widgets/page_frame.dart';
import 'package:movie_app/widgets/page_slivers.dart';
import 'package:movie_app/widgets/poster_grid.dart';

/// Pantalla con una lista propia de películas y un filtro por título.
class MovieListPage extends StatefulWidget {
  final AsyncValue<List<MovieEntity>> movies;
  final String title;
  final String subtitle;
  final Widget? action;
  final String searchHint;

  /// Lo que se muestra cuando la lista no tiene nada.
  final SliverMessage empty;
  final Future<void> Function() onReload;
  final void Function(MovieEntity) onFavoriteTap;

  const MovieListPage({
    super.key,
    required this.movies,
    required this.title,
    required this.subtitle,
    this.action,
    required this.searchHint,
    required this.empty,
    required this.onReload,
    required this.onFavoriteTap,
  });

  @override
  State<MovieListPage> createState() => _MovieListPageState();
}

class _MovieListPageState extends State<MovieListPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final margin = pageMargin(MediaQuery.sizeOf(context).width);
    final query = _searchController.text.trim();
    // Sin películas, el botón ya aparece en el aviso
    final hasMovies = widget.movies.valueOrNull?.isNotEmpty ?? false;

    return PageFrame(
      bar: SearchPill(
        controller: _searchController,
        hint: widget.searchHint,
        onChanged: (_) => setState(() {}),
      ),
      child: RefreshIndicator(
        onRefresh: widget.onReload,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Baja el título para que el degradé no lo tape
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverHeading(widget.title,
                margin: margin, subtitle: widget.subtitle, action: hasMovies ? widget.action : null),
            ...widget.movies.when(
              data: (all) {
                final movies = all.where((m) => m.title.toLowerCase().contains(query.toLowerCase())).toList();
                return [
                  if (all.isEmpty)
                    widget.empty
                  else if (movies.isEmpty)
                    SliverMessage(Icons.search_off, 'Ninguna película de esta lista coincide con “$query”.')
                  else
                    PosterGrid(movies: movies, margin: margin, onFavoriteTap: widget.onFavoriteTap),
                ];
              },
              loading: () => [PosterGrid.loading(margin: margin)],
              error: (error, _) => [
                SliverMessage.error('No se pudo cargar la lista', error, onRetry: widget.onReload),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
