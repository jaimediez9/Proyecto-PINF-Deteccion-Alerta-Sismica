// Estado global de la app (`ChangeNotifier`): datos descargados, filtros de la
// lista, ajustes del usuario y suscripción a los avisos. Las pantallas escuchan
// esta única instancia (`gestor`) en lugar de pasarse los datos entre ellas.
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/data/servicio_web_roa.dart';
import 'package:frontend/resources/notifications/servicio_avisos.dart';
import 'package:frontend/resources/notifications/suscripciones.dart';
import 'package:frontend/resources/location/servicio_ubicacion.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/widgets.dart';
import 'dart:convert';

/// Muestra en Ajustes los grupos «Servidor» y «Demostración». Son para el equipo:
/// salen al depurar o compilando con `--dart-define=MODO_PRUEBAS=true`.
const modoPruebas = kDebugMode || bool.fromEnvironment('MODO_PRUEBAS');

class GestorApp extends ChangeNotifier {
  final ServicioWebROA _servicio = ServicioWebROA();

  final ConfigUsuario config = ConfigUsuario();

  /// Suscripción a los topics de avisos (FCM).
  final ServicioAvisos avisos = ServicioAvisos();
  /// Quien obtiene la ubicación del móvil. No es `final` para que las pruebas
  /// puedan poner uno falso.
  ProveedorUbicacion proveedorUbicacion = ProveedorGeolocator();

  /// Última posición del usuario, solo en memoria: no se guarda en
  /// disco ni se envía. Es `null` si no la ha activado.
  PosicionUsuario? posicionUsuario;
  
  EstadoUbicacion estadoUbicacion = EstadoUbicacion.desactivada;

  List<Terremoto> _cache = [];
  List<EstacionSismica> estaciones = [];

  DateTime? ultimaDescarga;

  bool cargando = false;
  bool desactualizado = false;
  bool legalAceptado = false;
  bool simularSinConexion = false;

  /// Datos directos del ROA, sin backend (el backend solo queda para los avisos).
  bool sinServidor = true; // por defecto la app no depende de ningún servidor

  Periodo periodo = Periodo.anio;
  double magMin = 2.5;
  String? zona;

  List<String> get zonas =>
      (_cache.map((q) => q.zona).toSet().toList()..sort());

  /// Zonas entre las que se puede elegir para los avisos (RF-17): las habituales,
  /// las que hayan aparecido alguna vez y la elegida, aunque hoy no tengan datos.
  List<String> get zonasAvisos => {
        ...zonasHabituales,
        ..._zonasVistas,
        ?config.zonaAvisos,
      }.toList()
        ..sort();
  final Set<String> _zonasVistas = {};

