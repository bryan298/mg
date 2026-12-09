#!/usr/bin/env python3
"""Pruebas del contrato de los modelos (tools/contrato_modelo.py).

Rompe modelos reales a propósito, de cada forma que le importa al juego, y mira que el chequeo lo
diga. Y lo contrario: que los 335 modelos de hoy, comparados contra sí mismos, no den nada (eso prueba
que el lector no se rompe con ninguno; que no haya falsas alarmas lo prueban los casos de AVISO).

    python3 tools/test_contrato_modelo.py
"""
import copy
import glob
import json
import math
import os
import struct
import sys
import tempfile
import unittest

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import contrato_modelo as c  # noqa: E402

RAIZ = c.RAIZ
SALMAR = os.path.join(RAIZ, "assets/buildings/salmar")
CARBONERA = os.path.join(SALMAR, "carbonera.glb")
PUESTO = os.path.join(SALMAR, "puesto.glb")
SALINA = os.path.join(SALMAR, "salina.glb")
PORTON = os.path.join(SALMAR, "porton.glb")
TUMBA = os.path.join(SALMAR, "tumba.glb")
CARRETILLA = os.path.join(RAIZ, "assets/props/carretilla.glb")
MATA = os.path.join(RAIZ, "assets/ground/salmar/mata_a.glb")
ALDEANO = os.path.join(RAIZ, "assets/characters/aldeano_bloques.glb")

TEXTOS = c.textos_del_codigo()
PAPELES = c.papeles()


def _escribir(ruta, datos):
    with open(ruta, "wb") as f:
        f.write(datos)


def partes(ruta):
    """El JSON (copia) y el binario de un .glb."""
    g = c._Glb(c._bytes(ruta), ruta)
    return copy.deepcopy(g.json), bytearray(g.bin)


def armar(j, binario) -> bytes:
    """Un .glb con este JSON y este binario."""
    js = json.dumps(j).encode("utf-8")
    js += b" " * (-len(js) % 4)
    bn = bytes(binario) + b"\0" * (-len(binario) % 4)
    total = 12 + 8 + len(js) + 8 + len(bn)
    return (struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js
            + struct.pack("<II", len(bn), 0x004E4942) + bn)


def revisar(ruta, j, binario, tope=c.TOPE_TRIANGULOS):
    base = c.leer(c._bytes(ruta), ruta)
    nuevo = c.leer(armar(j, binario), ruta)
    return c.comparar(base, nuevo, TEXTOS, PAPELES, tope)


def fallas(h):
    return [t for n, t in h if n == c.FALLA]


def avisos(h):
    return [t for n, t in h if n == c.AVISO]


def nodo(j, nombre):
    for i, n in enumerate(j["nodes"]):
        if n.get("name") == nombre:
            return i, n
    raise AssertionError(f"no está el nodo {nombre}")


def renombrar_nodo(j, viejo, nuevo):
    nodo(j, viejo)[1]["name"] = nuevo


def envolver(j, **trs):
    """Cuelga toda la escena de un nodo nuevo con esta traslación/escala."""
    esc = j["scenes"][j.get("scene", 0)]
    j["nodes"].append(dict(name="Envoltura", children=list(esc["nodes"]), **trs))
    esc["nodes"] = [len(j["nodes"]) - 1]


def primitiva_con_piel(j):
    return next(p for m in j["meshes"] for p in m["primitives"] if "WEIGHTS_0" in p["attributes"])


def escribir_vertice(j, b, attr, valores, v=0):
    """Escribe el vértice `v` de un atributo de la primera primitiva con piel (en su formato)."""
    a = j["accessors"][primitiva_con_piel(j)["attributes"][attr]]
    bv = j["bufferViews"][a["bufferView"]]
    fmt, tam, norma = c._COMP[a["componentType"]]
    paso = bv.get("byteStride") or tam * 4
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0) + v * paso
    if attr.startswith("WEIGHTS") and norma:
        valores = [int(round(x * norma)) for x in valores]
    struct.pack_into("<" + fmt * 4, b, off, *valores)


def leer_vertice(j, b, attr, v=0):
    a = j["accessors"][primitiva_con_piel(j)["attributes"][attr]]
    bv = j["bufferViews"][a["bufferView"]]
    fmt, tam, _ = c._COMP[a["componentType"]]
    paso = bv.get("byteStride") or tam * 4
    return struct.unpack_from("<" + fmt * 4, b, bv.get("byteOffset", 0) + a.get("byteOffset", 0) + v * paso)


