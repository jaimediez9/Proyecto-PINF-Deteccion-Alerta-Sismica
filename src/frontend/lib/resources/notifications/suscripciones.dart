import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/modelos.dart';

/// Topics de magnitud que publica el backend (`app/services/topic_router.py`).
///
/// Suscribirse a `mg_mayor_k` significa "quiero avisos de seísmos con
/// magnitud >= k". El backend manda el aviso a **todos** los niveles que
/// cubre el terremoto, así que basta con el nivel más alto que pida el
/// usuario para no recibir avisos por debajo de su umbral.
const nivelesMagnitud = [1, 2, 3];

/// Nivel de topic que corresponde al umbral elegido en ajustes.
///
/// Se redondea hacia arriba para no avisar de nada por debajo de lo pedido.
/// Si el umbral supera el nivel máximo disponible, se usa el máximo: el
/// servicio no distingue por encima de 3.
int nivelPara(double magAvisos) {
  final bruto = magAvisos.ceil();
  if (bruto < nivelesMagnitud.first) return nivelesMagnitud.first;
  if (bruto > nivelesMagnitud.last) return nivelesMagnitud.last;
  return bruto;
}

/// Sufijo de los topics para quien quiere los avisos sin sonido (RF-18).
///
/// En Android el sonido depende del canal al que va dirigido el mensaje, así que
/// el emisor manda cada aviso dos veces: con sonido a `mg_mayor_k` y en silencio
/// a `mg_mayor_k_silencio`. El móvil se suscribe solo a uno.
const sufijoSilencio = '_silencio';

/// Código de una zona del ROA dentro de un topic: letras a-z y cifras tal cual, y
/// cualquier otro byte como `.hh`.
///
/// Tiene que dar lo mismo que `codigoZona` en `src/emisor/src/index.js`: si
/// difieren, el aviso se pierde sin ningún error.
String codigoZona(String zona) => utf8
    .encode(zona.trim().toLowerCase())
    .map((b) => (b >= 0x61 && b <= 0x7a) || (b >= 0x30 && b <= 0x39)
        ? String.fromCharCode(b)
        : '.${b.toRadixString(16).padLeft(2, '0')}')
    .join();

/// Zonas que se ofrecen para los avisos aunque no haya habido terremotos allí en
/// los últimos días. El ROA no publica una lista: son los nombres vistos en sus
/// datos, y la app añade sola los nuevos que vaya encontrando.
const zonasHabituales = [
  'Andalucía occidental', 'Andalucía oriental', 'Cabo de San Vicente', 'España',
  'Golfo de Cádiz', 'Mar de Alborán', 'Marruecos', 'Norte de Marruecos',
  'Portugal', 'Sur de Portugal',
];

/// Topics sin zona. Los de zona no se pueden enumerar: [SincronizadorTopics]
/// recuerda en disco los que se han usado.
final Set<String> todosLosTopics = {
  for (final n in nivelesMagnitud) ...{'mg_mayor_$n', 'mg_mayor_$n$sufijoSilencio'},
};

/// Topics a los que debe estar suscrito el dispositivo con esta configuración.
///
/// Es siempre uno solo: con zona elegida (RF-17), `mg_mayor_k_z_<zona>`; sin ella,
/// `mg_mayor_k`. Estar en los dos haría llegar avisos de cualquier zona.
Set<String> topicsPara(ConfigUsuario config) {
  if (!config.avisos) return {};
  final sufijo = config.sonido ? '' : sufijoSilencio;
  final zona = config.zonaAvisos;
  final region = zona == null ? '' : '_z_${codigoZona(zona)}';
  return {'mg_mayor_${nivelPara(config.magAvisos)}$region$sufijo'};
}

/// Lleva la suscripción del móvil a los topics deseados.
///
/// La suscripción vive en Firebase y sobrevive al cierre de la app. Por eso se
/// apunta en disco cada topic **antes** de darse de alta: si la baja falla o la
/// app se cierra a medias, se reintenta en el siguiente arranque y no quedan
/// llegando avisos de una zona que ya no interesa.
class SincronizadorTopics {
  SincronizadorTopics({required this.alta, required this.baja});

  final Future<void> Function(String topic) alta;
  final Future<void> Function(String topic) baja;

  static const _clave = 'topicsUsados';

  final Set<String> suscritos = {};
  Set<String>? _porLimpiar;

  Future<void> sincronizar(Set<String> deseados) async {
    final prefs = await SharedPreferences.getInstance();
    final limpiar =
        _porLimpiar ??= {...todosLosTopics, ...?prefs.getStringList(_clave)};
    Future<void> apuntar(Set<String> topics) =>
        prefs.setStringList(_clave, topics.toList());

    await apuntar({...limpiar, ...suscritos, ...deseados});

    for (final topic in deseados.difference(suscritos)) {
      try {
        await alta(topic);
        suscritos.add(topic);
      } catch (_) {
        // Sin red: se reintenta en el próximo cambio o arranque.
      }
    }
    for (final topic in {...suscritos, ...limpiar}.difference(deseados)) {
      try {
        await baja(topic);
        suscritos.remove(topic);
        limpiar.remove(topic);
      } catch (_) {
        limpiar.add(topic);
      }
    }

    await apuntar({...limpiar, ...suscritos, ...deseados});
  }
}
