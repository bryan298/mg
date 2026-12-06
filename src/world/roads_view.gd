class_name RoadsView
extends Node3D
## Los caminos dibujados (13a; docs/referencias/fase13/caminos_1_tipos.jpg, paneles 1 a 4 y 8). Por
## camino:
## - lo hecho: una cinta facetada sobre el terreno, como el suelo de los campos (caras planas con
##   su normal: la luz y la nieve saben qué mira al cielo), con dos huellas de carro más oscuras y
##   el borde que se pierde en el pasto; el color, por el nivel de cada tramo (tierra, grava,
##   empedrado: la grava y el empedrado los hace 13c, el color ya está);
## - lo planeado: estacas a los dos lados y una línea de puntos clara en el borde, como el
##   panel 4 de la referencia ("Laying out a road");
## - el pasto: se saca de los tramos hechos (contado una vez por tramo con GrassView.instances_in)
##   y vuelve si se quita el camino. Un camino que cambió de forma (lo partió un cruce) devuelve
##   todo y lo vuelve a sacar, y también sus vecinos, para que el cruce no quede con pasto.
## Una malla por camino: se rehace solo cuando cambia ese camino (Roads.changed).

const LIFT: float = 0.08            ## el medio del camino, apenas arriba del terreno facetado
const EDGE_LIFT: float = 0.03       ## el borde, más abajo: se pierde en el pasto
const SKIRT: float = 0.35           ## lo que sale el borde de afuera del ancho, bajando al terreno
const STAKE_EVERY: float = 4.0
const DASH_EVERY: float = 1.2
const VIEW_DIST: float = 260.0
const GRASS_PER_FRAME: int = 6      ## tramos por cuadro a los que se les saca el pasto (al cargar una partida, todos a la vez trababan)
## Las columnas de la cinta a lo ancho (en medios anchos). Entre una y otra, una franja: borde,
## huella, medio, medio, huella, borde (STRIPES).
const COLS := [-1.0, -0.62, -0.38, 0.0, 0.38, 0.62, 1.0]
const STRIPES := [2, 1, 0, 0, 1, 2]   ## qué color lleva cada franja: 0 el medio, 1 la huella, 2 el borde
## Por nivel: [el medio, las huellas, el borde] (sRGB). La tierra, ocre apagado con huellas tenues y
## el borde que tira al pasto (el panel "Dirt path" de la referencia).
const LOOK := {
	0: [Color(0.55, 0.42, 0.29), Color(0.48, 0.36, 0.24), Color(0.50, 0.45, 0.29)],   # tierra
	1: [Color(0.70, 0.66, 0.58), Color(0.62, 0.58, 0.51), Color(0.58, 0.55, 0.48)],   # grava: gris beige
	2: [Color(0.53, 0.55, 0.57), Color(0.46, 0.47, 0.50), Color(0.36, 0.37, 0.40)],   # empedrado: gris frío, cordón oscuro
}
const JUNCTION_STEP: float = 0.006  ## cada camino, un pelito más alto que el anterior: en un cruce no titilan

var roads: Roads = null
var terrain: TerrainData = null
var grass: GrassView = null
var stats := {"cintas": 0, "estacas": 0, "pasto": 0}
var _nodes := {}                   ## camino → {root, key, shape, hidden: {tramo: [matas]}}
var _dirty := {}                   ## caminos para rehacer (-1: todos)
var _grass_left := false            ## quedan tramos hechos con pasto: se siguen sacando el cuadro que viene
var _budget := 0
var _mat: StandardMaterial3D = null
var _stake_mat: StandardMaterial3D = null
var _dash_mat: StandardMaterial3D = null
var _stake_mesh: BoxMesh = null
var _dash_mesh: BoxMesh = null

func setup(p_roads: Roads, p_terrain: TerrainData, p_grass: GrassView) -> void:
	roads = p_roads
	terrain = p_terrain
	grass = p_grass
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.95
	_stake_mat = StandardMaterial3D.new()
	_stake_mat.albedo_color = Color(0.48, 0.32, 0.17)
	_dash_mat = StandardMaterial3D.new()
	_dash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dash_mat.albedo_color = Color(0.96, 0.92, 0.74, 0.8)
	_dash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stake_mesh = BoxMesh.new()
	_stake_mesh.size = Vector3(0.09, 0.7, 0.09)
	_dash_mesh = BoxMesh.new()
	_dash_mesh.size = Vector3(0.12, 0.02, 0.55)
	if roads: roads.changed.connect(func(id: int): _dirty[id] = true)
	_dirty[-1] = true

func _process(_delta: float) -> void:
	if not _dirty.is_empty() or _grass_left: refresh()

