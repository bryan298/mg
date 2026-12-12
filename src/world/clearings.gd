class_name Clearings
extends Node
## Lo talado vuelve a ser pradera (12-dic, el usuario: los manchones oscuros donde se taló el bosque "parecen una mancha
## en el suelo"). Solo se ve: no toca la capa del bosque ni lo que se planta.
##
## Una imagen sobre toda la isla (M_PER_PX m por punto): en r, cuánto de lo que había alrededor se taló (0 nada, 1 todo:
## un árbol talado entre muchos parados no aclara nada); en g, el día en que se taló (el promedio de los de alrededor).
## El terreno la lee en el centro de cada cara (terrain.gdshader, así el borde sigue las facetas) y la pasa del color del
## piso del bosque a tierra pelada y, con los días, al color que tendría sin el bosque (TerrainView lo guarda en CUSTOM0):
## de BARE_DAYS a MEADOW_DAYS (los mismos números que el shader). La hora de juego le llega en `global_day`. Se repinta
## solo alrededor del árbol que se taló o que volvió a crecer.
##
## Y el pasto vuelve: matas como las del prado (las de GrassView, el mismo material) en trozos de TILE m donde algo se
## taló, solo donde el bosque no dejaba pasto. Se ponen una vez por trozo; el shader del pasto (`regrow`) las hace crecer
## con lo que volvió a ser pradera y las esconde en un camino; las de un campo no se ponen (se rehacen si cambian los
## campos). Números PROPUESTOS.
const M_PER_PX: float = 2.0
const RADIUS: float = 7.0          ## m: hasta dónde cuenta cada árbol (talado o parado) para una cara
const BARE_DAYS: float = 3.0       ## los primeros días, tierra pelada (terrain.gdshader: CLEAR_BARE_DAYS)
const MEADOW_DAYS: float = 21.0    ## y a las tres estaciones, pradera (CLEAR_MEADOW_DAYS)
const CELL: float = 8.0            ## m: la grilla para buscar los árboles de alrededor
const TILE: float = 16.0           ## m: los trozos de matas que vuelven
const STEP: float = 1.1            ## m entre matas (como el prado: VegetationPlanner.GRASS_STEP)
const FOREST_FROM: float = 0.55    ## donde el bosque deja pasto (más ralo), ya hay matas del prado: ahí no se ponen

var harvest: Harvest = null
var now_days: Callable = Callable()
var img: Image = null
var tex: ImageTexture = null
var n := 0
var _grid := {}                    ## celda → [ids de árboles]
var _dirty := false
var _hour := -1
var terrain: TerrainData = null
var grass: GrassView = null
var fields: Fields = null
var sites: Sites = null            ## debajo de una obra no vuelve (como el pasto del prado: Main._on_site_changed)
var _sites_sig := ""
var _sites_t := 0.0
var _seed := 0
var _tiles := {}                   ## trozo → {"cands": [[Transform3D, Color]], "mmi": [MultiMeshInstance3D, …]}
var _patches: FastNoiseLite = null
var _nz: Array = []
var _meshes: Array = []            ## la mata de cerca y la de lejos, con el material del pasto
var _fields_sig_now := ""

## `t`, `seed`, `p_grass` y `p_fields`: para las matas que vuelven (sin ellos, solo el color del suelo: las pruebas).
func setup(p_harvest: Harvest, world_size: float, t: TerrainData = null, seed: int = 0, p_grass: GrassView = null, p_fields: Fields = null) -> void:
	harvest = p_harvest
	terrain = t
	grass = p_grass
	fields = p_fields
	_seed = seed
	if terrain and grass and grass.material:
		_patches = VegetationPlanner._noise(seed + 17, 0.028)   # los manchones del prado (el mismo ruido que grass_plan)
		_nz = TerrainPalette.noises(seed)
		for blades in [GrassView.BLADES, GrassView.FAR_BLADES]:
			var m := GrassView.clump_mesh(3, blades)
			m.surface_set_material(0, grass.material)
			_meshes.append(m)
		if fields: fields.changed.connect(func(_id: int):   # el trabajo del campo también avisa: se rehace solo si cambió un contorno
			var sig := _fields_sig()
			if sig != _fields_sig_now:
				_fields_sig_now = sig
				for k in _tiles: _fill_tile(k))
		_fields_sig_now = _fields_sig()
	n = int(ceil(world_size / M_PER_PX))
	img = Image.create(n, n, false, Image.FORMAT_RGF)
	_grid.clear()
	for id in harvest.nodes.size():
		var node: Dictionary = harvest.nodes[id]
		if node.tipo != "arbol": continue
		var k := Vector2i(floori(node.pos.x / CELL), floori(node.pos.z / CELL))
		if not _grid.has(k): _grid[k] = []
		(_grid[k] as Array).append(id)
	for id in harvest.felled:
		_paint_around(harvest.nodes[int(id)].pos)
		_tiles_around(harvest.nodes[int(id)].pos)
	tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("global_clear_tex", tex)
	RenderingServer.global_shader_parameter_set("global_clear_map", Vector2(1.0 / (M_PER_PX * n), 0.0))
	harvest.changed.connect(_on_changed)

