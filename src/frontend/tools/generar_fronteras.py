"""Genera los límites administrativos del mapa (provincias y comunidades).

Fuente: Natural Earth 10m `ne_10m_admin_1_states_provinces` (dominio público).
Para España trae las **52 provincias** con nombre en español; las comunidades
autónomas no vienen como capa propia, así que se obtienen agrupando provincias
y disolviendo sus geometrías (shapely). Portugal, Marruecos, Francia y Argelia
se dibujan con sus divisiones de primer nivel tal cual.

    /tmp/geoenv/bin/python tools/generar_fronteras.py

Salida: lib/resources/data/fronteras.dart
"""

import json

from shapely.geometry import box, shape
from shapely.ops import unary_union

ORIGEN = "/tmp/ne10_admin1.geojson"
DESTINO = ("/home/jd/Projects/Proyecto-PINF-Deteccion-Alerta-Sismica/src/frontend/"
           "lib/resources/data/fronteras.dart")

LON_MIN, LON_MAX = -11.0, 6.0
LAT_MIN, LAT_MAX = 28.0, 45.0
TOLERANCIA = 0.012  # grados (~1,3 km): a 8 aumentos el borde sigue limpio

# Provincia -> comunidad autónoma. Los nombres son los de Natural Earth.
COMUNIDADES = {
    "Andalucía": ["Almería", "Cádiz", "Córdoba", "Granada", "Huelva", "Jaén",
                  "Málaga", "Sevilla"],
    "Aragón": ["Huesca", "Teruel", "Zaragoza"],
    "Asturias": ["Asturias"],
    "Islas Baleares": ["Baleares"],
    "Canarias": ["Las Palmas", "Santa Cruz de Tenerife"],
    "Cantabria": ["Cantabria"],
    "Castilla y León": ["Ávila", "Burgos", "León", "Palencia", "Salamanca",
                        "Segovia", "Soria", "Valladolid", "Zamora"],
    "Castilla-La Mancha": ["Albacete", "Ciudad Real", "Cuenca", "Guadalajara",
                           "Toledo"],
    "Cataluña": ["Barcelona", "Gerona", "Lérida", "Tarragona"],
    "Comunidad Valenciana": ["Alicante", "Castellón", "Valencia"],
    "Extremadura": ["Badajoz", "Cáceres"],
    "Galicia": ["La Coruña", "Lugo", "Orense", "Pontevedra"],
    "La Rioja": ["La Rioja"],
    "Madrid": ["Madrid"],
    "Murcia": ["Murcia"],
    "Navarra": ["Navarra"],
    "País Vasco": ["Álava", "Bizkaia", "Gipuzkoa"],
    "Ceuta": ["Ceuta"],
    "Melilla": ["Melilla"],
}

ventana = box(LON_MIN, LAT_MIN, LON_MAX, LAT_MAX)
datos = json.load(open(ORIGEN))

provincias = {}          # nombre -> geometría (España, todas)
otras = []               # divisiones de primer nivel de los países vecinos
for f in datos["features"]:
    p = f["properties"]
    if p.get("adm0_a3") not in ("ESP", "PRT", "MAR", "FRA", "DZA"):
        continue
    geom = shape(f["geometry"]).buffer(0)
    nombre = p.get("name", "?")
    if p.get("adm0_a3") == "ESP":
        provincias[nombre] = geom
    elif geom.intersects(ventana):
        otras.append(geom)

# Comprobación de que el mapa de provincias no tiene erratas: si un nombre no
# existe en Natural Earth, la comunidad se quedaría sin dibujar en silencio.
faltan = {n for nombres in COMUNIDADES.values() for n in nombres if n not in provincias}
assert not faltan, f"provincias que no existen en Natural Earth: {faltan}"


