class_name Roads
extends RefCounted
## Los caminos (paso 13 de docs/ALDEANOS.md, 5.22; sección "caminos" de la partida). Como en Manor
## Lords se trazan con una curva por los puntos que marca el jugador (RoadTool) y quedan como un plan
## con estacas que los peones apisonan a mano, sin material; como en Farthest Frontier, cada tramo
## se mejora después a grava y a empedrado con piedra y trabajo (13c).
##
## - Un camino va de un cruce a otro (`nodes`: id → Vector3). Los extremos se pegan al fin de otro
##   camino, al medio de otro (que se parte en dos: el cruce queda en el medio) o a la puerta de una
##   obra. Así, en 13b, la red es un grafo: los cruces son los nodos y los caminos las aristas.
## - La forma es una Catmull-Rom centrípeta por los puntos (no hace rulos ni picos entre puntos
##   juntos), muestreada cada STEP metros: `puntos` es lo que se guarda y lo que se dibuja.
## - Se reparte en tramos de unos TRAMO_M metros. Cada tramo tiene su nivel (-1 sin hacer, 0 tierra,
##   1 grava, 2 empedrado), la meta (hasta dónde se lo quiere llevar), el trabajo hecho hacia el
##   nivel que sigue (0 … 1) y los árboles y rocas que lo tapan (`tapan`, ids de Harvest): esos se
##   marcan para talar al trazarlo y el tramo no se apisona hasta que no quede ninguno en pie.
## - Mejorar (13c): el jugador pide el nivel que sigue para todo el camino (`upgrade`); los tramos
##   pedidos llevan `mejora` y su meta sube. Cada uno espera su piedra (`piedra`: la que ya le llevaron
##   hacia el nivel que sigue, `stone_need` la que pide) y recién con toda se trabaja; mientras tanto se
##   camina con el nivel que tenía. La piedra no se pierde nunca: al quitar el camino, cancelar la
##   mejora o partir un tramo que la esperaba vuelve a las pilas (`returned`), y la que se usó queda en
##   `spent` (la cuenta de la partida emulada).
## - Lo que el camino marcó para talar queda anotado (`marcados`): si se quita el camino antes, se
##   desmarca (lo que el jugador había marcado él, no).
## Lo puro está acá (sin el mundo); la herramienta le pasa el suelo, lo que no se pisa y los árboles.

signal changed(id: int)            ## un camino nuevo, quitado, partido o con un tramo hecho (-1: todos, al cargar)
signal finished(id: int)           ## el último tramo que faltaba llegó a su meta (el aviso)
signal returned(n: int, at: Vector3)   ## piedra que vuelve a las pilas (13c): quitado, mejora cancelada, tramo partido

const WIDTH: float = 2.6           ## de ancho: dos aldeanos lado a lado (la referencia, panel 1)
const HALF: float = WIDTH * 0.5
const STEP: float = 1.0            ## cada cuánto se muestrea la curva
const TRAMO_M: float = 10.0        ## de qué largo son los tramos (como mucho)
const MIN_LEN: float = 4.0
const MAX_LEN: float = 300.0       ## de una vez; más largo, en varios
const MIN_RADIUS: float = 3.0      ## la curva más cerrada (más cerrada, el borde de adentro se dobla)
const MAX_SLOPE: float = 20.0      ## más empinado que esto no se apisona
const SNAP_END: float = 3.0        ## un extremo se pega al fin de otro camino desde acá …
const SNAP_DOOR: float = 3.0       ## … a la puerta de una obra desde acá …
const SNAP_MID: float = 2.0        ## … y al medio de otro camino desde acá
const MIN_GAP: float = 0.5         ## dos puntos más juntos que esto son uno
const CLEAR: float = 0.3           ## lo que deja libre alrededor de una obra, un campo o el campamento
const NO_LEVEL: int = -1
const LEVELS := ["tierra", "grava", "empedrado"]
## Lo que pide cada nivel por cada TRAMO_M metros: los segundos de trabajo y la piedra (13c).
const LEVEL_INFO := {
	"tierra": {"nombre": "Camino de tierra", "s": 20.0, "piedra": 0},
	"grava": {"nombre": "Camino de grava", "s": 30.0, "piedra": 2},
	"empedrado": {"nombre": "Camino empedrado", "s": 50.0, "piedra": 5},
}

var roads: Array = []              ## [{id, a, b, puntos: PackedVector3Array, tramos: [...], marcados: [...]}]
var _by_id := {}                   ## id → Dictionary: búsqueda en O(1) para get_road (fase 10 de Gemini)
var nodes := {}                    ## cruce → Vector3
var next_id := 1
var next_node := 1
var _held := {}                    ## persona → [camino, tramo]
var _blocked := {}                 ## "camino|tramo" → hora de juego hasta la que no se llega (no se guarda)
var _grid := {}                    ## celda de 4 m → [[camino, índice de la muestra]] (para lo que pisa otro camino)
var _grid_dirty := true
var version := 0                   ## sube con cada cambio de la red (lo que se guarda aparte, como las cajas de RoadRoutes, sabe cuándo rehacerse)
var spent := 0                     ## la piedra puesta en los caminos (13c; se guarda: la partida emulada cuadra la piedra)
var _incoming := {}                ## "camino|tramo" → piedras en camino (no se guarda: el que la lleva al cargar la entrega igual)
var _haulers := {}                 ## persona → [camino, tramo, n] que lleva piedra (13c)

func _init() -> void:
	changed.connect(func(_id: int): version += 1)

# ── La forma (puro) ─────────────────────────────────────────────────────────

## La curva por estos puntos, muestreada cada STEP metros (los extremos son exactos). Los puntos
## más juntos que MIN_GAP se juntan; con uno solo, vacío. La altura sale de los puntos (la vista la
## pone sobre el terreno).
static func curve(ctrl: Array) -> PackedVector3Array:
	var pts: Array = []
	for q in ctrl:
		var v := Vector3(q)
		if pts.is_empty() or _flat(pts[-1]).distance_to(_flat(v)) >= MIN_GAP: pts.append(v)
	if pts.size() < 2: return PackedVector3Array()
	# Los fantasmas de las puntas, reflejados: con dos puntos sale la recta
	var ext: Array = [Vector3(pts[0]) * 2.0 - Vector3(pts[1])] + pts + [Vector3(pts[-1]) * 2.0 - Vector3(pts[-2])]
	var dense: Array = [pts[0]]
	for i in range(1, ext.size() - 2):
		var p0: Vector3 = ext[i - 1]
		var p1: Vector3 = ext[i]
		var p2: Vector3 = ext[i + 1]
		var p3: Vector3 = ext[i + 2]
		var k := maxi(8, int(ceil(p1.distance_to(p2) * 2.0)))
		for j in range(1, k + 1): dense.append(_centripetal(p0, p1, p2, p3, float(j) / k))
	return _resample(dense, STEP)

## Un punto de la Catmull-Rom centrípeta (alfa 0,5) entre p1 y p2, con `u` de 0 a 1.
static func _centripetal(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var t0 := 0.0
	var t1 := t0 + maxf(sqrt(p0.distance_to(p1)), 1e-4)
	var t2 := t1 + maxf(sqrt(p1.distance_to(p2)), 1e-4)
	var t3 := t2 + maxf(sqrt(p2.distance_to(p3)), 1e-4)
	var t := lerpf(t1, t2, u)
	var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
	return b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))

