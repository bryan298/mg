class_name CemeteryView
extends Node3D
## Los cementerios dibujados (paso 11.5·4b; docs/referencias/fase11/vida_7_cementerio.jpg, paneles 1 a
## 3). Cada uno se traza de su tamaño, así que se arma con piezas de tools/blender/salmar_cementerio.py:
## las esquinas, el muro en tramos de 1 m (estirados apenas para cerrar justo) y la tranquera al frente.
## En obra (panel 2): primero las estacas con la soga marcando el contorno, después el muro que se va
## levantando tramo a tramo, a medida que avanza el trabajo. Terminado: el muro entero y, en sus
## lugares, las tumbas (frescas los primeros días, después asentadas con la lápida).

const PIECES := "res://assets/buildings/salmar/%s.glb"
const STAKES_UNTIL: float = 0.25   ## hasta este avance, solo las estacas y la soga
const SETTLE_DAYS: float = 4.0     ## a los tantos días la tumba fresca se asienta (el pasto y la lápida)
const STAKE_EVERY: float = 2.0
const PILLAR: float = 0.48         ## el ancho de un pilar de la tranquera (salmar_cementerio.py)

var sites: Sites = null
var terrain: TerrainData = null
var deaths: Deaths = null
var _roots := {}                   ## cementerio → {root, key}

func setup(p_sites: Sites, t: TerrainData, p_deaths: Deaths) -> void:
	sites = p_sites
	terrain = t
	deaths = p_deaths
	sites.changed.connect(refresh)
	sites.removed.connect(func(id: int):
		if _roots.has(id):
			(_roots[id].root as Node).queue_free()
			_roots.erase(id))
	if deaths: deaths.changed.connect(func(): for s in sites.sites: refresh(int(s.id)))
	Clock.day_changed.connect(func(_d: int): for s in sites.sites: refresh(int(s.id)))   # las tumbas se asientan con los días
	for s in sites.sites: refresh(int(s.id))

## Lo que se ve de un cementerio (puro): las piezas hasta el avance `p` (0 a 1) y si está terminado.
## Devuelve {estacas: bool, tramos: cuántos del muro, tranquera: bool}.
static func stage(p: float, done: bool, pieces: int) -> Dictionary:
	if done: return {"estacas": false, "tramos": pieces, "tranquera": true}
	if p < STAKES_UNTIL: return {"estacas": true, "tramos": 0, "tranquera": false}
	var f := (p - STAKES_UNTIL) / (1.0 - STAKES_UNTIL)
	return {"estacas": true, "tramos": int(floor(f * float(pieces))), "tranquera": f >= 0.95}

## Las piezas del muro en coordenadas del cementerio (puro): [[centro, giro, largo, lado], …], de un tramo
## de 1 m estirado lo justo; el frente, a los dos lados de la tranquera. En el orden en que se levantan.
## `lado`: 0 izquierdo, 1 el fondo, 2 derecho, 3 el frente (las dos mitades).
static func wall_pieces(w: float, d: float) -> Array:
	var out: Array = []
	var hw := w * 0.5
	var hd := d * 0.5
	var gate_half := Cemetery.GATE_W * 0.5 + PILLAR
	var runs: Array = [
		[Vector3(-hw, 0, hd), Vector3(-hw, 0, -hd)],        # el costado izquierdo, de adelante hacia atrás
		[Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd)],        # el fondo
		[Vector3(hw, 0, -hd), Vector3(hw, 0, hd)],          # el costado derecho
		[Vector3(hw, 0, hd), Vector3(gate_half, 0, hd)],    # el frente, a la derecha de la tranquera
		[Vector3(-gate_half, 0, hd), Vector3(-hw, 0, hd)]]  # y a la izquierda
	for ri in runs.size():
		var r: Array = runs[ri]
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var len := a.distance_to(b)
		if len < 0.2: continue
		var n := maxi(int(round(len)), 1)
		var step := len / float(n)
		var dir := (b - a).normalized()
		var yaw := atan2(-dir.z, dir.x)   # el tramo va a lo largo de su X
		for k in n:
			out.append([a + dir * (step * (float(k) + 0.5)), yaw, step, mini(ri, 3)])
	return out

