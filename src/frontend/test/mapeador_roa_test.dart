import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/models/modelos.dart';

/// El parser del ROA es el corazón del modo sin servidor: si traduce mal un
/// campo, la app miente sobre un terremoto. Se prueba con una respuesta real.
void main() {
  late Map<String, dynamic> cuerpo;

  setUpAll(() {
    final texto = File('test/fixtures/ultimos_roa.json').readAsStringSync();
    cuerpo = jsonDecode(texto) as Map<String, dynamic>;
  });

  test('el sobre trae eventos y el estado de frescura', () {
    expect(cuerpo['eventos'], isA<List>());
    expect(cuerpo['stale'], isA<bool>());
    expect(cuerpo['eventos'], isNotEmpty);
  });

  test('traduce los campos del ROA al modelo de la app', () {
    final crudo = (cuerpo['eventos'] as List).first as Map<String, dynamic>;
    final t = Terremoto.desdeRoa(crudo);

    expect(t.id, crudo['id']);
    expect(t.mag, (crudo['mag'] as num).toDouble());
    expect(t.lat, (crudo['lat'] as num).toDouble());
    expect(t.lon, (crudo['lon'] as num).toDouble());
    expect(t.prof, (crudo['depth'] as num).toDouble());
    expect(t.tipo, crudo['mag_type']);
    expect(t.zona, crudo['zona']);
    expect(t.revisado, crudo['revisado']);
    expect(t.utc, DateTime.parse(crudo['time'] as String).toUtc());
    expect(t.utc.isUtc, isTrue);
  });

  test('usa "updated" como última modificación', () {
    final crudo = (cuerpo['eventos'] as List).first as Map<String, dynamic>;
    final t = Terremoto.desdeRoa(crudo);
    final updated = crudo['updated'];
    if (updated is String) {
      expect(t.ultimaModificacion, DateTime.parse(updated).toUtc());
    }
  });

  test('aguanta los campos opcionales que el ROA deja a null', () {
    final t = Terremoto.desdeRoa({
      'id': 'roa2026xxxxx',
      'time': '2026-12-02T10:00:00.000Z',
      'lat': 36.5,
      'lon': -7.6,
      'depth': null,
      'mag': 2.1,
      'mag_type': null,
      'zona': null,
      'region': 'Strait of Gibraltar',
      'revisado': false,
      'updated': null,
    });

    expect(t.prof, 0.0);
    expect(t.tipo, '');
    expect(t.zona, 'Strait of Gibraltar'); // si no hay zona, se usa la región
    expect(t.ultimaModificacion, t.utc);   // sin updated, la hora del evento
    expect(t.revisado, isFalse);
  });
}