## Muestras a distancia pareja a lo largo de la línea (la última, en la punta).
static func _resample(line: Array, step: float) -> PackedVector3Array:
	var total := 0.0
	for i in range(1, line.size()): total += _flat(line[i - 1]).distance_to(_flat(line[i]))
	var out := PackedVector3Array()
	if total < 1e-3: return out
	var n := maxi(1, int(round(total / step)))
	var d := total / n
	out.append(line[0])
	var seg := 1
	var acc := 0.0   # lo recorrido hasta el comienzo del tramo `seg`
	for k in range(1, n):
		var want := d * k
		while seg < line.size() - 1 and acc + _flat(line[seg - 1]).distance_to(_flat(line[seg])) < want:
			acc += _flat(line[seg - 1]).distance_to(_flat(line[seg]))
			seg += 1
		var a: Vector3 = line[seg - 1]
		var b: Vector3 = line[seg]
		var l := maxf(_flat(a).distance_to(_flat(b)), 1e-6)
		out.append(a.lerp(b, clampf((want - acc) / l, 0.0, 1.0)))
	out.append(line[-1])
	return out

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func length_of(path: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, path.size()): l += _flat(path[i - 1]).distance_to(_flat(path[i]))
	return l

## Cómo se reparte un largo en tramos (puro): [[desde, hasta], …] en metros, todos del mismo largo y
## de TRAMO_M como mucho.
static func split_tramos(total: float) -> Array:
	var n := maxi(1, int(ceil(total / TRAMO_M - 1e-6)))
	var out: Array = []
	for k in n: out.append([total * k / n, total * (k + 1) / n])
	return out

## La dirección del camino en la muestra `i` (en el plano).
static func dir_at(path: PackedVector3Array, i: int) -> Vector3:
	var a := path[maxi(i - 1, 0)]
	var b := path[mini(i + 1, path.size() - 1)]
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return d.normalized() if d.length() > 1e-6 else Vector3.FORWARD

## A qué lado (a la derecha mirando hacia adelante) en la muestra `i`.
static func side_at(path: PackedVector3Array, i: int) -> Vector3:
	return dir_at(path, i).cross(Vector3.UP).normalized()

## Las muestras de un tramo [desde, hasta] (índices, con las dos puntas).
static func samples_of(path: PackedVector3Array, a: float, b: float) -> Array:
	var total := length_of(path)
	var n := path.size() - 1
	if n <= 0 or total <= 0.0: return []
	var i0 := clampi(int(round(a / total * n)), 0, n)
	var i1 := clampi(int(round(b / total * n)), 0, n)
	return range(i0, i1 + 1)

## El punto a `s` metros del comienzo.
static func point_at(path: PackedVector3Array, s: float) -> Vector3:
	var acc := 0.0
	for i in range(1, path.size()):
		var l := _flat(path[i - 1]).distance_to(_flat(path[i]))
		if acc + l >= s: return path[i - 1].lerp(path[i], clampf((s - acc) / maxf(l, 1e-6), 0.0, 1.0))
		acc += l
	return path[-1] if not path.is_empty() else Vector3.ZERO

## Lo más cerca de `p` sobre el camino: {d (distancia en el plano), s (metros desde el comienzo), pos}.
static func nearest_on(path: PackedVector3Array, p: Vector3) -> Dictionary:
	var best := {"d": INF, "s": 0.0, "pos": Vector3.INF}
	var acc := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var ab := _flat(b) - _flat(a)
		var l := ab.length()
		var t := clampf((_flat(p) - _flat(a)).dot(ab) / maxf(l * l, 1e-9), 0.0, 1.0)
		var q := a.lerp(b, t)
		var d := _flat(q).distance_to(_flat(p))
		if d < float(best.d): best = {"d": d, "s": acc + l * t, "pos": q}
		acc += l
	return best

## Lo que pisaría el camino: cada muestra con sus dos bordes (en el plano). [Vector3, …]
static func probes_of(path: PackedVector3Array) -> Array:
	var out: Array = []
	for i in path.size():
		var s := side_at(path, i) * HALF
		out.append(path[i])
		out.append(path[i] + s)
		out.append(path[i] - s)
	return out

## ¿La forma sirve? "" si sí; si no, por qué (puro: largo, curva cerrada, se cruza consigo mismo).
static func why_bad_shape(path: PackedVector3Array) -> String:
	if path.size() < 2: return "marcá otro punto"
	var l := length_of(path)
	if l < MIN_LEN: return "muy corto: por lo menos %d m" % int(MIN_LEN)
	if l > MAX_LEN: return "muy largo: hasta %d m de una vez" % int(MAX_LEN)
	var step := l / (path.size() - 1)
	var max_turn := step / MIN_RADIUS   # el giro entre dos muestras que da ese radio
	for i in range(1, path.size() - 1):
		var d0 := _flat(path[i] - path[i - 1])
		var d1 := _flat(path[i + 1] - path[i])
		if d0.length() < 1e-6 or d1.length() < 1e-6: continue
		if absf(d0.angle_to(d1)) > max_turn + 0.02: return "la curva es muy cerrada"
	var skip := int(ceil(WIDTH * 2.0 / maxf(step, 0.1)))
	var grid := {}   # celdas de WIDTH: cada muestra se mira solo contra las de las celdas vecinas (antes, todas contra todas)
	for i in path.size():
		var cell := Vector2i(int(floor(path[i].x / WIDTH)), int(floor(path[i].z / WIDTH)))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for j in grid.get(cell + Vector2i(dx, dz), []):
					if i - int(j) >= skip and _flat(path[i]).distance_to(_flat(path[int(j)])) < WIDTH * 0.9: return "se cruza consigo mismo"
		if not grid.has(cell): grid[cell] = []
		grid[cell].append(i)
	return ""

# ── Pegar los extremos ──────────────────────────────────────────────────────

