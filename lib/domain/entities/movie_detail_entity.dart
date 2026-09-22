import 'genre_entity.dart';

class MovieDetailEntity {
  final int id;
  final String title;
  final String originalTitle;
  final String overview;
  final String releaseDate;
  final int runtime;
  final bool favorite;
  final String? posterPath;
  final List<GenreEntity> genres;

  MovieDetailEntity({
    required this.id,
    required this.title,
    required this.originalTitle,
    required this.overview,
    required this.releaseDate,
    required this.runtime,
    required this.favorite,
    this.posterPath,
    required this.genres,
  });

  factory MovieDetailEntity.fromJson(Map<String, dynamic> json) {
    final genresList = json['genres'] as List<dynamic>? ?? [];
    return MovieDetailEntity(
      id: json['id'] as int,
      title: json['title'] as String,
      originalTitle: json['original_title'] as String,
      overview: json['overview'] as String,
      releaseDate: json['release_date'] as String,
      runtime: json['runtime'] as int,
      favorite: json['favorite'] as bool,
      posterPath: json['poster_path'] as String?,
      genres: genresList.map((g) => GenreEntity.fromJson(g as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'original_title': originalTitle,
      'overview': overview,
      'release_date': releaseDate,
      'runtime': runtime,
      'favorite': favorite,
      'poster_path': posterPath,
      'genres': genres.map((g) => g.toJson()).toList(),
    };
  }
}