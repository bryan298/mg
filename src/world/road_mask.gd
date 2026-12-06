class_name RoadMask
extends RefCounted
## Los caminos pintados en el terreno (13a, segunda vuelta: el usuario, 5-dic: "que feo cuando se
## conecta uno a otro; que se difumine con el césped como un camino; el final, que no sea recto").
## Una textura sobre toda la isla (M_PER_PX metros por píxel) que lee el shader del terreno
## (`global_road_tex`, `global_road_map`) y mezcla la tierra con el pasto con ruido en el borde:
##   R: cuánto camino hay (1 en el medio, baja suave pasando el medio ancho);
##   G: a qué distancia del medio (0 … 1 de medio ancho): las huellas van a una distancia fija;
##   B: en la tierra, cuánta huella (se apaga en los cruces y al final de un camino); en la piedra
##      (13c), 0 grava y 1 empedrado;
##   A: 0 tierra, 1 piedra (grava o empedrado).
## El nivel va en dos canales y no en uno (13c): con uno solo (A = nivel / 3, filtrado), entre un
## tramo de tierra y uno empedrado el valor pasaba por el de la grava y se veía una franja de grava.
## Dos caminos pintados en la misma textura son una sola mancha: el cruce se funde solo. Donde se
## juntan dos o más puntas hechas del mismo nivel, la esquina de adentro se redondea con una unión
## suave de los brazos (`paint_join`; antes un disco, que con el cordón del empedrado hinchaba el
## camino del lado donde no llegaba nadie); adentro de un camino de más nivel, el de menos no entra
## (la tierra que llega al empedrado termina en su borde). Al final de un camino sin salida, se
## angosta los últimos metros y termina redondo.
## Se pinta de a rectángulos (lo que cambió) sobre una Image (borrar es `fill_rect`, nativo: el revisor
## encontró que borrar el mapa entero byte por byte costaba uno o dos segundos en cada arranque) y se
## sube la textura entera.

const M_PER_PX: float = 0.5
const FRINGE_OUT: float = 0.9      ## pasando el medio ancho, hasta dónde llega lo que se difumina
const FRINGE_IN: float = 0.6       ## antes del medio ancho, desde dónde empieza a bajar
const RUT_FADE_M: float = 4.0      ## las huellas se apagan a esta distancia de un cruce
const TAPER_M: float = 2.5         ## el final sin salida se angosta estos metros…
const TAPER_MIN: float = 0.55      ## …hasta esta parte del ancho
const HARD: float = 0.61           ## la cobertura donde el empedrado corta neto (el shader): adentro de eso manda el nivel más alto
const JOIN_K: float = 1.6          ## cuánto se redondea la esquina de adentro de un cruce (la unión suave de los brazos)
const JOIN_ARM_M: float = 7.0      ## hasta dónde se mira cada brazo desde el cruce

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
## más caminos hechos (Vector3); `dead`: sus puntas sin salida, [inicio?, fin?]; `stony`: si en el
## cruce de su inicio y de su fin llega piedra (13c: las huellas de la tierra se apagan antes de
## llegar a la grava o al empedrado, de su mismo camino o de otro).
func paint_road(r: Dictionary, crosses: Array, dead: Array, clip: Rect2i, stony: Array = [false, false]) -> void:
	var path: PackedVector3Array = r.puntos
	var total := Roads.length_of(path)
	var half := Roads.HALF
	var reach := half + FRINGE_OUT
	var tr: Array = r.tramos
	for ti in tr.size():
		var t: Dictionary = tr[ti]
		if int(t.nivel) < 0: continue
		var stone_a := INF   # de este tramo de tierra, dónde empieza o termina la piedra (metros desde el comienzo del camino)
		var stone_b := INF
		if int(t.nivel) == 0:
			if (ti > 0 and int(tr[ti - 1].nivel) >= 1) or (ti == 0 and bool(stony[0])): stone_a = float(t.a)
			if (ti < tr.size() - 1 and int(tr[ti + 1].nivel) >= 1) or (ti == tr.size() - 1 and bool(stony[1])): stone_b = float(t.b)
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
				var rut := rut_weight(to_cross, to_end)
				if stone_a != INF or stone_b != INF: rut *= smoothstep(0.5, 2.5, minf(absf(at_s - stone_a), absf(at_s - stone_b)))
				_put(x, y, cov, clampf(best / half, 0.0, 1.0), rut, lvl)

