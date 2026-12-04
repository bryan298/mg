# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la leña partida (paso 11a), según la referencia del usuario
#  (docs/referencias/fase11/lena_11a.jpg, paneles 1 y 2)
# ═══════════════════════════════════════════════════════════════════════════
#  Módulo que comparten salmar_obras.py (la leñera) y salmar_campamento.py (la pila de leña):
#  cada leño es una CUÑA, un cuarto de tronco partido a lo largo: la corteza en la parte curva,
#  las dos caras partidas en madera clara y las puntas cortadas más claras todavía. Visto de
#  frente, una estiba muestra las puntas desparejas con su corteza, como en la referencia (las
#  cajas con tapas cuadradas de antes se leían como cajones).
#  `M(nombre)` es el que devuelve el material en el script que lo usa; acá se piden
#  "Corteza", "Corteza_Osc", "Lena_Cara" (la cara partida) y "Lena_Corte" (las puntas).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math

def wedge(M, center, yaw, length, r, roll, rnd, name="Lena", ang=None):
    """Una cuña de leña acostada: su largo va según `yaw` (0 = a lo largo de Y), `roll` gira
    la cuña sobre su largo (con roll = π/2 − ang/2 la corteza queda arriba), `center` es el
    medio de la pieza (z = la altura de su centro). `ang`: lo abierta que es (π = medio tronco)."""
    if ang is None: ang = rnd.uniform(1.25, 1.75)     # un cuarto de tronco, más o menos (70°–100°)
    arc = [roll + ang * t for t in (0.0, 0.34, 0.67, 1.0)]
    sec = [(0.0, 0.0)] + [(r * math.cos(a), r * math.sin(a)) for a in arc]
    cu = sum(p[0] for p in sec) / len(sec)
    cv = sum(p[1] for p in sec) / len(sec)
    sec = [(u - cu, v - cv) for u, v in sec]           # centrada en su centro
    n = len(sec)
    half = length / 2.0
    c, s = math.cos(yaw), math.sin(yaw)
    verts = []
    for y in (-half, half):
        for u, v in sec:
            # local: u a lo ancho (X), y a lo largo (Y), v para arriba (Z); después el giro
            verts.append((center[0] + u * c - y * s, center[1] + u * s + y * c, center[2] + v))
    faces, mats = [], []
    faces.append(list(range(n))[::-1]); mats.append(3)               # la punta de atrás
    faces.append([n + i for i in range(n)]); mats.append(3)          # la punta de adelante
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
        # 0→1 y último→0: las caras partidas (desde el centro del tronco); el resto, corteza
        mats.append(2 if (i == 0 or j == 0) else (0 if i % 2 else 1))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    for m in ("Corteza", "Corteza_Osc", "Lena_Cara", "Lena_Corte"): me.materials.append(M(m))
    for k, p in enumerate(me.polygons): p.material_index = mats[k]
    bm = bmesh.new()   # las normales para afuera (la cuña se arma con su sección girada)
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob

def crisscross(M, rnd, layers=7, size=0.95, per_layer=6, z0=0.18, r=0.145, layer_h=0.14, name="Capa"):
    """La pila cruzada de la referencia (panel 2): cada capa en cruz con la de abajo, los leños
    juntos y gruesos, casi todos con la corteza para arriba (así se ve desde la cámara del
    juego). Devuelve las capas, cada una una lista de objetos (el que llama junta una por capa)."""
    out = []
    step = size / per_layer
    for layer in range(layers):
        yaw = 0.0 if layer % 2 == 0 else math.pi / 2
        z = z0 + layer * layer_h
        pieces = []
        for i in range(per_layer):
            o = (i - (per_layer - 1) / 2.0) * step + rnd.uniform(-0.012, 0.012)
            loc = (o, rnd.uniform(-0.035, 0.035), z) if layer % 2 == 0 else (rnd.uniform(-0.035, 0.035), o, z)
            ang = rnd.uniform(1.3, 1.7)
            roll = math.pi / 2 - ang / 2 + rnd.uniform(-0.7, 0.7) + (math.pi if rnd.random() < 0.2 else 0.0)
            pieces.append(wedge(M, loc, yaw + rnd.uniform(-0.05, 0.05), size * rnd.uniform(0.92, 1.02), r * rnd.uniform(0.9, 1.08), roll, rnd, "%s_%02d" % (name, layer), ang))
        out.append(pieces)
    return out

def stack(M, rnd, x0, x1, y0, y1, z0, z1, r=0.11):
    """La leña estibada en un hueco (panel 1): hileras de cuñas a lo largo de Y, las puntas
    mirando hacia afuera, desparejas, hasta la altura `z1`."""
    out = []
    row = 0
    z = z0 + r * 0.8
    while z < z1 - r * 0.4:
        x = x0 + r * (0.9 if row % 2 else 0.5)
        while x < x1 - r * 0.6:
            rr = r * rnd.uniform(0.85, 1.12)
            length = (y1 - y0) * rnd.uniform(0.9, 0.98)
            yc = (y0 + y1) / 2 + rnd.uniform(-0.04, 0.04)
            out.append(wedge(M, (x, yc, z + rnd.uniform(-0.015, 0.015)), rnd.uniform(-0.04, 0.04), length, rr, rnd.uniform(0, math.tau), rnd))
            x += rr * 1.75
        z += r * 1.55
        row += 1
    return out
