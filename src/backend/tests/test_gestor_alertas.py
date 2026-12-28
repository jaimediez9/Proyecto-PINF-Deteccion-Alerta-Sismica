"""Pruebas del motor de avisos (app/services/gestor_alertas.py).

Todo con dobles: ni red, ni Firebase, ni base de datos. Se comprueba la regla
de **RF-20** (no reavisar salvo cambio apreciable de magnitud) y que un fallo de
la fuente o del envío **no rompe el bucle**.
"""

import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.services.gestor_alertas import (  # noqa: E402
    GestorAlertas,
    RegistroAvisosMemoria,
)

# --- dobles ---

class FuenteFalsa:
    """Devuelve el JSON que se le diga, o lanza el error indicado."""

    def __init__(self, payload=None, error: Exception | None = None) -> None:
        self.payload = payload
        self.error = error
        self.llamadas = 0

    def obtener_ultimos(self):
        self.llamadas += 1
        if self.error is not None:
            raise self.error
        return self.payload


class NotificadorFalso:
    """Apunta los avisos en vez de mandarlos; puede fallar a propósito."""

    def __init__(self, error: Exception | None = None) -> None:
        self.avisados: list[tuple[str, float]] = []
        self.error = error

    def avisar(self, terremoto):
        if self.error is not None:
            raise self.error
        self.avisados.append((terremoto.identificador, terremoto.magnitud))
        return [f"msg-{len(self.avisados)}"]


def evento(identificador: str, magnitud: float, updated: str, *, horas: float = 1.0,
           revisado: bool = True) -> dict:
    """Un evento con la forma de los de /api/ultimos."""
    instante = datetime.now(timezone.utc) - timedelta(hours=horas)
    return {
        "id": identificador,
        "time": instante.strftime("%Y-%m-%dT%H:%M:%S.000Z"),
        "lat": 36.1,
        "lon": -4.2,
        "depth": 10.0,
        "mag": magnitud,
        "mag_type": "M",
        "zona": "Mar de Alborán",
        "revisado": revisado,
        "mode": "manual" if revisado else "automatic",
        "updated": updated,
    }


def payload(*eventos: dict) -> dict:
    return {"generated": "2026-11-24T00:00:00Z", "stale": False, "n": len(eventos),
            "eventos": list(eventos)}


def montar(*eventos, registro=None, notificador=None, **kwargs):
    fuente = FuenteFalsa(payload(*eventos))
    notif = notificador or NotificadorFalso()
    reg = registro or RegistroAvisosMemoria()
    motor = GestorAlertas(fuente=fuente, registro=reg, notificador=notif, **kwargs)
    return motor, notif, reg, fuente


# --- lo básico ---

def test_un_terremoto_nuevo_avisa():
    motor, notif, reg, _ = montar(evento("a", 2.6, "2026-11-24T09:00:00Z"))
    informe = motor.ciclo()
    assert informe.avisados == ("a",)
    assert notif.avisados == [("a", 2.6)]
    assert len(reg) == 1
    assert informe.fallo is None


def test_el_mismo_terremoto_no_se_reavisa():
    motor, notif, _, _ = montar(evento("a", 2.6, "2026-11-24T09:00:00Z"))
    motor.ciclo()
    informe = motor.ciclo()
    assert informe.avisados == ()
    assert informe.repetidos == ("a",)
    assert len(notif.avisados) == 1


def test_avisa_del_mas_antiguo_al_mas_nuevo():
    """El servicio los da del más reciente al más antiguo; los avisos, al revés."""
    motor, notif, _, _ = montar(
        evento("nuevo", 2.0, "2026-11-24T09:00:00Z", horas=1),
        evento("medio", 2.0, "2026-11-24T08:00:00Z", horas=2),
        evento("viejo", 2.0, "2026-11-24T07:00:00Z", horas=3),
    )
    informe = motor.ciclo()
    assert informe.avisados == ("viejo", "medio", "nuevo")
    assert [i for i, _ in notif.avisados] == ["viejo", "medio", "nuevo"]


# --- RF-20: revisión y magnitud apreciable ---

def test_revision_con_cambio_apreciable_reavisa():
    motor, notif, _, _ = montar(evento("a", 2.0, "2026-11-24T09:00:00Z"))
    motor.ciclo()
    # El ROA revisa y sube la magnitud 1.4 (por encima de 0.2)
    motor.fuente = FuenteFalsa(payload(evento("a", 3.4, "2026-11-24T11:00:00Z")))
    informe = motor.ciclo()
    assert informe.avisados == ("a",)
    assert notif.avisados == [("a", 2.0), ("a", 3.4)]


def test_cambio_de_dos_decimas_exactas_reavisa():
    """1.7 - 1.5 da 0.19999999999999996 en coma flotante."""
    motor, _, _, _ = montar(evento("a", 1.5, "2026-11-24T09:00:00Z"))
    motor.ciclo()
    motor.fuente = FuenteFalsa(payload(evento("a", 1.7, "2026-11-24T11:00:00Z")))
    assert motor.ciclo().avisados == ("a",)


