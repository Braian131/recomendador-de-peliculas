class MovieEntity {
  final int id;
  final String title;
  final String? posterPath;
  final bool isFavorite;

  MovieEntity({
    required this.id,
    required this.title,
    this.posterPath,
    this.isFavorite = false,
  });

  factory MovieEntity.fromMap(Map<String, dynamic> map) {
    return MovieEntity(
      id: map['id'] as int,
      title: map['title'] as String,
      posterPath: map['poster_path'] as String?,
      isFavorite: map['favorite'] as bool,
    );
  }

  factory MovieEntity.favoriteFromMap(Map<String, dynamic> map) {
    return MovieEntity(
      id: map['tmdb_id'] as int,
      title: map['movie_title'] as String,
      posterPath: map['poster_path'] as String?,
      isFavorite: true,
    );
  }

  factory MovieEntity.fromJson(Map<String, dynamic> json) {
    return MovieEntity(
      id: (json['id'] ?? json['tmdb_id']) as int,
      title: (json['title'] ?? json['movie_title']) as String,
      posterPath: json['poster_path'] as String?,
      isFavorite: json['favorite'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'poster_path': posterPath,
      'isFavorite': isFavorite,
    };
  }

  MovieEntity copyWith({
    int? id,
    String? title,
    String? posterPath,
    bool? isFavorite,
  }) {
    return MovieEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      posterPath: posterPath ?? this.posterPath,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}