"""Cliente del servicio del ROA (fuente de terremotos del motor de avisos).

Es el adaptador HTTP del puerto
:class:`~app.services.gestor_alertas.FuenteTerremotos`: pide ``/api/ultimos`` y
devuelve el JSON tal cual, para que lo traduzca :class:`ParserJSON`.

Del servicio se tienen en cuenta tres cosas:

- **ETag**: se guarda el de la última respuesta y se manda en ``If-None-Match``.
  Si nada ha cambiado, el servicio responde **304 sin cuerpo** y se reutiliza la
  última lista sin gastar descarga.
- **No más de una consulta por minuto** (**RNF-09**): la espera entre consultas
  la controla quien llama al motor, no este cliente.
- **La URL se toma de la configuración** (``ROA_URL``), no del código
  (**RD-01**). El valor por defecto es el servicio de pruebas del ROA.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field

#: Servicio del ROA (entorno de pruebas). Se puede cambiar con ``ROA_URL``.
URL_ROA_POR_DEFECTO = "http://150.214.94.17:20000/api/ultimos"

TIEMPO_MAXIMO_S = 15.0


@dataclass
class FuenteTerremotosHttp:
    """Pide la lista de terremotos de los últimos 7 días al servicio del ROA."""

    url: str = URL_ROA_POR_DEFECTO
    tiempo_maximo_s: float = TIEMPO_MAXIMO_S
    _etag: str | None = field(default=None, init=False, repr=False)
    _ultima: dict | None = field(default=None, init=False, repr=False)

    @classmethod
    def desde_entorno(cls, entorno: dict | None = None) -> "FuenteTerremotosHttp":
        """Construye la fuente leyendo ``ROA_URL`` del entorno."""
        fuente = entorno if entorno is not None else os.environ
        return cls(url=fuente.get("ROA_URL") or URL_ROA_POR_DEFECTO)

    def obtener_ultimos(self) -> dict | None:
        """Devuelve el JSON de ``/api/ultimos``.

        Con ETag y respuesta **304**, devuelve la última lista conocida (o
        ``None`` si aún no hay ninguna). Los errores HTTP (por ejemplo el 503 que
        da el servicio cuando los datos llevan más de 10 minutos sin actualizarse)
        **se propagan**: es el motor quien decide que un fallo no rompa el bucle.
        """
        import httpx  # import perezoso: los tests no necesitan la red

        cabeceras = {"If-None-Match": self._etag} if self._etag else {}
        respuesta = httpx.get(self.url, headers=cabeceras, timeout=self.tiempo_maximo_s)

        if respuesta.status_code == 304:
            return self._ultima

        respuesta.raise_for_status()
        self._etag = respuesta.headers.get("ETag")
        self._ultima = respuesta.json()
        return self._ultima