func _on_changed(id: int) -> void:
	if id < 0 or id >= harvest.nodes.size() or harvest.nodes[id].tipo != "arbol": return
	_paint_around(harvest.nodes[id].pos)   # talado, o retoño que volvió a ser árbol
	if harvest.felled.has(id): _tiles_around(harvest.nodes[id].pos)
	_dirty = true

func _process(delta: float) -> void:
	_sites_t -= delta
	if _sites_t <= 0.0 and sites and not _tiles.is_empty():   # una obra nueva (o que se fue) sobre lo talado: cada segundo
		_sites_t = 1.0
		var sig := _sites_signature()
		if sig != _sites_sig:
			_sites_sig = sig
			for k in _tiles: _fill_tile(k)
	if _dirty and tex:
		tex.update(img)
		_dirty = false
	if now_days.is_valid():   # la hora de juego, para lo que crece (una vez por hora)
		var now := float(now_days.call())
		var hour := int(floor(now * 24.0))
		if hour != _hour:
			_hour = hour
			RenderingServer.global_shader_parameter_set("global_day", now)

## Repinta los puntos alrededor de `p` (hasta 2 radios: lo que ese árbol cambia).
func _paint_around(p: Vector3) -> void:
	var r := RADIUS * 2.0
	var i0 := clampi(int(floor((p.x - r) / M_PER_PX)), 0, n - 1)
	var i1 := clampi(int(floor((p.x + r) / M_PER_PX)), 0, n - 1)
	var j0 := clampi(int(floor((p.z - r) / M_PER_PX)), 0, n - 1)
	var j1 := clampi(int(floor((p.z + r) / M_PER_PX)), 0, n - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var q := Vector2((i + 0.5) * M_PER_PX, (j + 0.5) * M_PER_PX)
			var v := clearing_at(q)
			img.set_pixel(i, j, Color(v.x, v.y, 0.0, 0.0))

## Cuánto está talado alrededor de `q` y desde cuándo (puro con la cosecha): (0 … 1, día). Cuentan los árboles a menos de
## RADIUS, más cuanto más cerca; aclara solo si la mayoría se taló (un árbol talado entre muchos parados, nada).
func clearing_at(q: Vector2) -> Vector2:
	var cut_w := 0.0
	var stand_w := 0.0
	var day_w := 0.0
	var c0 := Vector2i(floori((q.x - RADIUS) / CELL), floori((q.y - RADIUS) / CELL))
	var c1 := Vector2i(floori((q.x + RADIUS) / CELL), floori((q.y + RADIUS) / CELL))
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for id in _grid.get(Vector2i(cx, cz), []):
				var pos: Vector3 = harvest.nodes[int(id)].pos
				var d := Vector2(pos.x - q.x, pos.z - q.y).length()
				if d >= RADIUS: continue
				var w := 1.0 - d / RADIUS
				if harvest.felled.has(int(id)):
					cut_w += w
					day_w += w * float(harvest.felled[int(id)])
				elif not harvest.gone.has(int(id)):
					stand_w += w
	if cut_w <= 0.0: return Vector2.ZERO
	return Vector2(smoothstep(0.35, 0.8, cut_w / (cut_w + stand_w)), day_w / cut_w)

## Cuánto volvió a ser pradera algo talado hace `age` días (puro, lo mismo que el shader): 0 tierra pelada, 1 pradera.
static func regrowth(age: float) -> float:
	return smoothstep(BARE_DAYS, MEADOW_DAYS, age)

# ── Las matas que vuelven ────────────────────────────────────────────────────

## Los trozos alrededor de un árbol talado: los que no tienen matas todavía, se arman.
func _tiles_around(p: Vector3) -> void:
	if _meshes.is_empty(): return
	var r := RADIUS
	for kz in range(floori((p.z - r) / TILE), floori((p.z + r) / TILE) + 1):
		for kx in range(floori((p.x - r) / TILE), floori((p.x + r) / TILE) + 1):
			var key := Vector2i(kx, kz)
			if _tiles.has(key): continue
			_tiles[key] = {"cands": candidates(key), "mmi": []}
			_fill_tile(key)

## Dónde podría volver una mata en el trozo `key` (con su color sin el bosque): las mismas reglas del prado (ni arena, ni
## agua, ni barro, ni pendiente o roca) pero solo donde el bosque no dejaba pasto. El azar sale del trozo: siempre igual.
func candidates(key: Vector2i) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, key.x, key.y])
	var x := key.x * TILE + STEP * 0.5
	while x < (key.x + 1) * TILE:
		var z := key.y * TILE + STEP * 0.5
		while z < (key.y + 1) * TILE:
			var p := Vector2(x + rng.randf_range(-0.45, 0.45) * STEP, z + rng.randf_range(-0.45, 0.45) * STEP)
			z += STEP
			var keep := rng.randf()
			var shade := rng.randf()
			if terrain.layer_at("forest", p.x, p.y) <= FOREST_FROM: continue
			var h := terrain.get_height(p.x, p.y)
			if h < VegetationPlanner.BEACH_H + 0.3 or h < terrain.water_level_at(p.x, p.y) + 0.4: continue
			if terrain.layer_at("lake", p.x, p.y) > 0.3 and h < terrain.water_level_at(p.x, p.y) + 1.0: continue
			var slope := terrain.slope_deg(p.x, p.y)
			if slope > 28.0 or (terrain.layer_at("cliff", p.x, p.y) > 0.5 and slope > 20.0): continue
			var dens := smoothstep(0.0, 0.22, _patches.get_noise_2d(p.x, p.y)) * 0.8 + 0.2   # menos pelado que el prado: lo talado se llena parejo
			if keep > dens: continue
			var c := TerrainPalette.ground_color(terrain, p.x, p.y, _nz, VegetationPlanner.BEACH_H, 0.0)
			out.append([VegetationPlanner._xf(terrain, p, rng, 0.85, 1.4), Color(c.r, c.g, c.b, shade)])
		x += STEP
	return out