## Adónde se pega un punto (el mouse, un extremo): al fin de un camino (un cruce), a la puerta de
## una obra (`doors`: [[Vector3, id de la obra, lado]]: RoadTool pasa los cuatro lados de cada obra,
## Sites.sides_of, y se queda el más cerca) o al medio de un camino. {tipo: "nodo" | "puerta" |
## "medio" | "", pos, nodo, camino, s, obra, lado}.
func snap(p: Vector3, doors: Array = []) -> Dictionary:
	var out := {"tipo": "", "pos": p, "nodo": -1, "camino": -1, "s": 0.0, "obra": -1}
	if p == Vector3.INF: return out
	var bd := SNAP_END
	for id in nodes:
		var d := _flat(nodes[id]).distance_to(_flat(p))
		if d < bd:
			bd = d
			out = {"tipo": "nodo", "pos": nodes[id], "nodo": int(id), "camino": -1, "s": 0.0, "obra": -1}
	if out.tipo != "": return out
	bd = SNAP_DOOR
	for dr in doors:
		var d := _flat(dr[0]).distance_to(_flat(p))
		if d < bd:
			bd = d
			out = {"tipo": "puerta", "pos": Vector3(dr[0]), "nodo": -1, "camino": -1, "s": 0.0, "obra": int(dr[1]), "lado": int(dr[2]) if dr.size() > 2 else 0}
	# Frente a una puerta imantada (a 2,8 m del eje), un clic sobre el camino, o más cerca de su borde que de la
	# puerta, es el camino: ganaba la puerta y un ramal que arrancaba ahí "cruza otro camino" (el revisor del 6-dic)
	if out.tipo != "" and not _road_beats_door(p, bd): return out
	bd = SNAP_MID
	for r in roads:
		var near := nearest_on(r.puntos, p)
		if float(near.d) < bd:
			bd = float(near.d)
			var total := length_of(r.puntos)
			if float(near.s) <= SNAP_END or float(near.s) >= total - SNAP_END:   # cerca de una punta: la punta (split no parte tan cerca: lo que se ve es lo que se traza)
				var nid := int(r.a) if float(near.s) <= SNAP_END else int(r.b)
				out = {"tipo": "nodo", "pos": nodes.get(nid, near.pos), "nodo": nid, "camino": -1, "s": 0.0, "obra": -1}
			else:
				out = {"tipo": "medio", "pos": near.pos, "nodo": -1, "camino": int(r.id), "s": float(near.s), "obra": -1}
	return out

## ¿El clic en `p`, a `door_d` m de una puerta, es del camino? Sí si está sobre uno (al medio, a menos de
## SNAP_MID del eje) o más cerca de su borde que de la puerta.
func _road_beats_door(p: Vector3, door_d: float) -> bool:
	for r in roads:
		var d := float(nearest_on(r.puntos, p).d)
		if d < SNAP_MID and (d <= HALF or d - HALF < door_d): return true
	return false

# ── Dónde se puede trazar ───────────────────────────────────────────────────

## ¿Se puede trazar este camino? "" si se puede; si no, por qué, dicho para el jugador.
## `ground(p)` → "" si el suelo sirve o el motivo; `blockers` → [[centro, radio, qué]] (las obras,
## el campamento, las matas de bayas…); `outlines` → las esquinas de cada campo; `ends` → los
## dos pegados (`snap`) de las puntas, para dejar pisar el camino al que se pegan.
func check(path: PackedVector3Array, ground: Callable, blockers: Array, outlines: Array, ends: Array = []) -> String:
	var why := why_bad_shape(path)
	if why != "": return why
	var probes := probes_of(path)
	for q in probes:
		why = String(ground.call(q))
		if why != "": return why
	var box := box_of(path, HALF + 1.0)
	for blk in blockers:
		var c := Vector3(blk[0])
		var r := float(blk[1])
		if c.x < box.position.x - r or c.x > box.end.x + r or c.z < box.position.y - r or c.z > box.end.y + r: continue
		for q in probes:
			if _flat(q).distance_to(_flat(c)) < r: return "pisa " + String(blk[2] if blk.size() > 2 else "el campamento")
	for o in outlines:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for c in o:
			lo = Vector2(minf(lo.x, c.x), minf(lo.y, c.z))
			hi = Vector2(maxf(hi.x, c.x), maxf(hi.y, c.z))
		if not Rect2(lo, hi - lo).grow(CLEAR).intersects(box): continue   # un campo lejos ni se mira
		for q in probes:
			if FieldShape.distance_to(o, q) < CLEAR: return "pisa un campo"
	return _why_other_roads(path, ends)

## Lo que pisa otros caminos: solo cerca de donde se pega (el cruce); en el medio, no.
func _why_other_roads(path: PackedVector3Array, ends: Array) -> String:
	if roads.is_empty(): return ""
	var joins: Array = []   # los puntos de pegado: cerca de ellos se deja pisar
	for e in ends:
		if e is Dictionary and String(e.get("tipo", "")) in ["nodo", "medio"]: joins.append(Vector3(e.pos))
	var grid := _sample_grid()
	for i in path.size():
		var q := path[i]
		var near_join := false
		for j in joins:
			if _flat(j).distance_to(_flat(q)) < WIDTH * 1.6: near_join = true
		if near_join: continue
		var cell := Vector2i(int(floor(q.x / 4.0)), int(floor(q.z / 4.0)))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for e in grid.get(cell + Vector2i(dx, dz), []):
					var r := get_road(int(e[0]))
					if r.is_empty(): continue
					if _flat(r.puntos[int(e[1])]).distance_to(_flat(q)) < WIDTH * 0.9:
						return "cruza otro camino: empezalo o terminalo en él" if _crosses(path, r.puntos) else "pisa otro camino"
	return ""

