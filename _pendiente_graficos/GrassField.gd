class_name GrassField
extends Node3D
## ═══════════════════════════════════════════════════════════════════════════
##  Pasto denso alrededor de la cámara (al estilo de Manor Lords)
## ═══════════════════════════════════════════════════════════════════════════
##  Una grilla de baldosas de 8 m centrada en lo que mira la cámara. Todas las
##  baldosas comparten la misma malla de matas (MultiMesh): cerca, matas finas y
##  tupidas; más lejos, menos matas y más grandes. Al moverse la cámara las
##  baldosas solo cambian de lugar: no se recalcula nada por mata en la CPU.
##
##  Lo que depende del lugar lo decide pasto_denso.gdshader con dos texturas:
##    height_tex: las alturas del mundo, una por metro (WorldGenerator3D._heights);
##    clear_tex:  dónde NO crece (lagos, edificios, obras, caminos). Se pinta acá
##                cuando se construye algo.
##  Además le dice al terreno hasta dónde hay hojas (grass_radius): bajo las hojas
##  el suelo es la base sombreada; más allá, el terreno solo ya parece pradera.
##
##  Reemplaza a grass_decoration.gd (50 000 matas de 6–18 cm, sueltas).
## ═══════════════════════════════════════════════════════════════════════════

const TILE: float = 8.0
const INNER_RING: int = 3          ## baldosas finas: ±3 alrededor del centro (7×7)
const OUTER_RING: int = 6          ## baldosas gruesas hasta ±6 (13×13)
const INNER_COUNT: int = 950       ## matas por baldosa cercana (~15 por m²)
const OUTER_COUNT: int = 260
const MAX_CAMERA_HEIGHT: float = 80.0   ## más alto que esto, el pasto no se distingue

var _world: Node = null
var _height_tex: ImageTexture
var _clear_img: Image
var _clear_tex: ImageTexture
var _clear_dirty: bool = false
var _mat_inner: ShaderMaterial
var _mat_outer: ShaderMaterial
var _tiles_inner: Array[MultiMeshInstance3D] = []
var _tiles_outer: Array[MultiMeshInstance3D] = []
var _center_tile := Vector2i(999999, 999999)
var _sync_t: float = 0.0
var _cells: int = 0

func initialize(world: Node) -> void:
	_world = world
	name = "GrassField"
	_cells = int(world.grid_size)
	var hw: int = _cells + 1
	# Alturas: el arreglo del mundo tal cual (float32) → textura RF, sin recorrerlo
	var himg := Image.create_from_data(hw, hw, false, Image.FORMAT_RF, (world._heights as PackedFloat32Array).to_byte_array())
	_height_tex = ImageTexture.create_from_image(himg)
	_clear_img = Image.create(hw, hw, false, Image.FORMAT_R8)
	_clear_img.fill(Color(1, 0, 0))
	if "_lake_cells" in world:
		for c in world._lake_cells:
			_paint(Vector2(c.x, c.y), 2.5)
	_clear_tex = ImageTexture.create_from_image(_clear_img)

	var shader: Shader = load("res://assets/shaders/pasto_denso.gdshader")
	_mat_inner = ShaderMaterial.new()
	_mat_inner.shader = shader
	_mat_inner.set_shader_parameter("height_tex", _height_tex)
	_mat_inner.set_shader_parameter("clear_tex", _clear_tex)
	_mat_inner.set_shader_parameter("world_cells", float(_cells))
	_mat_inner.set_shader_parameter("sea_level", float(world.sea_level))
	_mat_inner.set_shader_parameter("radius", (float(OUTER_RING) + 0.5) * TILE * 0.95)
	_mat_outer = _mat_inner.duplicate()
	_mat_outer.set_shader_parameter("height_scale", 1.15)

	var mm_in := _build_multimesh(INNER_COUNT, _build_clump_mesh(6, 0.038, 0.40, 11), 101)
	var mm_out := _build_multimesh(OUTER_COUNT, _build_clump_mesh(4, 0.07, 0.46, 23), 202)
	for ix in range(-OUTER_RING, OUTER_RING + 1):
		for iz in range(-OUTER_RING, OUTER_RING + 1):
			var inner: bool = absi(ix) <= INNER_RING and absi(iz) <= INNER_RING
			var t := MultiMeshInstance3D.new()
			t.multimesh = mm_in if inner else mm_out
			t.material_override = _mat_inner if inner else _mat_outer
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			t.set_meta("off", Vector2i(ix, iz))
			add_child(t)
			if inner: _tiles_inner.append(t)
			else: _tiles_outer.append(t)

	var old = get_node_or_null("/root/Main/GrassDecoration")
	if old:
		old.queue_free()     # el pasto viejo (matas sueltas de 6–18 cm)
	_connect_clearing()