## Las matas de un trozo, sin las que caen en un campo: de cerca la mata entera, de lejos la de pocas hojas (como GrassView).
func _fill_tile(key: Vector2i) -> void:
	var e: Dictionary = _tiles[key]
	for mi in e.mmi: (mi as Node).queue_free()
	e.mmi = []
	var polys: Array = []
	if fields:
		for f in fields.fields:
			var poly := PackedVector2Array()
			for q in f.pts: poly.append(Vector2(q.x, q.z))
			polys.append(poly)
	var circles := built_circles()
	var keep: Array = []
	for cnd in e.cands:
		var o: Vector3 = (cnd[0] as Transform3D).origin
		var q := Vector2(o.x, o.z)
		var inside := false
		for poly in polys:
			if Geometry2D.is_point_in_polygon(q, poly):
				inside = true
				break
		if not inside:
			for c in circles:
				if q.distance_squared_to(c[0]) < float(c[1]) * float(c[1]):
					inside = true
					break
		if not inside: keep.append(cnd)
	if keep.is_empty(): return
	for lod in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _meshes[lod]
		mm.instance_count = keep.size()
		for i in keep.size():
			mm.set_instance_transform(i, keep[i][0])
			var c: Color = keep[i][1]
			var lin := Color(c.r, c.g, c.b).srgb_to_linear()
			mm.set_instance_custom_data(i, Color(lin.r, lin.g, lin.b, c.a))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "PastoQueVuelve_%d_%d_%d" % [key.x, key.y, lod]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if lod == 0:
			mmi.visibility_range_end = GrassView.NEAR_DIST
			mmi.visibility_range_end_margin = 8.0
		else:
			mmi.visibility_range_begin = GrassView.NEAR_DIST
			mmi.visibility_range_begin_margin = 8.0
			mmi.visibility_range_end = GrassView.VIEW_DIST
			mmi.visibility_range_end_margin = 20.0
		add_child(mmi)
		mmi.set_instance_shader_parameter("regrow", 1.0)
		e.mmi.append(mmi)

## Cuántas matas que vuelven hay puestas (para las sondas y las pruebas).
func regrowth_count() -> int:
	var k := 0
	for key in _tiles:
		for mi in _tiles[key].mmi: k += (mi as MultiMeshInstance3D).multimesh.instance_count
	return k / 2

## Lo que tapan las obras ([centro, radio] en el plano): lo mismo que se le saca al pasto del prado (Main._on_site_changed):
## la empalizada a lo largo, el cementerio no (adentro queda el pasto), las demás su radio y un poco más.
func built_circles() -> Array:
	var out: Array = []
	if sites == null: return out
	for st in sites.sites:
		if Walls.is_wall(String(st.tipo)):
			for c in Sites.blockers_of(st, 0.5, ""): out.append([Vector2(c[0].x, c[0].z), float(c[1])])
		elif not bool(Sites.BUILDINGS[st.tipo].get("cementerio", false)):
			out.append([Vector2(st.pos.x, st.pos.z), Sites.radius_of(st) + 0.8])
	return out

func _sites_signature() -> String:
	var parts: PackedStringArray = []
	for st in sites.sites: parts.append("%d:%s:%.2f" % [int(st.id), str(st.pos), Sites.radius_of(st)])
	return ",".join(parts)

func _fields_sig() -> String:
	if fields == null: return ""
	var parts: PackedStringArray = []
	for f in fields.fields: parts.append("%d:%s" % [int(f.id), str(f.pts)])
	return ",".join(parts)
