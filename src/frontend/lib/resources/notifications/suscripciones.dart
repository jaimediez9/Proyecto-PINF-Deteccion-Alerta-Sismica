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

/// Todos los topics de avisos que existen, para poder darse de baja de los que
/// quedaran de una ejecución anterior.
final Set<String> todosLosTopics = {
  for (final n in nivelesMagnitud) ...{'mg_mayor_$n', 'mg_mayor_$n$sufijoSilencio'},
};

/// Topics a los que debe estar suscrito el dispositivo con esta configuración.
///
/// Las zonas **todavía no** se traducen a topics: la rejilla del backend
/// (`zona_fila_col`, celdas de 0,25°) no coincide con las cinco regiones del
/// frontend y falta la tabla de equivalencia. Hasta que exista, la zona se
/// filtra en la lista y el aviso llega de cualquier punto.
Set<String> topicsPara(ConfigUsuario config) {
  if (!config.avisos) return {};
  final sufijo = config.sonido ? '' : sufijoSilencio;
  return {'mg_mayor_${nivelPara(config.magAvisos)}$sufijo'};
}