# ── Mallas ──────────────────────────────────────────────────────────────────

## Una mata: `blades` hojas angostas de 3 tramos que se afinan hacia la punta y se
## curvan un poco. UV.y = 0 en la base, 1 en la punta (el shader lo usa para color y viento).
func _build_clump_mesh(blades: int, width: float, height: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.11)
		var base := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var facing := rng.randf() * TAU
		var side := Vector3(cos(facing), 0.0, sin(facing))
		var lean_dir := Vector3(-side.z, 0.0, side.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var h := height * rng.randf_range(0.65, 1.15)
		var w := width * rng.randf_range(0.8, 1.2)
		# Inclinación variada: unas casi derechas, otras bien vencidas (un pasto todo
		# derecho se ve como una lija)
		var lean := rng.randf_range(0.10, 0.55)
		var tone := rng.randf()          # tono propio de la hoja (UV.x)
		var rows: Array = []
		for k in 3:
			var t := float(k) / 2.0
			var center := base + Vector3(0.0, h * t * (1.0 - lean * 0.35 * t), 0.0) + lean_dir * lean * h * t * t
			var half_w := w * 0.5 * (1.0 - t * 0.9)
			rows.append([center - side * half_w, center + side * half_w, t])
		for k in 2:
			var a: Array = rows[k]
			var c: Array = rows[k + 1]
			_tri(st, a[0], a[1], c[1], a[2], a[2], c[2], tone)
			_tri(st, a[0], c[1], c[0], a[2], c[2], c[2], tone)
	st.index()       # vértices compartidos: la mitad de trabajo en el shader
	return st.commit()

func _tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, h0: float, h1: float, h2: float, tone: float) -> void:
	for pair in [[p0, h0], [p1, h1], [p2, h2]]:
		st.set_uv(Vector2(tone, pair[1]))
		st.set_normal(Vector3.UP)
		st.add_vertex(pair[0])

