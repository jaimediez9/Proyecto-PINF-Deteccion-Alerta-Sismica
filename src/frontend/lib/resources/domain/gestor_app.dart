import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/data/servicio_web_roa_mock.dart';
import 'package:flutter/widgets.dart';

class GestorApp extends ChangeNotifier {
  final ServicioWebROAMock _servicio = ServicioWebROAMock();

  final ConfigUsuario config = ConfigUsuario();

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
      desactualizado = false;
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
  }

  Future<void> enviarRespuesta(RespuestaSentido r) =>
      _servicio.enviarRespuesta(r);

  double? distanciaKm(Terremoto q) {
    return null;
  }
}

final gestor = GestorApp();
