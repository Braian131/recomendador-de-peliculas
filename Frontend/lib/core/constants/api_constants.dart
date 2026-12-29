abstract class ApiConstants {
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8080');

  static const String registerEndpoint = '/users/register';
  static const String loginEndpoint = '/users/login';
  static const String searchEndpoint = '/search';
  static const String trendingEndpoint = '/trending';
  static const String favoritesEndpoint = '/favorites';
  static const String recommendationsEndpoint = '/recommendations';
  static const String movieDetailEndpoint = '/movies';
}