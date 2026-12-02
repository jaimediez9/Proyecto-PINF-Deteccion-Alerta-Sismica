import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/screens/map_screen.dart';

/// La barra de navegación del sistema (los tres botones de Android, o la barra
/// de gestos) se dibuja encima de la app. Si los controles van a una distancia
/// fija del borde, quedan debajo y no se pueden pulsar.
///
/// Aquí se simula un móvil de 390x844 con 48 px de barra de botones y se
/// comprueba que el botón de ubicación y el aviso del pie quedan por encima.
void main() {
  testWidgets('los controles del mapa respetan la barra de navegación',
      (tester) async {
    const alto = 844.0;
    const barra = 48.0;

    tester.view.physicalSize = const Size(390, alto);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: barra);
    tester.view.viewPadding = const FakeViewPadding(bottom: barra);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MapaPage()));
    await tester.pump(const Duration(milliseconds: 300));

    final ubicacion = find.byTooltip('Mi ubicación');
    expect(ubicacion, findsOneWidget);
    expect(tester.getRect(ubicacion).bottom, lessThanOrEqualTo(alto - barra),
        reason: 'el botón de ubicación se queda debajo de la barra del sistema');

    final aviso = find.textContaining('Mapa de referencia');
    expect(aviso, findsOneWidget);
    expect(tester.getRect(aviso).bottom, lessThanOrEqualTo(alto - barra),
        reason: 'el aviso del pie se queda debajo de la barra del sistema');

    final acercar = find.byTooltip('Acercar');
    expect(tester.getRect(acercar).bottom, lessThanOrEqualTo(alto - barra));
  });

  testWidgets('sin barra del sistema los controles bajan al borde',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MapaPage()));
    await tester.pump(const Duration(milliseconds: 300));

    final ubicacion = find.byTooltip('Mi ubicación');
    expect(tester.getRect(ubicacion).bottom, greaterThan(844 - 40));
  });
}
