"""Dispara un aviso real de FCM usando el backend, como si fuera un seísmo nuevo.

Se ejecuta desde src/backend/app/list para que los imports funcionen:

    AVISOS_SOLO_MAGNITUD=1 ../../.venv/bin/python disparar_aviso.py [magnitud]
"""

from __future__ import annotations

import sys

import logica
from notificador import avisar_terremoto

# Se pide al ROA antes de elegir: la copia en disco puede estar atrasada y
# acabaríamos avisando de un terremoto de ayer.
# En un proceso nuevo ``primera_carga_hecha`` es False, así que esta primera
# lectura solo rellena el historial y no envía nada por su cuenta.
logica.actualizar()
if not logica.historial:
    logica.cargar_copia()

if not logica.historial:
    print("No hay terremotos: el ROA no ha devuelto nada.")
    raise SystemExit(1)

# El más reciente de la copia local.
terremoto = max(logica.historial, key=lambda t: t.fechaHoraUTC)

print(f"Terremoto: {terremoto.identificador} M{terremoto.magnitud} "
      f"{terremoto.zona} {terremoto.fechaHoraUTC.isoformat()}")

ids = avisar_terremoto(terremoto)

if ids:
    print(f"Enviados {len(ids)} mensaje(s):")
    for identificador in ids:
        print("  ", identificador)
else:
    print("No se ha enviado nada (FCM desactivado o magnitud por debajo del nivel mínimo).")
    sys.exit(2)
