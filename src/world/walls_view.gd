class_name WallsView
extends Node3D
## La empalizada y el portón dibujados (7-dic; referencia docs/referencias/defensa/empalizada_1.jpg; las piezas, de
## tools/blender/salmar_empalizada.py). Cada tramo se arma con módulos de 2 m (estirados apenas para cerrar justo),
## cada uno al suelo que tiene debajo, y postes gruesos en las puntas de lo terminado (sin repetir: una esquina, un
## poste). En obra (panel 4 de la referencia): la zanja con estacas a lo largo y los módulos que se levantan de a uno a
## medida que avanza el trabajo. El portón: su armazón mientras se hace; terminado, las dos hojas, que se abren cuando
## alguien está por pasar y se cierran solas (los animales no pasan igual: WildlifeRun).

const PIECES := "res://assets/buildings/salmar/%s.glb"
const OPEN_M: float = 2.6         ## alguien a menos de esto del portón: se abre
const OPEN_SPEED: float = 2.2     ## rad/s
const LOOK_S: float = 0.15        ## cada cuánto mira si viene alguien

var sites: Sites = null
var terrain: TerrainData = null
var people: People = null
var _roots := {}                   ## obra → {root, key, hojas: [Node3D, Node3D], abre: float, quiere: float}
var _posts: Node3D = null
var _posts_key := ""
var _scenes := {}
var _look := 0.0
var _loading := false

func setup(p_sites: Sites, t: TerrainData, p_people: People) -> void:
	sites = p_sites
	terrain = t
	people = p_people
	_posts = Node3D.new()
	_posts.name = "Postes"
	add_child(_posts)
	sites.changed.connect(refresh)
	sites.removed.connect(func(id: int):
		if _roots.has(id):
			(_roots[id].root as Node).queue_free()
			_roots.erase(id)
		_refresh_posts())
	_loading = true   # los postes, una vez al final (el revisor: uno por tramo, al cargar 100 tramos tardaba 140 ms)
	for s in sites.sites: refresh(int(s.id))
	_loading = false
	_refresh_posts()

## Lo que se ve de un tramo (puro): {zanja: la zanja con estacas a lo largo, tramos: cuántos módulos levantados}.
static func stage(p: float, done: bool, modules: int) -> Dictionary:
	if done: return {"zanja": false, "tramos": modules}
	return {"zanja": true, "tramos": clampi(int(floor(clampf(p, 0.0, 1.0) * float(modules))), 0, modules)}

## Los módulos de un tramo de `a` a `b` (puro): [[centro, estirado], …], en el orden en que se levantan.
static func modules(a: Vector3, b: Vector3) -> Array:
	var l := Walls.length_of(a, b)
	var n := Walls.modules_of(l)
	var out: Array = []
	for i in n: out.append([a.lerp(b, (float(i) + 0.5) / float(n)), l / float(n) / Walls.MODULE_M])
	return out

## Los postes (puro con la lista): las puntas de los tramos de empalizada TERMINADOS, sin repetir y sin las del portón
## (el portón trae los suyos). `walls`: [[id, a, b, tipo], …] (Sites.wall_list con `done`).
static func post_spots(walls: Array) -> Array:
	var gate_ends: Array = []
	for w in walls:
		if String(w[3]) == "porton": gate_ends.append_array([w[1], w[2]])
	var out: Array = []
	for q in Walls.posts(walls.filter(func(w): return String(w[3]) == "empalizada")):
		if not gate_ends.any(func(g): return Vector2((g as Vector3).x - (q as Vector3).x, (g as Vector3).z - (q as Vector3).z).length() < 0.3): out.append(q)
	return out

