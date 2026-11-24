import 'package:frontend/resources/models/modelos.dart';

// Servicio de demostración: NO realiza peticiones al ROA ni envía respuestas.
// Se sustituirá por el cliente HTTPS cuando el backend facilite el contrato JSON.
class ServicioWebROAMock {
  bool sinConexion = false;

  Future<List<Terremoto>> obtenerLista() async {
    await Future.delayed(const Duration(milliseconds: 700));
    if (sinConexion) throw Exception('Sin conexión');
    final ahora = DateTime.now().toUtc();
    Terremoto t(String id, int h, double la, double lo, double p, double m,
            String tipo, String z, bool rev) =>
        Terremoto(id, ahora.subtract(Duration(hours: h, minutes: 7)), la, lo, p, m, tipo, z, rev, ahora);
    return [
      t('roa2026-0412', 3, 40.2, 2.5, 0, 4.5, 'mbLg', 'Mediterráneo-Baleares', true),
      t('roa2026-0411', 7, 36.5, -7.2, 18, 2.1, 'mbLg', 'Golfo de Cádiz', false),
      t('roa2026-0410', 30, 35.6, -3.0, 12, 3.2, 'mbLg', 'Alborán Sur', true),
      t('roa2026-0409', 40, 37.22, -3.69, 9, 1.8, 'mbLg', 'Atarfe (Granada)', true),
      t('roa2026-0408', 80, 36.9, -9.4, 33, 5.1, 'Mw', 'Cabo de San Vicente', true),
      t('roa2026-0407', 100, 37.67, -1.7, 7, 2.6, 'mbLg', 'Lorca (Murcia)', true),
      t('roa2026-0406', 130, 28.3, -16.5, 24, 3.8, 'mbLg', 'Tenerife (Canarias)', true),
      t('roa2026-0405', 150, 36.74, -5.17, 5, 1.5, 'mbLg', 'Ronda (Málaga)', true),
      t('roa2026-0398', 400, 36.1, -3.4, 15, 4.1, 'mbLg', 'Alborán Norte', true),
    ];
  }

  Future<List<EstacionSismica>> obtenerEstaciones() async => const [
        EstacionSismica('SFS', 'San Fernando', 36.4667, -6.1986),
        EstacionSismica('EBR', 'Ebro', 41.1, 0.5),
        EstacionSismica('ALM', 'Almería', 36.8, -2.4),
        EstacionSismica('HUE', 'Huelva', 37.3, -6.9),
        EstacionSismica('CBR', 'Córdoba', 37.9, -4.8),
      ];

  Future<void> enviarRespuesta(RespuestaSentido r) async {
    await Future.delayed(const Duration(milliseconds: 500));
    // Simulación local: no se transmite ningún dato.
  }
}