## ¿Se cruzan las dos líneas (no solo se tocan)?
static func _crosses(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	for i in range(1, a.size()):
		for j in range(1, b.size()):
			if Geometry2D.segment_intersects_segment(_flat(a[i - 1]), _flat(a[i]), _flat(b[j - 1]), _flat(b[j])) != null: return true
	return false

func _sample_grid() -> Dictionary:
	if not _grid_dirty: return _grid
	_grid.clear()
	for r in roads:
		var path: PackedVector3Array = r.puntos
		for i in path.size():
			var cell := Vector2i(int(floor(path[i].x / 4.0)), int(floor(path[i].z / 4.0)))
			if not _grid.has(cell): _grid[cell] = []
			_grid[cell].append([int(r.id), i])
	_grid_dirty = false
	return _grid

static func box_of(path: PackedVector3Array, pad: float) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q in path:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
	return Rect2(lo - Vector2.ONE * pad, hi - lo + Vector2.ONE * pad * 2.0)

## Los árboles y rocas que quedan en el camino (puro): `trees` → [[id, pos, radio]] (lo que no se
## taló todavía). Devuelve, por tramo, los ids que lo tapan.
static func blockers_per_tramo(path: PackedVector3Array, tramos: Array, trees: Array) -> Array:
	var out: Array = []
	for t in tramos: out.append([])
	if trees.is_empty() or path.size() < 2: return out
	var box := box_of(path, HALF + 3.0)
	for tr in trees:
		var pos := Vector3(tr[1])
		if not box.grow(float(tr[2])).has_point(_flat(pos)): continue   # una roca grande tapa desde más lejos
		var reach := HALF + float(tr[2])
		for k in tramos.size():
			var hit := false
			var idx: Array = samples_of(path, float(tramos[k][0]), float(tramos[k][1]))
			for n in range(1, idx.size()):   # contra cada pedacito del tramo, no solo las muestras
				var a := path[int(idx[n - 1])]
				var b := path[int(idx[n])]
				if Geometry2D.get_closest_point_to_segment(_flat(pos), _flat(a), _flat(b)).distance_to(_flat(pos)) < reach:
					hit = true
					break
			if hit: out[k].append(int(tr[0]))
	return out

# ── Agregar, partir y quitar ────────────────────────────────────────────────

## Agrega el camino (ya revisado con `check`). `ends`: los pegados de las dos puntas (`snap`);
## `trees`: [[id, pos, radio]] de lo que no se taló; `marked_before`: lo que el jugador ya había
## marcado (eso no se desmarca al quitar el camino). Devuelve {id, talar: [ids a marcar]}.
func add(path: PackedVector3Array, ends: Array, trees: Array = [], marked_before: Dictionary = {}) -> Dictionary:
	var ea: Dictionary = ends[0] if ends.size() > 0 and ends[0] is Dictionary else {}
	var eb: Dictionary = ends[1] if ends.size() > 1 and ends[1] is Dictionary else {}
	var a := _node_for(path[0], ea)
	var b := _node_for(path[-1], eb)
	var p2 := path.duplicate()
	p2[0] = Vector3(nodes[a].x, p2[0].y, nodes[a].z)   # las puntas, exactas sobre el cruce
	p2[p2.size() - 1] = Vector3(nodes[b].x, p2[-1].y, nodes[b].z)
	var spans := split_tramos(length_of(p2))
	var per := blockers_per_tramo(p2, spans, trees)
	var tramos: Array = []
	var cut: Array = []
	for k in spans.size():
		tramos.append({"a": float(spans[k][0]), "b": float(spans[k][1]), "nivel": NO_LEVEL, "meta": 0, "trabajo": 0.0, "tapan": per[k], "piedra": 0, "mejora": false})
		for id in per[k]:
			if not id in cut: cut.append(id)
	var mine: Array = cut.filter(func(id): return not marked_before.has(id))
	var id := next_id
	next_id += 1
	var road := {"id": id, "a": a, "b": b, "puntos": p2, "tramos": tramos, "marcados": mine, "prioridad": 0}
	_set_mids(road)
	roads.append(road)
	_by_id[id] = road
	_grid_dirty = true
	changed.emit(id)
	return {"id": id, "talar": cut}

## El medio de cada tramo, guardado en el tramo ("m", no va a la partida): el peón que decide lo
## mira para cada tramo de cada camino.
static func _set_mids(r: Dictionary) -> void:
	for t in r.tramos: t["m"] = point_at(r.puntos, (float(t.a) + float(t.b)) * 0.5)

## El cruce para una punta: el que ya estaba, uno nuevo en el medio de otro camino (que se parte)
## o uno nuevo suelto.
func _node_for(p: Vector3, e: Dictionary) -> int:
	match String(e.get("tipo", "")):
		"nodo":
			if nodes.has(int(e.nodo)): return int(e.nodo)
		"medio":   # por la posición, no por el id: si las dos puntas caen en el mismo camino, la primera ya lo partió
			var at_m := Vector3(e.pos)
			var best_r := -1
			var best_s := 0.0
			var bd := 0.3
			for r in roads:
				var near := nearest_on(r.puntos, at_m)
				if float(near.d) < bd:
					bd = float(near.d)
					best_r = int(r.id)
					best_s = float(near.s)
			if best_r >= 0:
				var n := split(best_r, best_s)
				if n >= 0: return n
	var at := Vector3(e.get("pos", p))
	for id in nodes:   # justo sobre un cruce que ya existe (dos caminos que empiezan en el mismo lugar)
		if _flat(nodes[id]).distance_to(_flat(at)) < 0.05: return int(id)
	var nid := next_node
	next_node += 1
	nodes[nid] = at
	return nid

## Parte el camino `id` a `s` metros del comienzo: el cruce nuevo queda ahí. Devuelve el cruce (o
## el de una punta, si `s` cae a menos de SNAP_END de ella; -1 si no hay tal camino). Los tramos se
## cortan justo en el cruce, no se reparten de nuevo (el revisor: re-espaciados, el tramo que caía
## entre uno hecho y uno sin hacer volvía a planeado y el pasto reaparecía): lo apisonado sigue
## apisonado. Un pedazo de menos de MIN_PIECE metros se junta con el de al lado, con el nivel del
## más largo.
const MIN_PIECE: float = 3.0

func split(id: int, s: float) -> int:
	var r := get_road(id)
	if r.is_empty(): return -1
	var path: PackedVector3Array = r.puntos
	var total := length_of(path)
	if s <= SNAP_END: return int(r.a)
	if s >= total - SNAP_END: return int(r.b)
	var cut := point_at(path, s)
	var first_raw: Array = [path[0]]
	var second_raw: Array = [cut]
	var acc := 0.0
	for i in range(1, path.size()):
		acc += _flat(path[i - 1]).distance_to(_flat(path[i]))
		if acc < s - 0.05: first_raw.append(path[i])
		elif acc > s + 0.05: second_raw.append(path[i])
	first_raw.append(cut)
	var first := _resample(first_raw, STEP)   # muestras parejas otra vez (la del cruce cae entre dos)
	var second := _resample(second_raw, STEP)
	var nid := next_node
	next_node += 1
	nodes[nid] = cut
	var left: Array = []
	var right: Array = []
	var back := 0   # la piedra del tramo partido vuelve a las pilas (13c): cada mitad pide la suya
	for t in r.tramos:
		var a := float(t.a)
		var b := float(t.b)
		if b <= s + 0.01: left.append(_piece(t, a, b, true))
		elif a >= s - 0.01: right.append(_piece(t, a - s, b - s, true))
		else:
			back += int(t.get("piedra", 0))
			left.append(_piece(t, a, s, false))
			right.append(_piece(t, 0.0, b - s, false))
	left = _merge_small(left)
	right = _merge_small(right)
	left[-1].b = length_of(first)   # las puntas, exactas con el largo de cada mitad
	right[-1].b = length_of(second)
	for t in left + right:   # juntar dos pedazos, o el largo nuevo de la punta, puede pedir menos que lo que ya tenían
		var extra := int(t.piedra) - stone_need(t)
		if extra > 0:
			t.piedra = int(t.piedra) - extra
			back += extra
	var new_id := next_id
	next_id += 1
	var halves := [[first, left, int(r.a), nid, id], [second, right, nid, int(r.b), new_id]]
	for h in halves:
		var cuts := {}
		for t in h[1]:
			for tid in t.tapan: cuts[int(tid)] = true
		var road := {"id": int(h[4]), "a": int(h[2]), "b": int(h[3]), "puntos": h[0], "tramos": h[1],
			"marcados": (r.marcados as Array).filter(func(t): return cuts.has(int(t))), "prioridad": int(r.get("prioridad", 0))}
		_set_mids(road)
		if int(h[4]) == id:
			roads[roads.find(r)] = road
		else:
			roads.append(road)
		_by_id[int(h[4])] = road
	_forget_road(id)   # los que iban a un tramo del camino partido sueltan la reserva (Roads.work los deja terminar si el tramo sigue empezando donde empezaba)
	_grid_dirty = true
	changed.emit(id)
	changed.emit(new_id)
	if back > 0: returned.emit(back, cut)
	return nid

## Un pedazo de un tramo (de `a` a `b`, en metros de su mitad): hereda nivel, meta y lo que lo tapa;
## el trabajo a medias, solo si es el tramo entero.
static func _piece(t: Dictionary, a: float, b: float, whole: bool) -> Dictionary:
	return {"a": a, "b": b, "nivel": int(t.nivel), "meta": int(t.meta), "trabajo": float(t.trabajo) if whole else 0.0, "tapan": (t.tapan as Array).duplicate(),
		"piedra": int(t.get("piedra", 0)) if whole else 0, "mejora": bool(t.get("mejora", false))}

## Junta los pedazos de menos de MIN_PIECE con el de al lado (el nivel del más largo).
static func _merge_small(pieces: Array) -> Array:
	var out := pieces.duplicate()
	var k := 0
	while k < out.size() and out.size() > 1:
		var t: Dictionary = out[k]
		if float(t.b) - float(t.a) >= MIN_PIECE:
			k += 1
			continue
		var j := k - 1 if k > 0 else k + 1
		var o: Dictionary = out[j]
		var longer: Dictionary = o if float(o.b) - float(o.a) >= float(t.b) - float(t.a) else t
		var tapan: Array = (o.tapan as Array).duplicate()
		for tid in t.tapan:
			if not tid in tapan: tapan.append(tid)
		var merged_lvl := int(longer.nivel)
		var merged_meta := maxi(int(t.meta), int(o.meta))
		var merged_up := (bool(t.get("mejora", false)) or bool(o.get("mejora", false))) and merged_meta > merged_lvl
		var merged := {"a": minf(float(t.a), float(o.a)), "b": maxf(float(t.b), float(o.b)), "nivel": merged_lvl, "meta": merged_meta, "trabajo": 0.0, "tapan": tapan,
			"piedra": int(t.get("piedra", 0)) + int(o.get("piedra", 0)), "mejora": merged_up}
		out[mini(k, j)] = merged
		out.remove_at(maxi(k, j))
		k = 0
	return out

## Lo que otro deja de necesitar (una obra que se cancela, 6-dic): el camino que todavía tiene un tramo
## tapado por eso lo adopta (queda en sus `marcados`). Devuelve lo que no adoptó ninguno.
func adopt_marks(ids: Array) -> Array:
	var out: Array = []
	for t in ids:
		var who: Dictionary = {}
		for r in roads:
			for tr in r.tramos:
				if int(t) in tr.tapan: who = r
		if who.is_empty():
			out.append(int(t))
		elif not int(t) in who.marcados:
			who.marcados.append(int(t))
	return out

## Quita el camino. Devuelve lo que hay que desmarcar en la cosecha: lo que marcó él y no tapa a
## ningún otro camino.
func remove(id: int) -> Array:
	var r := get_road(id)
	if r.is_empty(): return []
	var back := 0   # la piedra que le habían llevado vuelve a las pilas (13c)
	var at := Vector3.INF
	for k in (r.tramos as Array).size():
		var n := int(r.tramos[k].get("piedra", 0))
		if n <= 0: continue
		back += n
		if at == Vector3.INF: at = mid_of(r, k)
	roads.erase(r)
	_by_id.erase(id)
	_forget_road(id)
	var others := {}   # árbol → el camino que todavía lo necesita
	for o in roads:
		for t in o.tramos:
			for tid in t.tapan:
				if not others.has(int(tid)): others[int(tid)] = o
	var out: Array = []
	for tid in r.marcados:
		if others.has(int(tid)):   # lo necesita otro: la marca pasa a ser de ese (si no, al quitarlo a él quedaba marcado sin dueño)
			var o: Dictionary = others[int(tid)]
			if not int(tid) in o.marcados: o.marcados.append(int(tid))
		else:
			out.append(int(tid))
	for n in [int(r.a), int(r.b)]:   # el cruce que quedó sin caminos se va
		if not roads.any(func(o): return int(o.a) == n or int(o.b) == n): nodes.erase(n)
	_grid_dirty = true
	changed.emit(id)
	if back > 0: returned.emit(back, at)
	return out

## Lo que se sabía de un camino que se quitó o se partió: las reservas, la piedra en camino (el que
## la lleva, al llegar, la entrega si el tramo todavía la pide o la devuelve) y lo que no se alcanza.
func _forget_road(id: int) -> void:
	for who in _held.keys():
		if int(_held[who][0]) == id: _held.erase(who)
	for who in _haulers.keys():
		if int(_haulers[who][0]) == id: _haulers.erase(who)
	for key in _incoming.keys():
		if String(key).begins_with("%d|" % id): _incoming.erase(key)
	for key in _blocked.keys():
		if String(key).begins_with("%d|" % id): _blocked.erase(key)

## ¿Algún camino pasa a menos de `rad` de `pos` (contando su medio ancho)? Para las obras.
func near(pos: Vector3, rad: float) -> bool:
	for r in roads:
		if not box_of(r.puntos, HALF + rad).has_point(_flat(pos)): continue
		if float(nearest_on(r.puntos, pos).d) < rad + HALF: return true
	return false

## ¿Algún camino toca este cuadrilátero (un campo), con CLEAR de aire?
func touches_quad(q: Array) -> bool:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in q:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var qbox := Rect2(lo, hi - lo).grow(CLEAR)
	for r in roads:
		if not box_of(r.puntos, HALF).intersects(qbox): continue
		for pr in probes_of(r.puntos):
			if FieldShape.distance_to(q, pr) < CLEAR: return true
	return false

func _rebuild_index() -> void:
	_by_id.clear()
	for r in roads: _by_id[int(r.id)] = r

func get_road(id: int) -> Dictionary:
	if _by_id.size() != roads.size(): _rebuild_index()
	if _by_id.has(id):
		var hit: Dictionary = _by_id[id]
		if int(hit.get("id", -1)) == id: return hit
	for r in roads:
		_by_id[int(r.id)] = r
		if int(r.id) == id: return r
	return {}

## El camino bajo un punto (a menos de medio ancho de su centro): -1 si ninguno.
func pick(p: Vector3) -> int:
	var best := -1
	var bd := HALF + 0.2
	for r in roads:
		var near := nearest_on(r.puntos, p)
		if float(near.d) < bd:
			bd = float(near.d)
			best = int(r.id)
	return best

## El tramo de un camino que cae en un punto (-1 si ninguno).
static func tramo_at(r: Dictionary, p: Vector3) -> int:
	var s := float(nearest_on(r.puntos, p).s)
	for k in (r.tramos as Array).size():
		if s >= float(r.tramos[k].a) - 0.01 and s <= float(r.tramos[k].b) + 0.01: return k
	return -1

# ── El trabajo ──────────────────────────────────────────────────────────────

## El nivel que sigue de un tramo (hasta su meta): -1 si ya llegó.
static func next_level(t: Dictionary) -> int:
	var nx := int(t.nivel) + 1
	return nx if nx <= int(t.meta) else -1

## ¿Ya no lo tapa nada? `gone`: lo talado (Harvest.gone).
static func cleared(t: Dictionary, gone: Dictionary) -> bool:
	for id in t.tapan:
		if not gone.has(int(id)): return false
	return true

## Los segundos de trabajo de un tramo para su nivel que sigue.
static func seconds_of(t: Dictionary) -> float:
	var nx := next_level(t)
	if nx < 0: return 0.0
	var info: Dictionary = LEVEL_INFO[LEVELS[nx]]
	return float(info.s) * (float(t.b) - float(t.a)) / TRAMO_M

## El próximo tramo para un peón en `from`: [camino, tramo] o [] si nada. El más cerca que no tomó
## nadie, que no tapa nada y al que se llega. `skip(pos)`: lo que se deja de lado (los lobos).
func next_tramo(from: Vector3, gone: Dictionary, now: float = 0.0, skip: Callable = Callable()) -> Array:
	var taken := {}
	for who in _held: taken["%d|%d" % _held[who]] = true
	var best: Array = []
	var bd := INF
	for r in roads:
		for k in (r.tramos as Array).size():
			var t: Dictionary = r.tramos[k]
			if next_level(t) < 0 or not cleared(t, gone) or not stone_ok(t): continue   # sin toda su piedra, todavía no (13c)
			var key := "%d|%d" % [int(r.id), k]
			if taken.has(key) or blocked(int(r.id), k, now): continue
			var at := mid_of(r, k)
			if skip.is_valid() and bool(skip.call(at)): continue
			var d := _flat(at).distance_to(_flat(from)) - float(r.get("prioridad", 0)) * 1.0e6   # los de prioridad, primero
			if d < bd:
				bd = d
				best = [int(r.id), k]
	return best

## La prioridad de un camino (13d; 0 normal, 1 alta), como la de una obra: con ella, apisonarlo y
## traerle piedra le gana a cosechar, acarrear y construir.
func set_priority(id: int, p: int) -> void:
	var r := get_road(id)
	if r.is_empty(): return
	r.prioridad = clampi(p, 0, 1)
	changed.emit(id)

## ¿Hay algo para apisonar? (barato: sin buscar el más cerca)
func has_work(gone: Dictionary) -> bool:
	for r in roads:
		for t in r.tramos:
			if next_level(t) >= 0 and cleared(t, gone) and stone_ok(t): return true
	return false

## El medio de un tramo.
static func mid_of(r: Dictionary, k: int) -> Vector3:
	var t: Dictionary = r.tramos[k]
	if t.has("m"): return t.m
	return point_at(r.puntos, (float(t.a) + float(t.b)) * 0.5)

## Dónde se apila la piedra que espera un tramo (13c): al costado de su medio, de un lado o del otro
## según el tramo (así una fila de pilas no queda toda del mismo lado).
static func heap_at(r: Dictionary, k: int) -> Vector3:
	var t: Dictionary = r.tramos[k]
	var path: PackedVector3Array = r.puntos
	var s := (float(t.a) + float(t.b)) * 0.5
	var j := clampi(int(round(s / maxf(length_of(path) / maxf(path.size() - 1, 1), 0.1))), 0, path.size() - 1)
	return point_at(path, s) + side_at(path, j) * (HALF + 0.45) * (1.0 if k % 2 == 0 else -1.0)   # en la orilla, donde el pasto ya es ralo (más afuera, el pasto alto la tapaba)

## Hacia dónde mira el que trabaja un tramo (un poco más adelante, sobre el camino).
static func look_of(r: Dictionary, k: int) -> Vector3:
	var t: Dictionary = r.tramos[k]
	return point_at(r.puntos, minf((float(t.a) + float(t.b)) * 0.5 + 1.5, float(t.b)))

func reserve(id: int, k: int, who: int) -> void:
	_held[who] = [id, k]

func release(who: int) -> void:
	_held.erase(who)
	_release_stone(who)

func reserved_by(who: int) -> Array:
	return _held.get(who, [])

## Cuántos están trabajando un camino: los que lo apisonan o echan la grava y los que le traen piedra (13c).
func workers_of(id: int) -> int:
	var n := 0
	for who in _held:
		if int(_held[who][0]) == id: n += 1
	for who in _haulers:
		if int(_haulers[who][0]) == id and not _held.has(who): n += 1
	return n

## `who` terminó de trabajar el tramo: sube un nivel. true si de verdad lo hizo (se quitó, ya estaba
## hecho o lo tiene otro: false). `a`: dónde empezaba el tramo cuando lo eligió; si un cruce partió el
## camino y el tramo ya no empieza ahí, no apisona otro pedazo. Sin reserva (las reservas no se
## guardan: el que estaba apisonando al cargar la partida) lo termina si no lo tiene otro.
func work(id: int, k: int, who: int, gone: Dictionary, a: float = -1.0) -> bool:
	var held: Array = _held.get(who, [])
	if not held.is_empty() and (int(held[0]) != id or int(held[1]) != k): return false
	if held.is_empty():
		for other in _held:
			if int(_held[other][0]) == id and int(_held[other][1]) == k: return false
	_held.erase(who)
	var r := get_road(id)
	if r.is_empty() or k < 0 or k >= (r.tramos as Array).size(): return false
	var t: Dictionary = r.tramos[k]
	if a >= 0.0 and absf(float(t.a) - a) > 0.05: return false
	var nx := next_level(t)
	if nx < 0 or not cleared(t, gone) or not stone_ok(t): return false
	spent += int(t.get("piedra", 0))   # la piedra queda puesta en el camino (13c)
	t.piedra = 0
	t.nivel = nx
	t.trabajo = 0.0
	changed.emit(id)
	if (r.tramos as Array).all(func(x): return next_level(x) < 0):
		for x in r.tramos: x.mejora = false   # la mejora pedida terminó: el avance de la ficha vuelve a cero
		finished.emit(id)
	return true

## Lo que quedó de lado vuelve a probarse (fase 3 de Gemini, 8-dic): cambió lo que tapa el paso.
func clear_unreachable() -> void:
	_blocked.clear()

## Un tramo al que no se llega queda de lado un rato; true la primera vez (para avisar una).
func mark_unreachable(id: int, k: int, until: float) -> bool:
	var key := "%d|%d" % [id, k]
	var first: bool = not _blocked.has(key)
	_blocked[key] = until
	return first

func blocked(id: int, k: int, now: float) -> bool:
	var key := "%d|%d" % [id, k]
	if not _blocked.has(key): return false
	if now >= float(_blocked[key]):
		_blocked.erase(key)
		return false
	return true

# ── Mejorar: la piedra (13c) ───────────────────────────────────────────────

## Las piedras que pide un nivel en `len_m` metros (puro): las de LEVEL_INFO por cada TRAMO_M, para
## arriba (un pedazo corto pide al menos una). La única cuenta: la ficha, el acarreo y el aviso suman esto.
static func stone_for(level: int, len_m: float) -> int:
	if level < 0 or level >= LEVELS.size(): return 0
	var per := int(LEVEL_INFO[LEVELS[level]].piedra)
	if per <= 0: return 0
	return maxi(1, ceili(float(per) * len_m / TRAMO_M - 0.001))

## Las piedras que pide un tramo para su nivel que sigue (0 si no pide o ya llegó).
static func stone_need(t: Dictionary) -> int:
	return stone_for(next_level(t), float(t.b) - float(t.a))

## ¿Ya tiene toda su piedra? (sin ella, no se trabaja)
static func stone_ok(t: Dictionary) -> bool:
	return int(t.get("piedra", 0)) >= stone_need(t)

## El nivel al que se puede mejorar un camino: el que sigue al más bajo, si está todo hecho y no se
## está mejorando ya; -1 si no (sin terminar, en obra o ya empedrado). Solo de a un nivel, como el
## panel 2 de la referencia: de tierra a empedrado son dos mejoras.
static func can_upgrade(r: Dictionary) -> int:
	var lo := 99
	for t in r.tramos:
		if int(t.nivel) < 0 or next_level(t) >= 0: return -1
		lo = mini(lo, int(t.nivel))
	return lo + 1 if lo + 1 < LEVELS.size() else -1

## Pide la mejora de todo el camino al nivel que sigue: los tramos de menos nivel llevan `mejora` y su
## meta sube. Se trabajan de a uno (cada tramo con su piedra), así lo más cerca acelera primero.
## Devuelve el nivel pedido (-1 si no se puede).
func upgrade(id: int) -> int:
	var r := get_road(id)
	if r.is_empty(): return -1
	var target := can_upgrade(r)
	if target < 0: return -1
	for t in r.tramos:
		if int(t.nivel) < target:
			t.meta = target
			t.mejora = true
	changed.emit(id)
	return target

## Cancela la mejora: los tramos que no llegaron se quedan como están y su piedra vuelve a las pilas
## (`returned`); los que ya se mejoraron, mejorados quedan. Devuelve cuántas piedras vuelven.
func cancel_upgrade(id: int) -> int:
	var r := get_road(id)
	if r.is_empty(): return 0
	var back := 0
	var at := Vector3.INF
	for k in (r.tramos as Array).size():
		var t: Dictionary = r.tramos[k]
		if not bool(t.get("mejora", false)) and not (int(t.meta) <= int(t.nivel) and int(t.get("piedra", 0)) > 0): continue
		t.mejora = false
		if int(t.meta) > int(t.nivel): t.meta = maxi(int(t.nivel), 0)
		var n := int(t.get("piedra", 0))
		t.piedra = 0
		if n > 0:
			back += n
			if at == Vector3.INF: at = mid_of(r, k)
	_forget_road(id)
	changed.emit(id)
	if back > 0: returned.emit(back, at)
	return back

## La mejora en curso de un camino (puro): {} si no hay; si no {nivel, tramos, hechos, piedra,
## piedra_total}: la piedra cuenta la ya puesta en los tramos mejorados y la que espera en los que faltan.
static func upgrade_of(r: Dictionary) -> Dictionary:
	var target := -1
	var n := 0
	var done := 0
	var got := 0
	var total := 0
	for t in r.tramos:
		if not bool(t.get("mejora", false)): continue
		target = maxi(target, int(t.meta))
		n += 1
		var cost := stone_for(int(t.meta), float(t.b) - float(t.a))
		total += cost
		if int(t.nivel) >= int(t.meta):
			done += 1
			got += cost
		else:
			got += mini(int(t.get("piedra", 0)), cost)
	if n == 0: return {}
	return {"nivel": target, "tramos": n, "hechos": done, "piedra": got, "piedra_total": total}

## Las piedras que le faltan a un tramo, sin contar las que ya van en camino.
func stone_missing(id: int, k: int) -> int:
	var r := get_road(id)
	if r.is_empty() or k < 0 or k >= (r.tramos as Array).size(): return 0
	var t: Dictionary = r.tramos[k]
	return stone_need(t) - int(t.get("piedra", 0)) - int(_incoming.get("%d|%d" % [id, k], 0))

## Cuántos tramos de un camino esperan piedra que nadie le está trayendo (el revisor: contando también
## la que va en camino, la ficha y el aviso decían "no hay piedra" mientras un peón la traía).
func stone_short(id: int) -> int:
	var r := get_road(id)
	var n := 0
	for k in (r.get("tramos", []) as Array).size():
		if stone_missing(id, k) > 0: n += 1
	return n

## ¿Algún tramo espera piedra? (barato)
func wants_stone() -> bool:
	for r in roads:
		for t in r.tramos:
			if int(t.get("piedra", 0)) < stone_need(t): return true
	return false

## La piedra que ya está en los caminos esperando ser puesta (para cuadrar la piedra).
func stone_waiting() -> int:
	var n := 0
	for r in roads:
		for t in r.tramos: n += int(t.get("piedra", 0))
	return n

## El tramo más cerca de `from` que espera piedra: [camino, tramo] o [] si ninguno. Los que no se
## alcanzan y lo que `skip(pos)` deja de lado (los lobos), no.
func next_stone(from: Vector3, now: float = 0.0, skip: Callable = Callable()) -> Array:
	var best: Array = []
	var bd := INF
	for r in roads:
		for k in (r.tramos as Array).size():
			if stone_missing(int(r.id), k) <= 0 or blocked(int(r.id), k, now): continue
			var at := mid_of(r, k)
			if skip.is_valid() and bool(skip.call(at)): continue
			var d := _flat(at).distance_to(_flat(from)) - float(r.get("prioridad", 0)) * 1.0e6
			if d < bd:
				bd = d
				best = [int(r.id), k]
	return best

## Reserva `n` piedras en camino a un tramo (`n` > 1 con la carretilla): las que faltan como mucho.
func reserve_stone(id: int, k: int, who: int, n: int = 1) -> bool:
	_release_stone(who)
	var m := mini(maxi(n, 1), stone_missing(id, k))
	if m <= 0: return false
	var key := "%d|%d" % [id, k]
	_incoming[key] = int(_incoming.get(key, 0)) + m
	_haulers[who] = [id, k, m]
	return true

func _release_stone(who: int) -> void:
	if not _haulers.has(who): return
	var h: Array = _haulers[who]
	_haulers.erase(who)
	var key := "%d|%d" % [int(h[0]), int(h[1])]
	var left := int(_incoming.get(key, 0)) - int(h[2])
	if left > 0: _incoming[key] = left
	else: _incoming.erase(key)

## Llega la piedra al tramo: cuántas toma (0 si ya no la pedía: se quitó, se canceló, se partió y
## ya no empieza en `a`). Lo que sobra lo devuelve el que la trajo.
func deliver_stone(id: int, k: int, who: int, n: int, a: float = -1.0) -> int:
	var mine: Array = _haulers.get(who, [])
	_release_stone(who)
	var r := get_road(id)
	if r.is_empty() or k < 0 or k >= (r.tramos as Array).size() or n <= 0: return 0
	var t: Dictionary = r.tramos[k]
	if a >= 0.0 and absf(float(t.a) - a) > 0.05: return 0
	var room := stone_need(t) - int(t.get("piedra", 0))
	if mine.is_empty() or int(mine[0]) != id or int(mine[1]) != k:   # sin reserva (al cargar, o después de partirse): lo que no van a traer otros
		room -= int(_incoming.get("%d|%d" % [id, k], 0))
	var took := clampi(n, 0, maxi(room, 0))
	if took <= 0: return 0
	t.piedra = int(t.get("piedra", 0)) + took
	changed.emit(id)
	return took

## Lo que falta de un camino (puro): {hechos, total, tapados (tramos que esperan la tala), en_pie
## (árboles o rocas que quedan en pie), sin_marcar (de esos, los que nadie marcó)}.
static func progress_of(r: Dictionary, gone: Dictionary, marked: Dictionary) -> Dictionary:
	var done := 0
	var waiting := 0
	var standing := {}
	var unmarked := {}
	var stones := 0
	var short := 0
	for t in r.tramos:
		stones += int(t.get("piedra", 0))
		if next_level(t) < 0:
			done += 1
			continue
		if not stone_ok(t): short += 1
		if not cleared(t, gone):
			waiting += 1
			for id in t.tapan:
				if gone.has(int(id)): continue
				standing[int(id)] = true
				if not marked.has(int(id)): unmarked[int(id)] = true
	return {"hechos": done, "total": (r.tramos as Array).size(), "tapados": waiting, "en_pie": standing.size(), "sin_marcar": unmarked.size(),
		"sin_piedra": short, "avance": done * 1000 + stones}   # avance: la piedra que llega también cuenta (el aviso de parado)

## Por qué no avanza un camino (puro, para el aviso; uno por camino, no por tramo): "" si no hay
## nada que decir. `stone_free`: las piedras de las pilas que no esperan las obras (-1: no se sabe).
static func stalled_why(pr: Dictionary, free_peons: int, working: int, stone_free: int = -1, prioritized: bool = false) -> String:
	if int(pr.hechos) >= int(pr.total): return ""
	if int(pr.sin_marcar) > 0: return "hay %d árboles o rocas en el camino que nadie marcó para talar" % int(pr.sin_marcar)
	if int(pr.get("sin_piedra", 0)) > 0 and stone_free == 0: return "no hay piedra libre en las pilas (mandá a picar rocas)"
	if int(pr.tapados) >= int(pr.total) - int(pr.hechos): return "esperan que talen %d árboles o rocas" % int(pr.en_pie)
	if working == 0 and free_peons == 0: return "no hay peones libres: sacá a alguien de un puesto"
	if working == 0 and not prioritized: return "los peones están con otras cosas; dale prioridad desde su ficha"   # 13d: si no, en el primer año no se hacía nunca
	return ""

## El nombre de un camino (puro): por su nivel más bajo hecho; sin hacer, "Camino planeado".
static func title_of(r: Dictionary) -> String:
	var lo := 99
	var any_done := false
	for t in r.tramos:
		lo = mini(lo, int(t.nivel))
		if int(t.nivel) >= 0: any_done = true
	if not any_done: return "Camino planeado"
	if lo < 0: return "Camino a medio hacer"
	return String(LEVEL_INFO[LEVELS[lo]].nombre)

# ── Guardar y cargar (sección "caminos") ────────────────────────────────────

func save_state() -> Dictionary:
	var ns := {}
	for id in nodes: ns[str(id)] = [snappedf(nodes[id].x, 0.01), snappedf(nodes[id].y, 0.01), snappedf(nodes[id].z, 0.01)]
	return {"siguiente": next_id, "siguiente_cruce": next_node, "cruces": ns, "piedra_puesta": spent, "caminos": roads.map(func(r): return {
		"id": r.id, "a": r.a, "b": r.b,
		"puntos": Array(r.puntos).map(func(q): return [snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)]),
		"tramos": (r.tramos as Array).map(func(t): return {"a": snappedf(float(t.a), 0.001), "b": snappedf(float(t.b), 0.001),
			"nivel": int(t.nivel), "meta": int(t.meta), "trabajo": snappedf(float(t.trabajo), 0.0001), "tapan": (t.tapan as Array).duplicate(),
			"piedra": int(t.get("piedra", 0)), "mejora": bool(t.get("mejora", false))}),
		"marcados": (r.marcados as Array).duplicate(), "prioridad": int(r.get("prioridad", 0))})}

