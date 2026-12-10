class_name RoadsView
extends Node3D
## Los caminos dibujados (13a; docs/referencias/fase13/caminos_1_tipos.jpg, paneles 1, 4, 6 y 8). Lo
## hecho va PINTADO en el terreno (RoadMask: el shader del terreno mezcla la tierra con el pasto, con
## ruido en el borde, y la luz sigue saliendo de la cara del terreno: facetado como todo). Así el borde
## se pierde en el pasto, dos caminos que se tocan son una sola mancha (el cruce se funde, sin huellas
## en el medio) y la punta sin salida se angosta y termina redonda. Antes era una cinta de malla encima
## y el usuario (5-dic): "que feo cuando se conecta uno a otro… el final, que no sea recto".
## - lo planeado: estacas a los dos lados y una línea de puntos clara, como el panel 4 ("Laying out a
##   road");
## - el pasto: se saca de los tramos hechos y se ralea en la orilla (contado una vez por tramo con
##   GrassView.instances_in); vuelve si se quita el camino. Un camino que cambió de forma (lo partió un
##   cruce) devuelve todo y lo vuelve a sacar, y también los que pasan cerca.
## - la grava (13c) suma piedras sueltas en la orilla (las del suelo, piedra_chica), como el panel
##   "Gravel road"; el tramo que se está mejorando, la pila de la piedra que le trajeron al costado
##   (el panel "Upgrading"). El dibujo de la grava y el empedrado en sí va en el shader del terreno.
## La máscara se repinta de a rectángulos: el de cada camino que cambió (antes y después), con margen
## para los vecinos del cruce, y se sube entera al terminar.

const STAKE_EVERY: float = 4.0
const DASH_EVERY: float = 1.2
const VIEW_DIST: float = 260.0
const GRASS_PER_FRAME: int = 6      ## tramos por cuadro a los que se les saca el pasto (al cargar una partida, todos a la vez trababan)
const GRASS_THIN_M: float = 1.0     ## pasando el borde, hasta dónde se ralea el pasto (cada vez menos)
const REPAINT_PAD: float = 5.0      ## lo que se repinta alrededor de un camino que cambió: las huellas que se apagan en el cruce
const EDGE_STONES_PER_10M: int = 5  ## piedras sueltas en la orilla de la grava (13c)
const ROCKS := ["res://assets/ground/salmar/piedra_chica_a.glb", "res://assets/ground/salmar/piedra_chica_b.glb"]

var roads: Roads = null
var terrain: TerrainData = null
var grass: GrassView = null
var mask: RoadMask = null
var stats := {"pintados": 0, "estacas": 0, "pasto": 0, "ms_pintar": 0}
var _nodes := {}                   ## camino → {root, key, shape, box, hidden: {tramo: [matas]}}
var _dirty := {}                   ## caminos para rehacer (-1: todos)
var _grass_left := false           ## quedan tramos hechos con pasto: se siguen sacando el cuadro que viene
var _budget := 0
var dead_ends := {}               ## camino → [inicio sin salida?, fin sin salida?] (para el pasto de las puntas)
var _painted_once := false         ## alguna vez se pintó algo (cargar una partida sin caminos encima de una con caminos)
var _tex: ImageTexture = null
var _stake_mat: StandardMaterial3D = null
var _dash_mat: StandardMaterial3D = null
var _stake_mesh: BoxMesh = null
var _dash_mesh: BoxMesh = null
static var _rock_meshes: Array = []   ## las piedritas del suelo (cargadas una vez)
## Lo que viste los caminos (10-dic, RoadDressing): los módulos de Gemini, sus props y las matas de la orilla.
## Se dibuja por celdas del mundo (un MultiMesh por modelo y por celda: los dibujos no crecen con los caminos)
## y se rehace entero cuando cambia un camino, se pone o se quita una obra o un campo (cuesta pocos ms).
const DRESS_CELL: float = 64.0
const DRESS_VIEW: float = 150.0      ## hasta dónde se ve la superficie y los bordes (de lejos queda lo pintado)
const DRESS_VIEW_PROPS: float = 260.0
const DRESS_VIEW_PLANTS: float = 210.0
const LAMP_GLOW := [0.0, 3.2]        ## el vidrio del farol, de día y de noche (emission_energy)
var vegetation: VegetationView = null   ## las plantas de la orilla salen de acá (viento, estaciones y nieve, como las del campo)
var sites: Sites = null                 ## no van matas adentro de una obra ni de su patio
var fields: Fields = null               ## ni en un campo
var night_now: Callable = Callable()    ## cuánto es de noche (0 … 1): los faroles
var dress_stats := {"items": 0, "celdas": 0, "dibujos": 0, "ms": 0}
var _dress_dirty := true
var _dress_sig := ""
var _dress_check := 0.0
var _dress_root: Node3D = null
var _lamp_mats: Array = []
var _lamp_t := 0.0
static var _modules := {}              ## modelo → [[Mesh, Transform3D local], …]
var _stake_glb: Mesh = null            ## la estaca de Gemini (lote 11): reemplaza la caja

