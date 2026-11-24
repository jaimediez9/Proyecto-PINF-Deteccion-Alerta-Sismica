import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/theme/app_theme.dart';

// Proyección lineal aproximada para el mapa esquemático de demostración.
// El mapa geográfico definitivo deberá usar un proveedor cartográfico autorizado.
Offset posicionMapa(double latitud, double longitud) =>
    Offset((longitud + 10) * 26, (44 - latitud) * 40);
bool estaEnMapa(double latitud, double longitud) =>
    latitud >= 30 && latitud <= 44 && longitud >= -10 && longitud <= 5;

class MapFit {
  final double s, dx, dy;
  MapFit(Size z)
      : s = math.max(z.width / 390, z.height / 560),
        dx = (z.width - 390 * math.max(z.width / 390, z.height / 560)) / 2,
        dy = (z.height - 560 * math.max(z.width / 390, z.height / 560)) / 2;
  Offset toScreen(Offset p) => Offset(p.dx * s + dx, p.dy * s + dy);
  Offset toMap(Offset p) => Offset((p.dx - dx) / s, (p.dy - dy) / s);
}

class MapaPainter extends CustomPainter {
  final List<Terremoto> quakes;
  final List<EstacionSismica> estaciones;
  final bool verEstaciones, dark;
  final Offset? focus, usuario;
  final String? selId;
  MapaPainter(this.quakes, this.estaciones, this.verEstaciones, this.dark,
      {this.focus, this.usuario, this.selId});

  static const _espana = [
    Offset(37.5, 91), Offset(70, 69.3), Offset(145, 75.5), Offset(225, 78.6), Offset(350, 112.7),
    Offset(350, 125.1), Offset(292.5, 153), Offset(275, 184), Offset(262.5, 202.6), Offset(275, 221.2),
    Offset(252.5, 258.4), Offset(217.5, 286.3), Offset(160, 286.3), Offset(130, 308),
    Offset(112.5, 289.4), Offset(85, 270.8), Offset(47.5, 277), Offset(50, 224.3),
    Offset(32.5, 221.2), Offset(47.5, 177.8), Offset(50, 122),
  ];
  static const _marruecos = [
    Offset(0, 470), Offset(100, 370), Offset(122.5, 314), Offset(137.5, 311), Offset(220, 336),
    Offset(295, 295.6), Offset(390, 280), Offset(390, 560), Offset(0, 560),
  ];

  Color _edad(double h) => h < 24
      ? const Color(0xFFDC2626)
      : h < 72
          ? const Color(0xFFF97316)
          : h < 168
              ? const Color(0xFFFACC15)
              : const Color(0xFF94A3B8);

  void _texto(Canvas c, String t, Offset p, double fs) {
    final tp = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
                fontSize: fs,
                fontWeight: FontWeight.w600,
                color: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(c, p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? const Color(0xFF0B1B2E) : const Color(0xFFD6E6F2));
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (focus != null) {
      final fit = MapFit(size);
      final s = fit.s * 2.4;
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(s);
      canvas.translate(-focus!.dx, -focus!.dy);
    } else {
      final fit = MapFit(size);
      canvas.translate(fit.dx, fit.dy);
      canvas.scale(fit.s);
    }
    final grid = Paint()
      ..color = dark ? const Color(0xFF16304B) : const Color(0xFFB9CFE0)
      ..strokeWidth = 1;
    for (double y = 0; y <= 560; y += 62) {
      canvas.drawLine(Offset(0, y), Offset(390, y), grid);
    }
    for (double x = 20; x <= 390; x += 50) {
      canvas.drawLine(Offset(x, 0), Offset(x, 560), grid);
    }
    final tierra = Paint()..color = dark ? const Color(0xFF26323F) : const Color(0xFFF3F1EA);
    final borde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = dark ? const Color(0xFF475569) : const Color(0xFFBEB6A2);
    for (final pts in [_espana, _marruecos]) {
      final p = Path()..addPolygon(pts, true);
      canvas.drawPath(p, pts == _marruecos ? (Paint()..color = dark ? const Color(0xFF212C38) : const Color(0xFFECE9DF)) : tierra);
      canvas.drawPath(p, borde);
    }
    for (final e in const [
      Rect.fromLTWH(331, 188, 28, 16), Rect.fromLTWH(367, 180, 14, 8), Rect.fromLTWH(304, 212, 12, 8)
    ]) {
      canvas.drawOval(e, tierra);
      canvas.drawOval(e, borde);
    }
    _texto(canvas, 'ESPAÑA', const Offset(150, 150), 10);
    _texto(canvas, 'MARRUECOS', const Offset(200, 430), 10);
    _texto(canvas, 'Mar Mediterráneo', const Offset(290, 252), 10);
    _texto(canvas, 'Océano Atlántico', const Offset(8, 340), 10);

    if (verEstaciones) {
      for (final e in estaciones.where((e) => estaEnMapa(e.latitud, e.longitud))) {
        final punto = posicionMapa(e.latitud, e.longitud);
        final p = Path()
          ..moveTo(punto.dx, punto.dy - 7)
          ..lineTo(punto.dx + 6, punto.dy + 5)
          ..lineTo(punto.dx - 6, punto.dy + 5)
          ..close();
        canvas.drawPath(p, Paint()..color = navy);
        canvas.drawPath(p, Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white
          ..strokeWidth = 1.5);
      }
    }
    for (final q in quakes.where((q) => estaEnMapa(q.lat, q.lon))) {
      final punto = posicionMapa(q.lat, q.lon);
      final r = 3 + q.mag * 3;
      final col = _edad(q.horas);
      canvas.drawCircle(punto, r, Paint()..color = col.withAlpha(215));
      if (q.revisado) {
        canvas.drawCircle(punto, r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.black54);
      } else {
        final dashed = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = Colors.black54;
        final bounds = Rect.fromCircle(center: punto, radius: r + 2);
        for (var i = 0; i < 12; i++) {
          canvas.drawArc(bounds, i * math.pi / 6, math.pi / 12, false, dashed);
        }
      }
      if (q.id == selId || focus != null) {
        canvas.drawCircle(punto, r + 7, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = col);
      }
    }
    if (usuario != null) {
      canvas.drawCircle(usuario!, 6, Paint()..color = azul);
      canvas.drawCircle(usuario!, 6, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MapaPainter o) => true;
}

