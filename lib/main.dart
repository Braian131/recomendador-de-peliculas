import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movie_app/core/services/snackbar_service.dart';
import 'package:movie_app/router.dart';

void main() {
  runApp(
    const ProviderScope(
      child: MyApp(),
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
      title: 'Sistema de Recomendaciones',
      routerConfig: router,
      scaffoldMessengerKey: SnackbarService.messengerKey,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      themeMode: ThemeMode.light,
    );
  }
}