func setup(p_roads: Roads, p_terrain: TerrainData, p_grass: GrassView) -> void:
	roads = p_roads
	terrain = p_terrain
	grass = p_grass
	mask = RoadMask.new(terrain.world_size() if terrain else 1024.0)
	_tex = ImageTexture.create_from_image(mask.image())
	RenderingServer.global_shader_parameter_set("global_road_tex", _tex)
	RenderingServer.global_shader_parameter_set("global_road_map", mask.uv_map())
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
	var stake: Array = _module("estaca_camino")
	if not stake.is_empty(): _stake_glb = stake[0][0]
	_dress_root = Node3D.new()
	_dress_root.name = "Adornos"
	add_child(_dress_root)
	if roads: roads.changed.connect(func(id: int): _dirty[id] = true)
	_dirty[-1] = true

## Al irse (se carga otra partida): la máscara del terreno queda vacía hasta que la nueva pinte la suya.
func _exit_tree() -> void:
	if mask: RenderingServer.global_shader_parameter_set("global_road_tex", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8)))

func _process(delta: float) -> void:
	if not _dirty.is_empty() or _grass_left: refresh()
	_dress_check -= delta
	if _dress_check <= 0.0:   # ¿se puso o se quitó una obra o un campo? (una vez por segundo: las matas que pisaban)
		_dress_check = 1.0
		var sig := _world_sig()
		if sig != _dress_sig:
			_dress_sig = sig
			_dress_dirty = true
	if _dress_dirty: _rebuild_dressing()
	_lamp_t -= delta
	if _lamp_t <= 0.0 and not _lamp_mats.is_empty():
		_lamp_t = 0.5
		var night: float = night_now.call() if night_now.is_valid() else 0.0
		for mat in _lamp_mats: (mat as BaseMaterial3D).emission_energy_multiplier = lerpf(LAMP_GLOW[0], LAMP_GLOW[1], night)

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
	var repaint: Array = []   # rectángulos del mundo para repintar
	var regrass := {}         # los que tienen que volver a sacar el pasto: los vecinos de uno que lo devolvió
	var reach := Roads.HALF + RoadMask.FRINGE_OUT
	var dressed := false   # cambió lo que se ve de algún camino (el revisor: con cada avance de obra se rehacía todo)
	for id in _nodes.keys():
		if alive.has(id): continue
		dressed = true
		if bool(_nodes[id].get("painted", false)): repaint.append(_nodes[id].get("box", Rect2()))   # solo si tenía algo pintado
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
			e = {"root": root, "key": "", "shape": "", "hidden": {}, "box": Rect2()}
			_nodes[id] = e
		var shape := shape_key(r)
		var reshaped := String(e.shape) != shape
		if reshaped and String(e.shape) != "":
			_give_back(id, regrass)   # cambió de forma: el pasto que sacó ya no es el suyo
		e.shape = shape
		var key := visual_key(r)
		if String(e.key) != key:
			e.key = key
			dressed = true
			_rebuild_plan(r, e)
			var levels: Array = (r.tramos as Array).map(func(t): return int(t.nivel))
			var any_now := levels.any(func(l): return int(l) >= 0)
			if reshaped:   # nuevo o partido por un cruce: lo de antes y lo de ahora enteros (si tenían algo pintado)
				if bool(e.get("painted", false)): repaint.append(e.box)
				if any_now: repaint.append(Roads.box_of(r.puntos, reach))
			else:   # el mismo camino: solo los tramos que cambiaron (el revisor: cada tramo apisonado repintaba el camino entero)
				var before: Array = e.get("levels", [])
				for k in levels.size():
					if k >= before.size() or int(before[k]) != int(levels[k]): repaint.append(tramo_box(r, k))
			e.levels = levels
			e.painted = any_now
		e.box = Roads.box_of(r.puntos, reach)
	if all:   # al arrancar o al cargar: todo, pero solo si hay algo hecho (sin caminos no se pinta ni se sube nada)
		var any_done := roads.roads.any(func(o): return (o.tramos as Array).any(func(t): return int(t.nivel) >= 0))
		repaint = [Rect2(0, 0, mask.n * RoadMask.M_PER_PX, mask.n * RoadMask.M_PER_PX)] if any_done or _painted_once else []
	if not repaint.is_empty(): _repaint(merged(repaint))
	if all or dressed: _dress_dirty = true
	dead_ends = ends_of(roads.roads, roads.nodes).sin_salida
	for r in roads.roads:   # lo hecho que todavía tiene pasto (también lo de los vecinos que lo devolvieron)
		if _nodes.has(int(r.id)): _clear_grass(r, _nodes[int(r.id)])
	stats.pintados = 0
	stats.estacas = 0
	for r in roads.roads:
		for t in r.tramos:
			if int(t.nivel) >= 0: stats.pintados += 1
	for id in _nodes:
		for c in (_nodes[id].root as Node).get_children():
			if c.name == "Estacas": stats.estacas += ((c as MultiMeshInstance3D).multimesh.instance_count)

