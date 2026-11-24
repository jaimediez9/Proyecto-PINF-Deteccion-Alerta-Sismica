// Modelos del dominio: no dependen de widgets ni de servicios externos.

class Terremoto {
  final String id;
  final DateTime utc;
  final double lat, lon, prof, mag;
  final String tipo, zona;
  final bool revisado;
  final DateTime ultimaModificacion;

  const Terremoto(
    this.id, this.utc, this.lat, this.lon, this.prof, this.mag,
    this.tipo, this.zona, this.revisado, this.ultimaModificacion,
  );

  double get horas => DateTime.now().toUtc().difference(utc).inHours.toDouble();
}

class EstacionSismica {
  final String codigo, nombre;
  final double latitud, longitud;
  const EstacionSismica(this.codigo, this.nombre, this.latitud, this.longitud);
}

class RespuestaSentido {
  final bool sintio;
  final String ubicacion, sensaciones, danos;
  final DateTime fechaEnvio;
  RespuestaSentido(this.sintio, this.ubicacion, this.sensaciones, this.danos)
      : fechaEnvio = DateTime.now().toUtc();
}

enum Periodo { dia, semana, mes }
extension PeriodoTexto on Periodo {
  String get corto => const ['24 h', '7 días', '30 días'][index];
  String get largo => const ['últimas 24 h', 'últimos 7 días', 'últimos 30 días'][index];
  int get dias => const [1, 7, 30][index];
}

enum TipoZona { toda, region, radio }
enum TemaPreferido { sistema, claro, oscuro }

const regiones = ['Golfo de Cádiz', 'Alborán', 'Estrecho', 'Mediterráneo', 'Atlántico'];

class ConfigUsuario {
  bool avisos = true, sonido = true, horaUTC = false, ubicacion = false;
  double magAvisos = 3.0, radioKm = 200;
  TipoZona tipoZona = TipoZona.toda;
  String region = regiones.first;
  bool millas = false;
  TemaPreferido tema = TemaPreferido.sistema;
}
