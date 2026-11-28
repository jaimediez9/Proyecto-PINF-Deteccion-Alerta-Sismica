from terremoto import Terremoto
import json
import os
import threading
import time
import requests

# ---------------------------------------------------------------------------
# CONFIGURACIÓN
# ---------------------------------------------------------------------------
IP = "150.214.94.17"        # TODO: rellenar
PUERTO = "20000"    # TODO: rellenar
# CAMBIO: antes la URL tenía escrito "ip:puerto" a mano y IP/PUERTO no se usaban.
URL_SERVICIO = f"http://{IP}:{PUERTO}/api/ultimos"

INTERVALO_SEGUNDOS = 15                   # NUEVO: cada cuánto se revisa solo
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


# Comprueba qué terremotos del json no se han visto (y detecta cambios de magnitud)
def procesar_terremotos(datos_json: list[dict]) -> list[Terremoto]:
    global primera_carga_hecha
    novedades = []        # nuevos + los que han cambiado de magnitud
    hubo_cambios = False  # cualquier cambio, aunque no merezca notificación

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
            else:
                # --- Ya lo conocíamos: ¿ha cambiado algo? ---
                # NUEVO: el ROA revisa los eventos a mano y a veces cambia la magnitud
                posicion = _posicion_en_historial(id_)
                anterior = historial[posicion]
                if terremoto != anterior:  # la clase Terremoto compara todos sus campos
                    historial[posicion] = terremoto
                    eventos_crudos[id_] = dato_crudo
                    hubo_cambios = True
                    if terremoto.magnitud != anterior.magnitud:
                        novedades.append(terremoto)  # solo avisamos si cambia la magnitud

        # NUEVO: mantener el historial ordenado, el más reciente primero
        historial.sort(key=lambda t: t.fechaHoraUTC, reverse=True)

        # NUEVO: la primera vez que se cargan datos se guardan en silencio;
        # si no, llegarían decenas de notificaciones antiguas de golpe.
        if primera_carga_hecha:
            pendientes_notificar.extend(novedades)
        else:
            primera_carga_hecha = True
            novedades = []

        if hubo_cambios:
            guardar_copia()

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
    """NUEVO: guarda los json originales en disco (se llama con el candado ya cogido)."""
    try:
        # CAMBIO: se escribe directamente en el archivo. Antes se usaba un .tmp + os.replace,
        # que en Windows falla con "Acceso denegado" si el archivo está abierto o bloqueado
        # por otro programa (antivirus, OneDrive, editor...).
        with open(ARCHIVO_COPIA, "w", encoding="utf-8") as f:
            json.dump(list(eventos_crudos.values()), f, ensure_ascii=False)
    except Exception as error:
        print(f"No se pudo guardar la copia: {error}")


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
