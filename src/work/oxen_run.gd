class_name OxenRun
extends Node
## Los bueyes en el juego (paso 10·3a; los datos y lo que se guarda, en Oxen): en una partida nueva,
## la estaca al lado del campamento con los dos del naufragio; cuando se termina un corral, los de la
## estaca caminan solos hasta él (por la malla de caminos) y viven ahí. El dibujo, en OxenView.

const OX_SPEED: float = 0.9      ## m/s de juego (al paso)
const STAKE_FROM: float = 9.0    ## la estaca, a tanto del centro del campamento (afuera de las pilas y las carpas)

var oxen: Oxen = null
var sites: Sites = null
var terrain: TerrainData = null
var people_sim: PeopleSim = null
var _walks := {}                  ## buey → {pts: PackedVector3Array, i: int}
## Los que tienen que caminar a su lugar esperan a que la malla esté (al cargar, `people_sim.running`) y
## a que se vuelva a hornear (un corral recién terminado: si no, el camino no conoce la cerca y la cruza;
## lo encontró el revisor).
var _home_pending := true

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
	return _walks.has(id)

## Hacia dónde camina (para el dibujo): Vector3.ZERO si está quieto.
func heading(id: int) -> Vector3:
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
