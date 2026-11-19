"""Comprueba el envío real a Firebase Cloud Messaging (HTTP v1).

Sirve para validar la cadena completa **sin necesidad de la app**: un mensaje
enviado a una condición de topics que nadie escucha lo acepta FCM igualmente y
devuelve un identificador (`projects/.../messages/...`). Si eso funciona, las
credenciales, la URL y el formato del mensaje están bien.

Uso (desde `src/backend`):

    python3 scripts/probar_fcm.py                  # enseña el mensaje, no envía
    python3 scripts/probar_fcm.py --enviar         # envía de verdad
    python3 scripts/probar_fcm.py --enviar --roa   # usando el último del ROA

Necesita `FIREBASE_PROJECT_ID` y `GOOGLE_APPLICATION_CREDENTIALS` en el
entorno o en `src/backend/.env` (ver `.env.example`). **La clave no va al repo**
(RNF-16).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

from app.models.terremoto import Terremoto  # noqa: E402
from app.services.fcm import (  # noqa: E402
    ConfiguracionFCM,
    EnviadorFCMHttp,
    construir_mensaje,
)
from app.services.parser_json import ParserJSON  # noqa: E402
from app.services.topic_router import build_conditions  # noqa: E402

FIXTURE = RAIZ / "tests" / "fixtures" / "ultimo.json"
URL_ROA = "http://150.214.94.17:20000/api/ultimo"


def cargar_terremoto(desde_roa: bool) -> Terremoto:
    """Devuelve el último terremoto del ROA o el del fixture grabado."""
    parser = ParserJSON()
    if desde_roa:
        import httpx

        respuesta = httpx.get(URL_ROA, timeout=15)
        respuesta.raise_for_status()
        return parser.parsear_evento(respuesta.json())
    return parser.parsear_evento(json.loads(FIXTURE.read_text(encoding="utf-8")))


def cargar_env(ruta: Path) -> None:
    """Carga `clave=valor` de un `.env` sencillo (sin dependencias extra)."""
    if not ruta.exists():
        return
    import os

    for linea in ruta.read_text(encoding="utf-8").splitlines():
        linea = linea.strip()
        if not linea or linea.startswith("#") or "=" not in linea:
            continue
        clave, valor = linea.split("=", 1)
        os.environ.setdefault(clave.strip(), valor.strip().strip('"').strip("'"))


def main() -> int:
    ap = argparse.ArgumentParser(description="Prueba de envío a FCM")
    ap.add_argument("--enviar", action="store_true", help="envía de verdad (por defecto solo enseña)")
    ap.add_argument("--roa", action="store_true", help="usa el último terremoto del servicio del ROA")
    args = ap.parse_args()

    terremoto = cargar_terremoto(args.roa)
    condiciones = build_conditions(terremoto.magnitud, terremoto.latitud, terremoto.longitud)

    print(f"Terremoto: {terremoto.identificador}  M{terremoto.magnitud}  "
          f"({terremoto.latitud}, {terremoto.longitud})  zona={terremoto.zona}")
    print(f"Condiciones ({len(condiciones)}):")
    for c in condiciones:
        print(f"  - {c}")

    mensajes = [construir_mensaje(c, terremoto) for c in condiciones]
    print("\nMensaje que se enviaría:")
    print(json.dumps(mensajes[0], ensure_ascii=False, indent=2))

    if not args.enviar:
        print("\n(modo seco: no se ha enviado nada. Añade --enviar para mandarlo de verdad)")
        return 0

    cargar_env(RAIZ / ".env")
    configuracion = ConfiguracionFCM.desde_entorno()
    print(f"\nEnviando a FCM del proyecto '{configuracion.project_id}'...")

    enviador = EnviadorFCMHttp(configuracion)
    for mensaje in mensajes:
        nombre = enviador.enviar(mensaje)
        print(f"  OK -> {nombre or '(sin identificador en la respuesta)'}")

    print("\nEnviado. Si no hay nadie suscrito a esos topics, FCM lo acepta igual:")
    print("que nadie reciba la notificación es lo esperado hasta que la app se suscriba.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
