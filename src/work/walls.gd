class_name Walls
extends RefCounted
## La empalizada y su portón (7-dic, pedido del usuario; investigación en docs/investigacion/defensa_ff.md; referencia
## docs/referencias/defensa/empalizada_1.jpg; los modelos, tools/blender/salmar_empalizada.py). Como el muro de Farthest
## Frontier: el jugador la traza de punto en punto (WallTool), en tramos rectos; cada tramo de hasta MAX_SITE_M es una
## obra (Sites, tipo "empalizada", con su `a` y su `b`) que se arma con módulos de troncos de MODULE_M, con postes
## gruesos en las puntas. Terminada, nadie la cruza: es un obstáculo de la navegación (una caja de THICK de ancho).
##
## Se une a lo que hay sin tocarlo (el revisor del 7-dic: partir una obra que ya existe obligaba a mudar lo que le
## llevaron, el trabajo y a quien iba en camino): las puntas del trazo se pegan a la punta de otro tramo (SNAP_M) o al
## medio de uno (SNAP_LINE_M: una T), y un trazo que cruza a otro se parte en el cruce, el nuevo; el viejo queda
## entero. Las cajas se tocan y la malla queda cerrada. Solo el portón reemplaza: se pone sobre un tramo (GATE_M de
## ancho) y lo corta en hasta tres pedazos (gate_cut). La gente pasa por el portón; los animales no (WildlifeRun frena
## el paso que cruza un muro o un portón terminado: blocks_step). La vida y la armadura (Farthest Frontier, en
## proporción) quedan anotadas para cuando lleguen los saqueadores. Todo esto es puro (test_muros). Números PROPUESTOS.

const MODULE_M: float = 2.0       ## el largo de un módulo de troncos (el modelo: 8 troncos)
const MAX_SITE_M: float = 12.0    ## un trazo largo se parte en obras de hasta esto (se levantan a la vez)
const MIN_M: float = 1.0          ## el tramo más corto
const GATE_M: float = 3.0         ## el ancho del portón (el modelo: de −1,5 a +1,5)
const THICK: float = 1.0          ## el ancho de la caja que se recorta de la malla (= Sites.FENCE_T: con una celda sola se colaban)
const END_PAD: float = 0.25       ## (lo que se dibuja termina en la punta; la caja de la malla sigue NAV_END más allá)
const NAV_HALF: float = 0.95      ## medio ancho de la caja que se recorta de la malla: el recorte no suma el radio del aldeano
const NAV_END: float = 0.85       ## y lo que sigue más allá de cada punta. Con 0,5 y 0,25, la simplificación del contorno se comía las
                                  ## esquinas de la caja y 14 de 33 caminos rozaban la línea junto a una punta suelta, donde el freno de
                                  ## la gente los dejaba trabados (sonda_muro_suelto, el revisor del 7-dic)
const SNAP_M: float = 1.6         ## una punta a menos de esto de otra punta se pega a ella
const SNAP_LINE_M: float = 1.0    ## y a menos de esto del medio de un tramo, se pega al tramo (una T)
const LOGS_PER_MODULE: int = 3    ## troncos por módulo (Farthest Frontier: 3 por casilla)
const WORK_PER_MODULE: float = 12.0
const GATE_LOGS: int = 12         ## el portón (Farthest Frontier: 12)
const GATE_WORK: float = 40.0
const HP_WALL: float = 800.0      ## Farthest Frontier 1.1.0: la empalizada 800 de vida y 18 de armadura; el portón, 650 y 15
const HP_GATE: float = 650.0
const MAX_SLOPE: float = 22.0     ## se traza por pendientes más fuertes que una casa (va por el terreno)
const ANIMAL_BACK: float = 0.9    ## el animal frena a tanto del muro (no se le mete adentro)
const BARRIER_PAD: float = 0.25   ## la línea que frena a los animales sigue tanto más allá de cada punta: el poste (0,2 m de medio ancho)

## Es un muro o un portón (puro).
static func is_wall(tipo: String) -> bool:
	return tipo == "empalizada" or tipo == "porton"

