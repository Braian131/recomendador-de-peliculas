class MovieEntity {
  final String id;
  final String title;
  final String? overview;
  final String? posterPath;
  final bool isFavorite;

  MovieEntity({
    required this.id,
    required this.title,
    this.overview,
    this.posterPath,
    this.isFavorite = false,
  });

  factory MovieEntity.fromJson(Map<String, dynamic> json) {
    return MovieEntity(
      id: json['id'] as String,
      title: json['title'] as String,
      overview: json['overview'] as String?,
      posterPath: json['poster_path'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'overview': overview,
      'poster_path': posterPath,
    };
  }

  MovieEntity copyWith({
    String? id,
    String? title,
    String? overview,
    String? posterPath,
    bool? isFavorite,
  }) {
    return MovieEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      overview: overview ?? this.overview,
      posterPath: posterPath ?? this.posterPath,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}