class ElContrato(unittest.TestCase):
    def test_los_modelos_de_hoy_contra_si_mismos_no_dan_nada(self):
        rutas = sorted(glob.glob(os.path.join(RAIZ, "assets/**/*.glb"), recursive=True))
        self.assertGreater(len(rutas), 100)
        for r in rutas:
            d = c._bytes(r)
            self.assertEqual(c.comparar(c.leer(d, r), c.leer(d, r), TEXTOS, PAPELES), [], r)

    def test_la_gente_de_hoy_cumple_lo_del_horneado(self):
        for r in sorted(glob.glob(os.path.join(RAIZ, "assets/characters/*_bloques.glb"))):
            m = c.leer(c._bytes(r), r)
            self.assertEqual((m.piel_partida, m.sin_peso, m.mallas_con_piel, m.sin_piel), (0, 0, 1, set()), r)

    def test_sin_cambios_cumple(self):
        j, b = partes(CARBONERA)
        self.assertEqual(revisar(CARBONERA, j, b), [])

    # Piezas con nombre
    def test_perder_una_etapa_de_la_carbonera_es_falla(self):
        j, b = partes(CARBONERA)
        renombrar_nodo(j, "Etapa_cono", "Cono")
        f = fallas(revisar(CARBONERA, j, b))
        self.assertTrue(any("Etapa_cono" in t and "sites_view.gd" in t for t in f), f)

    def test_perder_la_rueda_de_la_carretilla_es_falla(self):
        j, b = partes(CARRETILLA)
        renombrar_nodo(j, "Rueda", "Rueda.001")
        self.assertTrue(any("«Rueda»" in t for t in fallas(revisar(CARRETILLA, j, b))))

    def test_los_comodines_protegen_cada_pieza(self):
        for ruta, viejo in ((PUESTO, "Nivel_comida_2"), (SALINA, "Estanque_1_Sal")):
            j, b = partes(ruta)
            renombrar_nodo(j, viejo, "Otra_cosa")
            f = fallas(revisar(ruta, j, b))
            self.assertTrue(any(f"«{viejo}»" in t for t in f), (ruta, f))

    def test_los_nombres_de_las_listas_y_los_return_tambien(self):
        for ruta, viejo in ((CARRETILLA, "Carga_lena"), (PORTON, "Hoja_izq"), (TUMBA, "Fosa")):
            j, b = partes(ruta)
            renombrar_nodo(j, viejo, "Pieza_X")
            f = fallas(revisar(ruta, j, b))
            self.assertTrue(any(f"«{viejo}»" in t for t in f), (ruta, f))

    def test_una_pieza_que_el_codigo_no_nombra_es_solo_aviso(self):
        j, b = partes(CARBONERA)
        base = c.leer(c._bytes(CARBONERA), CARBONERA)
        libre = next(n for n in sorted(base.nodos) if not c.pieza_nombrada(n, TEXTOS, "carbonera"))
        renombrar_nodo(j, libre, libre + "_otra")
        h = revisar(CARBONERA, j, b)
        self.assertEqual(fallas(h), [], libre)
        self.assertTrue(any(libre in t for t in avisos(h)), h)

    def test_la_pieza_raiz_que_se_llama_como_el_archivo_no_esta_protegida(self):
        j, b = partes(PORTON)
        renombrar_nodo(j, "porton", "Porton_tablas")
        self.assertEqual(fallas(revisar(PORTON, j, b)), [])

    def test_una_pieza_vacia_es_falla(self):
        j, b = partes(CARBONERA)
        _, n = nodo(j, "Etapa_cono")
        n.pop("mesh", None)
        n.pop("children", None)
        f = fallas(revisar(CARBONERA, j, b))
        self.assertTrue(any("«Etapa_cono» quedó vacía" in t for t in f), f)

    def test_correr_el_origen_de_la_rueda_es_falla(self):
        j, b = partes(CARRETILLA)
        _, n = nodo(j, "Rueda")
        t = n.get("translation", [0.0, 0.0, 0.0])
        n["translation"] = [t[0] + 0.3, t[1], t[2]]
        f = fallas(revisar(CARRETILLA, j, b))
        self.assertTrue(any("origen de la pieza «Rueda»" in t for t in f), f)

    # Materiales y el teñido de la gente
    def test_sin_material_de_pelo_no_se_puede_tenir(self):
        j, b = partes(ALDEANO)
        for m in j["materials"]:
            if c.papel_de(m["name"], PAPELES) == "HAIR":
                m["name"] = "Material_" + m["name"][::-1]
        f = fallas(revisar(ALDEANO, j, b))
        self.assertTrue(any("material de pelo" in t for t in f), f)

    def test_un_material_nuevo_con_nombre_de_ropa_avisa(self):
        j, b = partes(ALDEANO)
        for m in j["materials"]:
            if m["name"] == "Cinturon":
                m["name"] = "camisa_cuero"
        h = revisar(ALDEANO, j, b)
        self.assertTrue(any("camisa_cuero" in t and "ropa" in t for t in avisos(h)), h)

    def test_sin_ningun_material_hojas_el_arbol_pierde_el_viento(self):
        j, b = partes(MATA)
        for m in j["materials"]:
            if m["name"].startswith("Hojas"):
                m["name"] = "Follaje" + m["name"][5:]
        f = fallas(revisar(MATA, j, b))
        self.assertTrue(any("empiece con «Hojas»" in t for t in f), f)

    # Huesos, la piel y las animaciones
    def test_perder_un_hueso_es_falla(self):
        j, b = partes(ALDEANO)
        renombrar_nodo(j, "mixamorigRightHand", "ManoDerecha")
        self.assertTrue(any("mixamorigRightHand" in t for t in fallas(revisar(ALDEANO, j, b))))

    def test_un_hueso_mas_largo_es_falla(self):
        j, b = partes(ALDEANO)
        _, n = nodo(j, "mixamorigLeftForeArm")
        n["translation"] = [x * 1.3 for x in n["translation"]]
        f = fallas(revisar(ALDEANO, j, b))
        self.assertTrue(any("«mixamorigLeftForeArm» cambió de largo" in t for t in f), f)

    def test_un_hueso_con_otro_padre_es_falla(self):
        j, b = partes(ALDEANO)
        mano, _ = nodo(j, "mixamorigLeftHand")
        _, izq = nodo(j, "mixamorigLeftForeArm")
        _, der = nodo(j, "mixamorigRightForeArm")
        izq["children"] = [x for x in izq.get("children", []) if x != mano]
        der["children"] = der.get("children", []) + [mano]
        f = fallas(revisar(ALDEANO, j, b))
        self.assertTrue(any("«mixamorigLeftHand» cambió de padre" in t for t in f), f)

    def test_repartir_el_peso_entre_dos_huesos_es_falla(self):
        j, b = partes(ALDEANO)
        j0 = leer_vertice(j, b, "JOINTS_0")[0]
        escribir_vertice(j, b, "JOINTS_0", [j0, (j0 + 1) % len(j["skins"][0]["joints"]), 0, 0])
        escribir_vertice(j, b, "WEIGHTS_0", [0.5, 0.5, 0.0, 0.0])
        f = fallas(revisar(ALDEANO, j, b))
        self.assertTrue(any("UN hueso" in t for t in f), f)

    def test_el_peso_en_el_segundo_lugar_es_falla(self):
        j, b = partes(ALDEANO)
        j0 = leer_vertice(j, b, "JOINTS_0")[0]
        escribir_vertice(j, b, "JOINTS_0", [j0, (j0 + 1) % len(j["skins"][0]["joints"]), 0, 0])
        escribir_vertice(j, b, "WEIGHTS_0", [0.0, 1.0, 0.0, 0.0])
        f = fallas(revisar(ALDEANO, j, b))
        self.assertTrue(any("primer hueso" in t for t in f), f)

    def test_un_vertice_sin_peso_es_falla(self):
        j, b = partes(ALDEANO)
        escribir_vertice(j, b, "WEIGHTS_0", [0.0, 0.0, 0.0, 0.0])
        f = fallas(revisar(ALDEANO, j, b))
        self.assertTrue(any("no tienen peso" in t for t in f), f)

    def test_una_segunda_malla_con_piel_es_falla(self):
        j, b = partes(ALDEANO)
        i, n = next((i, n) for i, n in enumerate(j["nodes"]) if "skin" in n)
        otra = dict(copy.deepcopy(n), name="ropa_aparte")
        j["nodes"].append(otra)
        j["scenes"][j.get("scene", 0)]["nodes"].append(len(j["nodes"]) - 1)
        f = fallas(revisar(ALDEANO, j, b, tope=1000))
        self.assertTrue(any("mallas con huesos" in t for t in f), f)

    def test_perder_una_animacion_es_falla(self):
        j, b = partes(ALDEANO)
        j["animations"] = [a for a in j["animations"] if a.get("name") != "cavar"]
        self.assertTrue(any("«cavar»" in t for t in fallas(revisar(ALDEANO, j, b))))

    def test_colores_por_vertice_avisan(self):
        j, b = partes(ALDEANO)
        p = primitiva_con_piel(j)
        p["attributes"]["COLOR_0"] = p["attributes"]["NORMAL"]
        h = revisar(ALDEANO, j, b)
        self.assertEqual(fallas(h), [])
        self.assertTrue(any("COLOR_0" in t for t in avisos(h)), h)

    def test_a_la_gente_la_planta_mas_ancha_solo_le_avisa(self):
        j, b = partes(ALDEANO)
        envolver(j, scale=[1.3, 1.0, 1.3])
        h = revisar(ALDEANO, j, b)
        self.assertEqual(fallas(h), [])
        self.assertTrue(any("planta creció" in t for t in avisos(h)), h)

    # Tamaño, origen y triángulos
    def test_levantarlo_es_falla_de_piso(self):
        j, b = partes(CARBONERA)
        envolver(j, translation=[0.0, 0.5, 0.0])
        self.assertTrue(any("piso" in t for t in fallas(revisar(CARBONERA, j, b))))

    def test_correrlo_es_falla_de_centro(self):
        j, b = partes(CARBONERA)
        envolver(j, translation=[0.6, 0.0, 0.0])
        self.assertTrue(any("centro" in t for t in fallas(revisar(CARBONERA, j, b))))

    def test_agrandarlo_pisa_la_huella(self):
        j, b = partes(CARBONERA)
        envolver(j, scale=[1.3, 1.0, 1.3])
        f = fallas(revisar(CARBONERA, j, b))
        self.assertTrue(any("planta creció en X" in t for t in f), f)
        self.assertTrue(any("planta creció en Z" in t for t in f), f)

    def test_el_doble_de_triangulos_pide_permiso_y_con_tope_mayor_pasa(self):
        j, b = partes(CARBONERA)
        esc = j["scenes"][j.get("scene", 0)]
        copias = []
        for i in list(esc["nodes"]):
            copias.append(len(j["nodes"]))
            otra = dict(copy.deepcopy(j["nodes"][i]), name=f"copia_{i}")
            otra.pop("children", None)   # un nodo solo puede tener un padre
            j["nodes"].append(otra)
        esc["nodes"] += copias
        base = c.leer(c._bytes(CARBONERA), CARBONERA)
        nuevo = c.leer(armar(j, b), CARBONERA)
        sube = (nuevo.triangulos - base.triangulos) * 100.0 / base.triangulos
        self.assertGreater(sube, c.TOPE_TRIANGULOS, "la prueba tiene que subir más del tope")
        self.assertTrue(any("permiso" in t for t in fallas(revisar(CARBONERA, j, b))))
        self.assertFalse(any("permiso" in t for t in fallas(revisar(CARBONERA, j, b, tope=sube + 1))))


