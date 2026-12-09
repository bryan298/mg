class_name RoadRoutes
extends RefCounted
## Usar los caminos (13b; docs/ALDEANOS.md 5.22). Puro, con pruebas.
## - La velocidad por nivel: sobre un tramo hecho se camina más rápido (tierra +25 %, grava +40 %,
##   empedrado +60 %). Un tramo planeado es pasto con estacas: como el campo.
## - La ruta honesta: de A a B se compara ir derecho con entrar al camino más cerca de A, seguir la
##   red (los cruces de Roads son los nodos; el tiempo de cada pedazo, por el nivel de cada tramo) y
##   salir en el punto del camino más cerca de B. Va por el camino solo si llega antes (con un margen,
##   para no dar vueltas por un segundo). Así no pasa lo de Farthest Frontier, donde el camino rendía
##   tan poco que nadie lo usaba, ni lo contrario: gente que da un rodeo por el camino y tarda más.
## Las distancias de entrar y salir son en línea recta (las dos opciones se miden igual); el recorrido
## de verdad lo arma PeopleSim con la navegación hasta la entrada y desde la salida.

const FACTOR := {-1: 1.0, 0: 1.25, 1: 1.4, 2: 1.6}   ## lo que rinde caminar sobre cada nivel
const MARGIN: float = 0.05         ## por el camino, solo si ahorra más que esto del viaje…
const MIN_GAIN_S: float = 2.0      ## …y más que estos segundos
const ENTRY_MAX: float = 120.0     ## un camino a más de esto de A o de B no se mira
const ENTRIES: int = 3             ## cuántos caminos se prueban para entrar y para salir (13d: con uno solo, el más cerca, si ese no llegaba al destino se iba derecho aunque otro sí llegara)

## Lo que rinde caminar sobre un nivel (-1: sin hacer).
static func factor(level: int) -> float:
	return float(FACTOR.get(level, 1.0))

## El factor del tramo que cae a `s` metros del comienzo de un camino.
static func factor_at(r: Dictionary, s: float) -> float:
	for t in r.tramos:
		if s >= float(t.a) - 0.001 and s <= float(t.b) + 0.001: return factor(int(t.nivel))
	return 1.0

## ¿Hay algo hecho en la red? (sin nada hecho, ni se mira)
static func any_done(roads: Roads) -> bool:
	for r in roads.roads:
		for t in r.tramos:
			if int(t.nivel) >= 0: return true
	return false

## El tiempo (s) de caminar un camino de `x` a `y` metros (en cualquier orden) a `speed` m/s.
static func time_along(r: Dictionary, x: float, y: float, speed: float) -> float:
	var lo := minf(x, y)
	var hi := maxf(x, y)
	var t_total := 0.0
	for t in r.tramos:
		var a := maxf(float(t.a), lo)
		var b := minf(float(t.b), hi)
		if b > a: t_total += (b - a) / (speed * factor(int(t.nivel)))
	return t_total

## Las cajas de los caminos con algo hecho (camino → Rect2 agrandada ENTRY_MAX), guardadas hasta que la
## red cambie (Roads.version): `best` corre en cada viaje de cada persona (el revisor).
static var _boxes := {}
static var _boxes_of: Roads = null
static var _boxes_ver := -1

static func _done_boxes(roads: Roads) -> Dictionary:
	if _boxes_of != roads or _boxes_ver != roads.version:
		_boxes = {}
		for r in roads.roads:
			if (r.tramos as Array).any(func(t): return int(t.nivel) >= 0): _boxes[int(r.id)] = Roads.box_of(r.puntos, ENTRY_MAX)
		_boxes_of = roads
		_boxes_ver = roads.version
	return _boxes

## El punto de la red más cerca de `p`: {camino, s, pos, d} o {} si no hay ninguno a ENTRY_MAX. Solo
## caminos con algo hecho: uno planeado más cerca tapaba al hecho (el revisor).
static func nearest_entry(roads: Roads, p: Vector3) -> Dictionary:
	var all := nearest_entries(roads, p, 1)
	return all[0] if not all.is_empty() else {}

## Los `n` caminos con algo hecho más cerca de `p` (a ENTRY_MAX como mucho), cada uno con su punto más
## cerca: [{camino, s, pos, d}], del más cerca al más lejos.
static func nearest_entries(roads: Roads, p: Vector3, n: int) -> Array:
	var out: Array = []
	var boxes := _done_boxes(roads)
	for r in roads.roads:
		if not boxes.has(int(r.id)) or not (boxes[int(r.id)] as Rect2).has_point(Vector2(p.x, p.z)): continue
		var near := Roads.nearest_on(r.puntos, p)
		if float(near.d) < ENTRY_MAX: out.append({"camino": int(r.id), "s": float(near.s), "pos": near.pos, "d": float(near.d)})
	out.sort_custom(func(x, y): return float(x.d) < float(y.d))
	return out.slice(0, n)