## El giro de un tramo de `a` a `b` (puro): el eje +X del modelo a lo largo del tramo (Basis(UP, yaw) * X = dirección).
static func yaw_of(a: Vector3, b: Vector3) -> float:
	return atan2(-(b.z - a.z), b.x - a.x)

## El largo en el plano (puro).
static func length_of(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()

## Cuántos módulos lleva un tramo de largo `l` (puro): de a MODULE_M, por lo menos uno.
static func modules_of(l: float) -> int:
	return maxi(int(round(l / MODULE_M)), 1)

## Lo de cada obra de muro (puro, como Cemetery.spec): sus puntas, su largo, lo que pide, el trabajo, el radio (la mitad
## del largo: para lo que mide de lejos) y la vida.
static func spec(tipo: String, a: Vector3, b: Vector3) -> Dictionary:
	var l := length_of(a, b)
	var gate := tipo == "porton"
	var n := modules_of(l)
	return {"a": a, "b": b, "largo": l, "modulos": n,
		"pide": {"madera": GATE_LOGS} if gate else {"madera": LOGS_PER_MODULE * n},
		"obra_trabajo": GATE_WORK if gate else WORK_PER_MODULE * n,
		"radio": l * 0.5 + 0.4, "vida": HP_GATE if gate else HP_WALL}

## Dónde va la obra (puro): en el medio, a la altura más baja de las dos puntas (la caja de la malla se proyecta desde
## ahí hacia arriba: en una ladera, desde la punta alta no tapaba la baja).
static func center_of(a: Vector3, b: Vector3) -> Vector3:
	var m := a.lerp(b, 0.5)
	return Vector3(m.x, minf(a.y, b.y), m.z)

## Parte un tramo de `a` a `b` en obras de hasta MAX_SITE_M, de igual largo (puro). [[a, b], …]
static func split_line(a: Vector3, b: Vector3) -> Array:
	var l := length_of(a, b)
	if l < 0.001: return []
	var n := maxi(int(ceil(l / MAX_SITE_M - 0.0001)), 1)
	var out: Array = []
	for i in n:
		out.append([a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n)])
	return out

## El punto del tramo [a, b] más cerca de `p`, como fracción (0…1) (puro).
static func project_t(a: Vector3, b: Vector3, p: Vector3) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var l2 := d.length_squared()
	if l2 < 0.000001: return 0.0
	return clampf(Vector2(p.x - a.x, p.z - a.z).dot(d) / l2, 0.0, 1.0)

## La distancia de `p` al tramo [a, b] en el plano (puro).
static func dist_to(a: Vector3, b: Vector3, p: Vector3) -> float:
	var q := a.lerp(b, project_t(a, b, p))
	return Vector2(p.x - q.x, p.z - q.z).length()

## Dónde se cruzan los tramos [a, b] y [c, d] en el plano, como fracción de [a, b] (puro): -1 si no se cruzan (o son
## paralelos). Con `margin` > 0 las puntas no cuentan (esas se pegan); con `ext` > 0, [c, d] se alarga tanto de cada lado
## y las puntas cuentan (para frenar a los animales: una esquina no deja un hueco).
static func cross_t(a: Vector3, b: Vector3, c: Vector3, d: Vector3, margin: float = 0.02, ext: float = 0.0) -> float:
	var r := Vector2(b.x - a.x, b.z - a.z)
	var s := Vector2(d.x - c.x, d.z - c.z)
	var sl := s.length()
	if sl < 0.000001 or r.length_squared() < 0.000001: return -1.0
	if ext > 0.0:   # el muro, un poco más largo
		var u0 := s / sl * ext
		c = Vector3(c.x - u0.x, c.y, c.z - u0.y)
		s += u0 * 2.0
	var den := r.x * s.y - r.y * s.x
	if absf(den) < 0.000001: return -1.0
	var ac := Vector2(c.x - a.x, c.z - a.z)
	var t := (ac.x * s.y - ac.y * s.x) / den
	var u := (ac.x * r.y - ac.y * r.x) / den
	if margin > 0.0:
		if t <= margin or t >= 1.0 - margin or u <= margin or u >= 1.0 - margin: return -1.0
	elif t < -0.000001 or t > 1.000001 or u < -0.000001 or u > 1.000001: return -1.0
	return clampf(t, 0.0, 1.0)