class ElLector(unittest.TestCase):
    def test_vertices_intercalados_y_un_nodo_girado(self):
        """POSITION y NORMAL intercalados (stride 24), sin índices; el nodo girado 90° en Y y trasladado."""
        pos = [(0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 0.0, 2.0)]
        datos = bytearray()
        for p in pos:
            datos += struct.pack("<3f", *p) + struct.pack("<3f", 0.0, 1.0, 0.0)
        s = math.sin(math.radians(45))
        j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
             "nodes": [{"name": "Tri", "mesh": 0, "rotation": [0.0, s, 0.0, s], "translation": [10.0, 0.0, 5.0]}],
             "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1}}]}],
             "buffers": [{"byteLength": len(datos)}],
             "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(datos), "byteStride": 24}],
             "accessors": [
                 {"bufferView": 0, "byteOffset": 0, "componentType": 5126, "count": 3, "type": "VEC3",
                  "min": [0.0, 0.0, 0.0], "max": [1.0, 0.0, 2.0]},
                 {"bufferView": 0, "byteOffset": 12, "componentType": 5126, "count": 3, "type": "VEC3"}]}
        m = c.leer(armar(j, datos), "tri.glb")
        self.assertEqual(m.triangulos, 1)
        (x0, y0, z0), (x1, y1, z1) = m.caja
        for got, want in zip((x0, y0, z0, x1, y1, z1), (10.0, 0.0, 4.0, 12.0, 0.0, 5.0)):
            self.assertAlmostEqual(got, want, places=5)
        self.assertEqual(m.piezas["Tri"][1], 1)
        for got, want in zip(m.piezas["Tri"][0], (10.0, 0.0, 5.0)):
            self.assertAlmostEqual(got, want, places=5)


