"""Motor de avisos: decide de qué terremotos hay que avisar.

Implementa la clase **``GestorAlertas``** del modelo de análisis: «detecta
terremotos nuevos o revisados comparando ``ultimaModificacion`` … y evita repetir
el aviso salvo cambio apreciable de magnitud» (**RF-16**, **RF-20**).

El motor no sabe de dónde vienen los datos ni cómo se entregan: recibe una
*fuente*, un *registro* y un *notificador*. Por eso se puede probar entero con
dobles, sin red y sin Firebase.

Reglas (ver ``docs/diseno_motor_avisos.md``):

- **Nuevo** → el identificador no está en el registro.
- **Revisado** → está, pero con ``ultimaModificacion`` anterior.
- **Repetido** → está y con la misma ``ultimaModificacion`` → no se avisa.
- Aun estando revisado, **solo se reavisa si la magnitud cambia de forma
  apreciable** (``DELTA_APRECIABLE``).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Protocol

from app.models.terremoto import Terremoto
from app.services.parser_json import ParserJSON

#: Cuánto tiene que cambiar la magnitud para volver a avisar de un terremoto ya
#: avisado (**RF-20**). El pliego dice «de forma apreciable» sin concretar; este
#: valor es una decisión nuestra, documentada y fácil de cambiar.
DELTA_APRECIABLE = 0.2

#: Tope de eventos que se procesan en un ciclo, por si la respuesta viniera
#: enorme. El servicio no pasa de unos pocos al día.
MAX_EVENTOS = 500


class FuenteTerremotos(Protocol):
    """De dónde salen los terremotos. HTTP contra el ROA en producción."""

    def obtener_ultimos(self) -> dict | None:
        """Devuelve el JSON de ``/api/ultimos``, o ``None`` si no hay nada nuevo."""
        ...


class Notificador(Protocol):
    """Quién entrega los avisos.

    En producción lo cumple ``app.services.fcm.GestorNotifs``; en los tests, un
    doble que apunta lo que se habría mandado.
    """

    def avisar(self, terremoto: Terremoto) -> list[str]:
        """Avisa de un terremoto y devuelve los identificadores de los envíos."""
        ...


@dataclass(frozen=True)
class AvisoRegistrado:
    """Lo que se guarda de un terremoto del que ya se ha avisado."""

    identificador: str
    magnitud: float
    ultimaModificacion: datetime | None


class RegistroAvisos(Protocol):
    """Qué se ha avisado ya. En memoria para pruebas; la BD en producción."""

    def buscar(self, identificador: str) -> AvisoRegistrado | None:
        """Devuelve lo registrado de ese terremoto, o ``None`` si no se avisó."""
        ...

    def registrar(self, terremoto: Terremoto) -> None:
        """Anota que se ha avisado de ese terremoto (lo crea o lo actualiza)."""
        ...


class RegistroAvisosMemoria:
    """Registro en memoria: sirve para pruebas y para desarrollo.

    **No sobrevive a un reinicio**, así que en producción hay que sustituirlo por
    uno persistente (la base de datos) o se reavisará de lo ya avisado.
    """

    def __init__(self) -> None:
        self._avisados: dict[str, AvisoRegistrado] = {}

    def buscar(self, identificador: str) -> AvisoRegistrado | None:
        return self._avisados.get(identificador)

    def registrar(self, terremoto: Terremoto) -> None:
        self._avisados[terremoto.identificador] = AvisoRegistrado(
            identificador=terremoto.identificador,
            magnitud=terremoto.magnitud,
            ultimaModificacion=terremoto.ultimaModificacion,
        )

    def __len__(self) -> int:
        return len(self._avisados)


@dataclass(frozen=True)
class InformeCiclo:
    """Qué ha pasado en una vuelta del motor. Sirve para los tests y los logs."""

    avisados: tuple[str, ...] = ()
    repetidos: tuple[str, ...] = ()
    ignorados: tuple[str, ...] = ()
    fallidos: tuple[str, ...] = ()
    fallo: str | None = None

    @property
    def hubo_fallo(self) -> bool:
        return self.fallo is not None


@dataclass
class GestorAlertas:
    """Una vuelta de sondeo: lee, decide y avisa."""

    fuente: FuenteTerremotos
    registro: RegistroAvisos
    notificador: Notificador
    parser: ParserJSON = field(default_factory=ParserJSON)
    delta_apreciable: float = DELTA_APRECIABLE
    #: Si se indica, los terremotos más antiguos que estas horas **se registran
    #: pero no se avisan**. Evita la ráfaga de avisos retroactivos al arrancar.
    antiguedad_maxima_h: float | None = None

    def ciclo(self) -> InformeCiclo:
        """Consulta la fuente y avisa de lo que corresponda.

        **Nunca lanza excepciones por un fallo de la fuente o del JSON**: devuelve
        el motivo en ``InformeCiclo.fallo`` para que el bucle siga vivo.
        """
        try:
            payload = self.fuente.obtener_ultimos()
        except Exception as error:  # noqa: BLE001 - el bucle no debe caerse
            return InformeCiclo(fallo=f"no se pudo consultar la fuente: {error}")

        if payload is None:
            return InformeCiclo(fallo="la fuente no devolvió datos")

        try:
            terremotos = self.parser.parsear_eventos(payload)
        except (KeyError, TypeError, ValueError) as error:
            return InformeCiclo(fallo=f"respuesta inesperada del servicio: {error}")

        avisados: list[str] = []
        repetidos: list[str] = []
        ignorados: list[str] = []
        fallidos: list[str] = []

        # El servicio entrega del más reciente al más antiguo; se avisa del más
        # antiguo al más nuevo para que las notificaciones lleguen en orden.
        for terremoto in reversed(terremotos[-MAX_EVENTOS:]):
            registrado = self.registro.buscar(terremoto.identificador)

            if registrado is None:
                if self._demasiado_viejo(terremoto):
                    self.registro.registrar(terremoto)
                    ignorados.append(terremoto.identificador)
                    continue
                debe_avisar = True
            else:
                debe_avisar = self._merece_reaviso(registrado, terremoto)

            if not debe_avisar:
                repetidos.append(terremoto.identificador)
                continue

            try:
                self._avisar(terremoto)
            except Exception as error:  # noqa: BLE001 - un envío roto no para el bucle
                fallidos.append(f"{terremoto.identificador}: {error}")
                continue
            avisados.append(terremoto.identificador)

        return InformeCiclo(
            avisados=tuple(avisados),
            repetidos=tuple(repetidos),
            ignorados=tuple(ignorados),
            fallidos=tuple(fallidos),
        )

    # --- reglas ---

    def _avisar(self, terremoto: Terremoto) -> None:
        """Avisa y anota. Se anota **después** de enviar: si el envío falla, no
        queda como avisado y se reintentará en el siguiente ciclo."""
        self.notificador.avisar(terremoto)
        self.registro.registrar(terremoto)

    def _merece_reaviso(self, registrado: AvisoRegistrado, terremoto: Terremoto) -> bool:
        """¿Hay que volver a avisar de un terremoto ya avisado? (**RF-20**)"""
        if not self._es_revision(registrado, terremoto):
            return False
        # Margen de coma flotante: 1.7 - 1.5 da 0.19999999999999996.
        return abs(terremoto.magnitud - registrado.magnitud) >= self.delta_apreciable - 1e-9

    @staticmethod
    def _es_revision(registrado: AvisoRegistrado, terremoto: Terremoto) -> bool:
        """Compara ``ultimaModificacion``: si es posterior, el evento se revisó."""
        if terremoto.ultimaModificacion is None or registrado.ultimaModificacion is None:
            # Sin fecha no se puede comparar: se da por revisado y manda la magnitud.
            return True
        return terremoto.ultimaModificacion > registrado.ultimaModificacion

    def _demasiado_viejo(self, terremoto: Terremoto) -> bool:
        if self.antiguedad_maxima_h is None:
            return False
        limite = datetime.now(timezone.utc) - timedelta(hours=self.antiguedad_maxima_h)
        return terremoto.fechaHoraUTC < limite
