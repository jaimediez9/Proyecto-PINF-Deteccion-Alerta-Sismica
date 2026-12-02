import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:frontend/resources/models/modelos.dart';
import 'package:http/http.dart' as http;

// Servicio REAL: habla con el backend FastAPI.
// Mantiene la misma "forma" que el mock (mismos métodos), así el resto
// de la app no necesita cambios.
class ServicioWebROA {
  bool sinConexion = false; // lo usa el interruptor "simular sin conexión" de Ajustes

  /// RD-06: el backend avisa de que sus datos no están al día.
  bool desactualizadoEnOrigen = false;

  // Dirección del backend según dónde se ejecute la app.
  // Se puede fijar al compilar con:
  //   flutter build apk --dart-define=API_BASE=http://192.168.1.35:8000
  static const String _baseFijada = String.fromEnvironment('API_BASE');

  static String get _baseUrl {
    if (_baseFijada.isNotEmpty) return _baseFijada;      // la que se pase al compilar
    if (kIsWeb) return 'http://127.0.0.1:8000';        // navegador
    if (Platform.isAndroid) return 'http://10.0.2.2:8000'; // emulador Android
    return 'http://127.0.0.1:8000';                     // Windows, macOS, Linux, simulador iOS
  }

  Future<List<Terremoto>> obtenerLista() async {
    if (sinConexion) throw Exception('Sin conexión');

    final respuesta = await http
        .get(Uri.parse('$_baseUrl/terremotos'))
        .timeout(const Duration(seconds: 8));

    if (respuesta.statusCode != 200) {
      throw Exception('Error del servidor: ${respuesta.statusCode}');
    }

    final dynamic cuerpo = jsonDecode(utf8.decode(respuesta.bodyBytes));
    // El backend devuelve {generated, stale, n, eventos}. Se admite también la
    // lista pelada por si queda sirviendo una versión anterior.
    final List<dynamic> datos =
        cuerpo is List ? cuerpo : (cuerpo['eventos'] as List<dynamic>);
    desactualizadoEnOrigen = cuerpo is Map && cuerpo['stale'] == true;
    return datos
        .map((e) => Terremoto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // El backend todavía no tiene endpoint de estaciones: se mantienen fijas.
  Future<List<EstacionSismica>> obtenerEstaciones() async => const [
        EstacionSismica('SFS', 'San Fernando', 36.4667, -6.1986),
        EstacionSismica('EBR', 'Ebro', 41.1, 0.5),
        EstacionSismica('ALM', 'Almería', 36.8, -2.4),
        EstacionSismica('HUE', 'Huelva', 37.3, -6.9),
        EstacionSismica('CBR', 'Córdoba', 37.9, -4.8),
      ];

  // Tampoco hay endpoint para el cuestionario: sigue siendo simulado.
  Future<void> enviarRespuesta(RespuestaSentido r) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }
}