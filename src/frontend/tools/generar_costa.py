"""Genera la costa real del mapa a partir de Natural Earth 50m.

Natural Earth es de dominio público. El recorte y la simplificación los hace
shapely (intersección de polígonos de verdad: hacerlo a mano deja costuras en
los bordes de la ventana cuando un polígono entra y sale varias veces).

Necesita el entorno /tmp/geoenv con shapely:

    python3 -m venv /tmp/geoenv && /tmp/geoenv/bin/pip install shapely
    /tmp/geoenv/bin/python tools/generar_costa.py
"""

import json

from shapely.geometry import box, shape
from shapely.ops import unary_union

ORIGEN = "/tmp/ne50.geojson"
DESTINO = ("/home/jd/Projects/Proyecto-PINF-Deteccion-Alerta-Sismica/src/frontend/"
           "lib/resources/data/costa.dart")

LON_MIN, LON_MAX = -11.0, 6.0
LAT_MIN, LAT_MAX = 28.0, 45.0
TOLERANCIA = 0.004  # grados (~450 m): a 8 aumentos el borde sigue suave

datos = json.load(open(ORIGEN))
tierra = unary_union([shape(f["geometry"]).buffer(0) for f in datos["features"]])
recortado = tierra.intersection(box(LON_MIN, LAT_MIN, LON_MAX, LAT_MAX))
recortado = recortado.simplify(TOLERANCIA, preserve_topology=True)

poligonos = []
if recortado.geom_type == "Polygon":
    poligonos = [recortado]
elif recortado.geom_type == "MultiPolygon":
    poligonos = list(recortado.geoms)

anillos = []
for poligono in poligonos:
    if poligono.area < 0.002:  # islas de cuatro puntos que no se ven
        continue
    anillos.append([(round(x, 4), round(y, 4)) for x, y in poligono.exterior.coords])

anillos.sort(key=len, reverse=True)
total = sum(len(a) for a in anillos)

lineas = [
    "// Costa real de la ventana del ROA, para el mapa.",
    "//",
    "// Fuente: Natural Earth 50m `ne_50m_land` (dominio público), recortada a",
    f"// lon [{LON_MIN}, {LON_MAX}] y lat [{LAT_MIN}, {LAT_MAX}] y simplificada a",
    f"// {TOLERANCIA}° (~450 m). Cada anillo es una lista de pares",
    "// [longitud, latitud]. Generado por tools/generar_costa.py.",
    "",
    "const List<List<List<double>>> costa = [",
]
for anillo in anillos:
    lineas.append("  [" + ", ".join(f"[{x},{y}]" for x, y in anillo) + "],")
lineas.append("];")
lineas.append("")

open(DESTINO, "w").write("\n".join(lineas))
print(f"anillos: {len(anillos)} | puntos: {total}")
print(f"tamaño: {len(open(DESTINO).read()) / 1024:.0f} KB")
