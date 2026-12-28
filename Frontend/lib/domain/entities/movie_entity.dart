class MovieEntity {
  final int id;
  final String title;
  final String? posterPath;
  final bool isFavorite;
  final String? backdropPath;
  final String overview;
  final String releaseDate;
  final double voteAverage;

  MovieEntity({
    required this.id,
    required this.title,
    this.posterPath,
    this.isFavorite = false,
    this.backdropPath,
    this.overview = '',
    this.releaseDate = '',
    this.voteAverage = 0,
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
      id: (json['tmdb_id'] ?? json['id']) as int,
      title: (json['title'] ?? json['movie_title']) as String,
      posterPath: json['poster_path'] as String?,
      isFavorite: json['favorite'] as bool,
      backdropPath: json['backdrop_path'] as String?,
      overview: json['overview'] as String? ?? '',
      releaseDate: json['release_date'] as String? ?? '',
      voteAverage: (json['vote_average'] as num? ?? 0).toDouble(),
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
      backdropPath: backdropPath,
      overview: overview,
      releaseDate: releaseDate,
      voteAverage: voteAverage,
    );
  }
}