## Las matas de una baldosa: grilla con sorteo dentro de cada celda (cubre parejo,
## sin agujeros ni amontonamientos).
func _build_multimesh(count: int, mesh: Mesh, seed_v: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var side := int(ceil(sqrt(float(count))))
	var cell := TILE / float(side)
	for i in count:
		var gx := i % side
		var gz := i / side
		var p := Vector3((float(gx) + rng.randf()) * cell, 0.0, (float(gz) + rng.randf()) * cell)
		mm.set_instance_transform(i, Transform3D(Basis(), p))
	# La altura la pone el shader: la caja de recorte tiene que abarcar todo el relieve
	mm.custom_aabb = AABB(Vector3(-1.0, -40.0, -1.0), Vector3(TILE + 2.0, 120.0, TILE + 2.0))
	return mm

# ── Seguir a la cámara ──────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if _world == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var rig := cam.get_parent()
	var focus: Vector3 = rig.global_position if rig is Node3D else cam.global_position
	var ground: float = _world.get_height(cam.global_position.x, cam.global_position.z)
	var show := cam.global_position.y - ground < MAX_CAMERA_HEIGHT
	if visible != show:
		visible = show
		_set_terrain_radius(_mat_inner.get_shader_parameter("radius") if show else 0.0)
	if not show: return
	var ct := Vector2i(floori(focus.x / TILE), floori(focus.z / TILE))
	if ct != _center_tile:
		_center_tile = ct
		for t in _tiles_inner + _tiles_outer:
			var o: Vector2i = t.get_meta("off")
			var tx := float(ct.x + o.x) * TILE
			var tz := float(ct.y + o.y) * TILE
			t.position = Vector3(tx, _world.get_height(tx + TILE * 0.5, tz + TILE * 0.5), tz)
	if _clear_dirty:
		_clear_dirty = false
		_clear_tex.update(_clear_img)
	# Estación: lo mismo que el terreno (SeasonVisuals escribe en su material)
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 1.0
		var tm = _world.get_meta("terrain_material") if _world.has_meta("terrain_material") else null
		if tm is ShaderMaterial:
			for m in [_mat_inner, _mat_outer]:
				m.set_shader_parameter("dryness", tm.get_shader_parameter("dryness"))
				m.set_shader_parameter("snow_amount", tm.get_shader_parameter("snow_amount"))
			if show:
				tm.set_shader_parameter("grass_radius", _mat_inner.get_shader_parameter("radius"))

func _set_terrain_radius(r: float) -> void:
	var tm = _world.get_meta("terrain_material") if _world.has_meta("terrain_material") else null
	if tm is ShaderMaterial:
		tm.set_shader_parameter("grass_radius", r)

# ── Despejar donde se construye ─────────────────────────────────────────────

func _paint(p: Vector2, r: float) -> void:
	var x0 := maxi(0, floori(p.x - r)); var x1 := mini(_cells, ceili(p.x + r))
	var z0 := maxi(0, floori(p.y - r)); var z1 := mini(_cells, ceili(p.y + r))
	var r2 := r * r
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if Vector2(x - p.x, z - p.y).length_squared() <= r2:
				_clear_img.set_pixel(x, z, Color(0, 0, 0))
	_clear_dirty = true

## Despeja un círculo (edificio, obra, tramo de camino).
func clear_area(center: Vector3, radius: float) -> void:
	_paint(Vector2(center.x, center.z), radius)

func _radius_for(btype: String) -> float:
	var gd = get_node_or_null("/root/Main/WorldGenerator/GroundDetail")
	if gd and gd.has_method("_radius_for"):
		return gd._radius_for(btype)
	return 4.5

func _connect_clearing() -> void:
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else get_node_or_null("/root/Main/BuildingManager")
	if bm == null: return
	if bm.has_signal("construction_started"):
		bm.construction_started.connect(func(site): if site: _clear_site(site))
	if bm.has_signal("building_placed"):
		bm.building_placed.connect(func(b): if b and b.type != "road": clear_area(b.position, _radius_for(b.type)))
	for b in bm.placed_buildings:
		if b.type != "road": clear_area(b.position, _radius_for(b.type))
	if "construction_sites" in bm:
		for s in bm.construction_sites:
			_clear_site(s)
	var main := get_node_or_null("/root/Main")
	var rp = main.find_child("RoadPlacement", true, false) if main else null
	if rp:
		if rp.has_signal("road_confirmed"):
			rp.road_confirmed.connect(func(_pts): _clear_roads(rp))
		_clear_roads(rp)

func _clear_site(site) -> void:
	# Las parcelas de casa despejan todo el cerco, no solo el lugar de la casa
	if "plot_data" in site and not site.plot_data.is_empty():
		var cs: Array = site.plot_data.get("corners", [])
		if cs.size() >= 4:
			var c: Vector3 = (cs[0] + cs[1] + cs[2] + cs[3]) / 4.0
			var r: float = 0.0
			for p in cs: r = maxf(r, Vector2(p.x - c.x, p.z - c.z).length())
			clear_area(c, r)
			return
	clear_area(site.position, _radius_for(site.type))

func _clear_roads(rp) -> void:
	if not ("placed_roads" in rp): return
	for r in rp.placed_roads:
		var pts: Array = r.get("smooth_points", [])
		for i in pts.size():
			if i % 2 == 0 or i == pts.size() - 1:
				clear_area(pts[i], 1.8)
