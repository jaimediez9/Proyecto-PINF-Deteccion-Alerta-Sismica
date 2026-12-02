import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/data/fuente_roa_directa.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// El modo sin servidor guarda la última respuesta del ROA en el móvil y tira
/// de ella cuando no hay red, avisando de que los datos no están frescos (RD-06).
///
/// La consulta real al ROA no se prueba aquí: flutter_test bloquea la red a
/// propósito (toda petición devuelve 400). Se comprueba con la app en marcha.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('sin red sirve la copia local y avisa (RD-06)', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'roa_cache',
        '{"stale":false,"eventos":[{'
        '"id":"roa2026test","time":"2026-12-02T10:00:00.000Z","lat":36.5,'
        '"lon":-7.6,"depth":10.0,"mag":2.1,"mag_type":"M","zona":"Golfo de Cádiz",'
        '"revisado":false,"updated":"2026-12-02T10:05:00Z"}]}');

    // Puerto cerrado: la consulta falla, como cuando no hay cobertura.
    final fuente = FuenteROADirecta(url: 'http://127.0.0.1:9/api/ultimos');
    final lista = await fuente.obtener();

    expect(lista, hasLength(1));
    expect(lista.first.id, 'roa2026test');
    expect(lista.first.mag, 2.1);
    expect(fuente.desactualizado, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('sin copia local devuelve lista vacía en vez de romper', () async {
    final fuente = FuenteROADirecta(url: 'http://127.0.0.1:9/api/ultimos');
    final lista = await fuente.obtener();

    expect(lista, isEmpty);
    expect(fuente.desactualizado, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