class LoQueNombraElCodigo(unittest.TestCase):
    def test_patrones_comodines_y_prefijos(self):
        self.assertEqual(c.lo_nombra("Lleno_12", {"Lleno_%d": "a.gd:1"}), "a.gd:1")
        self.assertEqual(c.lo_nombra("Etapa_cono", {"Etapa_": "b.gd:2"}), "b.gd:2")
        self.assertEqual(c.lo_nombra("Nivel_agua_3", {"Nivel_*": "f.gd:6"}), "f.gd:6")
        self.assertEqual(c.lo_nombra("Andamio_escalera", {"Andamio*": "g.gd:7"}), "g.gd:7")
        self.assertIsNone(c.lo_nombra("Cube.001", {"*": "h.gd:8"}))              # un comodín suelto no vale
        self.assertIsNone(c.lo_nombra("Cube.001", {"%s%d": "c.gd:3"}))           # sin letras fijas no vale
        self.assertIsNone(c.lo_nombra("Cube.001", {"Mejorar a %s: más camas": "d.gd:4"}))
        self.assertIsNone(c.lo_nombra("m_algo", {"m_": "e.gd:5"}))               # prefijo demasiado corto

    def test_el_codigo_de_hoy_nombra_las_piezas_conocidas(self):
        for n in ["Etapa_vacia", "Lleno_3", "Tapada", "Rueda", "Carga_madera", "Carga_lena", "Nivel_lena_1",
                  "Estanque_2_Agua", "Capa_03", "Andamio", "Hoja_der", "Fosa", "Campana", "Soga"]:
            self.assertIsNotNone(c.pieza_nombrada(n, TEXTOS), n)
        self.assertIsNotNone(c.lo_nombra("pelo", TEXTOS.materiales, []))
        self.assertIn("Hojas", [p for p, _ in TEXTOS.prefijos])

    def test_lee_las_palabras_de_role_of(self):
        self.assertIsNotNone(PAPELES)
        self.assertEqual(c.papel_de("piel_morena", PAPELES), "SKIN")
        self.assertEqual(c.papel_de("Barba_gris", PAPELES), "HAIR")
        self.assertEqual(c.papel_de("vestido_largo", PAPELES), "CLOTHES")
        self.assertIsNone(c.papel_de("Madera", PAPELES))