func load_state(d: Dictionary) -> void:
	roads.clear()
	_by_id.clear()
	nodes.clear()
	_held.clear()
	_blocked.clear()
	_incoming.clear()
	_haulers.clear()
	_grid_dirty = true
	spent = maxi(SaveGame.whole(d, "piedra_puesta", 0), 0)   # una partida de antes de 13c: 0
	next_id = SaveGame.whole(d, "siguiente", 1)
	next_node = SaveGame.whole(d, "siguiente_cruce", 1)
	var ns = d.get("cruces", {})
	if ns is Dictionary:
		for k in ns:
			var q = ns[k]
			if q is Array and (q as Array).size() == 3 and String(k).is_valid_int():
				nodes[int(k)] = Vector3(float(q[0]), float(q[1]), float(q[2]))
				next_node = maxi(next_node, int(k) + 1)
	for rd in d.get("caminos", []):
		if not rd is Dictionary: continue
		var r := _road_from_save(rd)
		if r.is_empty():
			push_warning("[caminos] un camino guardado no se entiende: no se carga")
			continue
		roads.append(r)
		_by_id[int(r.id)] = r
		next_id = maxi(next_id, int(r.id) + 1)
	for id in nodes.keys():   # los cruces sin caminos
		if not roads.any(func(o): return int(o.a) == int(id) or int(o.b) == int(id)): nodes.erase(id)
	changed.emit(-1)

