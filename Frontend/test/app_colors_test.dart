import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, String> _colores(String texto, RegExp patron) =>
    {for (final m in patron.allMatches(texto)) m[1]!: m[2]!.toUpperCase()};

void main() {
  test('los colores de la app coinciden con docs/colores.html', () {
    final documento = File('docs/colores.html').readAsStringSync();
    final elegida = RegExp(r"const ELEGIDA = '(\w+)'").firstMatch(documento)![1]!;
    final paletas = documento.substring(documento.indexOf('const PALETAS'));
    final paleta = RegExp('$elegida: \\{.*?colores: \\{(.*?)\\}', dotAll: true).firstMatch(paletas)![1]!;

    final enDocumento = _colores(paleta, RegExp(r"(\w+): '#(\w{6})'"));
    final enApp = _colores(
      File('lib/core/theme/app_colors.dart').readAsStringSync(),
      RegExp(r'const (\w+) = Color\(0xFF(\w{6})\)'),
    );

    expect(enDocumento, isNotEmpty);
    expect(enApp, enDocumento);
  });
}