class LaLineaDeComandos(unittest.TestCase):
    def test_sale_con_1_si_hay_falla_y_con_0_si_no(self):
        with tempfile.TemporaryDirectory() as tmp:
            j, b = partes(CARBONERA)
            renombrar_nodo(j, "Etapa_vacia", "Vacia")
            roto = os.path.join(tmp, "roto.glb")
            _escribir(roto, armar(j, b))
            self.assertEqual(c.main([roto, "--base", CARBONERA]), 1)
            self.assertEqual(c.main([CARBONERA, "--base", CARBONERA]), 0)

    def test_un_archivo_que_no_es_glb_es_falla(self):
        with tempfile.TemporaryDirectory() as tmp:
            malo = os.path.join(tmp, "malo.glb")
            _escribir(malo, b"esto no es un glb")
            self.assertEqual(c.main([malo, "--base", CARBONERA]), 1)

    def test_una_rama_que_no_existe_no_deja_pasar_nada(self):
        self.assertEqual(c.main([CARBONERA, "--ref", "rama_que_no_existe_zz"]), 2)
        self.assertEqual(c.main(["--cambiados", "--ref", "rama_que_no_existe_zz"]), 2)

    def test_fuera_del_repo_sin_base_es_falla(self):
        with tempfile.TemporaryDirectory() as tmp:
            afuera = os.path.join(tmp, "carbonera.glb")
            _escribir(afuera, c._bytes(CARBONERA))
            self.assertEqual(c.main([afuera]), 1)

    def test_contra_git_el_modelo_de_hoy_cumple(self):
        self.assertEqual(c.main([CARBONERA]), 0)


if __name__ == "__main__":
    unittest.main(verbosity=1)
