import 'package:flutter/material.dart';

class SnackbarService {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static void show(
    String message, {
    bool isError = false,
    Duration? duration,
  }) {
    messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
        duration: duration ?? const Duration(seconds: 3),
        action: isError
            ? SnackBarAction(
                label: 'OK',
                onPressed: () {},
              )
            : null,
      ),
    );
  }

  static void showError(String message) => show(message, isError: true);

  static void showSuccess(String message) => show(message, isError: false);
}