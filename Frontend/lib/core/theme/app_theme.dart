import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';

/// Ancho desde el que la navegación pasa de abajo a arriba.
const double kWideLayout = 900;

/// Degradé del encabezado: 0 es el azul de arriba y 1 el fondo de la página.
/// Baja por la barra (0 a 0,15) y el buscador (hasta 0,3), y termina detrás del contenido.
Color headerShade(double t) => Color.lerp(AppColors.header, AppColors.fondo, t)!;

BoxDecoration headerGradient(Color from, Color to) => BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [from, to]),
    );

/// Margen lateral que centra el contenido con un ancho máximo de 1200.
double pageMargin(double width) => width >= kWideLayout ? math.max(32, (width - 1200) / 2) : 16;

final ThemeData appTheme = _buildTheme();

ThemeData _buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.acento,
    onPrimary: AppColors.sobreAcento,
    secondary: AppColors.resaltado,
    onSecondary: AppColors.fondo,
    surface: AppColors.fondo,
    onSurface: AppColors.texto,
    onSurfaceVariant: AppColors.textoSecundario,
    surfaceContainerHighest: AppColors.superficie,
    outline: AppColors.bordeControl,
    outlineVariant: AppColors.borde,
    error: AppColors.error,
    onError: AppColors.fondo,
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
  const padding = EdgeInsets.symmetric(horizontal: 20, vertical: 16);
  const focusSide = BorderSide(color: AppColors.resaltado, width: 2);
  OutlineInputBorder inputBorder(BorderSide side) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: side);

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.fondo,
    focusColor: AppColors.resaltado.withValues(alpha: 0.35),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.resaltado),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape, padding: padding).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered) ? AppColors.acentoHover : AppColors.acento,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused) ? focusSide : null,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        padding: padding,
        foregroundColor: AppColors.texto,
        backgroundColor: AppColors.superficie,
      ).copyWith(
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? focusSide
              : const BorderSide(color: AppColors.bordeControl),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: shape, foregroundColor: AppColors.texto).copyWith(
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused) ? focusSide : null,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused) ? focusSide : null,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.superficie,
      hintStyle: const TextStyle(color: AppColors.textoSecundario),
      enabledBorder: inputBorder(const BorderSide(color: AppColors.bordeControl)),
      focusedBorder: inputBorder(focusSide),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.superficie,
      indicatorColor: AppColors.acento,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? AppColors.sobreAcento : AppColors.textoSecundario,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          color: states.contains(WidgetState.selected) ? AppColors.texto : AppColors.textoSecundario,
        ),
      ),
    ),
  );
}