## Rehace lo que cambió (lo llama `_process`; las sondas también, para no esperar un cuadro). El pasto
## se saca de a GRASS_PER_FRAME tramos por cuadro; con `all_grass`, todo ya.
func refresh(all_grass: bool = false) -> void:
	if roads == null: return
	_budget = 1 << 30 if all_grass else GRASS_PER_FRAME
	_grass_left = false
	var all := _dirty.has(-1)
	var todo: Dictionary = _dirty.duplicate()
	_dirty.clear()
	var alive := {}
	for r in roads.roads: alive[int(r.id)] = true
	var regrass := {}   # los que tienen que volver a sacar el pasto: los vecinos de uno que lo devolvió
	for id in _nodes.keys():
		if alive.has(id): continue
		_give_back(id, regrass)
		(_nodes[id].root as Node).queue_free()
		_nodes.erase(id)
	for r in roads.roads:
		var id := int(r.id)
		if not (all or todo.has(id) or regrass.has(id) or not _nodes.has(id)): continue
		var e: Dictionary = _nodes.get(id, {})
		if e.is_empty():
			var root := Node3D.new()
			root.name = "Camino_%d" % id
			add_child(root)
			e = {"root": root, "key": "", "shape": "", "hidden": {}}
			_nodes[id] = e
		var shape := shape_key(r)
		if String(e.shape) != shape and String(e.shape) != "":
			_give_back(id, regrass)   # cambió de forma: el pasto que sacó ya no es el suyo
		e.shape = shape
		e.box = Roads.box_of(r.puntos, Roads.HALF + 1.0)
		var key := visual_key(r)
		if String(e.key) != key:
			e.key = key
			_rebuild(r, e)
	for r in roads.roads:   # lo hecho que todavía tiene pasto (también lo de los vecinos que lo devolvieron)
		if _nodes.has(int(r.id)): _clear_grass(r, _nodes[int(r.id)])
	stats.cintas = 0
	stats.estacas = 0
	for id in _nodes:
		for c in (_nodes[id].root as Node).get_children():
			if c.name == "Cinta": stats.cintas += 1
			elif c.name == "Estacas": stats.estacas += ((c as MultiMeshInstance3D).multimesh.instance_count)

# ── Lo puro ─────────────────────────────────────────────────────────────────

## La forma de un camino (sus puntas, su largo y sus tramos): si cambia, el pasto se rehace.
static func shape_key(r: Dictionary) -> String:
	var path: PackedVector3Array = r.puntos
	return "%d|%s|%s|%d" % [path.size(), str(path[0].snapped(Vector3.ONE * 0.01)), str(path[-1].snapped(Vector3.ONE * 0.01)), (r.tramos as Array).size()]

## Lo que se ve de un camino: la forma y el nivel de cada tramo.
static func visual_key(r: Dictionary) -> String:
	return shape_key(r) + "|" + ",".join((r.tramos as Array).map(func(t): return str(int(t.nivel))))

## El color de una franja de la cinta (puro; `stripe` de 0 a 5, de izquierda a derecha): el borde,
## la huella o el medio de su nivel, con un poco de variación por cara (facetado, como el terreno).
static func color_of(level: int, stripe: int, jitter: float) -> Color:
	var look: Array = LOOK.get(level, LOOK[0])
	var c: Color = look[int(STRIPES[clampi(stripe, 0, STRIPES.size() - 1)])]
	return Color(c.r * jitter, c.g * jitter, c.b * jitter)

# ── Con el mundo ────────────────────────────────────────────────────────────

func _height(p: Vector3) -> float:
	return terrain.ground_height(p.x, p.z) if terrain else p.y

func _rebuild(r: Dictionary, e: Dictionary) -> void:
	var root: Node3D = e.root
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	var path: PackedVector3Array = r.puntos
	var ga := FieldsView.GroundArrays.new()
	var stakes: Array = []
	var dashes: Array = []
	var any := false
	for k in (r.tramos as Array).size():
		var t: Dictionary = r.tramos[k]
		var idx: Array = Roads.samples_of(path, float(t.a), float(t.b))
		if int(t.nivel) >= 0:
			any = true
			_ribbon(ga, path, idx, int(t.nivel), int(r.id) * 131 + k * 17, JUNCTION_STEP * float(int(r.id) % 5))
		else:
			_planned(path, idx, stakes, dashes, k == 0, k == (r.tramos as Array).size() - 1)
	if any:
		var mi := MeshInstance3D.new()
		mi.name = "Cinta"
		mi.mesh = ga.commit()
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = VIEW_DIST
		root.add_child(mi)
		SnowCover.dress(root)   # la nieve encima del camino en invierno (panel 8): pisada, menos y más gris
		mi.set_instance_shader_parameter("trod", 1.0)
	if not stakes.is_empty(): root.add_child(_multi("Estacas", _stake_mesh, _stake_mat, stakes))
	if not dashes.is_empty(): root.add_child(_multi("Plan", _dash_mesh, _dash_mat, dashes))

