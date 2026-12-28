import 'package:flutter/material.dart';
import 'package:movie_app/core/theme/app_colors.dart';
import 'package:movie_app/core/theme/app_theme.dart';
import 'package:movie_app/features/home/main_shell.dart';

/// Marco de las secciones: continúa el degradé del encabezado y difumina
/// lo que se scrollea por debajo de [bar].
class PageFrame extends StatelessWidget {
  final Widget? bar;
  final Widget child;

  /// Muestra una línea de progreso debajo de [bar].
  final bool loading;

  const PageFrame({super.key, this.bar, this.loading = false, required this.child});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= kWideLayout;
    final margin = pageMargin(width);
    final top = isWide ? 0.15 : 0.0;
    final bottom = isWide && bar == null ? top : 0.3;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              decoration: headerGradient(headerShade(top), headerShade(bottom)),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    if (!isWide)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 4, 0),
                        // Wrap para que no se corte en pantallas angostas o con letra grande
                        child: SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [AppBrand(), AccountActions()],
                          ),
                        ),
                      ),
                    if (bar != null) Padding(padding: EdgeInsets.fromLTRB(margin, 12, margin, 0), child: bar),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _band(280, headerShade(bottom), headerShade(1)),
                  child,
                  // Al scrollear, el contenido se difumina en vez de cortarse
                  _band(44, headerShade(bottom), headerShade(bottom + 0.1).withValues(alpha: 0)),
                  if (loading)
                    const Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        backgroundColor: Colors.transparent,
                        semanticsLabel: 'Buscando…',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _band(double height, Color from, Color to) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(child: DecoratedBox(decoration: headerGradient(from, to))),
    );
  }
}

/// Buscador en forma de píldora, para el encabezado.
class SearchPill extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  const SearchPill({super.key, required this.controller, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(BorderSide side) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: side);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: hint,
              // Translúcido, para que tome el azul del encabezado
              fillColor: AppColors.sobreAcento.withValues(alpha: 0.1),
              enabledBorder: border(const BorderSide(color: AppColors.bordeHeader)),
              focusedBorder: border(const BorderSide(color: AppColors.resaltado, width: 2)),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Borrar búsqueda',
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
