import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/data/fuente_roa_directa.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/screens/cuestionario_screen.dart';
import 'package:frontend/screens/ficha_screen.dart';

final _q = Terremoto('x', DateTime.utc(2026, 12, 2), 36.5, -7.6, 10, 3.1, 'M',
    'Golfo de Cádiz', true, DateTime.utc(2026, 12, 2));

void main() {
  test('se descargan los días del periodo más largo (RF-06)', () {
    final dias = int.parse(Uri.parse(FuenteROADirecta.urlPorDefecto).queryParameters['dias']!);
    expect(dias, Periodo.values.map((p) => p.dias).reduce((a, b) => a > b ? a : b));
  });

  testWidgets('en oscuro el botón de la ficha tiene contraste WCAG AA (RNF-11)', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: Brightness.dark), home: FichaPage(_q)));
    await tester.scrollUntilVisible(find.text('¿Lo has sentido?'), 200);
    final estilo = tester
        .widget<FilledButton>(find.ancestor(
            of: find.text('¿Lo has sentido?'), matching: find.bySubtype<FilledButton>()))
        .style!;
    final a = estilo.foregroundColor!.resolve({})!.computeLuminance();
    final b = estilo.backgroundColor!.resolve({})!.computeLuminance();
    expect((a + .05) / (b + .05), greaterThan(4.5));
  });

  testWidgets('el cuestionario avisa si falta alguna respuesta (CU-10)', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: CuestionarioPage(_q)));
    expect(find.textContaining('Incompleto'), findsOneWidget);
    for (final r in ['En casa', 'Vibración leve', 'Ninguno']) {
      await tester.tap(find.text(r));
      await tester.pump();
    }
    expect(find.textContaining('Incompleto'), findsNothing);
  });
}
