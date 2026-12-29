import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';

class SnackbarService {
  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

  static void show(
    String message, {
    bool isError = false,
    Duration? duration,
  }) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    // El aviso nuevo reemplaza al anterior en vez de esperar a que se cierre
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        width: math.min(480, MediaQuery.sizeOf(messenger.context).width - 32),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError ? AppColors.error : AppColors.resaltado,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        // Los errores se leen más despacio
        duration: duration ?? Duration(seconds: isError ? 6 : 3),
        // Con un botón, Flutter lo deja abierto si no se lo indica
        persist: false,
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