func _road_from_save(rd: Dictionary) -> Dictionary:
	var id := SaveGame.whole(rd, "id", 0)
	var a := SaveGame.whole(rd, "a", -1)
	var b := SaveGame.whole(rd, "b", -1)
	if id <= 0 or not nodes.has(a) or not nodes.has(b): return {}
	var path := PackedVector3Array()
	var raw = rd.get("puntos", [])
	if not raw is Array: return {}
	for q in raw:
		if not (q is Array and (q as Array).size() == 3): return {}
		path.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
	if path.size() < 2: return {}
	var total := length_of(path)
	var tramos: Array = []
	var last := 0.0
	for td in rd.get("tramos", []):
		if not td is Dictionary: return {}
		var ta := SaveGame.num(td, "a")
		var tb := SaveGame.num(td, "b")
		if absf(ta - last) > 0.05 or tb <= ta: return {}
		last = tb
		var tapan: Array = []
		var raw_t = td.get("tapan", [])
		if raw_t is Array:
			for x in raw_t: tapan.append(int(x))
		var t := {"a": ta, "b": tb, "nivel": clampi(SaveGame.whole(td, "nivel", NO_LEVEL), NO_LEVEL, LEVELS.size() - 1),
			"meta": clampi(SaveGame.whole(td, "meta", 0), 0, LEVELS.size() - 1), "trabajo": clampf(SaveGame.num(td, "trabajo"), 0.0, 1.0), "tapan": tapan,
			"piedra": maxi(SaveGame.whole(td, "piedra", 0), 0), "mejora": td.get("mejora", false) == true}
		var extra := int(t.piedra) - stone_need(t)   # una partida rara (tocada a mano): lo que no pide no queda atrapado en el tramo
		if extra > 0:
			t.piedra = int(t.piedra) - extra
			spent += extra
		tramos.append(t)
	if tramos.is_empty() or absf(last - total) > 0.5: return {}
	var marked: Array = []
	var raw_m = rd.get("marcados", [])
	if raw_m is Array:
		for x in raw_m: marked.append(int(x))
	var road := {"id": id, "a": a, "b": b, "puntos": path, "tramos": tramos, "marcados": marked, "prioridad": clampi(SaveGame.whole(rd, "prioridad", 0), 0, 1)}
	_set_mids(road)
	return road