# ── Lo puro ─────────────────────────────────────────────────────────────────

## La forma de un camino (sus puntas, su largo y sus tramos): si cambia, el pasto se rehace.
static func shape_key(r: Dictionary) -> String:
	var path: PackedVector3Array = r.puntos
	return "%d|%s|%s|%d" % [path.size(), str(path[0].snapped(Vector3.ONE * 0.01)), str(path[-1].snapped(Vector3.ONE * 0.01)), (r.tramos as Array).size()]

## Lo que se ve de un camino: la forma, el nivel de cada tramo y la piedra que espera al costado (13c).
static func visual_key(r: Dictionary) -> String:
	return shape_key(r) + "|" + ",".join((r.tramos as Array).map(func(t): return "%d:%d" % [int(t.nivel), int(t.get("piedra", 0))]))

## Las piedras sueltas en la orilla de un tramo de grava (puro, siempre las mismas): [[pos (sin
## altura), giro, escala, cuál]]. `id`/`k`: el camino y el tramo (el azar sale de ahí: regla 13).
static func edge_stones(r: Dictionary, k: int) -> Array:
	var t: Dictionary = r.tramos[k]
	var path: PackedVector3Array = r.puntos
	var len_m := float(t.b) - float(t.a)
	var n := maxi(1, int(round(len_m / Roads.TRAMO_M * EDGE_STONES_PER_10M)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(int(r.id), k, int(round(float(t.a) * 10.0))))
	var out: Array = []
	for i in n:
		var s := lerpf(float(t.a), float(t.b), (float(i) + rng.randf_range(0.15, 0.85)) / float(n))
		var p := Roads.point_at(path, s)
		var j := clampi(int(round(s / maxf(Roads.length_of(path) / maxf(path.size() - 1, 1), 0.1))), 0, path.size() - 1)
		var side := Roads.side_at(path, j) * (1.0 if rng.randf() < 0.5 else -1.0)
		var d := Roads.HALF + rng.randf_range(-0.1, 0.6)
		var sc := rng.randf_range(0.45, 0.95)
		out.append([p + side * d, rng.randf_range(0.0, TAU), sc, rng.randi() % 2])
		if rng.randf() < 0.35:   # a veces de a dos, una chica al lado (las del panel "Gravel road" van juntas)
			var along := Roads.dir_at(path, j)
			out.append([p + side * (d + rng.randf_range(0.1, 0.3)) + along * rng.randf_range(-0.35, 0.35), rng.randf_range(0.0, TAU), sc * 0.55, rng.randi() % 2])
	return out

## La pila de piedra que espera un tramo que se mejora (puro): [[pos (y = cuánto sube su capa), giro, escala, cuál]],
## una por piedra (hasta 12), al costado del medio del tramo (Roads.heap_at), abajo cuatro y arriba el resto.
static func heap_stones(r: Dictionary, k: int) -> Array:
	var n := mini(int(r.tramos[k].get("piedra", 0)), 12)
	if n <= 0: return []
	var at := Roads.heap_at(r, k)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(r.id), k))
	var out: Array = []
	var ring: Array = [Vector2(0.0, 0.0), Vector2(0.28, 0.06), Vector2(-0.2, 0.22), Vector2(-0.08, -0.26), Vector2(0.24, -0.22), Vector2(-0.3, -0.05), Vector2(0.1, 0.3)]
	for i in n:   # una pila como la del panel "Upgrading": piedras de la cantera, de medio metro, unas sobre otras
		var layer := 0 if i < 7 else 1
		var o: Vector2 = ring[i % 7] * (0.75 if layer == 1 else 1.6)
		out.append([Vector3(at.x + o.x, 0.2 * layer, at.z + o.y), rng.randf_range(0.0, TAU), rng.randf_range(0.95, 1.3), rng.randi() % 2, layer])   # y: solo lo que sube la capa (la altura del suelo la pone la vista)
	return out

