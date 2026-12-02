"""Puente entre el servicio de la lista (``logica.py``) y el envío real a FCM.

``logica.py`` vive suelto en ``app/list/`` y se arranca con ``uvicorn Api:app``
desde esa carpeta, así que la raíz del backend no está en ``sys.path``. Este
módulo la añade y reutiliza el adapter de :mod:`app.services.fcm` en vez de
duplicar el envío.

Si Firebase no está configurado (faltan ``FIREBASE_PROJECT_ID`` o
``GOOGLE_APPLICATION_CREDENTIALS``), el servicio sigue funcionando exactamente
igual: el envío queda desactivado y se avisa por consola.
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

# ``app/list/logica.py`` → ``src/backend``
RAIZ_BACKEND = Path(__file__).resolve().parents[2]
if str(RAIZ_BACKEND) not in sys.path:
    sys.path.insert(0, str(RAIZ_BACKEND))

from app.services.fcm import (  # noqa: E402  (tras ajustar sys.path)
    ConfiguracionFCM,
    EnviadorFCMHttp,
    GestorNotifs,
)

#: Cambio mínimo de magnitud para volver a avisar de un terremoto ya avisado
#: (**RF-20**). Mismo valor que el motor: ``GestorAlertas.DELTA_APRECIABLE``.
DELTA_APRECIABLE = 0.2

_notificador: GestorNotifs | None = None
_intentado = False


def _cargar_env(ruta: Path) -> None:
    """Carga un ``.env`` sencillo (clave=valor) sin dependencias extra."""
    if not ruta.exists():
        return
    for linea in ruta.read_text(encoding="utf-8").splitlines():
        linea = linea.strip()
        if not linea or linea.startswith("#") or "=" not in linea:
            continue
        clave, valor = linea.split("=", 1)
        os.environ.setdefault(clave.strip(), valor.strip().strip('"').strip("'"))


def _obtener_notificador() -> GestorNotifs | None:
    """Crea el gestor una sola vez. Devuelve ``None`` si no hay configuración."""
    global _notificador, _intentado
    if _intentado:
        return _notificador
    _intentado = True
    _cargar_env(RAIZ_BACKEND / ".env")
    try:
        configuracion = ConfiguracionFCM.desde_entorno()
    except RuntimeError as error:
        print(f"[avisos] FCM desactivado: {error}")
        return None
    _notificador = GestorNotifs(EnviadorFCMHttp(configuracion))
    print(f"[avisos] FCM activo en el proyecto '{configuracion.project_id}'")
    return _notificador


def avisar_terremoto(terremoto) -> list[str]:
    """Manda el aviso de un terremoto y devuelve los ids de los mensajes.

    Acepta el ``Terremoto`` de ``app/list/terremoto.py`` por tipado estructural:
    solo se leen sus atributos, no se comprueba la clase.
    """
    gestor = _obtener_notificador()
    if gestor is None:
        return []
    return gestor.avisar(terremoto)