## Los brazos de un cruce (puro): por cada punta que llega, su recorrido desde medio ancho del cruce
## hasta JOIN_ARM_M (PackedVector2Array), sin pasar los tramos de nivel `level` que salen de ahí (el
## revisor: con un tramo de punta corto, el brazo pintaba el tramo de al lado aunque no estuviera
## hecho, o con el nivel equivocado). Empiezan a medio ancho: si no, el brazo de un costado llegaba
## hasta el medio del camino que cruza y lo hinchaba del otro lado. `ends`: [[camino, ¿empieza ahí?]].
static func arms_of(roads: Array, ends: Array, level: int = 99) -> Array:
	var out: Array = []
	for e in ends:
		var r: Dictionary = {}
		for o in roads:
			if int(o.id) == int(e[0]): r = o
		if r.is_empty(): continue
		var reach := JOIN_ARM_M
		if level != 99:
			var tr: Array = r.tramos
			var total := Roads.length_of(r.puntos)
			var run := 0.0   # cuánto del camino, desde esta punta, es del nivel del cruce
			var order: Array = range(tr.size()) if bool(e[1]) else range(tr.size() - 1, -1, -1)
			for k in order:
				if int(tr[k].nivel) != level: break
				run = float(tr[k].b) if bool(e[1]) else total - float(tr[k].a)
			reach = minf(reach, run)
			if reach <= Roads.HALF + 0.05: continue
		var path: PackedVector3Array = r.puntos
		var pts: Array = Array(path)
		if not bool(e[1]): pts.reverse()
		var arm := PackedVector2Array()
		var acc := 0.0
		for i in range(1, pts.size()):
			var a := Vector2(pts[i - 1].x, pts[i - 1].z)
			var b := Vector2(pts[i].x, pts[i].z)
			var l := a.distance_to(b)
			if acc + l >= Roads.HALF and arm.is_empty(): arm.append(a.lerp(b, clampf((Roads.HALF - acc) / maxf(l, 1e-6), 0.0, 1.0)))
			if acc + l >= reach:   # el brazo termina justo donde termina lo del nivel del cruce
				arm.append(a.lerp(b, clampf((reach - acc) / maxf(l, 1e-6), 0.0, 1.0)))
				break
			acc += l
			if acc >= Roads.HALF: arm.append(b)
		if arm.size() >= 2: out.append(arm)
	return out

## La unión suave de dos distancias (puro): igual al mínimo lejos de la esquina, menos en ella.
static func smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

## Pinta la esquina redondeada de un cruce adentro de `clip`: la unión suave de sus brazos (los del
## mismo nivel, `level`). Solo cambia donde suma camino (la esquina de adentro); en lo demás manda lo
## que pintó cada camino (sus huellas, su punta).
func paint_join(at: Vector3, arms: Array, clip: Rect2i, level: int) -> void:
	if arms.size() < 2: return
	var reach := JOIN_ARM_M
	var pr := rect_px(Rect2(at.x - reach, at.z - reach, reach * 2.0, reach * 2.0)).intersection(clip)
	var half := Roads.HALF
	for y in range(pr.position.y, pr.end.y):
		var wz := (y + 0.5) * M_PER_PX
		for x in range(pr.position.x, pr.end.x):
			var q := Vector2((x + 0.5) * M_PER_PX, wz)
			var ds: Array = []
			for arm in arms:
				var best := INF
				var pts: PackedVector2Array = arm
				for i in range(1, pts.size()):
					best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i - 1], pts[i])))
				ds.append(best)
			var dmin: float = ds.min()
			if dmin > half + FRINGE_OUT + JOIN_K: continue
			var d: float = ds[0]
			for i in range(1, ds.size()): d = smin(d, float(ds[i]), JOIN_K)
			var cov := coverage(d, half)
			if cov > 0.0: _put(x, y, cov, clampf(dmin / half, 0.0, 1.0), 0.0, level)

## El nivel de un píxel ya pintado (0 tierra, 1 grava, 2 empedrado).
static func level_of(c: Color) -> int:
	if c.a < 0.5: return 0
	return 2 if c.b > 0.5 else 1

## Escribe un píxel si tiene más camino que lo que había (el que más cubre manda: así se juntan). En
## el medio todos cubren entero: ahí manda el que lo tiene más cerca de su medio (el píxel del borde
## entre dos tramos medía hasta la punta del primero y corría las huellas). Entre niveles distintos,
## adentro de lo que se ve de un camino (HARD) manda el de más nivel: la tierra que llega al
## empedrado termina en su borde, no se mete hasta el medio (13c).
func _put(x: int, y: int, cov: float, dist: float, rut: float, level: int) -> void:
	var old := img.get_pixel(x, y)
	var c := int(round(cov * 255.0))
	var c0 := int(round(old.r * 255.0))
	var db := int(round(dist * 255.0))
	var lv := clampi(level, 0, 2)
	var col := Color(c / 255.0, db / 255.0, (round(rut * 255.0) / 255.0) if lv == 0 else (1.0 if lv == 2 else 0.0), 0.0 if lv == 0 else 1.0)
	if c0 > 0:
		var old_lv := level_of(old)
		var hard := int(round(HARD * 255.0))
		if old_lv > lv and c0 >= hard: return
		if lv > old_lv and c >= hard:
			img.set_pixel(x, y, col)
			return
	if c < c0: return
	if c == c0 and c0 > 0 and db >= int(round(old.g * 255.0)): return
	img.set_pixel(x, y, col)

func image() -> Image:
	return img