## Los cruces y las puntas sin salida de la red, contando solo lo HECHO (puro): {cruces: [Vector3]
## (donde se juntan tres o más puntas hechas: ahí se apagan las huellas), uniones: [{pos, nivel,
## puntas: [[camino, ¿empieza ahí?]]}] (donde se juntan dos o más puntas hechas del nivel más alto que
## llega: su esquina se redondea, RoadMask.paint_join), sin_salida: {camino: [inicio?, fin?]}}. Un
## camino hecho que sigue en uno planeado todavía termina ahí. En un cruce mezclado se redondea solo lo
## del nivel más alto (el empedrado dobla la esquina con su cordón; la tierra llega hasta su borde,
## como el panel "Crossroads").
static func ends_of(list: Array, nodes: Dictionary) -> Dictionary:
	var at := {}   # cruce → [[camino, ¿empieza ahí?, nivel]] de las puntas hechas
	for r in list:
		var tr: Array = r.tramos
		if tr.is_empty(): continue
		for e in [[int(r.a), tr[0], true], [int(r.b), tr[-1], false]]:
			var lv := int(e[1].nivel)
			if lv < 0: continue
			if not at.has(e[0]): at[e[0]] = []
			at[e[0]].append([int(r.id), bool(e[2]), lv])
	var crosses: Array = []
	var joins: Array = []
	for nid in at:
		if not nodes.has(nid): continue
		var ends: Array = at[nid]
		if ends.size() >= 3: crosses.append(nodes[nid])
		var top := -1
		for e in ends: top = maxi(top, int(e[2]))
		var mine: Array = ends.filter(func(e): return int(e[2]) == top).map(func(e): return [int(e[0]), bool(e[1])])
		if mine.size() >= 2: joins.append({"pos": nodes[nid], "nivel": top, "puntas": mine})
	var dead := {}
	var stony := {}   # camino → [¿llega piedra al cruce de su inicio?, ¿al de su fin?] (las huellas se apagan antes)
	for r in list:
		dead[int(r.id)] = [(at.get(int(r.a), []) as Array).size() <= 1, (at.get(int(r.b), []) as Array).size() <= 1]
		stony[int(r.id)] = [(at.get(int(r.a), []) as Array).any(func(e): return int(e[0]) != int(r.id) and int(e[2]) >= 1),
			(at.get(int(r.b), []) as Array).any(func(e): return int(e[0]) != int(r.id) and int(e[2]) >= 1)]
	return {"cruces": crosses, "uniones": joins, "sin_salida": dead, "piedra_en": stony}

## El rectángulo del mundo de un tramo, con lo que alcanza a pintar.
static func tramo_box(r: Dictionary, k: int) -> Rect2:
	var path: PackedVector3Array = r.puntos
	var t: Dictionary = r.tramos[k]
	var idx: Array = Roads.samples_of(path, float(t.a), float(t.b))
	return Roads.box_of(PackedVector3Array(idx.map(func(i): return path[int(i)])), Roads.HALF + RoadMask.FRINGE_OUT)

## Junta los rectángulos que se tocan (puro): así lo que se pisa se repinta una vez.
static func merged(rects: Array) -> Array:
	var out: Array = []
	for r in rects:
		var cur: Rect2 = r
		if not cur.has_area(): continue
		var again := true
		while again:
			again = false
			for i in out.size():
				if (out[i] as Rect2).grow(RoadsView.REPAINT_PAD).intersects(cur):
					cur = cur.merge(out[i])
					out.remove_at(i)
					again = true
					break
		out.append(cur)
	return out

## ¿Se saca esta mata de pasto a `d` metros del medio del camino? (puro) Adentro, siempre; en la orilla
## (hasta GRASS_THIN_M pasando el borde), cada vez menos: el pasto se ralea. `roll`: su azar fijo (0 … 1);
## `half`: el medio ancho ahí (en una punta sin salida, angostado como la tierra: RoadMask.taper).
static func grass_goes(d: float, roll: float, half: float = Roads.HALF) -> bool:
	var edge := half + 0.1
	if d < edge: return true
	if d >= edge + GRASS_THIN_M: return false
	return roll < 1.0 - (d - edge) / GRASS_THIN_M

# ── Con el mundo ────────────────────────────────────────────────────────────

func _height(p: Vector3) -> float:
	return terrain.ground_height(p.x, p.z) if terrain else p.y

## Repinta estos rectángulos del mundo: los borra y vuelve a pintar todo lo que los toca, y sube la
## textura al terreno.
func _repaint(rects: Array) -> void:
	var t0 := Time.get_ticks_msec()
	var info := ends_of(roads.roads, roads.nodes)
	var disc := RoadMask.JOIN_ARM_M
	for wr in rects:
		var clip := mask.rect_px((wr as Rect2).grow(REPAINT_PAD))
		if clip.size.x <= 0 or clip.size.y <= 0: continue
		var box := mask.world_of(clip)   # lo que de verdad se borra (hasta medio píxel más que lo pedido): lo que lo toca se repinta
		mask.clear(clip)
		for r in roads.roads:
			if not Roads.box_of(r.puntos, Roads.HALF + RoadMask.FRINGE_OUT).intersects(box): continue
			mask.paint_road(r, info.cruces, info.sin_salida.get(int(r.id), [true, true]), clip, info.piedra_en.get(int(r.id), [false, false]))
		for j in info.uniones:   # la esquina redondeada de un cruce que toca el rectángulo aunque su centro quede afuera (el revisor: quedaba cortado)
			var c: Vector3 = j.pos
			if Rect2(c.x - disc, c.z - disc, disc * 2.0, disc * 2.0).intersects(box): mask.paint_join(c, RoadMask.arms_of(roads.roads, j.puntas, int(j.nivel)), clip, int(j.nivel))
	_tex.update(mask.image())
	_painted_once = true
	stats.ms_pintar = Time.get_ticks_msec() - t0

