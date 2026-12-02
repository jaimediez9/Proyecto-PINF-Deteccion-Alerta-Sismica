import 'package:flutter/material.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/theme/app_theme.dart';
import 'package:frontend/layout/common_widgets.dart';
import 'package:frontend/resources/navigation.dart';
import 'package:frontend/layout/map_painter.dart';

class MapaPage extends StatefulWidget {
  const MapaPage({super.key});
  @override
  State<MapaPage> createState() => _MapaPageState();
}

class _MapaPageState extends State<MapaPage> {
  bool estaciones = true;
  Terremoto? sel;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final quakes = gestor.filtrados;
    return Scaffold(
      appBar: AppBar(title: const Text('Mapa de terremotos'), actions: [
        IconButton(
            tooltip: 'Ver lista',
            icon: const Icon(Icons.format_list_bulleted),
            onPressed: () => Navigator.pop(context)),
      ]),
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final fit = MapFit(size);
        return Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTapUp: (d) {
                final p = fit.toMap(d.localPosition);
                Terremoto? best;
                double bd = 26;
                for (final q in quakes.where((q) => estaEnMapa(q.lat, q.lon))) {
                  final dist = (posicionMapa(q.lat, q.lon) - p).distance;
                  if (dist < bd) {
                    bd = dist;
                    best = q;
                  }
                }
                setState(() => sel = best);
              },
              child: Semantics(
                label: 'Mapa con ${quakes.length} epicentros',
                child: CustomPaint(
                  painter: MapaPainter(quakes, gestor.estaciones, estaciones, dark,
                      selId: sel?.id,
                      usuario: null),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Material(
              color: cardOf(context),
              elevation: 2,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => estaciones = !estaciones),
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 12),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Switch(value: estaciones, onChanged: (v) => setState(() => estaciones = v)),
                    const Text('Estaciones (demo)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ),
          Positioned(right: 12, top: 12, child: _leyenda(context)),
          const Positioned(left: 12, bottom: 12, child: _AvisoMapaEsquematico()),
          Positioned(
            right: 12,
            bottom: sel == null ? 24 : 190,
            child: FloatingActionButton.small(
              backgroundColor: cardOf(context),
              foregroundColor: azul,
              tooltip: 'Mi ubicación',
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('La ubicación real del dispositivo todavía no está integrada en esta versión.')));
              },
              child: const Icon(Icons.my_location),
            ),
          ),
          if (sel != null)
            Positioned(left: 0, right: 0, bottom: 0, child: _hoja(context, sel!)),
        ]);
      }),
    );
  }

  Widget _leyenda(BuildContext context) {
    Widget fila(Color c, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(t, style: const TextStyle(fontSize: 11)),
          ]),
        );
    Widget aro(double d) => Container(
        width: d,
        height: d,
        margin: const EdgeInsets.only(right: 6),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: mutedOf(context), width: 1.5)));
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
          color: cardOf(context),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        const Text('Antigüedad', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        fila(const Color(0xFFDC2626), 'Últimas 24 h'),
        fila(const Color(0xFFF97316), '1–3 días'),
        fila(const Color(0xFFFACC15), '3–7 días'),
        fila(const Color(0xFF94A3B8), 'Más de 7 días'),
        const Text('Magnitud', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [aro(8), aro(14), aro(22)]),
      ]),
    );
  }

  Widget _hoja(BuildContext context, Terremoto q) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
            color: cardOf(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 16)]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),
          Row(children: [
            MagBadge(q.mag, q.tipo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(q.zona, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${fFecha(vista(q))} · ${fHora(vista(q))} · Prof. ${fProf(q.prof)}',
                    style: TextStyle(fontSize: 13, color: mutedOf(context))),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: azul, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => abrirFicha(context, q),
              icon: const Icon(Icons.chevron_right),
              label: const Text('Ver ficha completa'),
              iconAlignment: IconAlignment.end,
            ),
          ),
        ]),
      );
}

// ---------- Ficha ----------

class _AvisoMapaEsquematico extends StatelessWidget {
  const _AvisoMapaEsquematico();
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: cardOf(context).withOpacity(.92), borderRadius: BorderRadius.circular(10)), child: const Text('Mapa esquemático · no apto para localización precisa', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)));
}