## La cinta de un tramo hecho: siete columnas a lo ancho y una fila por muestra, más la pollera de
## afuera que baja al terreno (el camino no flota al costado de una loma).
func _ribbon(ga: FieldsView.GroundArrays, path: PackedVector3Array, idx: Array, level: int, seed: int, up: float = 0.0) -> void:
	var rows: Array = []
	for i in idx:
		var p := path[int(i)]
		var side := Roads.side_at(path, int(i)) * Roads.HALF
		var row: Array = []
		row.append(_on_ground(p - side * (1.0 + SKIRT / Roads.HALF), -0.06))
		for c in COLS:
			var lift := EDGE_LIFT if absf(float(c)) > 0.9 else LIFT
			row.append(_on_ground(p + side * float(c), lift + up))
		row.append(_on_ground(p + side * (1.0 + SKIRT / Roads.HALF), -0.06))
		rows.append(row)
	for n in range(1, rows.size()):
		var r0: Array = rows[n - 1]
		var r1: Array = rows[n]
		for c in range(r0.size() - 1):
			var h := hash(Vector3i(seed, n, c))
			var j0 := 0.95 + float(h % 97) / 97.0 * 0.10
			var j1 := 0.95 + float((h / 97) % 89) / 89.0 * 0.10
			var skirt := c == 0 or c == r0.size() - 2
			var stripe := 0 if c == 0 else (5 if skirt else c - 1)   # la pollera, con el color del borde
			var ca := color_of(level, stripe, j0)
			var cb := color_of(level, stripe, j1)
			if skirt:   # la pollera, hacia el pasto
				ca = ca.lerp(Color(0.36, 0.43, 0.20), 0.55)
				cb = cb.lerp(Color(0.36, 0.43, 0.20), 0.55)
			ga.tri(r0[c], r1[c], r1[c + 1], ca, ca, ca)
			ga.tri(r0[c], r1[c + 1], r0[c + 1], cb, cb, cb)

func _on_ground(p: Vector3, lift: float) -> Vector3:
	return Vector3(p.x, _height(p) + lift, p.z)

## Lo planeado: estacas a los dos lados cada STAKE_EVERY metros y la línea de puntos en el borde.
func _planned(path: PackedVector3Array, idx: Array, stakes: Array, dashes: Array, first: bool, last: bool) -> void:
	var step := Roads.length_of(path) / maxf(path.size() - 1, 1)
	var every_s := maxi(1, int(round(STAKE_EVERY / maxf(step, 0.1))))
	var every_d := maxi(1, int(round(DASH_EVERY / maxf(step, 0.1))))
	for n in idx.size():
		var i := int(idx[n])
		var p := path[i]
		var side := Roads.side_at(path, i) * Roads.HALF
		var along := Roads.dir_at(path, i)
		var at_end := (first and n == 0) or (last and n == idx.size() - 1)
		if i % every_s == 0 or at_end:
			for s in [side, -side]:
				var q: Vector3 = p + s
				stakes.append(Transform3D(Basis(Vector3.UP, float(i) * 0.7), Vector3(q.x, _height(q) + 0.3, q.z)))
		if i % every_d == 0:
			for s in [side * 0.92, -side * 0.92]:
				var q: Vector3 = p + s
				dashes.append(Transform3D(Basis.looking_at(along, Vector3.UP), Vector3(q.x, _height(q) + 0.07, q.z)))

func _multi(name: String, mesh: Mesh, mat: Material, xfs: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = VIEW_DIST
	return mmi

## Saca el pasto de los tramos hechos que todavía lo tienen (una vez por tramo).
func _clear_grass(r: Dictionary, e: Dictionary) -> void:
	if grass == null or r.is_empty(): return
	var path: PackedVector3Array = r.puntos
	var hidden: Dictionary = e.hidden
	for k in (r.tramos as Array).size():
		var t: Dictionary = r.tramos[k]
		if int(t.nivel) < 0 or hidden.has(k): continue
		if _budget <= 0:
			_grass_left = true
			return
		_budget -= 1
		var idx: Array = Roads.samples_of(path, float(t.a), float(t.b))
		var mid := Roads.point_at(path, (float(t.a) + float(t.b)) * 0.5)
		var reach := (float(t.b) - float(t.a)) * 0.5 + Roads.HALF + 1.0
		var mine: Array = []
		for g in grass.instances_in(Vector2(mid.x, mid.z), reach):
			var at: Vector3 = (g[2] as Transform3D).origin
			for n in range(1, idx.size()):
				var a := path[int(idx[n - 1])]
				var b := path[int(idx[n])]
				if Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(Vector2(at.x, at.z)) < Roads.HALF + 0.15:
					mine.append(g)
					break
		GrassView.hide_list(mine)
		hidden[k] = mine
		stats.pasto += mine.size()

## Devuelve el pasto que había sacado un camino y el de los que pasan cerca (los del cruce), que lo
## vuelven a sacar enteros en `refresh`: lo que tapaba uno solo de los dos no queda con pasto.
func _give_back(id: int, regrass: Dictionary) -> void:
	var e: Dictionary = _nodes.get(id, {})
	if e.is_empty() or (e.hidden as Dictionary).is_empty(): return
	var box: Rect2 = e.get("box", Rect2())
	_return_grass(e)
	for other in _nodes:
		if int(other) == id or regrass.has(int(other)): continue
		var oe: Dictionary = _nodes[other]
		if not box.grow(Roads.WIDTH).intersects(oe.get("box", Rect2())): continue
		regrass[int(other)] = true
		_return_grass(oe)

func _return_grass(e: Dictionary) -> void:
	for k in e.hidden:
		GrassView.hide_list(e.hidden[k], true)
		stats.pasto -= (e.hidden[k] as Array).size()
	e.hidden = {}