## A qué se pega un punto (puro): {pos, tipo: "punta" | "tramo" | "", obra, t}. `walls`: [[id, a, b, tipo], …] (los
## tramos de muro y portón que hay). Primero a una punta (SNAP_M); si no, al medio de un tramo de muro (SNAP_LINE_M; a
## un portón no). `extra`: las puntas del trazo en curso (para cerrar el círculo sobre el primer punto).
static func snap(p: Vector3, walls: Array, extra: Array = []) -> Dictionary:
	var best := {"pos": p, "tipo": "", "obra": -1, "t": -1.0}
	var best_d := SNAP_M
	for e in extra:
		var q: Vector3 = e
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best_d:
			best_d = d
			best = {"pos": q, "tipo": "punta", "obra": -1, "t": -1.0}
	for w in walls:
		for k in 2:
			var q: Vector3 = w[1 + k]
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < best_d:
				best_d = d
				best = {"pos": q, "tipo": "punta", "obra": int(w[0]), "t": float(k)}
	if String(best.tipo) != "": return best
	var line_d := SNAP_LINE_M
	for w in walls:
		if w.size() > 3 and String(w[3]) == "porton": continue
		var t := project_t(w[1], w[2], p)
		var q: Vector3 = (w[1] as Vector3).lerp(w[2], t)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		var l := length_of(w[1], w[2])
		if d < line_d and t * l >= MIN_M and (1.0 - t) * l >= MIN_M:   # cerca de una punta, se pegó a la punta
			line_d = d
			best = {"pos": q, "tipo": "tramo", "obra": int(w[0]), "t": t}
	return best

