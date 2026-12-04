class_name OxenRun
extends Node
## Los bueyes en el juego (paso 10·3; los datos y lo que se guarda, en Oxen): en una partida nueva,
## la estaca al lado del campamento con los dos del naufragio; cuando se termina un corral, los de la
## estaca caminan solos hasta él (por la malla de caminos) y viven ahí. El dibujo, en OxenView.
##
## Con el yugo puesto (6b) el buey va detrás de su boyero por donde pasó él (un rastro de sus pasos,
## LEAD_M atrás): dobla donde dobló el boyero y no corta camino por una cerca. Al soltarlo vuelve
## solo a su lugar.

const OX_SPEED: float = 0.9      ## m/s de juego (al paso)
const STAKE_FROM: float = 9.0    ## la estaca, a tanto del centro del campamento (afuera de las pilas y las carpas)
const LEAD_SPEED: float = 0.85   ## con el buey, el boyero camina a este paso (m/s de juego)
const LEAD_M: float = 2.4        ## el buey va tanto detrás del boyero, por el rastro
const CATCH_UP: float = 1.4      ## lo más rápido que lo alcanza si quedó atrás (al salir del corral)

var oxen: Oxen = null
var sites: Sites = null
var terrain: TerrainData = null
var people_sim: PeopleSim = null
var _walks := {}                  ## buey → {pts: PackedVector3Array, i: int}
## Los que tienen que caminar a su lugar esperan a que la malla esté (al cargar, `people_sim.running`) y
## a que se vuelva a hornear (un corral recién terminado: si no, el camino no conoce la cerca y la cruza;
## lo encontró el revisor).
var _home_pending := true
var _trails := {}                 ## buey con el yugo → {pts: el rastro del boyero (del más viejo al último), at: m del rastro donde va el buey, dir, moving}

func setup(p_oxen: Oxen, p_sites: Sites, t: TerrainData, p_sim: PeopleSim, camp: Dictionary) -> void:
	oxen = p_oxen
	sites = p_sites
	terrain = t
	people_sim = p_sim
	if oxen.stake == Vector3.INF: oxen.start(stake_spot(t, camp))   # partida nueva (o una de antes de los bueyes): los del naufragio
	oxen.house(sites)   # un corral terminado con lugar los recibe también al cargar (Sites ya avisó antes de que esto escuchara)
	for ox in oxen.oxen: ox.pos = _on_ground(ox.pos)   # el que nunca caminó no pasó por el suelo
	sites.changed.connect(_on_site_changed)
	_home_pending = true   # el que quedó en el camino sigue hasta su lugar, con la malla lista

## Dónde va la estaca (puro con el terreno): en tierra seca y pareja, a STAKE_FROM del campamento,
## lejos de lo que ya armó el campamento (pilas, carpas, fogata, pozo).
static func stake_spot(t: TerrainData, camp: Dictionary) -> Vector3:
	var c: Vector3 = camp.get("centro", Vector3.ZERO)
	var obstacles: Array = camp.get("obstacles", [])
	for r in [STAKE_FROM, STAKE_FROM + 3.0, STAKE_FROM + 6.0, STAKE_FROM + 10.0]:
		for k in 16:
			var a := k * TAU / 16.0 + 0.3
			var p: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * float(r)
			if t and not stake_ground_ok(t, p): continue
			var free := true
			for o in obstacles:
				if Vector2(p.x - o[0].x, p.z - o[0].z).length() < float(o[1]) + 2.5: free = false
			if free: return Vector3(p.x, t.ground_height(p.x, p.z) if t else c.y, p.z)
	var last: Vector3 = c + Vector3(STAKE_FROM, 0.0, 0.0)
	return Vector3(last.x, t.ground_height(last.x, last.z) if t else c.y, last.z)

## ¿Sirve el suelo para la estaca y los dos bueyes alrededor? (con el terreno): seco, parejo, en el
## claro, como el pozo del campamento (CampPlanner.well_site).
static func stake_ground_ok(t: TerrainData, p: Vector3) -> bool:
	for off in [Vector3.ZERO] + Oxen.STAKE_SPOTS:
		var q: Vector3 = p + (off as Vector3)
		if q.x < 4.0 or q.z < 4.0 or q.x > t.world_size() - 4.0 or q.z > t.world_size() - 4.0: return false
		if t.is_water(q.x, q.z) or t.layer_at("lake", q.x, q.z) > 0.0: return false
		if t.slope_deg(q.x, q.z) > 10.0 or t.layer_at("cliff", q.x, q.z) > 0.15 or t.layer_at("forest", q.x, q.z) > 0.15: return false
	return true

