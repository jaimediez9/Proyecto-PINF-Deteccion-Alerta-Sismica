import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';

void abrirFicha(BuildContext context, Terremoto q) {
  Navigator.pushNamed(context, '/ficha', arguments: q);
}
