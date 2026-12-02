"""Genera la costa del mapa a partir de los polígonos administrativos.

Natural Earth es de dominio público. La costa **no** se toma de `ne_10m_land`
sino de los mismos polígonos de `ne_10m_admin_1_states_provinces` de los que
salen los límites de comunidades y provincias: así el borde de una provincia que
llega al mar coincide exactamente con la costa dibujada, sin dos trazos
paralelos ni fragmentos sobre el agua. Es la lección de haberlos tomado de dos
datasets distintos (50m para la costa, 10m para los límites): no hay forma de
hacerlos cuadrar si no salen de la misma geometría.

El recorte y la simplificación los hace shapely (intersección de polígonos de
verdad: hacerlo a mano deja costuras en los bordes de la ventana).

    python3 -m venv /tmp/geoenv && /tmp/geoenv/bin/pip install shapely
    /tmp/geoenv/bin/python tools/generar_costa.py
"""

import json

from shapely.geometry import box, shape
from shapely.ops import unary_union

ORIGEN = "/tmp/ne10_admin1.geojson"
DESTINO = ("/home/jd/Projects/Proyecto-PINF-Deteccion-Alerta-Sismica/src/frontend/"
           "lib/resources/data/costa.dart")

LON_MIN, LON_MAX = -11.0, 6.0
LAT_MIN, LAT_MAX = 28.0, 45.0
TOLERANCIA = 0.004     # grados (~450 m): LA MISMA que en generar_fronteras.py
PAISES = ("ESP", "PRT", "MAR", "FRA", "DZA")

datos = json.load(open(ORIGEN))
tierra = unary_union([shape(f["geometry"]).buffer(0) for f in datos["features"]
                      if f["properties"].get("adm0_a3") in PAISES])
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
    "// Costa de la ventana del ROA, para el mapa.",
    "//",
    "// Fuente: Natural Earth 10m `ne_10m_admin_1_states_provinces` (dominio",
    "// público) —los MISMOS polígonos de los que salen los límites del mapa, para",
    "// que la costa y los bordes coincidan exactamente—, recortada a",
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