## La mejor ruta por la red de `a` a `b` caminando a `speed` m/s (puro): {} si no hay red cerca o si
## derecho se llega antes. Si conviene: {entrada, salida, puntos, factores, tiempo, directo}: `puntos`
## va de la entrada a la salida por los caminos y `factores[i]` es lo que rinde el pedazo que termina en
## el punto i (el primero, 1).
static func best(roads: Roads, a: Vector3, b: Vector3, speed: float) -> Dictionary:
	if roads == null or roads.roads.is_empty() or speed <= 0.0: return {}
	var direct := Vector2(a.x - b.x, a.z - b.z).length() / speed
	var ins := nearest_entries(roads, a, ENTRIES)
	var outs := nearest_entries(roads, b, ENTRIES)
	var total := INF
	var e1 := {}
	var e2 := {}
	var legs := {}
	for i in ins:   # entrar por uno de los caminos más cerca y salir por otro: el par que llega antes
		for o in outs:
			var off := (float(i.d) + float(o.d)) / speed
			if off >= direct * (1.0 - MARGIN) or off >= total: continue   # solo entrar y salir ya cuesta más que ir derecho
			var l := _shortest(roads, i, o, speed)
			if l.is_empty(): continue
			if off + float(l.tiempo) < total:
				total = off + float(l.tiempo)
				e1 = i
				e2 = o
				legs = l
	if legs.is_empty(): return {}
	if total >= direct * (1.0 - MARGIN) or direct - total < MIN_GAIN_S: return {}
	var pts := PackedVector3Array()
	var fac := PackedFloat32Array()
	for leg in legs.tramos:
		_append(pts, fac, roads.get_road(int(leg[0])), float(leg[1]), float(leg[2]))
	if pts.size() < 2: return {}
	return {"entrada": e1.pos, "salida": e2.pos, "puntos": pts, "factores": fac, "tiempo": total, "directo": direct, "tiempo_camino": float(legs.tiempo)}

## ¿El viaje por el camino sigue conviniendo con los tramos de verdad de la navegación? (puro) `first` y
## `last`: los metros de ir hasta la entrada y de la salida al destino; `road_s`: el tiempo del camino;
## `direct_m`: la línea recta de A a B (lo menos que puede costar ir derecho). Con un lago o un
## acantilado entre A y la entrada, la línea recta decía "por el camino" y el rodeo real tardaba más.
static func still_worth(first_m: float, road_s: float, last_m: float, direct_m: float, speed: float) -> bool:
	if speed <= 0.0: return false
	var total := (first_m + last_m) / speed + road_s
	var direct := direct_m / speed
	return total < direct * (1.0 - MARGIN) and direct - total >= MIN_GAIN_S

## El largo (en el plano) de un recorrido.
static func length_xz(path: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, path.size()): l += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
	return l

## Grafo de adyacencia de la red cacheado por `roads.version` (fase 10 de Gemini: evita reconstruir todas las
## aristas y buscar caminos linealmente hasta 9 veces por viaje).
static var _graph_adj := {}        ## nodo (int) → [[vecino, road_dict, sa, sb], …]
static var _graph_lens := {}       ## road_id → largo total
static var _graph_of: Roads = null
static var _graph_ver: int = -1

static func _ensure_graph(roads: Roads) -> void:
	if _graph_of == roads and _graph_ver == roads.version: return
	_graph_adj = {}
	_graph_lens = {}
	for r in roads.roads:
		var rid := int(r.id)
		var l := Roads.length_of(r.puntos)
		_graph_lens[rid] = l
		var na := int(r.a)
		var nb := int(r.b)
		if not _graph_adj.has(na): _graph_adj[na] = []
		if not _graph_adj.has(nb): _graph_adj[nb] = []
		(_graph_adj[na] as Array).append([nb, r, 0.0, l])
		(_graph_adj[nb] as Array).append([na, r, l, 0.0])
	_graph_of = roads
	_graph_ver = roads.version

