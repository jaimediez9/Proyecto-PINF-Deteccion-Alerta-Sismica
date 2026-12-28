// Punto de entrada: arranca Firebase para los avisos, recupera la dirección
// del servidor guardada y lanza la primera descarga antes de pintar la app.
import 'package:flutter/material.dart';
import 'package:frontend/app.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/navigation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Dirección del servidor guardada en Ajustes (si hay alguna).
  await gestor.cargarPreferencias();
  gestor.avisos.alPulsar = abrirFichaDeAviso; // RF-19
  // Sin await: si Firebase falla (o no hay móvil), la app arranca igual.
  gestor.iniciarAvisos();
  runApp(const App());
}
