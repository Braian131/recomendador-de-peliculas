import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesHelper {
  late final SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<void> saveToken(String token) async {
    await _prefs.setString('auth_token', token);
  }

  String getToken() {
    return _prefs.getString('auth_token') ?? '';
  }

  Future<void> clearToken() async {
    await _prefs.remove('auth_token');
  }

  Future<void> saveFavorite(String movieId) async {
    final favorites = getFavorites();
    if (!favorites.contains(movieId)) {
      favorites.add(movieId);
      await _prefs.setStringList('favorites', favorites);
    }
  }

  Future<void> removeFavorite(String movieId) async {
    final favorites = getFavorites();
    favorites.remove(movieId);
    await _prefs.setStringList('favorites', favorites);
  }

  List<String> getFavorites() {
    return _prefs.getStringList('favorites') ?? [];
  }

  bool isFavorite(String movieId) {
    return getFavorites().contains(movieId);
  }
}