def lineas(geom):
    """Anillos y líneas de un recorte, como listas de pares [lon, lat]."""
    geom = geom.intersection(ventana)
    if geom.is_empty:
        return []
    if geom.geom_type == "LineString":
        return [geom]
    if geom.geom_type in ("MultiLineString", "GeometryCollection"):
        return [g for g in geom.geoms if g.geom_type == "LineString"]
    return []


def a_puntos(ls):
    return [(round(x, 3), round(y, 3)) for x, y in ls.coords]


# --- Provincias de España -------------------------------------------------
salida_provincias = []
for nombre, geom in provincias.items():
    if not geom.intersects(ventana):
        continue  # Canarias, por ejemplo, queda fuera de la ventana
    for ls in lineas(geom.boundary.simplify(TOLERANCIA)):
        if len(ls.coords) >= 2:
            salida_provincias.append(a_puntos(ls))

# --- Comunidades autónomas (unión de sus provincias) ----------------------
salida_comunidades = []
etiquetas = []
fuera = []               # comunidades que no tocan la ventana
for comunidad, nombres in COMUNIDADES.items():
    unida = unary_union([provincias[n] for n in nombres])
    if not unida.intersects(ventana):
        fuera.append(comunidad)
        continue
    for ls in lineas(unida.boundary.simplify(TOLERANCIA)):
        if len(ls.coords) >= 2:
            salida_comunidades.append(a_puntos(ls))
    dentro = unida.intersection(ventana)
    if not dentro.is_empty:
        punto = dentro.representative_point()
        etiquetas.append((comunidad, round(punto.x, 3), round(punto.y, 3)))

# --- Países vecinos, al peso de provincia ---------------------------------
for geom in otras:
    for ls in lineas(geom.boundary.simplify(TOLERANCIA)):
        if len(ls.coords) >= 2:
            salida_provincias.append(a_puntos(ls))



total = sum(len(a) for a in salida_provincias) + sum(len(a) for a in salida_comunidades)
lineas_dart = [
    "// Límites administrativos de la ventana del ROA, para el mapa.",
    "//",
    "// Fuente: Natural Earth 10m `ne_10m_admin_1_states_provinces` (dominio",
    f"// público), recortada a lon [{LON_MIN}, {LON_MAX}] y lat [{LAT_MIN}, {LAT_MAX}],",
    f"// simplificada a {TOLERANCIA}° y separada en dos niveles. Las comunidades",
    "// autónomas se obtienen disolviendo las provincias que las forman.",
    "// Generado por tools/generar_fronteras.py.",
    "",
    "/// Provincias españolas y divisiones de primer nivel de Portugal,",
    "/// Marruecos, Francia y Argelia. Cada elemento es una polilínea de [lon, lat].",
    "const List<List<List<double>>> fronterasProvincias = [",
]
for anillo in salida_provincias:
    lineas_dart.append("  [" + ", ".join(f"[{x},{y}]" for x, y in anillo) + "],")
lineas_dart.append("];")
lineas_dart.append("")
lineas_dart.append("/// Comunidades autónomas de España (17) más Ceuta y Melilla.")
lineas_dart.append("const List<List<List<double>>> fronterasComunidades = [")
for anillo in salida_comunidades:
    lineas_dart.append("  [" + ", ".join(f"[{x},{y}]" for x, y in anillo) + "],")
lineas_dart.append("];")
lineas_dart.append("")
lineas_dart.append("/// Nombre y centro de cada comunidad, para rotularlas al hacer zoom.")
lineas_dart.append("const List<(String, double, double)> nombreComunidad = [")
for nombre, lon, lat in sorted(etiquetas):
    lineas_dart.append(f"  ('{nombre}', {lon}, {lat}),")
lineas_dart.append("];")
lineas_dart.append("")

open(DESTINO, "w").write("\n".join(lineas_dart))
print(f"provincias: {len(salida_provincias)} líneas")
print(f"comunidades: {len(salida_comunidades)} líneas, {len(etiquetas)} etiquetas")
print(f"puntos: {total} | tamaño: {len(open(DESTINO).read()) / 1024:.0f} KB")