## ¿El tramo [a, b] va encima de [c, d]? (puro): casi paralelos (menos de ~17°) y con al menos un metro de [a, b] a
## menos de medio ancho de [c, d]. Un cruce o una T no es ir encima.
static func overlaps(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> bool:
	var r := Vector2(b.x - a.x, b.z - a.z)
	var s := Vector2(d.x - c.x, d.z - c.z)
	if r.length() < 0.01 or s.length() < 0.01: return false
	if absf(r.normalized().cross(s.normalized())) > 0.3: return false
	var l := r.length()
	var steps := maxi(int(ceil(l / 0.25)), 1)
	var run := 0.0
	for i in steps + 1:
		var q := a.lerp(b, float(i) / steps)
		if dist_to(c, d, q) < THICK * 0.6:
			run += l / steps
			if run >= 1.0: return true
		else: run = 0.0
	return false

## Por qué no se puede trazar el tramo [a, b], "" si se puede (puro con lo que se le pasa). `walls` como en `snap`;
## `ground` (pos → "" o el porqué: agua, pendiente) y `blocked` (pos, radio → "" o qué tapa: una obra que no es muro, el
## campamento, una veta; los muros no van ahí: este se pega a ellos).
static func check_segment(a: Vector3, b: Vector3, walls: Array, ground: Callable, blocked: Callable) -> String:
	var l := length_of(a, b)
	if l < MIN_M: return "muy corto"
	var steps := maxi(int(ceil(l / 0.75)), 1)
	for i in steps + 1:
		var q := a.lerp(b, float(i) / steps)
		var why := String(ground.call(q)) if ground.is_valid() else ""
		if why != "": return why
		var tapa := String(blocked.call(q, THICK * 0.5)) if blocked.is_valid() else ""
		if tapa != "": return "pasa por " + tapa
	for w in walls:
		if overlaps(a, b, w[1], w[2]): return "va encima de otro muro"
		if w.size() > 3 and String(w[3]) == "porton":
			if cross_t(a, b, w[1], w[2], 0.02) >= 0.0: return "cruza un portón"
			for e in [a, b]:   # una punta en el medio de un portón lo tapa (el revisor del 7-dic)
				if dist_to(w[1], w[2], e) < 1.0 and minf(length_of(e, w[1]), length_of(e, w[2])) > 0.3: return "llega a un portón"
	return ""

## El trazo entero (puro): los puntos marcados → las obras [[a, b], …]. Cada lado se parte donde cruza un muro de los
## que hay (el viejo queda entero: las cajas se tocan) y después en obras de hasta MAX_SITE_M; un pedazo de menos de
## MIN_M junto al cruce se suma al de al lado (no queda un palito).
static func trace(pts: Array, walls: Array) -> Array:
	var out: Array = []
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var l := length_of(a, b)
		if l < 0.01: continue
		var cuts: Array = [0.0]
		for c in crossings(a, b, walls):
			var t := float(c[2])
			if t * l - float(cuts[-1]) * l >= MIN_M and (1.0 - t) * l >= MIN_M: cuts.append(t)
		cuts.append(1.0)
		for k in range(1, cuts.size()):
			out.append_array(split_line(a.lerp(b, float(cuts[k - 1])), a.lerp(b, float(cuts[k]))))
	return out

## Dónde cruza [a, b] los tramos de muro que hay (puro): [[obra, t en la obra, t en el nuevo], …], ordenados por el
## nuevo. Los portones no se cruzan (check_segment lo dice).
static func crossings(a: Vector3, b: Vector3, walls: Array) -> Array:
	var out: Array = []
	for w in walls:
		if w.size() > 3 and String(w[3]) == "porton": continue
		var t_new := cross_t(a, b, w[1], w[2])
		if t_new < 0.0: continue
		var t_old := cross_t(w[1], w[2], a, b)
		if t_old < 0.0: continue
		out.append([int(w[0]), t_old, t_new])
	out.sort_custom(func(x, y): return float(x[2]) < float(y[2]))
	return out

## El portón sobre el tramo [a, b] centrado en la fracción `t` (puro): los pedazos [[tipo, a, b], …] (muro a un lado si
## queda, el portón, muro al otro si queda), o [] si no entra. El portón mide GATE_M y se corre hacia la punta si del
## otro lado quedaría menos de MIN_M (el revisor: estirarlo daba portones de 5 m con un modelo de 3); en un tramo de
## menos de GATE_M + MIN_M, el portón lo ocupa entero.
static func gate_cut(a: Vector3, b: Vector3, t: float) -> Array:
	var l := length_of(a, b)
	if l < GATE_M - 0.01: return []
	if l < GATE_M + MIN_M: return [["porton", a, b]]
	var free := l - GATE_M   # lo que queda de muro, entre los dos lados
	var want := clampf(t * l - GATE_M * 0.5, 0.0, free)   # lo del lado de `a`, con el portón donde se pidió
	var left := want
	var best := INF
	for cand in [want, 0.0, MIN_M, free - MIN_M, free]:   # cada lado, nada o por lo menos MIN_M: lo más cerca de lo pedido
		var c := float(cand)
		var right := free - c
		if c < -0.0001 or right < -0.0001: continue
		if (c > 0.0001 and c < MIN_M - 0.0001) or (right > 0.0001 and right < MIN_M - 0.0001): continue
		if absf(c - want) < best:
			best = absf(c - want)
			left = c
	var out: Array = []
	var g0 := a.lerp(b, left / l) if left > 0.0001 else a
	var g1 := a.lerp(b, (left + GATE_M) / l) if free - left > 0.0001 else b
	if left > 0.0001: out.append(["empalizada", a, g0])
	out.append(["porton", g0, g1])
	if free - left > 0.0001: out.append(["empalizada", g1, b])
	return out

## Las puntas de todos los tramos, sin repetir (puro): donde van los postes. `walls` como en `snap`.
static func posts(walls: Array) -> Array:
	var out: Array = []
	for w in walls:
		for k in 2:
			var q: Vector3 = w[1 + k]
			if not out.any(func(o): return Vector2((o as Vector3).x - q.x, (o as Vector3).z - q.z).length() < 0.3): out.append(q)
	return out

## El obstáculo de un tramo terminado para la navegación (como Sites.fence_obstacles: una caja girada, NavBuilder.shape_of).
## El portón no tiene (la gente pasa por ahí).
static func obstacle(a: Vector3, b: Vector3) -> Array:
	var c := center_of(a, b)
	var hx := length_of(a, b) * 0.5 + NAV_END
	var hz := NAV_HALF
	return [c, Vector2(hx, hz).length(), c, hx, hz, yaw_of(a, b), "caja"]

## ¿El paso de `p0` a `p1` cruza alguna de estas líneas? (puro) `lines`: [[a, b], …] de los muros y portones terminados.
static func blocks_step(p0: Vector3, p1: Vector3, lines: Array) -> bool:
	return first_hit(p0, p1, lines) >= 0.0

## La primera línea que cruza el paso de `p0` a `p1`, como fracción del paso (puro): -1 si ninguna. Las líneas se alargan
## BARRIER_PAD de cada lado y las puntas cuentan: por una esquina no se pasa.
static func first_hit(p0: Vector3, p1: Vector3, lines: Array) -> float:
	var best := 2.0
	var lo := Vector2(minf(p0.x, p1.x), minf(p0.z, p1.z)) - Vector2.ONE * BARRIER_PAD
	var hi := Vector2(maxf(p0.x, p1.x), maxf(p0.z, p1.z)) + Vector2.ONE * BARRIER_PAD
	for ln in lines:
		var a: Vector3 = ln[0]
		var b: Vector3 = ln[1]
		if maxf(a.x, b.x) < lo.x or minf(a.x, b.x) > hi.x or maxf(a.z, b.z) < lo.y or minf(a.z, b.z) > hi.y: continue
		var t := cross_t(p0, p1, a, b, 0.0, BARRIER_PAD)
		if t >= 0.0 and t < best: best = t
	return best if best <= 1.0 else -1.0

## ¿Una persona que va de `p0` a `p1` atraviesa un muro? (puro) `lines`: los tramos de empalizada terminados (el
## portón no: por ahí se pasa). Sin alargar las puntas (las esquinas las cierra la malla). Es la red de abajo (la sonda
## del encierro, 7-dic): un camino viejo de antes de que se terminara el muro, uno pedido mientras la malla se rehace,
## o el camino de la aldea, que se recorre por sus puntos y no por la malla. Quien quedó parado sobre la línea cuando se
## terminó el muro lo suelta PeopleSim (`near`), no esto: con la excepción acá, el que se acercaba de a centímetros
## entraba a la franja y desde ahí cruzaba.
static func person_blocked(p0: Vector3, p1: Vector3, lines: Array) -> bool:
	for ln in lines:
		var a: Vector3 = ln[0]
		var b: Vector3 = ln[1]
		if maxf(a.x, b.x) < minf(p0.x, p1.x) or minf(a.x, b.x) > maxf(p0.x, p1.x) or maxf(a.z, b.z) < minf(p0.z, p1.z) or minf(a.z, b.z) > maxf(p0.z, p1.z): continue
		if cross_t(p0, p1, a, b, 0.0, 0.0) >= 0.0: return true
	return false

## ¿`p` está sobre alguna de las líneas (a menos de `r`)? (puro)
static func near(p: Vector3, lines: Array, r: float) -> bool:
	for ln in lines:
		if dist_to(ln[0], ln[1], p) < r: return true
	return false

## ¿Algún pedazo de `pts` atraviesa alguna de las líneas? (puro) Para el camino de la aldea: si cruza un muro sin
## portón, ese viaje no va por el camino (va por la malla, que rodea).
static func path_crosses(pts: PackedVector3Array, lines: Array) -> bool:
	for i in range(1, pts.size()):
		for ln in lines:
			if cross_t(pts[i - 1], pts[i], ln[0], ln[1], 0.0, 0.0) >= 0.0: return true
	return false

## Quienes de `people` (vivos y fuera de la cuna) no llegan a `camp` por `find_fn(a, b) -> PackedVector3Array`
## (fase 10 de Gemini: deduplica por celda de 2,5 m lejos de muros y aprovecha los puntos del camino exitoso
## para no repetir cientos de `find_path` síncronos en un solo cuadro).
const ENCLOSE_CELL: float = 2.5
static func apart_from_camp(people: Array, camp: Vector3, find_fn: Callable, wall_lines: Array) -> Array:
	var apart: Array = []
	var cell_ok := {}   # Vector2i → bool (solo para celdas sin un muro pegado que pueda partirlas en dos)
	for p in people:
		if p.health <= 0.0 or p.in_cradle: continue
		if Vector2(p.position.x - camp.x, p.position.z - camp.z).length() < 3.0: continue
		var cell := Vector2i(int(floor(p.position.x / ENCLOSE_CELL)), int(floor(p.position.z / ENCLOSE_CELL)))
		var safe_cell := not near(p.position, wall_lines, ENCLOSE_CELL)
		if safe_cell and cell_ok.has(cell):
			if not bool(cell_ok[cell]): apart.append(p)
			continue
		var path: PackedVector3Array = find_fn.call(p.position, camp)
		var ok := path.size() > 0 and Vector2(path[path.size() - 1].x - camp.x, path[path.size() - 1].z - camp.z).length() < 3.0
		if safe_cell: cell_ok[cell] = ok
		if ok:
			for pt in path:
				var pc := Vector2i(int(floor(pt.x / ENCLOSE_CELL)), int(floor(pt.z / ENCLOSE_CELL)))
				if not cell_ok.has(pc) and not near(pt, wall_lines, ENCLOSE_CELL):
					cell_ok[pc] = true
		else:
			apart.append(p)
	return apart

## El aviso de quién quedó encerrado (puro). `camp_out`: el campamento tiene salida; `with_camp`: cuántos están del
## lado del campamento; `apart`: los nombres de los que no llegan al campamento; `trapped`: de esos, los que no tienen
## salida. "" si nadie quedó encerrado.
static func enclosed_text(camp_out: bool, with_camp: int, apart: Array, trapped: Array) -> String:
	var parts: PackedStringArray = []
	if not camp_out:
		parts.append("La empalizada cerró el campamento sin portón: %s no %s salir a trabajar, a talar ni a buscar lo que hay afuera" % ["nadie" if with_camp <= 0 else ("el que está adentro" if with_camp == 1 else "los %d de adentro" % with_camp), "puede" if with_camp <= 1 else "pueden"])
		if not apart.is_empty(): parts.append("%s quedó afuera sin poder volver" % _names(apart) if apart.size() == 1 else "%s quedaron afuera sin poder volver" % _names(apart))
	elif not trapped.is_empty():
		parts.append("%s %s adentro de la empalizada, sin salida" % [_names(trapped), "quedó" if trapped.size() == 1 else "quedaron"])
	if parts.is_empty(): return ""
	return ". ".join(parts) + ". Poné un portón en la empalizada."

static func _names(list: Array) -> String:
	if list.size() <= 3: return ", ".join(PackedStringArray(list.map(func(x): return String(x))))
	return "%s y %d más" % [", ".join(PackedStringArray(list.slice(0, 2).map(func(x): return String(x)))), list.size() - 2]

## El camino de un animal cortado en el primer muro o portón que cruza (puro): llega hasta ANIMAL_BACK antes y no
## pasa. Si el muro está justo al lado, el camino queda de un punto (se queda quieto, no pide otro).
static func clip_path(path: PackedVector3Array, lines: Array) -> PackedVector3Array:
	if path.size() < 2 or lines.is_empty(): return path
	var out := PackedVector3Array([path[0]])
	for i in range(1, path.size()):
		var p0 := path[i - 1]
		var p1 := path[i]
		var t := first_hit(p0, p1, lines)
		if t >= 0.0:
			var seg := length_of(p0, p1)
			var stop := maxf(t - ANIMAL_BACK / maxf(seg, 0.001), 0.0)
			if stop * seg > 0.05: out.append(p0.lerp(p1, stop))
			return out
		out.append(p1)
	return out