def test_revision_con_cambio_pequeno_no_reavisa():
    motor, notif, _, _ = montar(evento("a", 2.0, "2026-11-24T09:00:00Z"))
    motor.ciclo()
    motor.fuente = FuenteFalsa(payload(evento("a", 2.1, "2026-11-24T11:00:00Z")))
    informe = motor.ciclo()
    assert informe.avisados == ()
    assert informe.repetidos == ("a",)
    assert len(notif.avisados) == 1


def test_si_la_magnitud_baja_apreciablemente_tambien_reavisa():
    """Al revisar, la magnitud puede bajar. El dato ha cambiado: se avisa."""
    motor, notif, _, _ = montar(evento("a", 3.4, "2026-11-24T09:00:00Z"))
    motor.ciclo()
    motor.fuente = FuenteFalsa(payload(evento("a", 2.1, "2026-11-24T11:00:00Z")))
    informe = motor.ciclo()
    assert informe.avisados == ("a",)
    assert notif.avisados == [("a", 3.4), ("a", 2.1)]


def test_sin_updated_nuevo_no_reavisa_aunque_cambie_la_magnitud():
    """Sin revisión (misma ultimaModificacion) no hay reaviso."""
    motor, _, _, _ = montar(evento("a", 2.0, "2026-11-24T09:00:00Z"))
    motor.ciclo()
    motor.fuente = FuenteFalsa(payload(evento("a", 4.5, "2026-11-24T09:00:00Z")))
    informe = motor.ciclo()
    assert informe.avisados == ()
    assert informe.repetidos == ("a",)


def test_el_umbral_es_configurable():
    motor, _, _, _ = montar(evento("a", 2.0, "2026-11-24T09:00:00Z"), delta_apreciable=1.0)
    motor.ciclo()
    motor.fuente = FuenteFalsa(payload(evento("a", 2.5, "2026-11-24T11:00:00Z")))
    assert motor.ciclo().avisados == ()          # 0.5 < 1.0
    motor.fuente = FuenteFalsa(payload(evento("a", 3.0, "2026-11-24T12:00:00Z")))
    assert motor.ciclo().avisados == ("a",)      # 1.0 >= 1.0


# --- fallos ---

def test_un_fallo_de_la_fuente_no_revienta():
    motor = GestorAlertas(
        fuente=FuenteFalsa(error=RuntimeError("503 del ROA")),
        registro=RegistroAvisosMemoria(),
        notificador=NotificadorFalso(),
    )
    informe = motor.ciclo()
    assert informe.hubo_fallo
    assert informe.fallo is not None and "503" in informe.fallo
    assert informe.avisados == ()


def test_un_json_sin_eventos_no_revienta():
    motor = GestorAlertas(
        fuente=FuenteFalsa(payload={"generated": "2026-11-24T00:00:00Z"}),
        registro=RegistroAvisosMemoria(),
        notificador=NotificadorFalso(),
    )
    informe = motor.ciclo()
    assert informe.hubo_fallo
    assert informe.fallo is not None and "eventos" in informe.fallo


def test_si_el_envio_falla_no_queda_como_avisado():
    """Se anota después de enviar: si falla, el siguiente ciclo reintenta."""
    notif = NotificadorFalso(error=RuntimeError("FCM caído"))
    motor, _, reg, fuente = montar(evento("a", 2.6, "2026-11-24T09:00:00Z"), notificador=notif)

    informe = motor.ciclo()
    assert informe.avisados == ()
    assert len(informe.fallidos) == 1
    assert "FCM caído" in informe.fallidos[0]
    assert len(reg) == 0          # no se anotó

    notif.error = None            # FCM vuelve
    informe = motor.ciclo()
    assert informe.avisados == ("a",)


# --- arranque en frío ---

def test_antiguedad_maxima_registra_sin_avisar():
    """Evita la ráfaga de avisos retroactivos al desplegar."""
    motor, notif, reg, _ = montar(
        evento("reciente", 2.6, "2026-11-24T09:00:00Z", horas=2),
        evento("antiguo", 4.8, "2026-11-20T09:00:00Z", horas=100),
        antiguedad_maxima_h=24,
    )
    informe = motor.ciclo()
    assert informe.avisados == ("reciente",)
    assert informe.ignorados == ("antiguo",)
    assert [i for i, _ in notif.avisados] == ["reciente"]
    # Queda registrado: no se avisará de él más tarde.
    assert reg.buscar("antiguo") is not None
    assert motor.ciclo().avisados == ()


def test_sin_antiguedad_maxima_no_se_ignora_nada():
    motor, _, _, _ = montar(evento("antiguo", 4.8, "2026-11-20T09:00:00Z", horas=100))
    assert motor.ciclo().avisados == ("antiguo",)
