import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/features/recommendations/recommendations_provider.dart';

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