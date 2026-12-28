// RNF-14: la política de privacidad se lee entera y dice lo que la app hace.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/layout/menu_lateral.dart';
import 'package:frontend/resources/legal_text.dart';

void main() {
  testWidgets('muestra todos los apartados', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacidadPage()));
    for (final (titulo, _) in politicaPrivacidad) {
      await tester.scrollUntilVisible(find.text(titulo), 150);
      expect(find.text(titulo), findsOneWidget);
    }
  });

  test('menciona a quién le llegan datos y no habla de datos simulados', () {
    final todo = politicaPrivacidad.map((p) => p.$2).join(' ');
    expect(todo, contains('Google'));
    expect(todo, contains('Real Observatorio de la Armada'));
    expect(todo, isNot(contains('datos sísmicos simulados')));
  });
}
