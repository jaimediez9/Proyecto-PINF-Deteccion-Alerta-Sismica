// RF-19: al pulsar un aviso se abre la ficha del terremoto.
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/navigation.dart';
import 'package:frontend/screens/ficha_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Lo que manda src/emisor/src/index.js: todo cadenas.
const datosEmisor = {
  'id': 'roa2026c', 'mag': '3.4', 'zona': 'Golfo de Cádiz',
  'lat': '36.5', 'lon': '-7.6', 'time': '2026-12-02T15:04:25.796Z',
  'depth': '12.5', 'mag_type': 'M', 'revisado': 'true',
  'updated': '2026-12-02T15:10:00Z',
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('lee los datos del emisor', () {
    final q = Terremoto.desdeAviso(datosEmisor)!;
    expect((q.id, q.mag, q.lat, q.lon, q.prof), ('roa2026c', 3.4, 36.5, -7.6, 12.5));
    expect(q.revisado, isTrue);
    expect(q.utc, DateTime.utc(2026, 12, 2, 15, 4, 25, 796));
  });

  test('lee los datos del backend de Python', () {
    final q = Terremoto.desdeAviso(const {
      'identificador': 'x', 'fechaHoraUTC': '2026-12-02T15:04:00+00:00',
      'latitud': '36', 'longitud': '-6', 'profundidad': '', 'magnitud': '2.0',
      'tipoMagnitud': '', 'zona': '', 'revisado': 'false',
    })!;
    expect((q.id, q.prof, q.zona, q.revisado), ('x', 0.0, 'Zona desconocida', false));
  });

  test('si faltan datos no se inventa la ficha', () {
    expect(Terremoto.desdeAviso({...datosEmisor}..remove('depth')), isNull);
    expect(Terremoto.desdeAviso(const {}), isNull);
  });

  test('el aviso legal aceptado se recuerda', () async {
    await gestor.aceptarLegal();
    gestor.legalAceptado = false;
    await gestor.cargarPreferencias();
    expect(gestor.legalAceptado, isTrue);
  });

  testWidgets('pulsado antes del primer fotograma (app cerrada)', (tester) async {
    gestor.legalAceptado = true;
    await abrirFichaDeAviso(datosEmisor);
    await tester.pumpWidget(const App());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FichaPage), findsOneWidget);
    expect(find.text('roa2026c'), findsOneWidget);
  });

  testWidgets('pulsado con la app en segundo plano', (tester) async {
    gestor.legalAceptado = true;
    await tester.pumpWidget(const App());
    expect(find.byType(FichaPage), findsNothing);
    await abrirFichaDeAviso(datosEmisor);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FichaPage), findsOneWidget);
  });
}