  Future<void> _recordarZonas() async {
    final nuevas = _cache
        .map((q) => q.zona.trim())
        .where((z) => z.isNotEmpty && z != 'Zona desconocida')
        .toSet()
        .difference(_zonasVistas);
    if (nuevas.isEmpty) return;
    _zonasVistas.addAll(nuevas);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_claveZonas, _zonasVistas.toList());
  }

  List<Terremoto> get filtrados => filtradosCon(periodo);

  /// Los mismos filtros pero con otro periodo, para las vistas que tienen su
  /// propio selector de fechas (el mapa).
  List<Terremoto> filtradosCon(Periodo p) {
    final ahora = DateTime.now().toUtc();

    final l = _cache
        .where((q) =>
            ahora.difference(q.utc).inHours < p.dias * 24 &&
            q.mag >= magMin &&
            (zona == null || q.zona == zona))
        .toList()
      ..sort((a, b) => b.utc.compareTo(a.utc));

    return l;
  }

  bool get hayFiltroExtra => magMin > 0 || zona != null;

  Future<void>? _enCurso;

  /// Descarga la lista. Si ya hay una descarga en marcha, espera a esa misma.
  Future<void> actualizar({bool forzar = false}) =>
      _enCurso ??= _actualizar(forzar).whenComplete(() => _enCurso = null);

  /// Actualiza a petición del usuario y devuelve cuántos terremotos no estaban
  /// antes, o `null` si no se han podido traer datos al día.
  Future<int?> actualizarContando() async {
    final antes = {for (final q in _cache) q.id};
    await actualizar(forzar: true);
    if (desactualizado) return null;
    return _cache.where((q) => !antes.contains(q.id)).length;
  }

  /// Terremoto que corresponde a un aviso pulsado (RF-19), o `null` si no hay
  /// forma de obtenerlo. Entre la copia descargada y lo que trae el aviso manda
  /// la versión modificada más tarde: un reaviso puede ser más nuevo que la lista.
  Future<Terremoto?> terremotoDeAviso(Map<String, dynamic> datos) async {
    final id = (datos['id'] ?? datos['identificador'])?.toString();
    Terremoto? enLista() {
      for (final q in _cache) {
        if (q.id == id) return q;
      }
      return null;
    }

    final delAviso = Terremoto.desdeAviso(datos);
    final descargado = enLista();
    if (delAviso != null) {
      return descargado != null &&
              !descargado.ultimaModificacion.isBefore(delAviso.ultimaModificacion)
          ? descargado
          : delAviso;
    }
    if (descargado != null || id == null) return descargado;
    await actualizar(forzar: true);
    return enLista();
  }

  Future<void> _actualizar(bool forzar) async {
    cargando = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      _servicio.sinConexion = simularSinConexion;
      _servicio.sinServidor = sinServidor;

      _cache = await _servicio.obtenerLista(forzar: forzar);
      await _recordarZonas();
      estaciones = await _servicio.obtenerEstaciones();

      // RD-06: solo actualizamos la hora si los datos vienen frescos del origen.
      desactualizado = _servicio.desactualizadoEnOrigen;
      if (!desactualizado) {
        ultimaDescarga = DateTime.now();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _claveUltimaDescarga,
          ultimaDescarga!.toIso8601String(),
        );
      }
    } catch (_) {
      desactualizado = true;
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  void cambiar(VoidCallback f) {
    f();
    notifyListeners();
    guardarPreferencias();
    // Cada cambio de ajustes recalcula la suscripción: si el usuario apaga los
    // avisos o sube la magnitud mínima, se da de baja de los topics que sobran.
    avisos.aplicar(config);
  }

  /// Arranca Firebase y deja el dispositivo suscrito según los ajustes.
  Future<void> iniciarAvisos() {
    avisos.alCambiar = notifyListeners;
    return avisos.iniciar(config);
  }

  // ---------- dirección del servidor ----------

  static const _claveServidor = 'servidor';
  static const _claveSinServidor = 'sinServidor';
  static const _claveConfig = 'configUsuario';
  static const _claveUltimaDescarga = 'ultimaDescargaOk';
  static const _claveZonas = 'zonasVistas';
  static const _claveLegal = 'legalAceptado';

  /// Recuerda que se aceptó el aviso legal: solo sale la primera vez (RS-02) y
  /// no tapa la ficha cuando la app se abre desde un aviso.
  Future<void> aceptarLegal() async {
    legalAceptado = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_claveLegal, true);
  }

  /// Total de terremotos descargados, sin filtros.
  int get total => _cache.length;

  /// Dirección del backend que se está usando.
  String get servidor => ServicioWebROA.baseUrl;

  /// Recupera la dirección guardada en Ajustes (si la hay).
  Future<void> cargarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    // Fuera del modo de pruebas se ignora lo que se guardó desde esos ajustes: ya
    // no se ven, y nadie podría deshacerlo.
    final guardada = modoPruebas ? prefs.getString(_claveServidor) : null;
    if (guardada != null && guardada.isNotEmpty) {
      ServicioWebROA.basePersonalizada = guardada;
    }
    sinServidor = (modoPruebas ? prefs.getBool(_claveSinServidor) : null) ??
        !ServicioWebROA.hayServidorFijado; // con API_BASE se arranca en modo servidor
      
    _zonasVistas.addAll(prefs.getStringList(_claveZonas) ?? const []);
    legalAceptado = prefs.getBool(_claveLegal) ?? false;

    final configJson = prefs.getString(_claveConfig);
    if (configJson != null) {
      try {
        config.cargarDesdeJson(jsonDecode(configJson) as Map<String, dynamic>);
      } catch (_) {}
    }

    final fechaGuardada = prefs.getString(_claveUltimaDescarga);
    if (fechaGuardada != null) {
      ultimaDescarga = DateTime.tryParse(fechaGuardada);
    }
  }

  Future<void> guardarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveConfig, jsonEncode(config.toJson()));
  }

  /// Activa o desactiva el modo sin servidor (datos directos del ROA).
  Future<void> cambiarModoServidor(bool directo) async {
    sinServidor = directo;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_claveSinServidor, directo);
    notifyListeners();
    await actualizar(forzar: true);
  }

  /// Cambia el servidor, lo guarda y recarga. Devuelve el error, o null si fue bien.
  Future<String?> cambiarServidor(String direccion) async {
    final limpia = direccion.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(limpia);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return 'Dirección no válida. Ejemplo: https://mi-servidor.ejemplo.com';
    }

    ServicioWebROA.basePersonalizada = limpia;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveServidor, limpia);
    await actualizar();
    notifyListeners();
    return null;
  }

  /// Vuelve a la dirección de fábrica (la que trae la compilación).
  Future<void> restaurarServidor() async {
    ServicioWebROA.basePersonalizada = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveServidor);
    await actualizar();
    notifyListeners();
  }

  Future<void> enviarRespuesta(RespuestaSentido r) =>
      _servicio.enviarRespuesta(r);


  /// Pide la ubicacion solo cuando el usuario lo pide
  /// Si sale bien, activa el ajuste y guarda la posicion
  Future<EstadoUbicacion> activarUbicacion() async {
    final r = await proveedorUbicacion.obtener();
    estadoUbicacion = r.estado;
    if (r.estado == EstadoUbicacion.disponible) {
      posicionUsuario = r.posicion;
      config.ubicacion = true;
    } else {
      posicionUsuario = null;
      config.ubicacion = false;
    }
    guardarPreferencias();
    notifyListeners();
    return r.estado;
  }

  /// Apaga la ubicación y **olvida** la posición.
  void desactivarUbicacion() {
    posicionUsuario = null;
    estadoUbicacion = EstadoUbicacion.desactivada;
    config.ubicacion = false;
    guardarPreferencias();
    notifyListeners();
  }

  /// Distancia en km del usuario al epicentro o `null` si no ha dado la
  /// ubicación (entonces la ficha simplemente no enseña la distancia).
  double? distanciaKm(Terremoto q) {
    final p = posicionUsuario;
    if (!config.ubicacion || p == null) return null;
    return distanciaEntreKm(p.lat, p.lon, q.lat, q.lon);
  }
}

final gestor = GestorApp();
