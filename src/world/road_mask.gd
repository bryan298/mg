class_name RoadMask
extends RefCounted
## Los caminos pintados en el terreno (13a, segunda vuelta: el usuario, 5-dic: "que feo cuando se
## conecta uno a otro; que se difumine con el césped como un camino; el final, que no sea recto").
## Una textura sobre toda la isla (M_PER_PX metros por píxel) que lee el shader del terreno
## (`global_road_tex`, `global_road_map`) y mezcla la tierra con el pasto con ruido en el borde:
##   R: cuánto camino hay (1 en el medio, baja suave pasando el medio ancho);
##   G: a qué distancia del medio (0 … 1 de medio ancho): las huellas van a una distancia fija;
##   B: cuánta huella (se apaga en los cruces, que quedan de tierra lisa, y al final de un camino);
##   A: el nivel (13c: grava, empedrado).
## Dos caminos pintados en la misma textura son una sola mancha: el cruce se funde solo. En un cruce
## de tres o más se pinta además un disco un poco más ancho (las esquinas redondeadas de la
## referencia); al final de un camino sin salida, se angosta los últimos metros y termina redondo.
## Se pinta de a rectángulos (lo que cambió) sobre una Image (borrar es `fill_rect`, nativo: el revisor
## encontró que borrar el mapa entero byte por byte costaba uno o dos segundos en cada arranque) y se
## sube la textura entera.

const M_PER_PX: float = 0.5
const FRINGE_OUT: float = 0.9      ## pasando el medio ancho, hasta dónde llega lo que se difumina
const FRINGE_IN: float = 0.6       ## antes del medio ancho, desde dónde empieza a bajar
const JUNCTION_R: float = 1.8      ## el disco del cruce, en medios anchos (con 1,45 casi no pasaba a los dos caminos solos: el revisor)
const RUT_FADE_M: float = 4.0      ## las huellas se apagan a esta distancia de un cruce
const TAPER_M: float = 2.5         ## el final sin salida se angosta estos metros…
const TAPER_MIN: float = 0.55      ## …hasta esta parte del ancho

var n: int = 0                     ## píxeles por lado
var img: Image = null              ## RGBA8

func _init(world_size: float = 0.0) -> void:
	if world_size <= 0.0: return
	n = int(ceil(world_size / M_PER_PX))
	img = Image.create(n, n, false, Image.FORMAT_RGBA8)

## De metros a la textura: uv = x · map.x + map.y (el centro del píxel k está en (k + 0,5) · M_PER_PX).
func uv_map() -> Vector2:
	return Vector2(1.0 / (n * M_PER_PX), 0.0)

## El píxel de un punto del mundo.
func px(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / M_PER_PX)), int(floor(z / M_PER_PX)))

## El rectángulo de píxeles que cubre un rectángulo del mundo (recortado a la textura).
func rect_px(r: Rect2) -> Rect2i:
	var a := px(r.position.x, r.position.y)
	var b := px(r.end.x, r.end.y)
	var lo := Vector2i(clampi(a.x, 0, n), clampi(a.y, 0, n))
	var hi := Vector2i(clampi(b.x + 1, 0, n), clampi(b.y + 1, 0, n))
	return Rect2i(lo, hi - lo)

## Lo que hay pintado en un punto (para las pruebas y las sondas): Color(R, G, B, A) de 0 a 1.
func value_at(x: float, z: float) -> Color:
	var p := px(x, z)
	if p.x < 0 or p.y < 0 or p.x >= n or p.y >= n: return Color(0, 0, 0, 0)
	return img.get_pixel(p.x, p.y)

## Borra un rectángulo de píxeles (nativo).
func clear(r: Rect2i) -> void:
	if r.size.x > 0 and r.size.y > 0: img.fill_rect(r, Color(0, 0, 0, 0))

## El rectángulo del mundo que cubren unos píxeles (el que de verdad se borra: hasta medio píxel más
## que lo pedido; lo que se repinta tiene que tocar ESTE, no el pedido).
func world_of(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position) * M_PER_PX, Vector2(r.size) * M_PER_PX)

# ── Lo puro ─────────────────────────────────────────────────────────────────

## Cuánto camino hay a `d` metros del medio de un camino de medio ancho `half` (puro): 1 adentro,
## baja suave entre half − FRINGE_IN y half + FRINGE_OUT.
static func coverage(d: float, half: float) -> float:
	return 1.0 - smoothstep(half - FRINGE_IN, half + FRINGE_OUT, d)

## El medio ancho a `to_end` metros de una punta sin salida (puro): se angosta los últimos TAPER_M.
static func taper(to_end: float, half: float) -> float:
	return half * lerpf(TAPER_MIN, 1.0, smoothstep(0.0, TAPER_M, to_end))

