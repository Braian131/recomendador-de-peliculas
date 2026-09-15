class RecommendationEntity {
  final String id;
  final String status;
  final List<MovieEntity>? movies;
  final DateTime generatedAt;

  RecommendationEntity({
    required this.id,
    required this.status,
    this.movies,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

  factory RecommendationEntity.fromJson(Map<String, dynamic> json) {
    return RecommendationEntity(
      id: json['id'] as String,
      status: json['status'] as String,
      movies: (json['movies'] as List?)
          ?.map((m) => MovieEntity.fromJson(m))
          .toList(),
      generatedAt: generatedAt != null
          ? DateTime.parse(generatedAt as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'status': status,
      'movies': movies?.map((m) => m.toJson()).toList(),
    };
  }
}