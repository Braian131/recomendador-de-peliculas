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
    return FavoriteEntity(
      movie: MovieEntity(
        id: map['movie_id'] as String,
        title: map['movie_title'] as String,
      ),
      favoritedAt: DateTime.parse(map['favorited_at'] as String),
    );
  }
}