func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, terrain.ground_height(p.x, p.z), p.z) if terrain and p != Vector3.INF else p

func _on_site_changed(id: int) -> void:
	var s := sites.get_site(id)
	if s.is_empty() or s.estado != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): return
	var moved := oxen.house(sites)
	if moved.is_empty(): return
	var names: Array = moved.map(func(e): return String(e[0].nombre))
	Events.say(Oxen.moved_text(names, Sites.named(s.tipo, "a")), "info")
	_home_pending = true   # caminan cuando la malla ya tiene la cerca

## Cada buey que no está en su lugar camina hasta él.
func _send_home_all() -> void:
	for ox in oxen.oxen:
		if oxen.leader_of(int(ox.id)) >= 0: continue   # lo lleva su boyero
		var to := oxen.home_spot(ox, sites)
		if Vector2(to.x - ox.pos.x, to.z - ox.pos.z).length() > 0.8: walk(ox, to)

## Camina a `to` por la malla. Si `to` queda adentro de un corral y el buey afuera, pasa por el medio
## de la tranquera (afuera, adentro y a su lugar, derecho); y al revés para salir.
func walk(ox: Dictionary, to: Vector3) -> void:
	var pen := _pen_at(to)
	var from_pen := _pen_at(ox.pos)
	var pts := PackedVector3Array()
	if not pen.is_empty() and not from_pen.is_empty() and int(pen.id) == int(from_pen.id):
		pts = PackedVector3Array([ox.pos, to])   # adentro del mismo corral: derecho
	else:
		var start: Vector3 = ox.pos
		if not from_pen.is_empty():   # sale de un corral: por la tranquera
			var g: Array = Oxen.gate_points(from_pen)
			pts.append(ox.pos)
			pts.append(g[1])
			start = g[0]
		var goal: Vector3 = to if pen.is_empty() else Oxen.gate_points(pen)[0]
		var leg: PackedVector3Array = people_sim.query.call(start, goal) if people_sim and people_sim.query.is_valid() else PackedVector3Array()
		if leg.is_empty(): leg = PackedVector3Array([start, goal])
		elif Vector2(leg[leg.size() - 1].x - goal.x, leg[leg.size() - 1].z - goal.z).length() > 0.5: leg.append(goal)   # la malla no llega justo: el último tramo, derecho
		pts.append_array(leg)
		if not pen.is_empty():
			pts.append(Oxen.gate_points(pen)[1])
			pts.append(to)
	_walks[int(ox.id)] = {"pts": pts, "i": 1}

## El corral terminado donde queda `p` ({} si en ninguno).
func _pen_at(p: Vector3) -> Dictionary:
	for s in sites.sites:
		if String(s.get("estado", "")) == "lista" and Sites.BUILDINGS[s.tipo].get("corral", false) and Oxen.inside_pen(s, p): return s
	return {}

func walking(id: int) -> bool:
	return _walks.has(id) or bool(_trails.get(id, {}).get("moving", false))

## ¿Lo lleva su boyero con el yugo puesto? (para el dibujo: la rastra y las sogas)
func led(id: int) -> bool:
	return _trails.has(id)

## Hacia dónde camina (para el dibujo): Vector3.ZERO si está quieto.
func heading(id: int) -> Vector3:
	if _trails.has(id): return _trails[id].dir if bool(_trails[id].moving) else Vector3.ZERO
	var w: Dictionary = _walks.get(id, {})
	if w.is_empty(): return Vector3.ZERO
	var ox := oxen.get_ox(id)
	var nxt: Vector3 = w.pts[mini(int(w.i), w.pts.size() - 1)]
	var d := Vector3(nxt.x - ox.pos.x, 0.0, nxt.z - ox.pos.z)
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO

## ¿Se puede pedir un camino ya? La malla en el mapa y sin recortes pendientes.
func _nav_ready() -> bool:
	if people_sim == null or not people_sim.running: return false
	return people_sim.nav == null or people_sim.nav.idle()

