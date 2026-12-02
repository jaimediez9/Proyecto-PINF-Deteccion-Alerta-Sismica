import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/data/servicio_web_roa.dart';
import 'package:frontend/resources/notifications/servicio_avisos.dart';
import 'package:flutter/widgets.dart';

class GestorApp extends ChangeNotifier {
  final ServicioWebROA _servicio = ServicioWebROA();

  final ConfigUsuario config = ConfigUsuario();

  /// Suscripción a los topics de avisos (FCM).
  final ServicioAvisos avisos = ServicioAvisos();

  List<Terremoto> _cache = [];
  List<EstacionSismica> estaciones = [];

  DateTime? ultimaDescarga;

  bool cargando = false;
  bool desactualizado = false;
  bool legalAceptado = false;
  bool simularSinConexion = false;

  Periodo periodo = Periodo.dia;
  double magMin = 0;
  String? zona;

  List<String> get zonas =>
      (_cache.map((q) => q.zona).toSet().toList()..sort());

  List<Terremoto> get filtrados {
    final ahora = DateTime.now().toUtc();

    final l = _cache
        .where((q) =>
            ahora.difference(q.utc).inHours < periodo.dias * 24 &&
            q.mag >= magMin &&
            (zona == null || q.zona == zona))
        .toList()
      ..sort((a, b) => b.utc.compareTo(a.utc));

    return l;
  }

  bool get hayFiltroExtra => magMin > 0 || zona != null;

  Future<void> actualizar() async {
    if (cargando) return;

    cargando = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      _servicio.sinConexion = simularSinConexion;

      _cache = await _servicio.obtenerLista();
      estaciones = await _servicio.obtenerEstaciones();

      ultimaDescarga = DateTime.now();
      // RD-06: si el backend avisa de que sus datos no están al día, se muestra
      // igual que cuando no hay conexión.
      desactualizado = _servicio.desactualizadoEnOrigen;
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
    // Cada cambio de ajustes recalcula la suscripción: si el usuario apaga los
    // avisos o sube la magnitud mínima, se da de baja de los topics que sobran.
    avisos.aplicar(config);
  }

  /// Arranca Firebase y deja el dispositivo suscrito según los ajustes.
  Future<void> iniciarAvisos() => avisos.iniciar(config);

  Future<void> enviarRespuesta(RespuestaSentido r) =>
      _servicio.enviarRespuesta(r);

  double? distanciaKm(Terremoto q) {
    return null;
  }
}

final gestor = GestorApp();
