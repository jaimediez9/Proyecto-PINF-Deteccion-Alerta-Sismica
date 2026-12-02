from terremoto import Terremoto
import json
import os
import threading
import time
import requests

# Cambio mínimo de magnitud para reavisar (RF-20). Lo aporta el bridge de FCM;
# si no estuviera, se usa el mismo valor por defecto.
try:
    from notificador import DELTA_APRECIABLE
except Exception:  # el servicio funciona igual sin el módulo de avisos
    DELTA_APRECIABLE = 0.2

# ---------------------------------------------------------------------------
# CONFIGURACIÓN
# ---------------------------------------------------------------------------
IP = "150.214.94.17"        # TODO: rellenar
PUERTO = "20000"    # TODO: rellenar
# CAMBIO: antes la URL tenía escrito "ip:puerto" a mano y IP/PUERTO no se usaban.
URL_SERVICIO = f"http://{IP}:{PUERTO}/api/ultimos"

# RNF-09: el ROA pide no consultar el servicio más de una vez por minuto.
# 60 s por defecto; se puede ajustar con la variable de entorno INTERVALO_SEGUNDOS.
INTERVALO_SEGUNDOS = int(os.getenv("INTERVALO_SEGUNDOS", "60"))
ARCHIVO_COPIA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "copia_eventos.json")  # CAMBIO: ruta junto a este archivo, no depende de desde dónde se ejecute      # NUEVO: copia en disco para no perder datos al reiniciar

# ---------------------------------------------------------------------------
# 1. MEMORIA
# ---------------------------------------------------------------------------
ids_vistos = set()          # ids de los terremotos que ya conocemos
historial = []              # lista de Terremoto, del más reciente al más antiguo
pendientes_notificar = []   # terremotos nuevos que aún no se han entregado como notificación
eventos_crudos = {}         # NUEVO: {id: json original}, solo sirve para guardar la copia en disco
primera_carga_hecha = False # NUEVO: evita notificar todo el histórico la primera vez
candado = threading.Lock()  # NUEVO: evita que el bucle automático y /actualizar se pisen


# ---------------------------------------------------------------------------
# 2. FUNCIONES
# ---------------------------------------------------------------------------
def _posicion_en_historial(identificador: str) -> int:
    """NUEVO: devuelve la posición de un terremoto en 'historial' (o -1 si no está)."""
    for i, terremoto in enumerate(historial):
        if terremoto.identificador == identificador:
            return i
    return -1


def _merece_reaviso(anterior: Terremoto, nuevo: Terremoto) -> bool:
    """RF-20: solo se reavisa si el evento se revisó **y** la magnitud cambió
    de forma apreciable.

    - Si el evento no se ha vuelto a tocar (`ultimaModificacion` igual o
      anterior), no hay reaviso.
    - Si la diferencia de magnitud es menor que `DELTA_APRECIABLE`, tampoco.
    """
    if abs(nuevo.magnitud - anterior.magnitud) < DELTA_APRECIABLE:
        return False
    if nuevo.ultimaModificacion is None or anterior.ultimaModificacion is None:
        return True
    return nuevo.ultimaModificacion > anterior.ultimaModificacion


def _avisar(terremoto: Terremoto) -> None:
    """Manda el aviso a FCM. Un fallo aquí no debe tumbar el servicio."""
    try:
        from notificador import avisar_terremoto

        avisar_terremoto(terremoto)
    except Exception as error:
        print(f"No se pudo enviar el aviso de {terremoto.identificador}: {error}")