func _process(delta: float) -> void:
	if people_sim != null and not people_sim.running: return   # el mundo todavía carga
	_follow(delta)
	if _home_pending and _nav_ready():
		_home_pending = false
		_send_home_all()
	for id in _walks.keys():
		var ox := oxen.get_ox(int(id))
		if ox.is_empty():
			_walks.erase(id)
			continue
		var w: Dictionary = _walks[id]
		var left := OX_SPEED * delta
		while left > 0.0 and int(w.i) < w.pts.size():
			var nxt: Vector3 = w.pts[int(w.i)]
			var d := Vector2(nxt.x - ox.pos.x, nxt.z - ox.pos.z)
			if d.length() <= left:
				ox.pos = Vector3(nxt.x, terrain.ground_height(nxt.x, nxt.z) if terrain else nxt.y, nxt.z)
				left -= d.length()
				w.i = int(w.i) + 1
			else:
				var p: Vector3 = ox.pos + Vector3(d.x, 0.0, d.y).normalized() * left
				ox.pos = Vector3(p.x, terrain.ground_height(p.x, p.z) if terrain else p.y, p.z)
				left = 0.0
		if int(w.i) >= w.pts.size(): _walks.erase(id)

# ── Con el yugo puesto (6b) ─────────────────────────────────────────────────

## Los que lleva un boyero van detrás de él por su rastro; el que soltaron vuelve solo a su lugar.
func _follow(delta: float) -> void:
	for ox in oxen.oxen:
		var id := int(ox.id)
		var who := oxen.leader_of(id)
		var guide: Person = people_sim.people.get_person(who) if who >= 0 and people_sim and people_sim.people else null
		if guide == null:
			if _trails.has(id):   # lo soltaron (lo devolvió, o lo interrumpieron): vuelve solo
				_trails.erase(id)
				_home_pending = true
			continue
		_walks.erase(id)
		if not _trails.has(id): _trails[id] = start_trail(ox.pos, guide.position, _pen_at(ox.pos))
		var tr: Dictionary = _trails[id]
		var pts: PackedVector3Array = tr.pts
		var last: Vector3 = pts[pts.size() - 1]
		if Vector2(guide.position.x - last.x, guide.position.z - last.z).length() > 0.25:
			pts.append(guide.position)
			tr.pts = pts
		var before := float(tr.at)
		tr.at = follow_step(float(tr.at), trail_length(tr.pts), delta)
		var p := point_at(tr.pts, float(tr.at))
		var ahead := point_at(tr.pts, float(tr.at) + 0.6)
		var d := Vector3(ahead.x - p.x, 0.0, ahead.z - p.z)
		if d.length() > 0.05: tr.dir = d.normalized()
		tr.moving = float(tr.at) - before > 0.0005
		ox.pos = _on_ground(p)
		_trim(tr)

## El rastro al ponerle el yugo (puro): desde donde está el buey hasta el boyero; si está adentro del
## corral, por el medio de la tranquera.
static func start_trail(at: Vector3, guide: Vector3, pen: Dictionary) -> Dictionary:
	var pts := PackedVector3Array([at])
	if not pen.is_empty():
		var g: Array = Oxen.gate_points(pen)
		pts.append(g[1])
		pts.append(g[0])
	pts.append(guide)
	return {"pts": pts, "at": 0.0, "dir": Vector3.FORWARD, "moving": false}

## Hasta dónde avanza el buey por el rastro (puro): LEAD_M detrás de la punta (el boyero), sin pasarse
## y sin volver (si el boyero vuelve hacia él, espera); a lo sumo CATCH_UP m/s.
static func follow_step(at: float, total: float, delta: float) -> float:
	var want := total - LEAD_M
	if want <= at: return at
	return minf(want, at + CATCH_UP * delta)

static func trail_length(pts: PackedVector3Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()): n += Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
	return n

## El punto a `m` metros del principio del rastro (puro).
static func point_at(pts: PackedVector3Array, m: float) -> Vector3:
	var left := maxf(m, 0.0)
	for i in range(1, pts.size()):
		var seg := Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
		if left <= seg and seg > 0.0: return pts[i - 1].lerp(pts[i], left / seg)
		left -= seg
	return pts[pts.size() - 1]

## Lo de atrás del rastro que ya no hace falta (más de 3 m detrás del buey) se tira.
func _trim(tr: Dictionary) -> void:
	var pts: PackedVector3Array = tr.pts
	while pts.size() > 2:
		var seg := Vector2(pts[1].x - pts[0].x, pts[1].z - pts[0].z).length()
		if float(tr.at) - seg < 3.0: break
		pts.remove_at(0)
		tr.at = float(tr.at) - seg
	tr.pts = pts
