"""Genera los límites administrativos del mapa (provincias y comunidades).

Fuente: Natural Earth 10m `ne_10m_admin_1_states_provinces` (dominio público).
Para España trae las **52 provincias** con nombre en español; las comunidades
autónomas no vienen como capa propia, así que se obtienen agrupando provincias
y disolviendo sus geometrías (shapely). Portugal, Marruecos, Francia y Argelia
se dibujan con sus divisiones de primer nivel tal cual.

Dos detalles que, si se hacen mal, se ven al primer vistazo:

1. **Unir las líneas antes de simplificar.** Simplificando el borde de cada
   polígono por separado, la misma frontera se mueve distinto en cada lado y
   quedan dos líneas descuadradas.
2. **Recortar contra la tierra que dibuja el mapa.** El borde de cada provincia
   incluye su costa, y esa costa viene del dataset 10m, que no coincide con el
   `ne_50m_land` que pinta `costa.dart`: salía una línea sobre el mar.

    /tmp/geoenv/bin/python tools/generar_fronteras.py

Salida: lib/resources/data/fronteras.dart
"""

import json

from shapely.geometry import MultiLineString, box, shape
from shapely.ops import linemerge, unary_union

ORIGEN = "/tmp/ne10_admin1.geojson"
TIERRA = "/tmp/ne10_land.geojson"  # el mismo que usa tools/generar_costa.py
DESTINO = ("/home/jd/Projects/Proyecto-PINF-Deteccion-Alerta-Sismica/src/frontend/"
           "lib/resources/data/fronteras.dart")

LON_MIN, LON_MAX = -11.0, 6.0
LAT_MIN, LAT_MAX = 28.0, 45.0
TOLERANCIA = 0.004   # la MISMA que la costa: si no, no coinciden
RETIRADA_COSTA = 0.0015  # ~170 m: solo para que el borde no repinte la costa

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
vecinos = {}             # país -> divisiones de primer nivel del país
for f in datos["features"]:
    p = f["properties"]
    pais = p.get("adm0_a3")
    if pais not in ("ESP", "PRT", "MAR", "FRA", "DZA"):
        continue
    geom = shape(f["geometry"]).buffer(0)
    if pais == "ESP":
        provincias[p.get("name", "?")] = geom
    elif geom.intersects(ventana):
        vecinos.setdefault(pais, []).append(geom)

# Comprobación de que el mapa de provincias no tiene erratas: si un nombre no
# existe en Natural Earth, la comunidad se quedaría sin dibujar en silencio.
faltan = {n for nombres in COMUNIDADES.values() for n in nombres if n not in provincias}
assert not faltan, f"provincias que no existen en Natural Earth: {faltan}"

# Tierra del mapa: la unión de los MISMOS polígonos de los que salen los
# bordes, retirada un pelo hacia dentro para que un borde no repinte la costa.
# Si la costa se tomara de otro dataset (ne_50m_land, por ejemplo), los límites
# no podrían coincidir con ella por mucho que se suavicen igual.
tierra = unary_union(list(provincias.values()) + [g for l in vecinos.values() for g in l])
interior = tierra.buffer(-RETIRADA_COSTA)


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


def unir(geom):
    """Une los trozos en líneas largas, ignorando puntos y restos de 1 vértice."""
    if geom.geom_type == "LineString":
        return geom
    trozos = [g for g in getattr(geom, "geoms", [])
              if g.geom_type == "LineString" and len(g.coords) >= 2]
    if not trozos:
        return None
    return linemerge(MultiLineString(trozos))


def bordes(geometrias):
    """Fronteras de un conjunto de polígonos, sin duplicar las compartidas.

    Unir las líneas deja una sola copia de cada frontera; simplificar después
    mueve esa copia una vez y no una por cada polígono, que es lo que dejaba
    los bordes descuadrados. `linemerge` vuelve a unir los trozos que la unión
    parte en los cruces (si no, salen miles de segmentos diminutos). El recorte
    contra `interior` quita la costa: la dibuja `costa.dart` con otro dataset y
    si no, salen dos líneas.
    """
    recortes = [g.boundary.intersection(interior) for g in geometrias]
    recortes = [g for g in recortes if not g.is_empty]
    unidas = unir(unary_union(recortes))
    if unidas is None:
        return []
    unidas = unidas.simplify(TOLERANCIA)
    # Segunda pasada: simplificar endereza el trazo y algún segmento acababa
    # cruzando una ensenada, así que aparecían trocitos de borde en el agua.
    unidas = unir(unidas.intersection(interior))
    if unidas is None:
        return []
    return [a_puntos(ls) for ls in lineas(unidas)
            if len(ls.coords) >= 2 and ls.length >= 0.03]  # 3 km: menos es un punto


# --- Provincias de España -------------------------------------------------
# Todas de una vez: así la frontera entre dos provincias es una sola línea.
salida_provincias = bordes([g for g in provincias.values() if g.intersects(ventana)])

# --- Comunidades autónomas (unión de sus provincias) ----------------------
comunidades = {}
for comunidad, nombres in COMUNIDADES.items():
    unida = unary_union([provincias[n] for n in nombres])
    if unida.intersects(ventana):
        comunidades[comunidad] = unida

salida_comunidades = bordes(comunidades.values())

etiquetas = []
for comunidad, geom in comunidades.items():
    dentro = geom.intersection(ventana)
    if not dentro.is_empty:
        punto = dentro.representative_point()
        etiquetas.append((comunidad, round(punto.x, 3), round(punto.y, 3)))

# --- Países vecinos -------------------------------------------------------
# A la vista general, las divisiones de Portugal y Marruecos se confunden con
# las españolas: la frontera hispanoportuguesa sale dibujada dos veces (una por
# cada país) y las regiones marroquíes rozan el Estrecho. Se dejan fuera; si
# algún día se quieren, basta con poner esto en True.
DIBUJAR_VECINOS = False
if DIBUJAR_VECINOS:
    salida_provincias += bordes([g for unidades in vecinos.values() for g in unidades])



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
