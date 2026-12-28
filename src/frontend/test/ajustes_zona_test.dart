// RF-17: la zona de los avisos se elige en Ajustes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/screens/ajustes_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('elegir zona cambia los avisos y no el filtro de la lista', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: AjustesPage()));
    final desplegable = find.text('Toda la zona del ROA');
    await tester.scrollUntilVisible(desplegable, 100);
    await tester.tap(desplegable);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golfo de Cádiz').last);
    await tester.pumpAndSettle();

    expect(gestor.config.zonaAvisos, 'Golfo de Cádiz');
    expect(gestor.zona, isNull);
    expect(find.text('Golfo de Cádiz'), findsOneWidget);
  });
}
