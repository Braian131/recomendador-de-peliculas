import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/features/recommendations/recommendations_provider.dart';
import 'package:movie_app/domain/entities/recommendation_entity.dart';

class RecommendationsPage extends ConsumerWidget {
  const RecommendationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recomendaciones IA')),
      body: const Center(child: Text('Recommendations Content')),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          final userId = ref.read(userIdProvider);
          ref.read(recommendationsProvider.notifier).triggerGenerate(userId);
        },
        child: const Icon(Icons.psychology),
      ),
    );
  }
}

class RecommendationBottomSheet extends ConsumerWidget {
  final String recommendationId;
  final Function(String) onToggleFavorite;

  const RecommendationBottomSheet({
    required this.recommendationId,
    required this.onToggleFavorite,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(recommendationsProvider);
    return state.maybeWhen(
      loaded: (rec) => _buildLoadedBottomSheet(context, rec),
      loading: () => const _LoadingBottomSheet(),
      error: (msg) => _ErrorBottomSheet(msg),
      orElse: () => const _InitialBottomSheet(),
    );
  }

  Widget _buildLoadedBottomSheet(BuildContext context, RecommendationEntity rec) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tus recomendaciones',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemCount: rec.movies?.length ?? 0,
              itemBuilder: (context, index) {
                final movie = rec.movies![index];
                return ListTile(
                  leading: const Icon(Icons.movie),
                  title: Text(movie.title),
                  trailing: IconButton(
                    icon: const Icon(Icons.favorite),
                    onPressed: () => onToggleFavorite(movie.id),
                  ),
                );
              },
            ),
          ),
          ElevatedButton(
            onPressed: () {},
            child: const Text('Ver más'),
          ),
        ],
      ),
    );
  }
}

class _LoadingBottomSheet extends StatelessWidget {
  const _LoadingBottomSheet({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

class _ErrorBottomSheet extends StatelessWidget {
  final String message;
  const _ErrorBottomSheet(this.message, {super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text('Error: $message'));
}

class _InitialBottomSheet extends StatelessWidget {
  const _InitialBottomSheet({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Text('Sin recomendaciones'));
}