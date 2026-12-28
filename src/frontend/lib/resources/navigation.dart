// Abre la ficha de un terremoto por la ruta con nombre `/ficha`.
import 'package:flutter/material.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';

/// Navegador raíz: los avisos llegan de fuera del árbol de widgets y no tienen
/// `BuildContext` con el que navegar.
final navegadorRaiz = GlobalKey<NavigatorState>();

/// Abre la ficha del terremoto de un aviso pulsado (RF-19).
Future<void> abrirFichaDeAviso(Map<String, dynamic> datos) async {
  final q = await gestor.terremotoDeAviso(datos);
  if (q == null) return; // sin datos ni red: se queda en la lista
  void abrir() => navegadorRaiz.currentState?.pushNamed('/ficha', arguments: q);
  if (navegadorRaiz.currentState != null) {
    abrir();
  } else {
    // App recién arrancada por el aviso: todavía no se ha pintado nada.
    WidgetsBinding.instance.addPostFrameCallback((_) => abrir());
  }
}

void abrirFicha(BuildContext context, Terremoto q) {
  Navigator.pushNamed(context, '/ficha', arguments: q);
}
