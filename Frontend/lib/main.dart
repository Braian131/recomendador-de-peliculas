import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/cache/shared_preferences_helper.dart';
import 'package:movie_app/core/providers.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Se espera la sesión guardada para que la primera pantalla ya la tenga
  final sharedPreferences = SharedPreferencesHelper();
  await sharedPreferences.init();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(sharedPreferences)],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Listen to auth changes to notify router
    ref.watch(authRouterNotifierProvider);

    return MaterialApp.router(
      title: 'MovieApp',
      routerConfig: router,
      scaffoldMessengerKey: SnackbarService.messengerKey,
      theme: appTheme,
    );
  }
}