func refresh(id: int) -> void:
	var s := sites.get_site(id)
	if s.is_empty() or not bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)): return
	var done: bool = String(s.estado) == "lista"
	var p := sites.progress(id)
	var w := float(s.get("ancho", Sites.BUILDINGS.cementerio.ancho))
	var d := float(s.get("fondo", Sites.BUILDINGS.cementerio.fondo))
	var pieces := wall_pieces(w, d)
	var st := stage(p, done, pieces.size())
	var graves := _graves_state(s)
	var key := "%s|%.2f|%.2f|%s|%s|%s" % [str(s.pos), w, d, str(s.yaw), str(st), str(graves)]
	if _roots.has(id) and _roots[id].key == key: return
	if _roots.has(id): (_roots[id].root as Node).queue_free()
	var root := Node3D.new()
	root.name = "Cementerio_%d" % id
	add_child(root)
	_roots[id] = {"root": root, "key": key}
	var basis := Basis(Vector3.UP, float(s.yaw))
	var center: Vector3 = s.pos
	var hw := w * 0.5
	var hd := d * 0.5
	if st.estacas and int(st.tramos) < pieces.size():   # la soga y las estacas, alrededor: las de un lado se van cuando su muro se cerró
		var corners := [Vector3(-hw, 0, hd), Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]
		var walled := walled_sides(pieces, int(st.tramos))
		for k in 4:
			if walled[k]: continue
			var a: Vector3 = corners[k]
			var b: Vector3 = corners[k + 1]
			var len := a.distance_to(b)
			var n := maxi(int(ceil(len / STAKE_EVERY)), 1)
			for i in n:
				var q := a.lerp(b, float(i) / float(n))
				var nxt := a.lerp(b, float(i + 1) / float(n))
				var dir := nxt - q
				_put(root, "estaca_cementerio", center, basis, q, atan2(-dir.z, dir.x), Vector3(dir.length(), 1.0, 1.0))
	for i in mini(int(st.tramos), pieces.size()):
		var pc: Array = pieces[i]
		_put(root, "muro_cementerio", center, basis, pc[0], float(pc[1]), Vector3(float(pc[2]), 1.0, 1.0))
	if int(st.tramos) > 0 or done:
		for c in [Vector3(-hw, 0, hd), Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd)]:
			_put(root, "esquina_cementerio", center, basis, c, 0.0, Vector3.ONE)
	if st.tranquera: _put(root, "tranquera_cementerio", center, basis, Vector3(0, 0, hd), 0.0, Vector3.ONE)   # la hoja se abre hacia adentro (+Y de Blender = −Z: el fondo)
	for g in graves:   # las tumbas, frescas o asentadas
		var n := _put(root, "tumba", center, basis, Cemetery.plot_local(int(s.columnas), int(s.filas), int(g[0])), 0.0, Vector3.ONE)
		for part in ["Fosa", "Fresca", "Asentada"]:
			var node: Node3D = n.find_child(part, true, false)
			if node: node.visible = part == String(g[1])
	# Terminado, el muro y la tranquera envejecen (12-dic, BuildingAge)
	if done: BuildingAge.track("cementerio_%d" % id, BuildingAge.dress(root), BuildingAge.born_of(s))
	else: BuildingAge.untrack("cementerio_%d" % id)

## Qué lados ya tienen el muro entero con `built` tramos levantados (puro): [izquierdo, fondo, derecho, frente].
static func walled_sides(pieces: Array, built: int) -> Array:
	var out := [true, true, true, true]
	for i in range(built, pieces.size()): out[int(pieces[i][3])] = false
	return out

## Las tumbas de un cementerio y cómo se ven (puro con el estado): [[lugar, "Fosa"|"Fresca"|"Asentada"], …].
## "Fosa" es la que se está cavando (la parte c); un muerto enterrado hace menos de SETTLE_DAYS, fresca.
func _graves_state(s: Dictionary) -> Array:
	var out: Array = []
	var now := float(Clock.day) + Clock.hour / 24.0
	var taken: Dictionary = s.get("tumbas", {})
	for plot in taken:
		var dead_id := int(taken[plot])
		var rec: Dictionary = deaths.get_dead(dead_id) if deaths and dead_id >= 0 else {}
		var digging: bool = dead_id < 0 or (not rec.is_empty() and int(rec.get("tumba", -1)) == -1)   # lo están por enterrar (PIT es la fosa común)
		var look := "Fosa" if digging else ("Asentada" if rec.is_empty() else grave_look(float(rec.get("enterrado", now)), now))   # sin registro (una partida vieja): asentada
		out.append([int(plot), look])
	out.sort()
	return out

## Cómo se ve una tumba (puro): fresca los primeros SETTLE_DAYS días enteros, después asentada. Por
## días enteros a propósito: la vista se rehace al cambiar el día, así se asienta justo esa mañana.
static func grave_look(buried_day: float, now: float) -> String:
	return "Fresca" if floorf(now) - floorf(buried_day) < SETTLE_DAYS else "Asentada"

func _put(root: Node3D, piece: String, center: Vector3, basis: Basis, local: Vector3, yaw: float, scale: Vector3) -> Node3D:
	var path := PIECES % piece
	var n: Node3D = (load(path) as PackedScene).instantiate() if ResourceLoader.exists(path) else Node3D.new()
	root.add_child(n)
	var w: Vector3 = center + basis * local
	var y := terrain.ground_height(w.x, w.z) if terrain else w.y
	n.transform = Transform3D(Basis(Vector3.UP, float(basis.get_euler().y) + yaw).scaled_local(scale), Vector3(w.x, y, w.z))
	return n

## El nodo de un cementerio (para la sonda).
func root_of(id: int) -> Node3D:
	return _roots[id].root if _roots.has(id) else null