## El camino más rápido por la red de la entrada a la salida (Dijkstra sobre los cruces, con la entrada
## y la salida como cruces de mentira en el medio de su camino): {tiempo, tramos: [[camino, desde_s,
## hasta_s], …]} o {} si no se conectan.
static func _shortest(roads: Roads, e1: Dictionary, e2: Dictionary, speed: float) -> Dictionary:
	var c1 := int(e1.camino)
	var c2 := int(e2.camino)
	if c1 == c2 and absf(float(e1.s) - float(e2.s)) < 0.01: return {}
	_ensure_graph(roads)
	# Adyacencia local solo para los caminos partidos por E1 y E2; el resto lee _graph_adj directo
	var split_ids := {c1: true, c2: true}
	var local_adj := {}
	for rid in split_ids:
		var r := roads.get_road(int(rid))
		if r.is_empty(): continue
		var cuts: Array = [[0.0, int(r.a)], [float(_graph_lens.get(int(rid), Roads.length_of(r.puntos))), int(r.b)]]
		if c1 == int(rid): cuts.append([float(e1.s), "E1"])
		if c2 == int(rid): cuts.append([float(e2.s), "E2"])
		cuts.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		for k in range(1, cuts.size()):
			var u0 = cuts[k - 1][1]
			var v0 = cuts[k][1]
			var s0 := float(cuts[k - 1][0])
			var s1 := float(cuts[k][0])
			if not local_adj.has(u0): local_adj[u0] = []
			if not local_adj.has(v0): local_adj[v0] = []
			(local_adj[u0] as Array).append([v0, r, s0, s1])
			(local_adj[v0] as Array).append([u0, r, s1, s0])
	var dist := {"E1": 0.0}
	var prev := {}
	var todo := ["E1"]
	var done := {}
	while not todo.is_empty():
		var u = todo[0]
		var ui := 0
		for i in todo.size():
			if float(dist[todo[i]]) < float(dist[u]):
				u = todo[i]
				ui = i
		todo.remove_at(ui)
		if done.has(u): continue
		done[u] = true
		if u is String and u == "E2": break
		if _graph_adj.has(u):
			for edge in _graph_adj[u]:
				var r_base: Dictionary = edge[1]
				if split_ids.has(int(r_base.id)): continue
				var v = edge[0]
				var sa := float(edge[2])
				var sb := float(edge[3])
				var nd := float(dist[u]) + time_along(r_base, sa, sb, speed)
				if not dist.has(v) or nd < float(dist[v]) - 1e-9:
					dist[v] = nd
					prev[v] = [u, int(r_base.id), sa, sb]
					todo.append(v)
		if local_adj.has(u):
			for edge in local_adj[u]:
				var r_loc: Dictionary = edge[1]
				var v = edge[0]
				var sa := float(edge[2])
				var sb := float(edge[3])
				var nd := float(dist[u]) + time_along(r_loc, sa, sb, speed)
				if not dist.has(v) or nd < float(dist[v]) - 1e-9:
					dist[v] = nd
					prev[v] = [u, int(r_loc.id), sa, sb]
					todo.append(v)
	if not dist.has("E2"): return {}
	var legs: Array = []
	var cur = "E2"
	while not _same(cur, "E1"):
		var pv: Array = prev[cur]
		legs.push_front([pv[1], pv[2], pv[3]])
		cur = pv[0]
	return {"tiempo": float(dist["E2"]), "tramos": legs}

static func _same(x, y) -> bool:
	return typeof(x) == typeof(y) and x == y

## Agrega los puntos de un camino de `from_s` a `to_s` (para atrás si to_s < from_s), con el factor
## de cada pedazo.
static func _append(pts: PackedVector3Array, fac: PackedFloat32Array, r: Dictionary, from_s: float, to_s: float) -> void:
	var path: PackedVector3Array = r.puntos
	var marks: Array = [from_s]   # los metros donde hay un punto, entre from_s y to_s
	var acc := 0.0
	var inner: Array = []
	for i in range(1, path.size() - 1):
		acc += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
		if acc > minf(from_s, to_s) + 0.01 and acc < maxf(from_s, to_s) - 0.01: inner.append(acc)
	if to_s < from_s: inner.reverse()
	marks.append_array(inner)
	marks.append(to_s)
	for k in marks.size():
		var s := float(marks[k])
		var q := Roads.point_at(path, s)
		if not pts.is_empty() and Vector2(q.x - pts[-1].x, q.z - pts[-1].z).length() < 0.01: continue
		pts.append(q)
		fac.append(1.0 if pts.size() == 1 else factor_at(r, (float(marks[k - 1]) + s) * 0.5 if k > 0 else s))
