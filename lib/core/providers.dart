import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';

final sharedPreferencesProvider = Provider<SharedPreferencesHelper>((ref) {
  final helper = SharedPreferencesHelper();
  helper.init();
  return helper;
});