func refresh(id: int) -> void:
	var s := sites.get_site(id)
	if s.is_empty() or not Walls.is_wall(String(s.tipo)) or not s.has("a"): return
	var done: bool = String(s.estado) == "lista"
	var gate := String(s.tipo) == "porton"
	var st := stage(sites.progress(id), done, int(s.get("modulos", 1)))
	var key := "%s|%s|%s" % [str(s.a), str(s.b), str(st)]
	if _roots.has(id) and String(_roots[id].key) == key: return
	if _roots.has(id): (_roots[id].root as Node).queue_free()
	var root := Node3D.new()
	root.name = "Muro_%d" % id
	add_child(root)
	var e := {"root": root, "key": key, "hojas": [], "abre": 0.0, "quiere": 0.0}
	_roots[id] = e
	var yaw := Walls.yaw_of(s.a, s.b)
	if gate:
		var l := Walls.length_of(s.a, s.b)
		var at: Vector3 = (s.a as Vector3).lerp(s.b, 0.5)
		var n := _piece("porton" if done else "armazon_porton", root, at, yaw, l / Walls.GATE_M)
		if done and n:
			for k in ["Hoja_izq", "Hoja_der"]:
				var h: Node3D = n.find_child(k, true, false)
				if h: e.hojas.append(h)
	else:
		var mods := modules(s.a, s.b)
		for i in mods.size():
			if i < int(st.tramos): _piece("empalizada_tramo", root, mods[i][0], yaw, float(mods[i][1]))
			elif st.zanja: _piece("armazon_empalizada", root, mods[i][0], yaw, float(mods[i][1]))
	# Terminado, envejece (12-dic, BuildingAge)
	if done: BuildingAge.track("muro_%d" % id, BuildingAge.dress(root), BuildingAge.born_of(s))
	else: BuildingAge.untrack("muro_%d" % id)
	if done and not _loading: _refresh_posts()

## Una pieza: a lo largo del tramo, estirada en su X, al suelo que tiene debajo.
func _piece(model: String, parent: Node3D, at: Vector3, yaw: float, stretch: float) -> Node3D:
	if not _scenes.has(model):
		_scenes[model] = load(PIECES % model) if ResourceLoader.exists(PIECES % model) else null
	if _scenes[model] == null: return null
	var n: Node3D = (_scenes[model] as PackedScene).instantiate()
	var y := terrain.ground_height(at.x, at.z) if terrain else at.y
	n.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(stretch, 1.0, 1.0)), Vector3(at.x, y, at.z))
	parent.add_child(n)
	return n

func _refresh_posts() -> void:
	var spots := post_spots(Sites.wall_list(sites.sites, true))
	var key := str(spots)
	if key == _posts_key: return
	_posts_key = key
	for c in _posts.get_children(): c.queue_free()
	var posts: Array = []
	for q in spots:
		var n := _piece("empalizada_poste", _posts, q, 0.0, 1.0)
		if n: posts.append_array(BuildingAge.dress(n))
	var born: float = NAN   # los postes, tan viejos como el tramo terminado más viejo
	for w in sites.sites:
		if Walls.is_wall(String(w.tipo)) and String(w.estado) == "lista" and w.has("lista_dia") and (is_nan(born) or float(w.lista_dia) < born): born = float(w.lista_dia)
	BuildingAge.track("postes_empalizada", posts, born)

## Las hojas: se abren si alguien está por pasar (a OPEN_M), hacia adentro (−Z del portón), y se cierran solas.
func _process(delta: float) -> void:
	_look -= delta
	var look := _look <= 0.0
	if look: _look = LOOK_S
	for id in _roots:
		var e: Dictionary = _roots[id]
		if (e.hojas as Array).is_empty(): continue
		if look:
			var s := sites.get_site(int(id))
			e.quiere = 1.0 if not s.is_empty() and _someone_near((s.a as Vector3).lerp(s.b, 0.5)) else 0.0
		var target := float(e.quiere) * (PI * 0.5)
		if is_equal_approx(float(e.abre), target): continue
		e.abre = move_toward(float(e.abre), target, OPEN_SPEED * delta)
		(e.hojas[0] as Node3D).rotation.y = float(e.abre)
		if e.hojas.size() > 1: (e.hojas[1] as Node3D).rotation.y = -float(e.abre)

func _someone_near(c: Vector3) -> bool:
	if people == null: return false
	var r2 := OPEN_M * OPEN_M
	for p in people.all():
		var dx := absf((p as Person).position.x - c.x)
		var dz := absf((p as Person).position.z - c.z)
		if dx < OPEN_M and dz < OPEN_M and dx * dx + dz * dz < r2: return true
	return false