# Comprueba qué terremotos del json no se han visto (y detecta cambios de magnitud)
def procesar_terremotos(datos_json: list[dict]) -> list[Terremoto]:
    global primera_carga_hecha
    novedades = []        # nuevos + los revisados con cambio apreciable
    hubo_cambios = False  # cualquier cambio, aunque no merezca notificación
    hay_que_avisar = False

    with candado:
        for dato_crudo in datos_json:
            # CAMBIO: la clase tiene el método desde_evento (antes se llamaba desde_resumen, que no existe)
            try:
                terremoto = Terremoto.desde_evento(dato_crudo)
            except Exception as error:
                # NUEVO: un evento mal formado no debe romper todos los demás
                print(f"Evento ignorado por error: {error}")
                continue

            id_ = terremoto.identificador

            if id_ not in ids_vistos:
                # --- Terremoto NUEVO ---
                ids_vistos.add(id_)
                historial.append(terremoto)
                eventos_crudos[id_] = dato_crudo
                novedades.append(terremoto)
                hubo_cambios = True
                continue

            # --- Ya lo conocíamos: ¿ha cambiado algo? ---
            posicion = _posicion_en_historial(id_)
            if posicion == -1:
                # Incoherencia: está en ids_vistos pero no en historial. Se añade
                # en vez de tocar historial[-1], que sería otro terremoto.
                historial.append(terremoto)
                eventos_crudos[id_] = dato_crudo
                novedades.append(terremoto)
                hubo_cambios = True
                continue

            anterior = historial[posicion]
            if terremoto != anterior:  # la clase Terremoto compara todos sus campos
                historial[posicion] = terremoto
                eventos_crudos[id_] = dato_crudo
                hubo_cambios = True
                # RF-20: no se avisa ante cualquier retoque, solo ante un cambio
                # apreciable de magnitud en un evento revisado.
                if _merece_reaviso(anterior, terremoto):
                    novedades.append(terremoto)

        # NUEVO: mantener el historial ordenado, el más reciente primero
        historial.sort(key=lambda t: t.fechaHoraUTC, reverse=True)

        # NUEVO: la primera vez que se cargan datos se guardan en silencio;
        # si no, llegarían decenas de notificaciones antiguas de golpe.
        if primera_carga_hecha:
            pendientes_notificar.extend(novedades)
            hay_que_avisar = True
        else:
            primera_carga_hecha = True
            novedades = []

        if hubo_cambios:
            guardar_copia()

    # Fuera del candado: el envío a FCM puede tardar y no debe bloquear /terremotos.
    if hay_que_avisar:
        for terremoto in novedades:
            _avisar(terremoto)

    return novedades


def descargar_datos() -> list[dict] | None:
    try:
        respuesta = requests.get(URL_SERVICIO, timeout=5.0)
        respuesta.raise_for_status()
        # CAMBIO: el json de /api/ultimos es un diccionario y los terremotos
        # están dentro de la clave "eventos" (antes se devolvía el json entero).
        return respuesta.json()["eventos"]

    except Exception as error:
        print(f"No se pudo leer el origen: {error}")
        return None


# Descarga los datos y revisa si están vistos, devuelve los no vistos/nuevos
def actualizar() -> list[Terremoto]:
    # CAMBIO: antes se llamaba descargar_datos(URL_SERVICIO) pero esa función no recibe nada
    datos = descargar_datos()
    # CAMBIO: si la descarga falla (None) no se procesa nada, y la API sigue con lo que tenía
    if datos is None:
        return []
    return procesar_terremotos(datos)


def guardar_copia():
    """NUEVO: guarda los json originales en disco (se llama con el candado ya cogido).

    Se escribe primero en un temporal y se renombra: si el proceso se corta a
    mitad, el fichero bueno no queda corrupto. Si el sistema no deja renombrar
    (Windows con el archivo bloqueado), se cae a la escritura directa.
    """
    contenido = json.dumps(list(eventos_crudos.values()), ensure_ascii=False)
    temporal = ARCHIVO_COPIA + ".tmp"
    try:
        with open(temporal, "w", encoding="utf-8") as f:
            f.write(contenido)
        os.replace(temporal, ARCHIVO_COPIA)
        return
    except Exception as error:
        print(f"No se pudo escribir el temporal ({error}); se intenta directo")
    try:
        with open(ARCHIVO_COPIA, "w", encoding="utf-8") as f:
            f.write(contenido)
    except Exception as error:
        print(f"No se pudo guardar la copia: {error}")
    finally:
        try:
            os.remove(temporal)
        except OSError:
            pass


def cargar_copia():
    """NUEVO: al arrancar, recupera lo guardado. Reutiliza procesar_terremotos,
    y como es la primera carga no genera notificaciones."""
    if not os.path.exists(ARCHIVO_COPIA):
        return
    try:
        with open(ARCHIVO_COPIA, encoding="utf-8") as f:
            procesar_terremotos(json.load(f))
    except Exception as error:
        print(f"No se pudo cargar la copia: {error}")


def bucle_automatico():
    """NUEVO: se ejecuta en segundo plano y revisa el origen cada X segundos."""
    while True:
        try:
            actualizar()
        except Exception as error:
            print(f"Error en la actualización automática: {error}")
        time.sleep(INTERVALO_SEGUNDOS)

# CAMBIO: eliminada obtener_id(); el id ya lo extrae la clase Terremoto (identificador).
