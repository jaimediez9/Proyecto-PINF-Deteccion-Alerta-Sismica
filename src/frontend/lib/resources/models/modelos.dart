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
    // Convierte el JSON del backend en un objeto Terremoto
  factory Terremoto.fromJson(Map<String, dynamic> j) {
    final utc = DateTime.parse(j['fechaHoraUTC'] as String).toUtc();
    return Terremoto(
      j['identificador'] as String,
      utc,
      (j['latitud'] as num).toDouble(),
      (j['longitud'] as num).toDouble(),
      (j['profundidad'] as num).toDouble(),
      (j['magnitud'] as num).toDouble(),
      (j['tipoMagnitud'] as String?) ?? '',
      (j['zona'] as String?) ?? 'Zona desconocida',
      j['revisado'] as bool,
      j['ultimaModificacion'] == null
          ? utc
          : DateTime.parse(j['ultimaModificacion'] as String).toUtc(),
    );
  }

  /// Construye un terremoto desde el JSON crudo del ROA (/api/ultimos).
  /// Es el camino sin backend: los nombres allí son id, time, mag, depth...
  factory Terremoto.desdeRoa(Map<String, dynamic> j) {
    final utc = DateTime.parse(j['time'] as String).toUtc();
    final actualizado = j['updated'];
    return Terremoto(
      (j['id'] as String?) ?? 'sin_id',
      utc,
      (j['lat'] as num).toDouble(),
      (j['lon'] as num).toDouble(),
      (j['depth'] as num?)?.toDouble() ?? 0.0,
      (j['mag'] as num?)?.toDouble() ?? 0.0,
      (j['mag_type'] as String?) ?? '',
      (j['zona'] as String?) ?? (j['region'] as String?) ?? 'Zona desconocida',
      j['revisado'] == true,
      actualizado is String ? DateTime.parse(actualizado).toUtc() : utc,
    );
  }

  /// Construye el terremoto con los datos que viajan dentro del aviso push.
  ///
  /// FCM solo transporta cadenas. Admite los nombres del emisor de Cloudflare
  /// (`id`, `time`…) y los del backend de Python (`identificador`…). Devuelve
  /// `null` si falta algo imprescindible, para no enseñar una ficha inventada.
  static Terremoto? desdeAviso(Map<String, dynamic> d) {
    String? campo(String a, String b) => (d[a] ?? d[b])?.toString();
    final id = campo('id', 'identificador');
    final utc = DateTime.tryParse(campo('time', 'fechaHoraUTC') ?? '')?.toUtc();
    final lat = double.tryParse(campo('lat', 'latitud') ?? '');
    final lon = double.tryParse(campo('lon', 'longitud') ?? '');
    final mag = double.tryParse(campo('mag', 'magnitud') ?? '');
    final prof = campo('depth', 'profundidad');
    if (id == null || utc == null || lat == null || lon == null || mag == null || prof == null) {
      return null;
    }
    final zona = campo('zona', 'zona') ?? '';
    return Terremoto(
      id, utc, lat, lon,
      double.tryParse(prof) ?? 0.0, // vacía si el ROA no la da, como en desdeRoa
      mag,
      campo('mag_type', 'tipoMagnitud') ?? '',
      zona.isEmpty ? 'Zona desconocida' : zona,
      campo('revisado', 'revisado') == 'true',
      DateTime.tryParse(campo('updated', 'ultimaModificacion') ?? '')?.toUtc() ?? utc,
    );
  }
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

/// Tipo de zona pedido en el pliego (RF-17/RF-18).
///
/// Hoy solo se usa [TipoZona.toda]: filtrar los **avisos** por zona exige la
/// rejilla de celdas y la ubicación del usuario, que aún no están. El filtro de
/// la lista no usa esto, porque trabaja con los nombres reales del ROA.
enum TipoZona { toda, region, radio }
enum TemaPreferido { sistema, claro, oscuro }

class ConfigUsuario {
  bool avisos = true, sonido = true, horaUTC = false, ubicacion = false;
  double magAvisos = 3.0;

  /// Radio en km alrededor del usuario (RF-17). Pendiente de la ubicación.
  double radioKm = 200;

  /// Pendiente (RF-17). Ver [TipoZona].
  TipoZona tipoZona = TipoZona.toda;

  bool millas = false;
  TemaPreferido tema = TemaPreferido.sistema;

  Map<String, dynamic> toJson() => {
        'avisos': avisos,
        'sonido': sonido,
        'horaUTC': horaUTC,
        'ubicacion': ubicacion,
        'magAvisos': magAvisos,
        'radioKm': radioKm,
        'tipoZona': tipoZona.name,
        'millas': millas,
        'tema': tema.name,
      };

  void cargarDesdeJson(Map<String, dynamic> j) {
    avisos = j['avisos'] as bool? ?? avisos;
    sonido = j['sonido'] as bool? ?? sonido;
    horaUTC = j['horaUTC'] as bool? ?? horaUTC;
    ubicacion = j['ubicacion'] as bool? ?? ubicacion;
    magAvisos = (j['magAvisos'] as num?)?.toDouble() ?? magAvisos;
    radioKm = (j['radioKm'] as num?)?.toDouble() ?? radioKm;
    millas = j['millas'] as bool? ?? millas;

    final nombreZona = j['tipoZona'] as String?;
    if (nombreZona != null) {
      tipoZona = TipoZona.values.firstWhere(
        (e) => e.name == nombreZona,
        orElse: () => tipoZona,
      );
    }

    final nombreTema = j['tema'] as String?;
    if (nombreTema != null) {
      tema = TemaPreferido.values.firstWhere(
        (e) => e.name == nombreTema,
        orElse: () => tema,
      );
    }
  }
}
