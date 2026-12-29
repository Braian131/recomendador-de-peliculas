class ImageUtils {
  static const String posterBaseUrl = 'https://image.tmdb.org/t/p/w500';

  static String getPosterUrl(String? relativePath) {
    if (relativePath == null || relativePath.isEmpty) return placeholderUrl;
    if (relativePath.startsWith('http')) return relativePath;
    return '$posterBaseUrl$relativePath';
  }

  static String getBackdropUrl(String relativePath) => 'https://image.tmdb.org/t/p/w1280$relativePath';

  static const String placeholderUrl = 'assets/images/placeholder_movie.png';
}