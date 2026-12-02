import 'package:flutter/material.dart';
import 'package:frontend/app.dart';
import 'package:frontend/resources/domain/gestor_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Dirección del servidor guardada en Ajustes (si hay alguna).
  await gestor.cargarPreferencias();
  // Sin await: si Firebase falla (o no hay móvil), la app arranca igual.
  gestor.iniciarAvisos();
  runApp(const App());
}
