abstract class ApiConstants {
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8080');

  static const String registerEndpoint = '/users/register';
  static const String loginEndpoint = '/users/login';
  static const String searchEndpoint = '/search';
  static const String trendingEndpoint = '/trending';
  static const String favoritesPostEndpoint = '/favorites';
  static const String favoritesGetEndpoint = '/favorites';
  static const String recommendationsPostEndpoint = '/recommendations';
  static const String recommendationsGetEndpoint = '/recommendations';
  static const String recommendationsNewEndpoint = '/recommendations/new';
  static const String movieDetailEndpoint = '/movies';
}