## Cuánta huella a `to_cross` metros de un cruce y `to_end` de una punta sin salida (puro).
static func rut_weight(to_cross: float, to_end: float) -> float:
	return smoothstep(RUT_FADE_M * 0.5, RUT_FADE_M, to_cross) * smoothstep(0.5, TAPER_M, to_end)

# ── Pintar ──────────────────────────────────────────────────────────────────

## Pinta los tramos hechos de un camino adentro de `clip` (píxeles). `crosses`: los cruces de tres o
## más caminos hechos (Vector3); `dead`: sus puntas sin salida, [inicio?, fin?].
func paint_road(r: Dictionary, crosses: Array, dead: Array, clip: Rect2i) -> void:
	var path: PackedVector3Array = r.puntos
	var total := Roads.length_of(path)
	var half := Roads.HALF
	var reach := half + FRINGE_OUT
	for t in r.tramos:
		if int(t.nivel) < 0: continue
		var idx: Array = Roads.samples_of(path, float(t.a), float(t.b))
		if idx.size() < 2: continue
		var seg_s: Array = []   # metros desde el comienzo, por muestra del tramo
		var acc := float(t.a)
		seg_s.append(acc)
		for k in range(1, idx.size()):
			acc += Vector2(path[int(idx[k])].x - path[int(idx[k - 1])].x, path[int(idx[k])].z - path[int(idx[k - 1])].z).length()
			seg_s.append(acc)
		var box := Roads.box_of(PackedVector3Array(idx.map(func(i): return path[int(i)])), reach)
		var pr := rect_px(box).intersection(clip)
		if pr.size.x <= 0 or pr.size.y <= 0: continue
		var near_x: Array = crosses.filter(func(cx): return box.grow(RUT_FADE_M).has_point(Vector2(cx.x, cx.z)))   # los cruces cerca de este tramo, una vez (no por píxel)
		var lvl := clampi(int(t.nivel), 0, 3)
		for y in range(pr.position.y, pr.end.y):
			var wz := (y + 0.5) * M_PER_PX
			for x in range(pr.position.x, pr.end.x):
				var wx := (x + 0.5) * M_PER_PX
				var q := Vector2(wx, wz)
				var best := INF
				var at_s := 0.0
				for k in range(1, idx.size()):
					var a := Vector2(path[int(idx[k - 1])].x, path[int(idx[k - 1])].z)
					var b := Vector2(path[int(idx[k])].x, path[int(idx[k])].z)
					var c := Geometry2D.get_closest_point_to_segment(q, a, b)
					var d := c.distance_to(q)
					if d < best:
						best = d
						var l := a.distance_to(b)
						at_s = lerpf(float(seg_s[k - 1]), float(seg_s[k]), a.distance_to(c) / l if l > 1e-6 else 0.0)
				if best > reach: continue
				var to_end := INF
				if bool(dead[0]): to_end = at_s
				if bool(dead[1]): to_end = minf(to_end, total - at_s)
				var hw := taper(to_end, half) if to_end < TAPER_M else half
				var cov := coverage(best, hw)
				if cov <= 0.0: continue
				var to_cross := INF
				for cx in near_x: to_cross = minf(to_cross, q.distance_to(Vector2(cx.x, cx.z)))
				_put(x, y, cov, clampf(best / half, 0.0, 1.0), rut_weight(to_cross, to_end), lvl)

## Pinta el disco de un cruce adentro de `clip` (tierra lisa, sin huellas).
func paint_cross(at: Vector3, clip: Rect2i, level: int) -> void:
	var rad := Roads.HALF * JUNCTION_R
	var reach := rad + FRINGE_OUT
	var pr := rect_px(Rect2(at.x - reach, at.z - reach, reach * 2.0, reach * 2.0)).intersection(clip)
	for y in range(pr.position.y, pr.end.y):
		for x in range(pr.position.x, pr.end.x):
			var d := Vector2((x + 0.5) * M_PER_PX - at.x, (y + 0.5) * M_PER_PX - at.z).length()
			var cov := coverage(d, rad)
			if cov > 0.0: _put(x, y, cov, 0.0, 0.0, level)

## Escribe un píxel si tiene más camino que lo que había (el que más cubre manda: así se juntan). En
## el medio todos cubren entero: ahí manda el que lo tiene más cerca de su medio (el píxel del borde
## entre dos tramos medía hasta la punta del primero y corría las huellas; el disco del cruce, a
## distancia 0, gana adentro).
func _put(x: int, y: int, cov: float, dist: float, rut: float, level: int) -> void:
	var old := img.get_pixel(x, y)
	var c := int(round(cov * 255.0))
	var c0 := int(round(old.r * 255.0))
	var db := int(round(dist * 255.0))
	if c < c0: return
	if c == c0 and c0 > 0 and db >= int(round(old.g * 255.0)): return
	img.set_pixel(x, y, Color(c / 255.0, db / 255.0, round(rut * 255.0) / 255.0, round(level * 85.0) / 255.0))

func image() -> Image:
	return img