## Lo planeado del camino: estacas a los dos lados cada STAKE_EVERY metros y la línea de puntos.
func _rebuild_plan(r: Dictionary, e: Dictionary) -> void:
	var root: Node3D = e.root
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	var path: PackedVector3Array = r.puntos
	var stakes: Array = []
	var dashes: Array = []
	for k in (r.tramos as Array).size():
		var t: Dictionary = r.tramos[k]
		if int(t.nivel) >= 0: continue
		_planned(path, Roads.samples_of(path, float(t.a), float(t.b)), stakes, dashes, k == 0, k == (r.tramos as Array).size() - 1)
	if not stakes.is_empty(): root.add_child(_multi("Estacas", _stake_glb if _stake_glb else _stake_mesh, null if _stake_glb else _stake_mat, stakes, _stake_glb != null))
	if not dashes.is_empty(): root.add_child(_multi("Plan", _dash_mesh, _dash_mat, dashes))
	# Las piedras (13c): sueltas en la orilla de la grava y la pila de lo que espera cada tramo que se mejora
	var rocks: Array = [[], []]
	for k in (r.tramos as Array).size():
		var t: Dictionary = r.tramos[k]
		if int(t.nivel) == 1:
			for st in edge_stones(r, k):
				var q: Vector3 = st[0]
				if roads and _on_other_road(q, int(r.id)): continue   # no en el medio del camino que cruza
				rocks[int(st[3])].append(Transform3D(Basis(Vector3.UP, float(st[1])).scaled(Vector3.ONE * float(st[2])), Vector3(q.x, _height(q) - 0.03, q.z)))
		for st in heap_stones(r, k):
			var q: Vector3 = st[0]
			rocks[int(st[3])].append(Transform3D(Basis(Vector3.UP, float(st[1])).scaled(Vector3.ONE * float(st[2])), Vector3(q.x, _height(q) + q.y - 0.02, q.z)))
	var meshes := _rocks()
	for i in 2:
		if not (rocks[i] as Array).is_empty() and meshes.size() > i: root.add_child(_multi("Piedras_%d" % i, meshes[i], null, rocks[i], true))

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
				stakes.append(Transform3D(Basis(Vector3.UP, float(i) * 0.7), Vector3(q.x, _height(q) + (-0.04 if _stake_glb else 0.3), q.z)))   # la de Gemini, con la base en 0
		if i % every_d == 0:
			for s in [side * 0.92, -side * 0.92]:
				var q: Vector3 = p + s
				dashes.append(Transform3D(Basis.looking_at(along, Vector3.UP), Vector3(q.x, _height(q) + 0.07, q.z)))

## ¿Cae en el medio de otro camino? (la piedra de la orilla de uno no va en el medio del que cruza)
func _on_other_road(q: Vector3, id: int) -> bool:
	for o in roads.roads:
		if int(o.id) == id: continue
		if not Roads.box_of(o.puntos, Roads.HALF + 0.3).has_point(Vector2(q.x, q.z)): continue
		if float(Roads.nearest_on(o.puntos, q).d) < Roads.HALF + 0.25: return true
	return false

## Las dos piedritas del suelo, cargadas una vez, con un gris más oscuro que el de las del prado (con el
## suyo, al sol, se leían blancas al lado de la grava clara).
static func _rocks() -> Array:
	if not _rock_meshes.is_empty(): return _rock_meshes
	for path in ROCKS:
		if not ResourceLoader.exists(path): continue
		var n: Node = (load(path) as PackedScene).instantiate()
		var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			var src: Mesh = (mis[0] as MeshInstance3D).mesh
			var am := ArrayMesh.new()
			for si in src.get_surface_count():
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(si))
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.56, 0.55, 0.53) if si == 0 else Color(0.43, 0.42, 0.41)
				mat.roughness = 0.95
				am.surface_set_material(si, mat)
			_rock_meshes.append(am)
		n.free()
	return _rock_meshes

