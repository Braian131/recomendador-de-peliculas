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
}