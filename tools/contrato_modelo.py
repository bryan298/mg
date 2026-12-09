#!/usr/bin/env python3
"""El contrato de un modelo: lo que el juego lee de un .glb y no puede perderse al rehacerlo.

Compara un .glb nuevo contra el de la rama base (por defecto `reinicio`) y dice qué se rompió.
Python 3 puro (3.8 o más), sin Blender ni librerías: corre igual en la Mac y en la PC con Windows.

    python3 tools/contrato_modelo.py --cambiados          # todos los .glb que difieren de reinicio
    python3 tools/contrato_modelo.py assets/buildings/salmar/carbonera.glb
    python3 tools/contrato_modelo.py nuevo.glb --base viejo.glb
    python3 tools/contrato_modelo.py --cambiados --tope-triangulos 60   # con permiso del usuario

Sale con 0 si cumple (los AVISOS no frenan), con 1 si hay alguna FALLA y con 2 si no se pudo comparar
(git no encuentra la rama base o no pudo listar los cambios): nunca da por bueno lo que no comparó.

Por qué existe (8-dic): el arte se lo damos a otro agente y el código lee los modelos POR NOMBRE.
Si un nombre se pierde, `find_child` devuelve null y el juego sigue sin quejarse: la carbonera deja
de mostrar sus etapas, la gente sale toda con la misma piel. Lo que se revisa:

- Piezas con nombre (nodos) que el código nombra, sacadas solas de los textos entre comillas de src/:
  - exactas: las de las líneas que buscan un nodo (find_child, get_node, NodePath, .name…), las de las
    escenas (.tscn/.tres) y todo texto con forma de nombre de los .gd de src/world, src/work y
    src/people (así entran las listas, como ["Hoja_izq", "Hoja_der"], y los `return "Carga_lena"`);
  - por patrón, de las líneas que buscan: `Lleno_%d`, comodines (`Nivel_*`, `Capa_*`, `Andamio*`) y
    prefijos (`"Etapa_" + k`);
  - por conteo, los `begins_with("X")`: si el viejo tenía alguna pieza (o material) que empieza con X,
    el nuevo también tiene que tener una (los árboles: begins_with("Hojas")).
  Y de cada pieza protegida que sigue estando: que no quede vacía y que su origen no se mueva (el
  código gira la rueda, la campana y las hojas del portón sobre su origen).
- Materiales: los que el código lee por nombre (los archivos con `resource_name`) y que no se pierda
  ningún papel de BoneBake.role_of (piel, pelo, ropa; las palabras se leen de bone_bake.gd).
- Huesos: ninguno se puede perder ni cambiar de padre ni de largo (las armas, el arco y el IK de las
  piernas usan el reposo); un giro de reposo distinto es un aviso.
- La piel de la gente: se dibuja horneada (BoneBake), que toma la PRIMERA malla y, de cada vértice, el
  PRIMER hueso de su lista (JOINTS_0[0]). Si el viejo lo cumplía: una sola malla con huesos, cada
  vértice al 100 % en su primer hueso, ningún vértice sin peso, ninguna pieza sin huesos.
- Animaciones: ninguna se puede perder.
- Tamaño y origen: el piso, el centro y la planta (la huella vive en el código). En los modelos con
  huesos la planta y el centro son avisos (el ancho depende de la pose de reposo).
- Triángulos: subir más del tope (30 %) necesita el permiso del usuario.
- Avisos de estilo: texturas nuevas y colores por vértice (COLOR_0; el juego toma el color del material).

NO toques este archivo para que un modelo pase: si el contrato está mal, se le avisa al usuario.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import math
import os
import re
import struct
import subprocess
import sys
from dataclasses import dataclass, field

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Tolerancias (decisión de diseño; cambiarlas es cosa del usuario, no del que hace el modelo).
TOPE_TRIANGULOS = 30.0      # % que pueden subir los triángulos sin pedir permiso
PISO_M = 0.05               # cuánto puede moverse el piso (min Y) antes de flotar o hundirse
CENTRO_M = 0.15             # cuánto puede correrse el centro de la planta (XZ)
PLANTA_CRECE = 0.05         # la planta puede crecer un 5 % (+ 5 cm) sin pisar la huella
PLANTA_ACHICA = 0.15        # achicarse más de un 15 % es un aviso
ALTO_CAMBIA = 0.20          # cambiar la altura más de un 20 % es un aviso
DURACION_CAMBIA = 0.25      # cambiar la duración de una animación más de un 25 % es un aviso
UN_HUESO = 0.999            # el peso del primer hueso sobre la suma: 1 = pegado al 100 %
PIVOTE_M = 0.05             # cuánto puede moverse el origen de una pieza que el código nombra
HUESO_LARGO = 0.10          # un hueso no puede cambiar su largo de reposo más de un 10 %
HUESO_GIRO = 10.0           # girar el reposo de un hueso más de 10° es un aviso

FALLA, AVISO, BIEN = "FALLA", "AVISO", "bien"

_COMP = {5120: ("b", 1, 127.0), 5121: ("B", 1, 255.0), 5122: ("h", 2, 32767.0),
         5123: ("H", 2, 65535.0), 5125: ("I", 4, None), 5126: ("f", 4, None)}
_TIPO = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
CARPETAS_MODELO = ("src/world/", "src/work/", "src/people/")


def _bytes(ruta: str) -> bytes:
    with open(ruta, "rb") as f:
        return f.read()


def _texto(ruta: str) -> str:
    with open(ruta, encoding="utf-8") as f:
        return f.read()


# ───────────────────────── matrices 4×4 (filas) ─────────────────────────

def _identidad():
    return [[1.0 if r == c else 0.0 for c in range(4)] for r in range(4)]


def _mul(a, b):
    return [[sum(a[r][k] * b[k][c] for k in range(4)) for c in range(4)] for r in range(4)]


def _de_columnas(v):
    """Una matriz de glTF (16 números por columnas) a filas."""
    return [[float(v[c * 4 + r]) for c in range(4)] for r in range(4)]


def _trs(n):
    if "matrix" in n:
        return _de_columnas(n["matrix"])
    tx, ty, tz = n.get("translation", [0.0, 0.0, 0.0])
    x, y, z, w = n.get("rotation", [0.0, 0.0, 0.0, 1.0])
    sx, sy, sz = n.get("scale", [1.0, 1.0, 1.0])
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    s = (sx, sy, sz)
    m = [[r[i][j] * s[j] for j in range(3)] + [(tx, ty, tz)[i]] for i in range(3)]
    return m + [[0.0, 0.0, 0.0, 1.0]]


def _aplicar(m, p):
    x, y, z = p[0], p[1], p[2]
    return (m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
            m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
            m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3])


def _sin_giro(m):
    return all(abs(m[r][c]) < 1e-6 for r in range(3) for c in range(3) if r != c)


def _angulo(q1, q2) -> float:
    """Grados entre dos giros (cuaterniones x, y, z, w)."""
    d = abs(sum(a * b for a, b in zip(q1, q2)))
    n = math.sqrt(sum(a * a for a in q1)) * math.sqrt(sum(b * b for b in q2))
    if n <= 0:
        return 0.0
    return math.degrees(2.0 * math.acos(min(1.0, d / n)))


# ───────────────────────── leer el .glb ─────────────────────────

@dataclass
class Modelo:
    ruta: str
    nodos: set = field(default_factory=set)
    materiales: set = field(default_factory=set)
    huesos: set = field(default_factory=set)
    huesos_info: dict = field(default_factory=dict)         # nombre → (padre, largo de reposo, giro o None)
    piezas: dict = field(default_factory=dict)              # nombre → (origen en el mundo, triángulos de su subárbol)
    animaciones: dict = field(default_factory=dict)         # nombre → duración (s)
    triangulos: int = 0
    caja: tuple | None = None                               # (min xyz, max xyz) en reposo
    piel_partida: int = 0                                   # vértices que no van enteros a su primer hueso
    piel_partida_en: set = field(default_factory=set)       # materiales donde pasa
    sin_peso: int = 0                                       # vértices con piel y peso total 0
    vertices_con_piel: int = 0
    mallas_con_piel: int = 0                                # nodos con malla y huesos
    sin_piel: set = field(default_factory=set)              # materiales de piezas sin huesos en un modelo con huesos
    colores: int = 0                                        # primitivas con colores por vértice (COLOR_0)
    imagenes: int = 0
    bytes_imagenes: int = 0
    bytes_archivo: int = 0


class _Glb:
    def __init__(self, datos: bytes, ruta: str):
        if len(datos) < 20 or datos[:4] != b"glTF":
            raise ValueError(f"{ruta}: no es un .glb (falta la marca glTF)")
        _, version, largo = struct.unpack_from("<4sII", datos, 0)
        if version != 2:
            raise ValueError(f"{ruta}: glTF versión {version}, se espera la 2")
        self.json, self.bin = None, b""
        off = 12
        while off + 8 <= min(largo, len(datos)):
            n, tipo = struct.unpack_from("<II", datos, off)
            trozo = datos[off + 8: off + 8 + n]
            if tipo == 0x4E4F534A:
                self.json = json.loads(trozo.decode("utf-8"))
            elif tipo == 0x004E4942:
                self.bin = trozo
            off += 8 + n   # el largo de cada trozo ya viene relleno a múltiplo de 4
        if self.json is None:
            raise ValueError(f"{ruta}: el .glb no trae JSON")

    def accesor(self, i: int) -> list:
        """Los elementos de un accesor, cada uno como tupla (normalizados si corresponde)."""
        a = self.json["accessors"][i]
        if "sparse" in a:
            raise ValueError("accesor disperso (sparse): no soportado")
        fmt, tam, norma = _COMP[a["componentType"]]
        k = _TIPO[a["type"]]
        cuenta = a["count"]
        if "bufferView" not in a:
            return [tuple([0.0] * k)] * cuenta
        bv = self.json["bufferViews"][a["bufferView"]]
        base = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        paso = bv.get("byteStride") or tam * k
        f = "<" + fmt * k
        if paso == tam * k:
            datos = list(struct.iter_unpack(f, self.bin[base: base + paso * cuenta]))
        else:
            datos = [struct.unpack_from(f, self.bin, base + i * paso) for i in range(cuenta)]
        if a.get("normalized") and norma:
            datos = [tuple(max(v / norma, -1.0) for v in t) for t in datos]
        return datos


def leer(datos: bytes, ruta: str) -> Modelo:
    g = _Glb(datos, ruta)
    j = g.json
    m = Modelo(ruta=ruta, bytes_archivo=len(datos))
    nodos = j.get("nodes", [])
    mallas = j.get("meshes", [])
    mats = j.get("materials", [])
    pieles = j.get("skins", [])

    def nombre_mat(i):
        if i is None or i >= len(mats):
            return "(sin material)"
        return mats[i].get("name") or f"(material {i})"

    padre_de = {}
    for i, n in enumerate(nodos):
        for c in n.get("children", []):
            padre_de[c] = i

    m.nodos = {n["name"] for n in nodos if n.get("name")}
    m.materiales = {x.get("name") for x in mats if x.get("name")}
    for s in pieles:
        for jn in s.get("joints", []):
            n = nodos[jn]
            if not n.get("name"):
                continue
            m.huesos.add(n["name"])
            if "matrix" in n:
                t, giro = n["matrix"][12:15], None
            else:
                t, giro = n.get("translation", [0.0, 0.0, 0.0]), tuple(n.get("rotation", [0.0, 0.0, 0.0, 1.0]))
            padre = nodos[padre_de[jn]].get("name", "") if jn in padre_de else ""
            m.huesos_info.setdefault(n["name"], (padre, math.sqrt(sum(float(v) ** 2 for v in t)), giro))
    for an in j.get("animations", []):
        dur = 0.0
        for sm in an.get("samplers", []):
            mx = j["accessors"][sm["input"]].get("max")
            if mx:
                dur = max(dur, float(mx[0]))
        m.animaciones[an.get("name") or f"(animación {len(m.animaciones)})"] = dur
    imgs = j.get("images", [])
    m.imagenes = len(imgs)
    for im in imgs:
        if "bufferView" in im:
            m.bytes_imagenes += j["bufferViews"][im["bufferView"]].get("byteLength", 0)

    # El mundo de cada nodo, desde las raíces de la escena.
    mundo = {}
    escenas = j.get("scenes") or [{"nodes": [i for i in range(len(nodos)) if i not in padre_de]}]
    esc = escenas[j.get("scene", 0)] if j.get("scene", 0) < len(escenas) else escenas[0]
    pila = [(i, _identidad()) for i in esc.get("nodes", [])]
    while pila:
        i, padre = pila.pop()
        w = _mul(padre, _trs(nodos[i]))
        mundo[i] = w
        pila.extend((c, w) for c in nodos[i].get("children", []))

    # Las matrices de enlace de cada piel (mundo del hueso × inversa del enlace).
    enlace = {}
    for si, s in enumerate(pieles):
        ibm = g.accesor(s["inverseBindMatrices"]) if "inverseBindMatrices" in s else None
        lista = []
        for k, jn in enumerate(s.get("joints", [])):
            inv = _de_columnas(ibm[k]) if ibm else _identidad()
            lista.append(_mul(mundo.get(jn, _identidad()), inv))
        enlace[si] = lista

    hay_piel = bool(pieles)
    propios = {}                    # nodo → sus triángulos (sin los hijos)
    lo = [math.inf] * 3
    hi = [-math.inf] * 3

    def sumar(p):
        for c in range(3):
            lo[c] = min(lo[c], p[c])
            hi[c] = max(hi[c], p[c])

    for ni, n in enumerate(nodos):
        if "mesh" not in n or ni not in mundo:
            continue
        piel = n.get("skin")
        if piel is not None:
            m.mallas_con_piel += 1
        for prim in mallas[n["mesh"]].get("primitives", []):
            at = prim.get("attributes", {})
            if "POSITION" not in at:
                continue
            if "COLOR_0" in at:
                m.colores += 1
            modo = prim.get("mode", 4)
            cuantos = (j["accessors"][prim["indices"]]["count"] if "indices" in prim
                       else j["accessors"][at["POSITION"]]["count"])
            tris = cuantos // 3 if modo == 4 else max(cuantos - 2, 0) if modo in (5, 6) else 0
            m.triangulos += tris
            propios[ni] = propios.get(ni, 0) + tris
            mat = nombre_mat(prim.get("material"))
            if piel is None or "JOINTS_0" not in at or "WEIGHTS_0" not in at:
                if hay_piel:
                    m.sin_piel.add(mat)
                w = mundo[ni]
                pa = j["accessors"][at["POSITION"]]
                if _sin_giro(w) and pa.get("min") and pa.get("max"):
                    for esq in [(x, y, z) for x in (pa["min"][0], pa["max"][0])
                                for y in (pa["min"][1], pa["max"][1]) for z in (pa["min"][2], pa["max"][2])]:
                        sumar(_aplicar(w, esq))
                else:
                    for p in g.accesor(at["POSITION"]):
                        sumar(_aplicar(w, p))
                continue
            pos = g.accesor(at["POSITION"])
            juegos = [(g.accesor(at[f"JOINTS_{k}"]), g.accesor(at[f"WEIGHTS_{k}"]))
                      for k in range(4) if f"JOINTS_{k}" in at and f"WEIGHTS_{k}" in at]
            mats_enlace = enlace.get(piel, [])
            for v, p in enumerate(pos):
                pesos = {}
                for js, ws in juegos:
                    for jn, wv in zip(js[v], ws[v]):
                        if wv > 0:
                            pesos[int(jn)] = pesos.get(int(jn), 0.0) + float(wv)
                total = sum(pesos.values())
                m.vertices_con_piel += 1
                if total <= 0:
                    m.sin_peso += 1
                    sumar(_aplicar(mundo[ni], p))
                    continue
                # BoneBake toma el hueso del primer lugar (JOINTS_0[0]): ahí tiene que estar todo el peso
                primero = int(juegos[0][0][v][0])
                if pesos.get(primero, 0.0) < UN_HUESO * total:
                    m.piel_partida += 1
                    m.piel_partida_en.add(mat)
                principal = max(pesos, key=pesos.get)
                mx = mats_enlace[principal] if principal < len(mats_enlace) else mundo[ni]
                sumar(_aplicar(mx, p))
    if lo[0] != math.inf:
        m.caja = (tuple(lo), tuple(hi))

    # Cada pieza con nombre: dónde queda su origen y cuántos triángulos cuelgan de ella.
    debajo = {}

    def subarbol(i):
        if i not in debajo:
            debajo[i] = propios.get(i, 0) + sum(subarbol(c) for c in nodos[i].get("children", []))
        return debajo[i]

    for i in mundo:
        nombre = nodos[i].get("name")
        if nombre and nombre not in m.piezas:
            w = mundo[i]
            m.piezas[nombre] = ((w[0][3], w[1][3], w[2][3]), subarbol(i))
    return m


# ───────────────────────── lo que nombra el código ─────────────────────────

_TEXTO = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
_FORMATO = re.compile(r'(%[-+ 0#]*\d*(?:\.\d+)?[dsfixX])')
_IDENT = re.compile(r'^[A-Za-z][A-Za-z0-9_]*$')
_EMPIEZA = re.compile(r'begins_with\(\s*"([^"]+)"\s*\)')
# Una línea que busca un nodo por nombre (el texto que tenga es el nombre de una pieza).
_BUSCA_NODO = re.compile(r'find_child|find_children|get_node|has_node|NodePath|\$"|\.name\b|begins_with|ends_with')


@dataclass
class Textos:
    """Lo que el código nombra, con su archivo:línea."""
    nodos: dict                                             # nombre exacto de una pieza (líneas que buscan, escenas)
    materiales: dict                                        # nombre exacto de un material
    nodos_patrones: list = field(default_factory=list)      # (regex, texto, archivo:línea)
    prefijos: list = field(default_factory=list)            # (prefijo de begins_with, archivo:línea)
    nodos_listas: dict = field(default_factory=dict)        # nombres sueltos de src/world, work y people (listas, return)


def _letras(t: str) -> int:
    return sum(ch.isalpha() for ch in t)


def _patron(t: str):
    """El patrón de un texto que busca piezas, o None si es un nombre a secas.

    `Lleno_%d` → Lleno_ y un número; `Nivel_*` → comodín; `Etapa_` → prefijo. Lo fijo tiene que tener
    al menos 3 letras (un "%s" o un "*" sueltos no valen).
    """
    if "*" in t or "?" in t:
        if _letras(t) < 3:
            return None
        return re.compile(fnmatch.translate(t))
    partes = _FORMATO.split(t)
    if len(partes) > 1:
        if _letras("".join(partes[0::2])) < 3:
            return None
        rx = "".join(re.escape(p) if i % 2 == 0 else
                     (r"\d+" if p[-1] in "dixX" else r"[\d.]+" if p[-1] == "f" else ".+")
                     for i, p in enumerate(partes))
        return re.compile("^" + rx + "$")
    if len(t) >= 3 and t.endswith("_") and _IDENT.match(t):
        return re.compile("^" + re.escape(t))
    return None


def patrones_de(textos: dict) -> list:
    return [(rx, t, d) for t, d in textos.items() if (rx := _patron(t))]


def textos_del_codigo(raiz: str = RAIZ) -> Textos:
    """Los textos entre comillas de src/ que nombran piezas o materiales de un modelo.

    - Piezas exactas: los textos de las líneas que buscan un nodo (find_child, get_node, NodePath…), los
      de las escenas (.tscn), con cada tramo de una ruta, y los textos con forma de nombre de los .gd de
      src/world, src/work y src/people (las listas y los return que después se buscan).
    - Patrones de piezas: los de las líneas que buscan (`Lleno_%d`, `Nivel_*`, `Etapa_`).
    - Prefijos: los begins_with("X") (por conteo, para piezas y materiales).
    - Materiales: los textos de los archivos que leen el nombre de un material (`resource_name`).
    Un texto de la interfaz que se llame igual que una pieza no la vuelve intocable.
    """
    nodos, listas, mats, patrones, prefijos = {}, {}, {}, {}, {}
    for base, _, archivos in os.walk(os.path.join(raiz, "src")):
        for a in sorted(archivos):
            if not a.endswith((".gd", ".tscn", ".tres")):
                continue
            ruta = os.path.join(base, a)
            rel = os.path.relpath(ruta, raiz).replace(os.sep, "/")
            try:
                texto = _texto(ruta)
            except (UnicodeDecodeError, OSError):
                continue
            lee_mats = "resource_name" in texto
            escena = a.endswith((".tscn", ".tres"))
            zona = a.endswith(".gd") and rel.startswith(CARPETAS_MODELO)
            for k, linea in enumerate(texto.splitlines(), 1):
                donde = f"{rel}:{k}"
                for x in _EMPIEZA.findall(linea):
                    if _IDENT.match(x):
                        prefijos.setdefault(x, donde)
                encontrados = _TEXTO.findall(linea)
                if not encontrados:
                    continue
                busca = escena or bool(_BUSCA_NODO.search(linea))
                for t in encontrados:
                    if busca and t not in patrones:
                        rx = _patron(t)
                        if rx:
                            patrones[t] = (rx, t, donde)
                    for parte in dict.fromkeys([t] + t.split("/")):
                        if not parte:
                            continue
                        if busca:
                            nodos.setdefault(parte, donde)
                        elif zona and _IDENT.match(parte) and _letras(parte) >= 3:
                            listas.setdefault(parte, donde)
                        if lee_mats:
                            mats.setdefault(parte, donde)
    return Textos(nodos, mats, list(patrones.values()), list(prefijos.items()), listas)


def lo_nombra(nombre: str, exactos: dict, patrones: list | None = None) -> str | None:
    """¿El código nombra esta pieza? Exacto o por patrón. Devuelve archivo:línea o None.

    Sin `patrones`, los saca de los mismos textos (`Lleno_%d`, `Nivel_*`, `Etapa_`).
    """
    if nombre in exactos:
        return exactos[nombre]
    for rx, _, donde in (patrones_de(exactos) if patrones is None else patrones):
        if rx.match(nombre):
            return donde
    return None


def pieza_nombrada(nombre: str, textos: Textos, tronco: str = "") -> str | None:
    """¿El código nombra esta pieza del modelo? Las líneas que buscan, los patrones y, de los nombres
    sueltos (listas, return), todos menos el del propio archivo: la pieza raíz se llama como el .glb
    (`almacen`, `armazon_choza`) y el juego carga el modelo por su ruta, no la busca por ese nombre."""
    donde = lo_nombra(nombre, textos.nodos, textos.nodos_patrones)
    if donde:
        return donde
    if nombre != tronco and nombre in textos.nodos_listas:
        return textos.nodos_listas[nombre]
    return None


def papeles(raiz: str = RAIZ):
    """Las palabras de BoneBake.role_of (qué materiales se tiñen como piel, pelo o ropa)."""
    ruta = os.path.join(raiz, "src", "people", "bone_bake.gd")
    try:
        texto = _texto(ruta)
        cuerpo = texto.split("static func role_of", 1)[1].split("\nstatic func", 1)[0]
    except (OSError, IndexError):
        return None
    pal = []
    for x, rol in re.findall(r'if "([^"]+)" in n: return ROLE_(\w+)', cuerpo):
        pal.append((rol, [x]))
    for lista, rol in re.findall(r'for k in \[([^\]]+)\]:\s*\n\s*if k in n: return ROLE_(\w+)', cuerpo):
        pal.append((rol, re.findall(r'"([^"]+)"', lista)))
    return pal or None


def papel_de(nombre: str, pal) -> str | None:
    n = nombre.lower()
    for rol, palabras in pal:
        if any(p in n for p in palabras):
            return rol
    return None


# ───────────────────────── comparar ─────────────────────────

_PAPEL = {"SKIN": "piel", "HAIR": "pelo", "CLOTHES": "ropa"}


def _lista(nombres, tope=8):
    nombres = sorted(nombres)
    extra = f" y {len(nombres) - tope} más" if len(nombres) > tope else ""
    return ", ".join(nombres[:tope]) + extra


def comparar(base: Modelo, nuevo: Modelo, textos: Textos, pal, tope: float = TOPE_TRIANGULOS) -> list:
    r = []
    con_huesos = bool(base.huesos)
    tronco = os.path.splitext(os.path.basename(nuevo.ruta))[0]

    def nombrada(n):
        return pieza_nombrada(n, textos, tronco)

    # Piezas con nombre (los huesos van aparte).
    faltan = (base.nodos - nuevo.nodos) - base.huesos
    leidas = {n: nombrada(n) for n in faltan}
    for n in sorted(x for x in faltan if leidas[x]):
        r.append((FALLA, f"se perdió la pieza «{n}», que el código busca ({leidas[n]})"))
    sueltas = [x for x in faltan if not leidas[x]]
    if sueltas:
        r.append((AVISO, f"{len(sueltas)} piezas del modelo viejo ya no están (el código no las nombra): {_lista(sueltas)}"))

    # Lo que el código busca por el principio del nombre (begins_with): que quede alguna.
    for pre, donde in textos.prefijos:
        if any(x.startswith(pre) for x in base.nodos) and not any(x.startswith(pre) for x in nuevo.nodos):
            r.append((FALLA, f"ya no queda ninguna pieza que empiece con «{pre}»: el código las busca así ({donde})"))
        if any(x.startswith(pre) for x in base.materiales) and not any(x.startswith(pre) for x in nuevo.materiales):
            r.append((FALLA, f"ya no queda ningún material que empiece con «{pre}»: el código los busca así ({donde})"))

    # Las piezas que el código nombra y siguen estando: que no queden vacías ni se corra su origen.
    for n in sorted((base.nodos & nuevo.nodos) - base.huesos - nuevo.huesos):
        donde = nombrada(n)
        b, nw = base.piezas.get(n), nuevo.piezas.get(n)
        if not donde or not b or not nw:
            continue
        if b[1] > 0 and nw[1] == 0:
            r.append((FALLA, f"la pieza «{n}» quedó vacía (tenía {b[1]} triángulos): el código la prende y la apaga ({donde})"))
        corrido = math.dist(b[0], nw[0])
        if corrido > PIVOTE_M:
            r.append((FALLA, f"el origen de la pieza «{n}» se movió {corrido:.2f} m: el código la busca ({donde}) y "
                             f"algunas las gira o las mueve sobre su origen (la rueda, la campana, las hojas del portón)"))

    # Materiales.
    mats_leidos = {n: lo_nombra(n, textos.materiales, []) for n in base.materiales - nuevo.materiales}
    for n in sorted(x for x in mats_leidos if mats_leidos[x]):
        r.append((FALLA, f"se perdió el material «{n}», que el código busca por nombre ({mats_leidos[n]})"))
    if pal is None:
        r.append((AVISO, "no pude leer BoneBake.role_of: no se revisó qué materiales se tiñen"))
    else:
        roles_b = {papel_de(x, pal) for x in base.materiales} - {None}
        roles_n = {papel_de(x, pal) for x in nuevo.materiales} - {None}
        for rol in sorted(roles_b - roles_n):
            r.append((FALLA, f"ya no hay ningún material de {_PAPEL.get(rol, rol)}: el juego no puede teñirlo por persona "
                             f"(BoneBake.role_of busca esas palabras en el nombre)"))
        for x in sorted(nuevo.materiales - base.materiales):
            rol = papel_de(x, pal)
            if rol and (base.huesos or nuevo.huesos):
                r.append((AVISO, f"el material nuevo «{x}» se va a teñir como {_PAPEL.get(rol, rol)} (por su nombre)"))
    otros = [x for x in mats_leidos if not mats_leidos[x]]
    if otros:
        r.append((AVISO, f"materiales que ya no están (el código no los nombra): {_lista(otros)}"))

    # Huesos: ninguno se pierde ni cambia de padre o de largo.
    for n in sorted(base.huesos - nuevo.huesos):
        r.append((FALLA, f"se perdió el hueso «{n}»: las animaciones y las armas lo buscan por nombre"))
    if nuevo.huesos - base.huesos:
        r.append((AVISO, f"huesos nuevos: {_lista(nuevo.huesos - base.huesos)}"))
    for n in sorted(base.huesos & nuevo.huesos):
        bp, bl, bg = base.huesos_info.get(n, ("", 0.0, None))
        np_, nl, ng = nuevo.huesos_info.get(n, ("", 0.0, None))
        if bp != np_:
            r.append((FALLA, f"el hueso «{n}» cambió de padre: «{bp or '(ninguno)'}» → «{np_ or '(ninguno)'}»"))
        if bl > 1e-6 and abs(nl - bl) / bl > HUESO_LARGO:
            r.append((FALLA, f"el hueso «{n}» cambió de largo en reposo: {bl:.4g} → {nl:.4g} "
                             f"({(nl - bl) * 100.0 / bl:+.0f} %; el arco, las armas y las piernas usan el reposo)"))
        if bg and ng and _angulo(bg, ng) > HUESO_GIRO:
            r.append((AVISO, f"el hueso «{n}» giró {_angulo(bg, ng):.0f}° en reposo"))

    # La piel de la gente (BoneBake: la primera malla y el primer hueso de cada vértice).
    if base.mallas_con_piel == 1 and nuevo.mallas_con_piel > 1:
        r.append((FALLA, f"{nuevo.mallas_con_piel} mallas con huesos: el horneado de la gente (BoneBake) toma solo la "
                         f"primera; todo tiene que ir en UNA malla"))
    if nuevo.piel_partida > base.piel_partida:
        # Si el viejo ya repartía pesos (los animales, que no se hornean), solo se avisa que empeoró.
        nivel = FALLA if base.vertices_con_piel and base.piel_partida == 0 else AVISO
        r.append((nivel, f"{nuevo.piel_partida} vértices no van enteros al primer hueso de su lista (JOINTS_0[0]) "
                         f"(en {_lista(nuevo.piel_partida_en)}); la gente se dibuja horneada (BoneBake), que usa solo "
                         f"ese hueso: cada vértice tiene que ir al 100 % a UN hueso"))
    if nuevo.sin_peso > base.sin_peso:
        nivel = FALLA if base.vertices_con_piel and base.sin_peso == 0 else AVISO
        r.append((nivel, f"{nuevo.sin_peso} vértices no tienen peso en ningún hueso: no se mueven con la animación"))
    if base.huesos and not base.sin_piel and nuevo.sin_piel:
        r.append((FALLA, f"piezas sin huesos en un modelo animado ({_lista(nuevo.sin_piel)}): no se mueven con la animación"))

    # Animaciones.
    for n in sorted(set(base.animaciones) - set(nuevo.animaciones)):
        r.append((FALLA, f"se perdió la animación «{n}»"))
    for n in sorted(set(base.animaciones) & set(nuevo.animaciones)):
        a, b = base.animaciones[n], nuevo.animaciones[n]
        if a > 0 and abs(b - a) / a > DURACION_CAMBIA:
            r.append((AVISO, f"la animación «{n}» pasó de {a:.2f} s a {b:.2f} s"))

    # Tamaño y origen (con huesos, la planta depende de la pose de reposo: aviso).
    planta = AVISO if con_huesos else FALLA
    if base.caja and nuevo.caja:
        (bx0, by0, bz0), (bx1, by1, bz1) = base.caja
        (nx0, ny0, nz0), (nx1, ny1, nz1) = nuevo.caja
        if abs(ny0 - by0) > PISO_M:
            r.append((FALLA, f"el piso se movió {ny0 - by0:+.2f} m (de {by0:.2f} a {ny0:.2f}): va a flotar o hundirse"))
        dc = math.hypot((nx0 + nx1 - bx0 - bx1) / 2, (nz0 + nz1 - bz0 - bz1) / 2)
        if dc > CENTRO_M:
            r.append((planta, f"el centro de la planta se corrió {dc:.2f} m: el origen tiene que quedar donde estaba"))
        for eje, b, n in (("X", bx1 - bx0, nx1 - nx0), ("Z", bz1 - bz0, nz1 - nz0)):
            if n > b * (1 + PLANTA_CRECE) + 0.05:
                r.append((planta, f"la planta creció en {eje}: de {b:.2f} m a {n:.2f} m (pisa la huella que fija el código)"))
            elif b > 0 and n < b * (1 - PLANTA_ACHICA):
                r.append((AVISO, f"la planta se achicó en {eje}: de {b:.2f} m a {n:.2f} m"))
        ab, an = by1 - by0, ny1 - ny0
        if ab > 0 and abs(an - ab) / ab > ALTO_CAMBIA:
            r.append((AVISO, f"la altura pasó de {ab:.2f} m a {an:.2f} m"))
    elif base.caja and not nuevo.caja:
        r.append((FALLA, "el modelo nuevo no tiene geometría"))

    # Triángulos.
    if base.triangulos:
        sube = (nuevo.triangulos - base.triangulos) * 100.0 / base.triangulos
        if sube > tope:
            r.append((FALLA, f"los triángulos subieron {sube:.0f} % ({base.triangulos} → {nuevo.triangulos}); "
                             f"el tope es {tope:.0f} %: hace falta el permiso del usuario"))

    # Estilo: colores lisos por material.
    if nuevo.imagenes > base.imagenes:
        r.append((AVISO, f"texturas: {base.imagenes} → {nuevo.imagenes} ({nuevo.bytes_imagenes // 1024} KB); "
                         f"el estilo es de colores lisos, facetado"))
    if nuevo.colores > base.colores:
        r.append((AVISO, f"colores por vértice (COLOR_0) en {nuevo.colores} partes: el juego toma el color del "
                         f"material, así que esos colores se pierden"))
    return r


def resumen(m: Modelo) -> str:
    caja = ""
    if m.caja:
        (x0, y0, z0), (x1, y1, z1) = m.caja
        caja = f", planta {x1 - x0:.2f}×{z1 - z0:.2f} m, alto {y1 - y0:.2f} m, piso {y0:+.2f}"
    return (f"{m.triangulos} triángulos{caja}, {len(m.materiales)} materiales, {len(m.huesos)} huesos, "
            f"{len(m.animaciones)} animaciones, {m.bytes_archivo // 1024} KB")


# ───────────────────────── git y la línea de comandos ─────────────────────────

def _git(*args):
    """Corre git en la raíz; None si git no está."""
    try:
        return subprocess.run(["git", *args], cwd=RAIZ, capture_output=True)
    except (FileNotFoundError, OSError):
        return None


def _git_ok(*args) -> bytes | None:
    r = _git(*args)
    return r.stdout if r is not None and r.returncode == 0 else None


def ref_valida(ref: str) -> bool:
    return _git_ok("rev-parse", "--verify", "--quiet", ref + "^{commit}") is not None


def parado_en(ref: str) -> bool:
    """¿HEAD es el mismo commit que la base? (entonces lo commiteado no se ve)."""
    a = _git_ok("rev-parse", "HEAD")
    b = _git_ok("rev-parse", ref + "^{commit}")
    return a is not None and a == b


def cambiados(ref: str) -> list | None:
    """Los .glb que difieren de la base (y los nuevos sin seguir); None si git falló."""
    dif = _git_ok("diff", "-z", "--name-only", ref, "--", "*.glb")
    nuevos = _git_ok("ls-files", "-z", "--others", "--exclude-standard", "--", "*.glb")
    if dif is None or nuevos is None:
        return None
    nombres = [x for x in (dif + nuevos).decode("utf-8", "replace").split("\0") if x]
    return sorted(set(nombres))


def base_en_git(ref: str, rel: str):
    """("hay", bytes) | ("nuevo", None) si no estaba en la base | ("error", None) si git no pudo leerla."""
    r = _git("cat-file", "-e", f"{ref}:{rel}")
    if r is None:
        return "error", None
    if r.returncode != 0:
        return "nuevo", None
    datos = _git_ok("show", f"{ref}:{rel}")
    return ("hay", datos) if datos is not None else ("error", None)


def relativa(ruta: str) -> str | None:
    """La ruta dentro del repo (con /), o None si queda afuera."""
    absoluta = os.path.abspath(ruta)
    try:
        rel = os.path.relpath(absoluta, RAIZ)
    except ValueError:   # Windows: otra unidad
        return None
    if rel == ".." or rel.startswith(".." + os.sep) or os.path.isabs(rel):
        return None
    return rel.replace(os.sep, "/")


def revisar(ruta: str, estado: str, base_datos: bytes | None, base_nombre: str, textos, pal, tope) -> int:
    rel = relativa(ruta) or os.path.abspath(ruta)
    print(f"\n== {rel}")
    if not os.path.exists(ruta):
        print(f"  {FALLA}: el archivo ya no existe (el juego lo carga si estaba en {base_nombre})")
        return 1
    try:
        nuevo = leer(_bytes(ruta), rel)
    except (ValueError, KeyError, IndexError, struct.error) as e:
        print(f"  {FALLA}: no se pudo leer: {e}")
        return 1
    print(f"  ahora: {resumen(nuevo)}")
    if estado == "afuera":
        print(f"  {FALLA}: está fuera del repo, no hay contra qué compararlo: pasá --base <el .glb viejo>")
        return 1
    if estado == "error":
        print(f"  {FALLA}: git no pudo leer la versión de {base_nombre}: no se comparó")
        return 1
    if estado == "nuevo":
        print(f"  {AVISO}: archivo nuevo, sin base en {base_nombre}: el juego no lo usa hasta que se conecte en el código")
        return 0
    try:
        base = leer(base_datos, base_nombre)
    except (ValueError, KeyError, IndexError, struct.error) as e:
        print(f"  {FALLA}: no se pudo leer la base ({e}): no se comparó")
        return 1
    print(f"  antes: {resumen(base)}")
    if base.triangulos:
        print(f"  triángulos: {base.triangulos} → {nuevo.triangulos} "
              f"({(nuevo.triangulos - base.triangulos) * 100.0 / base.triangulos:+.0f} %)")
    hallazgos = comparar(base, nuevo, textos, pal, tope)
    for nivel, texto in sorted(hallazgos, key=lambda h: h[0] != FALLA):
        print(f"  {nivel}: {texto}")
    fallas = sum(1 for h in hallazgos if h[0] == FALLA)
    print(f"  → {fallas} fallas, {len(hallazgos) - fallas} avisos" if hallazgos else "  → cumple el contrato")
    return 1 if fallas else 0


def main(argv=None) -> int:
    try:   # Windows: con la salida a un archivo o a otro programa, cp1252 no tiene «→»
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except (AttributeError, ValueError, OSError):
        pass
    ap = argparse.ArgumentParser(description="El contrato de los modelos .glb (lo que el juego lee de ellos).")
    ap.add_argument("modelos", nargs="*", help="los .glb a revisar")
    ap.add_argument("--cambiados", action="store_true", help="todos los .glb que difieren de la rama base")
    ap.add_argument("--ref", default="reinicio", help="rama o commit contra el que se compara (reinicio)")
    ap.add_argument("--base", help="comparar contra este archivo en vez de la rama (un solo modelo)")
    ap.add_argument("--tope-triangulos", type=float, default=TOPE_TRIANGULOS,
                    help="%% que pueden subir los triángulos (subirlo solo con permiso del usuario)")
    a = ap.parse_args(argv)
    if a.base and a.cambiados:
        ap.error("--base va con un solo modelo, no con --cambiados")
    if not a.base:
        if not ref_valida(a.ref):
            print(f"{FALLA}: git no encuentra «{a.ref}» (¿falta la rama? probá --ref origin/{a.ref} o un commit): "
                  f"no se comparó nada")
            return 2
        if parado_en(a.ref):
            print(f"{AVISO}: estás parado en la base ({a.ref}): solo se comparan los cambios sin commitear; "
                  f"para lo commiteado usá --ref <commit anterior>")
    rutas = list(a.modelos)
    if a.cambiados:
        lista = cambiados(a.ref)
        if lista is None:
            print(f"{FALLA}: git no pudo listar los .glb cambiados contra «{a.ref}»: no se comparó nada")
            return 2
        rutas += [os.path.join(RAIZ, p) for p in lista]
    if not rutas:
        print("Nada que revisar (no hay .glb cambiados ni se pasó ninguno).")
        return 0
    if a.base and len(rutas) != 1:
        ap.error("--base va con un solo modelo")
    textos = textos_del_codigo()
    pal = papeles()
    malos = 0
    for ruta in rutas:
        if a.base:
            estado, base_datos, base_nombre = "hay", _bytes(a.base), a.base
        else:
            rel = relativa(ruta)
            base_nombre = a.ref
            if rel is None:
                estado, base_datos = "afuera", None
            else:
                estado, base_datos = base_en_git(a.ref, rel)
        malos += revisar(ruta, estado, base_datos, base_nombre, textos, pal, a.tope_triangulos)
    print(f"\n{len(rutas)} modelos, {malos} con fallas." if malos else f"\n{len(rutas)} modelos: todos cumplen el contrato.")
    return 1 if malos else 0


if __name__ == "__main__":
    sys.exit(main())
