"""Modelo de datos de un terremoto publicado por el servicio del ROA.

Corresponde a la clase **`Terremoto`** del diagrama de clases del equipo
(Documentación de Requisitos y Análisis, §8.2.1) y a los campos que pide el
pliego (**RD-03**). Se construye a partir del JSON del servicio y aísla al resto
del código de su formato crudo.

Las horas están siempre en UTC. La **zona** se corresponde con el campo `region`
del servicio; el ROA no usa identificadores de zona (se deriva de las
coordenadas, ver `app.services.topic_router`).
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone


def _parsear_utc(texto: str | None) -> datetime | None:
    """Convierte un instante ISO-8601 del ROA (p. ej. ``...Z``) a datetime UTC.

    El servicio usa el sufijo ``Z``; se normaliza a ``+00:00`` porque
    ``datetime.fromisoformat`` solo acepta ``Z`` a partir de Python 3.11.
    """
    if not texto:
        return None
    try:
        return datetime.fromisoformat(texto.replace("Z", "+00:00")).astimezone(timezone.utc)
    except (AttributeError, TypeError, ValueError):
        raise ValueError(f"Fecha del ROA no válida: {texto!r}") from None


def _parsear_utc_obligatorio(texto: str) -> datetime:
    """Como :func:`_parsear_utc` pero para instantes que no pueden faltar."""
    instante = _parsear_utc(texto)
    if instante is None:
        raise ValueError("El resumen del ROA no trae el instante obligatorio")
    return instante

def _obligatorio(evento: dict, campo: str):
    """Devuelve evento[campo] o lanza ValueError diciendo qué falta (ERR-L-PJ-02)."""
    valor = evento.get(campo)
    if valor is None or valor == "":
        raise ValueError(
            f"El evento {evento.get('id', '?')} del ROA no trae el campo obligatorio '{campo}'"
        )
    return valor


def _numero(evento: dict, campo: str, minimo: float, maximo: float,
            obligatorio: bool = True) -> float | None:
    """Convierte evento[campo] a float y comprueba su rango físico (ERR-L-PJ-03)."""
    if not obligatorio and evento.get(campo) is None:
        return None
    crudo = _obligatorio(evento, campo)
    try:
        valor = float(crudo)
    except (TypeError, ValueError):
        raise ValueError(
            f"El evento {evento.get('id', '?')} del ROA trae '{campo}' no numérico: {crudo!r}"
        ) from None
    if not minimo <= valor <= maximo:
        raise ValueError(
            f"El evento {evento.get('id', '?')} del ROA trae '{campo}'={valor} "
            f"fuera de rango [{minimo}, {maximo}]"
        )
    return valor

def _esta_revisado(evento: dict) -> bool:
    """Lee el flag ``revisado``; si no viene, lo deduce de ``mode``.

    El servicio lo manda ya explícito desde que publicó ``/api/ultimos``; el
    respaldo por ``mode`` cubre las respuestas del endpoint antiguo.
    """
    valor = evento.get("revisado")
    if isinstance(valor, bool):
        return valor
    if valor is None:
        return (evento.get("mode") or "").lower() == "manual"
    return str(valor).strip().lower() in {"true", "1", "sí", "si"}


@dataclass(frozen=True)
class Terremoto:
    """Un terremoto publicado por el ROA (a partir del objeto ``resumen``).

    Los nombres de los campos son los de la clase homónima del modelo de análisis.
    """

    identificador: str                # identificador del evento
    fechaHoraUTC: datetime            # instante del terremoto, en UTC
    latitud: float
    longitud: float
    profundidad: float | None              # en km
    magnitud: float
    tipoMagnitud: str | None
    zona: str | None                 # campo `region` del servicio
    revisado: bool                   # False si el evento es automático
    ultimaModificacion: datetime | None  # última modificación, en UTC
    tipo: str |None = None

    @classmethod
    def desde_evento(cls, evento: dict) -> "Terremoto":
        """Construye un ``Terremoto`` desde un evento del servicio del ROA.

        Sirve tanto para el objeto ``resumen`` de ``/api/ultimo`` y
        ``/api/ultimo/resumen`` como para cada elemento de ``eventos`` de
        ``/api/ultimos`` y ``/api/eventos``: traen los mismos campos.

        - ``zona`` es el nombre del ROA en español (``"Mar de Alborán"``);
          ``region`` es el nombre antiguo, en inglés, y queda como respaldo.
        - ``revisado`` viene ya explícito; si faltara, se deduce de ``mode``
          (**RS-03**).
        - ``profundidad`` 0 o 10 km suele indicar que no se ha podido
          determinar, según el propio servicio.
        """
        return cls(
            identificador=str(_obligatorio(evento, "id")),
            fechaHoraUTC=_parsear_utc_obligatorio(_obligatorio(evento, "time")),
            latitud=_numero(evento, "lat", -90.0, 90.0),
            longitud=_numero(evento, "lon", -180.0, 180.0),
            profundidad=_numero(evento, "depth", 0.0, 800.0, obligatorio=False),
            magnitud=_numero(evento, "mag", -2.0, 10.0),
            tipoMagnitud=evento.get("mag_type"),
            zona=evento.get("zona") or evento.get("region"),
            revisado=_esta_revisado(evento),
            ultimaModificacion=_parsear_utc(evento.get("updated")),
            tipo=evento.get("type"),
        )
