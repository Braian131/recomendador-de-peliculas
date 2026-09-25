import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesHelper {
  late final SharedPreferences _prefs;
  String _token = '';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _token = _prefs.getString('auth_token') ?? '';
    // Clear token on every app start
    _token = '';
    _prefs.remove('auth_token');
  }

  Future<void> saveToken(String token) async {
    _token = token;
    await _prefs.setString('auth_token', token);
  }

  String getToken() {
    return _token;
  }

  Future<void> clearToken() async {
    _token = '';
    await _prefs.remove('auth_token');
  }
}