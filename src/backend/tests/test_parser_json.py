"""Pruebas del parser del JSON del ROA (app/services/parser_json.py).

Se ejecutan sin red: los casos usan respuestas REALES del servicio, grabadas en
tests/fixtures/:

- ``ultimo.json``  → un evento suelto, capturado ANTES de que el servicio
  añadiera ``zona`` y ``revisado``: sirve para comprobar los respaldos.
- ``ultimos.json`` → la lista de los últimos 7 días (``/api/ultimos``), con los
  campos nuevos.
"""

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

# Permite importar el paquete 'app' al ejecutar pytest desde cualquier carpeta.
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.models.terremoto import Terremoto  # noqa: E402
from app.services.parser_json import ParserJSON  # noqa: E402

FIXTURES = Path(__file__).parent / "fixtures"


def _fixture(nombre: str) -> dict:
    return json.loads((FIXTURES / nombre).read_text(encoding="utf-8"))


# --- evento suelto (/api/ultimo y /api/ultimo/resumen), formato antiguo ---

def test_parsea_el_evento_real():
    """Evento real roa2026whof, tal y como lo daba /api/ultimo el 14/11."""
    t = ParserJSON().parsear_evento(_fixture("ultimo.json"))
    assert isinstance(t, Terremoto)
    assert t.identificador == "roa2026whof"
    assert t.latitud == 37.0959
    assert t.longitud == -4.1395
    assert t.profundidad == 10.0
    assert t.magnitud == 2.0
    assert t.tipoMagnitud == "M"


def test_la_hora_es_utc_y_aware():
    t = ParserJSON().parsear_evento(_fixture("ultimo.json"))
    assert t.fechaHoraUTC == datetime(2026, 11, 14, 4, 54, 56, 895000, tzinfo=timezone.utc)
    assert t.fechaHoraUTC.tzinfo is not None
    assert t.ultimaModificacion == datetime(2026, 11, 14, 4, 58, 12, tzinfo=timezone.utc)


def test_respaldo_por_mode_cuando_no_viene_revisado():
    """Ese fixture no trae `revisado`: se deduce de `mode=automatic` -> False."""
    fixture = _fixture("ultimo.json")
    assert "revisado" not in fixture["resumen"]
    assert fixture["resumen"]["mode"] == "automatic"
    assert ParserJSON().parsear_evento(fixture).revisado is False


def test_respaldo_por_region_cuando_no_viene_zona():
    """Ese fixture no trae `zona`: cae en `region` ("Spain")."""
    fixture = _fixture("ultimo.json")
    assert "zona" not in fixture["resumen"]
    assert ParserJSON().parsear_evento(fixture).zona == "Spain"


def test_vale_tanto_para_ultimo_como_para_resumen():
    """Ambos endpoints devuelven la misma clave 'resumen'."""
    parser = ParserJSON()
    fixture = _fixture("ultimo.json")
    solo_resumen = {"generated": fixture["generated"], "resumen": fixture["resumen"]}
    assert parser.parsear_evento(fixture) == parser.parsear_evento(solo_resumen)


def test_payload_sin_resumen_lanza_error():
    try:
        ParserJSON().parsear_evento({"generated": "2026-01-01T00:00:00Z"})
    except ValueError:
        pass
    else:
        raise AssertionError("esperaba un ValueError si falta la clave 'resumen'")


# --- lista (/api/ultimos y /api/eventos), formato nuevo ---

def test_parsea_la_lista_completa():
    terremotos = ParserJSON().parsear_eventos(_fixture("ultimos.json"))
    assert len(terremotos) == 20
    assert all(isinstance(t, Terremoto) for t in terremotos)


def test_la_lista_llega_del_mas_reciente_al_mas_antiguo():
    terremotos = ParserJSON().parsear_eventos(_fixture("ultimos.json"))
    assert terremotos[0].identificador == "roa2026xfqv"
    assert terremotos[-1].identificador == "roa2026wowa"
    fechas = [t.fechaHoraUTC for t in terremotos]
    assert fechas == sorted(fechas, reverse=True)


def test_usa_la_zona_del_roa_y_no_la_region_inglesa():
    """El servicio manda `zona` ("Mar de Alborán") y `region` ("Strait of Gibraltar")."""
    terremotos = ParserJSON().parsear_eventos(_fixture("ultimos.json"))
    primera = terremotos[0]
    assert primera.zona == "Mar de Alborán"
    assert primera.zona != "Strait of Gibraltar"
    assert all(t.zona for t in terremotos)


def test_el_flag_revisado_se_lee_tal_cual_viene():
    """Ya viene explícito: 12 revisados y 8 automáticos en la lista real."""
    terremotos = ParserJSON().parsear_eventos(_fixture("ultimos.json"))
    assert sum(1 for t in terremotos if t.revisado) == 12
    assert sum(1 for t in terremotos if not t.revisado) == 8


def test_la_profundidad_cero_se_conserva():
    """depth 0.0 significa 'no determinada', pero es un valor, no un hueco."""
    terremotos = ParserJSON().parsear_eventos(_fixture("ultimos.json"))
    assert terremotos[0].profundidad == 0.0


def test_lista_sin_eventos_lanza_error():
    try:
        ParserJSON().parsear_eventos({"generated": "2026-01-01T00:00:00Z"})
    except ValueError:
        pass
    else:
        raise AssertionError("esperaba un ValueError si falta la clave 'eventos'")


# --- casos de borde (dicts a mano) ---

def test_revisado_explicito_manda_sobre_mode():
    """Si viene `revisado`, manda; `mode` solo es el respaldo."""
    t = Terremoto.desde_evento({
        "id": "x", "time": "2026-01-01T00:00:00Z", "lat": 1.0, "lon": 2.0,
        "depth": 5.0, "mag": 3.0, "mag_type": "M", "zona": "España",
        "mode": "automatic", "revisado": True,
    })
    assert t.revisado is True


def test_zona_tiene_prioridad_sobre_region():
    t = Terremoto.desde_evento({
        "id": "x", "time": "2026-01-01T00:00:00Z", "lat": 1.0, "lon": 2.0,
        "depth": 5.0, "mag": 3.0, "zona": "Golfo de Cádiz", "region": "Spain",
    })
    assert t.zona == "Golfo de Cádiz"


def test_campos_opcionales_ausentes():
    """tipoMagnitud/zona/ultimaModificacion pueden faltar o ser null."""
    t = Terremoto.desde_evento({
        "id": "x", "time": "2026-01-01T00:00:00Z", "lat": 1.0, "lon": 2.0,
        "depth": 5.0, "mag": 3.0, "mag_type": None, "zona": None, "region": None,
        "mode": None, "updated": None,
    })
    assert t.tipoMagnitud is None
    assert t.zona is None
    assert t.ultimaModificacion is None
    assert t.revisado is False
