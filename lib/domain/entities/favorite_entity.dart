import 'movie_entity.dart';

class FavoriteEntity {
  final MovieEntity movie;
  final DateTime favoritedAt;

  FavoriteEntity({
    required this.movie,
    DateTime? favoritedAt,
  }) : favoritedAt = favoritedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'movie_id': movie.id,
      'movie_title': movie.title,
      'favorited_at': favoritedAt.toIso8601String(),
    };
  }

  factory FavoriteEntity.fromMap(Map<String, dynamic> map) {
    // Handle both possible field names from API
    final movieId = (map['movie_id'] ?? map['id']) as String;
    final movieTitle = map['movie_title'] as String;
    final favoritedAtStr = map['favorited_at'] as String?;

    return FavoriteEntity(
      movie: MovieEntity(
        id: movieId,
        title: movieTitle,
      ),
      favoritedAt: favoritedAtStr != null ? DateTime.parse(favoritedAtStr) : DateTime.now(),
    );
  }
}