func _multi(name: String, mesh: Mesh, mat: Material, xfs: Array, shadows := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	mmi.multimesh = mm
	if mat: mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = VIEW_DIST
	return mmi

## Saca el pasto de los tramos hechos que todavía lo tienen (una vez por tramo): adentro todo, en la
## orilla cada vez menos (`grass_goes`).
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
		var reach := (float(t.b) - float(t.a)) * 0.5 + Roads.HALF + GRASS_THIN_M + 1.0
		var mine: Array = []
		var total := Roads.length_of(path)
		var dead: Array = dead_ends.get(int(r.id), [true, true])
		for g in grass.instances_in(Vector2(mid.x, mid.z), reach):
			var at: Vector3 = (g[2] as Transform3D).origin
			var q := Vector2(at.x, at.z)
			var best := INF
			var at_s := 0.0
			var acc := float(t.a)
			for n in range(1, idx.size()):
				var a := Vector2(path[int(idx[n - 1])].x, path[int(idx[n - 1])].z)
				var b := Vector2(path[int(idx[n])].x, path[int(idx[n])].z)
				var c := Geometry2D.get_closest_point_to_segment(q, a, b)
				if c.distance_to(q) < best:
					best = c.distance_to(q)
					at_s = acc + a.distance_to(c)
				acc += a.distance_to(b)
			var to_end := INF   # en una punta sin salida la tierra se angosta: el pasto, igual (si no, quedaba un parche pelado)
			if bool(dead[0]): to_end = at_s
			if bool(dead[1]): to_end = minf(to_end, total - at_s)
			var half := RoadMask.taper(to_end, Roads.HALF) if to_end < RoadMask.TAPER_M else Roads.HALF
			var roll := float(hash(Vector2i(int(at.x * 10.0), int(at.z * 10.0))) % 1000) / 1000.0
			if grass_goes(best, roll, half): mine.append(g)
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

# ── Lo que viste los caminos (10-dic, RoadDressing) ─────────────────────

## Las mallas de un modelo de assets/roads (o una planta "veg:<tipo>" de la vegetación), con su transform local.
func _module(m: String) -> Array:
	if m.begins_with("veg:"):
		return vegetation.parts_of(m.trim_prefix("veg:")) if vegetation else []
	if _modules.has(m): return _modules[m]
	var out: Array = []
	var path := RoadDressing.DIR % m
	if ResourceLoader.exists(path):
		var root: Node3D = (load(path) as PackedScene).instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh == null: continue
			var xf := Transform3D()
			var n: Node = mi
			while n != null and n != root:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			out.append([(mi as MeshInstance3D).mesh, xf])
		root.free()
	_modules[m] = out
	return out

## Lo que cambia las orillas sin cambiar un camino: las obras (y sus patios) y los campos que hay.
func _world_sig() -> String:
	var a := 0
	if sites:
		for s in sites.sites: a = a * 31 + int(s.id) + 7 * int(String(s.tipo).hash() & 0xFF)
	var f := 0
	if fields:
		for fl in fields.fields: f = f * 31 + hash(str(Fields.outline(fl)))   # un campo que cambió de forma (el revisor)
	return "%d|%d|%d|%d" % [sites.sites.size() if sites else -1, a, fields.fields.size() if fields else -1, f]

## El marco del camino en `p` (mirando a lo largo de `along`), inclinado como el terreno: [Basis, altura].
func _frame(p: Vector3, along: Vector3) -> Array:
	var side := along.cross(Vector3.UP).normalized()
	var f := p + along * 1.0
	var bk := p - along * 1.0
	var r := p + side * 1.0
	var l := p - side * 1.0
	var hf := _height(f)
	var hb := _height(bk)
	var hr := _height(r)
	var hl := _height(l)
	var t := (Vector3(f.x, hf, f.z) - Vector3(bk.x, hb, bk.z)).normalized()
	var n := (Vector3(r.x, hr, r.z) - Vector3(l.x, hl, l.z)).normalized()
	var u := n.cross(t).normalized()
	n = t.cross(u).normalized()
	return [Basis(t, u, n), (hf + hb + hr + hl) * 0.25]

## ¿Cae en otro camino (a menos de `pad` de su borde)? Devuelve el nivel de ese tramo y su id, o [-2, -1].
func _other_road_at(q: Vector3, own_id: int, boxes: Dictionary, pad: float) -> Array:
	var best := [-2, -1]
	for o in roads.roads:
		var oid := int(o.id)
		if oid == own_id or not (boxes[oid] as Rect2).has_point(Vector2(q.x, q.z)): continue
		var near: Dictionary = Roads.nearest_on(o.puntos, q)
		if float(near.d) >= Roads.HALF + pad: continue
		var lvl := -1
		for t in o.tramos:
			if float(near.s) >= float(t.a) - 0.01 and float(near.s) <= float(t.b) + 0.01: lvl = maxi(lvl, int(t.nivel))
		if lvl > int(best[0]) or (lvl == int(best[0]) and oid < int(best[1])): best = [lvl, oid]
	return best

var _field_lines: Array = []   ## [[contorno, caja]] de los campos, armados una vez por rehecho (el revisor)

## ¿Una planta de la orilla pisaría algo? (una obra o su patio, un muro, un campo, el agua o la pendiente)
func _plant_blocked(q: Vector3) -> bool:
	if terrain and (terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.15 or terrain.slope_deg(q.x, q.z) > 32.0): return true
	if sites:
		for s in sites.sites:
			var c: Vector3 = s.pos
			if absf(c.x - q.x) > 26.0 or absf(c.z - q.z) > 26.0: continue
			if Sites.edge_dist(s, q) < 0.4: return true
	for fl in _field_lines:
		if not (fl[1] as Rect2).has_point(Vector2(q.x, q.z)): continue
		if FieldShape.distance_to(fl[0], q) < 0.6: return true
	return false

## Rehace todo lo que viste los caminos: junta lo de cada tramo (RoadDressing), lo apoya en el terreno, saca
## lo que pisa otra cosa y lo reparte por celdas, un MultiMesh por modelo y celda.
func _rebuild_dressing() -> void:
	_dress_dirty = false
	if roads == null or _dress_root == null: return
	var t0 := Time.get_ticks_msec()
	for c in _dress_root.get_children():
		_dress_root.remove_child(c)
		c.queue_free()
	_lamp_mats.clear()
	_field_lines.clear()
	if fields:
		for f in fields.fields:
			var o: Array = Fields.outline(f)
			var box := Rect2(Vector2(o[0].x, o[0].z), Vector2.ZERO)
			for c in o: box = box.expand(Vector2(c.x, c.z))
			_field_lines.append([o, box.grow(1.0)])
	var boxes := {}
	for o in roads.roads: boxes[int(o.id)] = Roads.box_of(o.puntos, Roads.HALF + 1.5)
	var crossings: Array = ends_of(roads.roads, roads.nodes).cruces
	var cells := {}     # Vector2i → {modelo: [[Transform3D, Color]]}
	var count := 0
	for r in roads.roads:
		var path: PackedVector3Array = r.puntos
		if path.size() < 2: continue
		var step := Roads.length_of(path) / maxf(path.size() - 1, 1)
		var cum := PackedFloat32Array([0.0])   # los largos acumulados: el punto a `s` sin recorrer el camino entero (el revisor)
		for i in range(1, path.size()): cum.append(cum[i - 1] + Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length())
		var own := int(r.id)
		var list: Array = []
		for k in (r.tramos as Array).size():
			list.append_array(RoadDressing.items(r, k))
			list.append_array(RoadDressing.heap_items(r, k))
		for it in list:
			var m := String(it.m)
			var s := float(it.s)
			var j := clampi(int(round(s / maxf(step, 0.1))), 0, path.size() - 1)
			var along := Roads.dir_at(path, j)
			var p := _at_s(path, cum, s) + along.cross(Vector3.UP).normalized() * float(it.lado)
			var plant := bool(it.get("planta", false))
			var other := _other_road_at(p, own, boxes, 0.25 if plant or not RoadDressing.is_surface(m) else -0.4)
			if plant:   # ni en otro camino, ni en un cruce, ni encima de algo
				if int(other[1]) >= 0 or _plant_blocked(p): continue
				if _near_own(path, j, p, Roads.HALF + 0.3): continue   # en una curva cerrada, la orilla de un lado cae sobre el camino
				var near_cross := false
				for c in crossings: if Vector2(c.x - p.x, c.z - p.z).length() < Roads.HALF + 2.5: near_cross = true
				if near_cross: continue
			elif RoadDressing.is_surface(m):   # la superficie: en un cruce, una sola (RoadDressing.surface_wins)
				var lvl := -1
				for tr in r.tramos: if s >= float(tr.a) and s <= float(tr.b): lvl = int(tr.nivel)
				if int(other[1]) >= 0 and not RoadDressing.surface_wins(lvl, own, int(other[0]), int(other[1])): continue
			else:   # bordes y props: no adentro de otro camino ni de una obra
				if int(other[1]) >= 0: continue
				if sites and m != "cordon_adoquin_3d" and m != "grava_borde_piedras":
					var hit := false
					for st in sites.sites:
						var c: Vector3 = st.pos
						if absf(c.x - p.x) < 26.0 and absf(c.z - p.z) < 26.0 and Sites.edge_dist(st, p) < 0.2: hit = true
					if hit: continue
			var xf: Transform3D
			if plant:
				xf = Transform3D(Basis(Vector3.UP, float(it.giro)).scaled(Vector3.ONE * float(it.esc)), Vector3(p.x, _height(p) + float(it.y), p.z))
			else:
				var fr := _frame(p, along)
				var rot := float(it.giro) + (PI * 0.5 if String(it.get("eje", "x")) == "z" else 0.0)
				xf = Transform3D((fr[0] as Basis) * Basis(Vector3.UP, rot).scaled(Vector3.ONE * float(it.esc)), Vector3(p.x, float(fr[1]) + float(it.y), p.z))
			var cell := Vector2i(floori(p.x / DRESS_CELL), floori(p.z / DRESS_CELL))
			if not cells.has(cell): cells[cell] = {}
			if not cells[cell].has(m): cells[cell][m] = []
			var hsh := VegetationView.plant_hash(p) if plant else Vector2.ZERO
			cells[cell][m].append([xf, Color(hsh.x, hsh.y, 0.0, 0.0)])
			count += 1
	# los cruces (lote 11): el poste indicador en una esquina libre; en el empedrado, bolardos en las otras
	for c in crossings:
		var lvl := -1
		for r in roads.roads:
			var near: Dictionary = Roads.nearest_on(r.puntos, c)
			if float(near.d) > 0.5: continue
			for tr in r.tramos: if float(near.s) >= float(tr.a) - 0.5 and float(near.s) <= float(tr.b) + 0.5: lvl = maxi(lvl, int(tr.nivel))
		if lvl < 0: continue
		var placed := 0
		for k in 8:
			var a := float(k) * PI * 0.25 + PI * 0.125
			var q: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * (Roads.HALF + 1.1)
			if int(_other_road_at(q, -1, boxes, 0.35)[1]) >= 0 or _plant_blocked(q): continue
			var m := "poste_cruce" if placed == 0 else "bolardo_piedra"
			if placed > 0 and lvl < 2: break
			var cell := Vector2i(floori(q.x / DRESS_CELL), floori(q.z / DRESS_CELL))
			if not cells.has(cell): cells[cell] = {}
			if not cells[cell].has(m): cells[cell][m] = []
			cells[cell][m].append([Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(q.x, _height(q) - 0.04, q.z)), Color(0, 0, 0, 0)])
			count += 1
			placed += 1
			if placed >= 3: break
	# los MultiMesh: uno por modelo (por parte del modelo) y por celda
	var draws := 0
	var snow := SnowCover.material()
	for cell in cells:
		for m in cells[cell]:
			var plant: bool = String(m).begins_with("veg:")
			var parts := _module(String(m))
			var inst: Array = cells[cell][m]
			for part in parts:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = plant
				mm.mesh = part[0]
				mm.instance_count = inst.size()
				for i in inst.size():
					mm.set_instance_transform(i, (inst[i][0] as Transform3D) * (part[1] as Transform3D))
					if plant: mm.set_instance_custom_data(i, inst[i][1])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "%s_%d_%d" % [String(m).replace(":", "_"), cell.x, cell.y]
				mmi.multimesh = mm
				var shadow: bool = String(m) in RoadDressing.SHADOWS or String(m) in ["veg:mata_a", "veg:mata_b"]
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = DRESS_VIEW_PLANTS if plant else (DRESS_VIEW_PROPS if String(m) in RoadDressing.SHADOWS else DRESS_VIEW)
				if not plant: mmi.material_overlay = snow   # la nieve encima, como en las obras
				_dress_root.add_child(mmi)
				draws += (part[0] as Mesh).get_surface_count()
				if String(m) == "farol_camino":
					for si in (part[0] as Mesh).get_surface_count():
						var mat := (part[0] as Mesh).surface_get_material(si) as BaseMaterial3D
						if mat and mat.emission_enabled and not mat in _lamp_mats: _lamp_mats.append(mat)
	_lamp_t = 0.0
	dress_stats = {"items": count, "celdas": cells.size(), "dibujos": draws, "ms": Time.get_ticks_msec() - t0}

## El punto a `s` metros del comienzo, con los largos acumulados (búsqueda binaria).
static func _at_s(path: PackedVector3Array, cum: PackedFloat32Array, s: float) -> Vector3:
	var i := clampi(cum.bsearch(s), 1, path.size() - 1)
	var l := cum[i] - cum[i - 1]
	return path[i - 1].lerp(path[i], clampf((s - cum[i - 1]) / maxf(l, 1e-6), 0.0, 1.0))

## ¿Cae a menos de `d` del mismo camino, mirando solo las muestras cerca de la `j` (±20)?
static func _near_own(path: PackedVector3Array, j: int, p: Vector3, d: float) -> bool:
	var q := Vector2(p.x, p.z)
	for i in range(maxi(1, j - 20), mini(path.size(), j + 21)):
		var a := Vector2(path[i - 1].x, path[i - 1].z)
		var b := Vector2(path[i].x, path[i].z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		if (a + ab * t).distance_to(q) < d: return true
	return false
