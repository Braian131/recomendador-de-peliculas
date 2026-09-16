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

  factory MovieEntity.fromJson(Map<String, dynamic> json) {
    return MovieEntity(
      id: json['id'] as int,
      title: json['title'] as String,
      posterPath: json['poster_path'] as String?,
      isFavorite: json['isFavorite'] as bool,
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