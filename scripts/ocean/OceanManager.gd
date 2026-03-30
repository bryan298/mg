extends Node3D

## ═══════════════════════════════════════════════════════════════════
##  OceanManager — Fix bordes pixelados y agua metiéndose a la isla
##
##  Cambios vs versión anterior:
##   1. MASK_RESOLUTION 512 → 1024 (2u/px → 1u/px para grid de 1000)
##   2. Blur 3×3 sobre el dist_map antes de subirlo al shader
##   3. max_dist_px = 60u (antes 40u) → transición más suave
## ═══════════════════════════════════════════════════════════════════

enum SeaState { CALM, LIGHT_CHOP, MODERATE, ROUGH, STORM, HURRICANE }
signal sea_state_changed(new_state: SeaState)

const SEA_STATE_PARAMS: Dictionary = {
	SeaState.CALM:       {"wave_scale": 0.25, "foam_amount": 0.02},
	SeaState.LIGHT_CHOP: {"wave_scale": 0.5,  "foam_amount": 0.10},
	SeaState.MODERATE:   {"wave_scale": 1.0,  "foam_amount": 0.25},
	SeaState.ROUGH:      {"wave_scale": 1.6,  "foam_amount": 0.50},
	SeaState.STORM:      {"wave_scale": 2.5,  "foam_amount": 0.80},
	SeaState.HURRICANE:  {"wave_scale": 3.5,  "foam_amount": 1.00},
}

@export var sea_level: float = 0.0

@export_group("Shore Waves")
@export var shore_wave_amplitude: float = 6.0
@export var shore_influence_radius: float = 60.0
@export var shore_fade_distance: float = 1.8
@export var wave_count: int = 120
@export var wave_spawn_radius_min: float = 35.0
@export var wave_spawn_radius_max: float = 55.0

@export_group("Foam")
@export var foam_intensity: float = 1.0
@export var crest_foam_subtle: float = 0.06

var waves: OceanWaves = null
var wave_manager: IslandWaveManager = null
var current_sea_state: SeaState = SeaState.MODERATE
var _target_sea_state: SeaState = SeaState.MODERATE
var _state_transition: float = 1.0
const STATE_TRANSITION_SPEED: float = 0.08

var _world_plane: MeshInstance3D = null
var _horizon_plane: MeshInstance3D = null
var _shader_material: ShaderMaterial = null
var _world: Node3D = null
var _gm: Node = null
var _ws: Node = null
var _grid_size_f: float = 1000.0

const OCEAN_SHADER_PATH: String = "res://assets/shaders/ocean_water.gdshader"
const MASK_RESOLUTION: int = 512   # 1024→512: -75% pixel work, suficiente para low-poly

func _ready() -> void:
	name = "OceanManager"
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm":"game_manager","_world":"world_generator","_ws":"weather_system"})
	if not _gm:   _gm   = get_node_or_null("/root/GameManager3D")
	if not _world: _world = get_tree().get_first_node_in_group("world")
	if _world and "sea_level" in _world: sea_level    = _world.sea_level
	if _world and "grid_size"  in _world: _grid_size_f = float(_world.grid_size)
	waves = OceanWaves.new()
	wave_manager = IslandWaveManager.new()
	wave_manager.target_wave_count = wave_count
	wave_manager.spawn_radius_min = wave_spawn_radius_min
	wave_manager.spawn_radius_max = wave_spawn_radius_max
	_create_shader_material()
	_create_ocean_meshes()
	_connect_weather()
	if OS.is_debug_build():
		print("[🌊 Ocean] Inicializado: sea_level=%.1f, grid=%.0f" % [sea_level, _grid_size_f])

func _create_shader_material() -> void:
	_shader_material = ShaderMaterial.new()
	if ResourceLoader.exists(OCEAN_SHADER_PATH):
		_shader_material.shader = load(OCEAN_SHADER_PATH)
	else:
		push_warning("[🌊 Ocean] Shader no encontrado: %s" % OCEAN_SHADER_PATH)
		return
	_shader_material.set_shader_parameter("wave_intensity",  waves.intensity)
	_shader_material.set_shader_parameter("mask_world_size", _grid_size_f)
	_apply_shore_params()

	# Initialize wave field texture from manager
	if wave_manager and wave_manager.field_texture:
		_shader_material.set_shader_parameter("wave_field", wave_manager.field_texture)

func _apply_shore_params() -> void:
	if not _shader_material: return
	_shader_material.set_shader_parameter("shore_wave_amplitude",   shore_wave_amplitude)
	_shader_material.set_shader_parameter("shore_influence_radius", shore_influence_radius)
	_shader_material.set_shader_parameter("shore_fade_distance",    shore_fade_distance)
	_shader_material.set_shader_parameter("foam_intensity",         foam_intensity)
	_shader_material.set_shader_parameter("crest_foam_subtle",      crest_foam_subtle)

func _create_ocean_meshes() -> void:
	_world_plane = MeshInstance3D.new()
	_world_plane.name = "OceanWorld"
	var wm := PlaneMesh.new()
	wm.size = Vector2(_grid_size_f * 1.15, _grid_size_f * 1.15)
	var subdiv: int = clampi(int(_grid_size_f / 3.5), 150, 450)
	wm.subdivide_width  = subdiv
	wm.subdivide_depth  = subdiv
	_world_plane.mesh              = wm
	_world_plane.material_override = _shader_material
	_world_plane.position          = Vector3(_grid_size_f * 0.5, sea_level, _grid_size_f * 0.5)
	_world_plane.cast_shadow       = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_plane.extra_cull_margin = 500.0
	_world_plane.set_layer_mask_value(1, true)
	_world_plane.set_layer_mask_value(2, false) # Excluir del NavMesh (si lo hornea por capas)
	_world_plane.add_to_group("ocean_water")
	_world_plane.sorting_offset = -10.0

	add_child(_world_plane)

	_horizon_plane = MeshInstance3D.new()
	_horizon_plane.name = "OceanHorizon"
	var hm := PlaneMesh.new()
	hm.size = Vector2(_grid_size_f * 12.0, _grid_size_f * 12.0)
	hm.subdivide_width  = 80
	hm.subdivide_depth  = 80
	_horizon_plane.mesh              = hm
	_horizon_plane.material_override = _shader_material
	_horizon_plane.position          = Vector3(_grid_size_f * 0.5, sea_level - 0.30, _grid_size_f * 0.5)
	_horizon_plane.cast_shadow       = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_horizon_plane.extra_cull_margin = 20000.0
	_horizon_plane.sorting_offset    = 100.0
	_horizon_plane.add_to_group("ocean_water")
	add_child(_horizon_plane)

	if OS.is_debug_build():
		print("[🌊 Ocean] Subdivs: %dx%d" % [subdiv, subdiv])

# ═══════════════════════════════════════════════════════════════
#  Máscara — con blur 3×3 y max_dist 60u
# ═══════════════════════════════════════════════════════════════

func _generate_ocean_mask() -> void:
	if not _world:
		push_warning("[🌊 Ocean] No world ref para generar máscara")
		return

	var gs:    int   = _world.grid_size if "grid_size" in _world else 1000
	var res:   int   = mini(MASK_RESOLUTION, gs)
	var scale: float = float(gs) / float(res)
	var sl:    float = sea_level
	if _world and "sea_level" in _world: sl = _world.get("sea_level")

	var dist:        PackedFloat32Array = PackedFloat32Array()
	var is_lake_arr: PackedByteArray    = PackedByteArray()
	dist.resize(res * res);        dist.fill(9999.0)
	is_lake_arr.resize(res * res); is_lake_arr.fill(0)

	# Marcar tierra y lagos como distancia 0
	for z in range(res):
		for x in range(res):
			var wx: float = (float(x) + 0.5) * scale
			var wz: float = (float(z) + 0.5) * scale
			var h: float = 0.0
			if _world.has_method("get_height"): h = _world.get_height(wx, wz)
			var is_lake: bool = false
			if _world.has_method("is_lake_at"):  is_lake = _world.is_lake_at(wx, wz)
			if is_lake: is_lake_arr[z * res + x] = 1
			if h >= sl or is_lake: dist[z * res + x] = 0.0

	# Chamfer pass 1: top-left → bottom-right
	for z in range(res):
		for x in range(res):
			var idx := z * res + x
			var d := dist[idx]
			if x > 0:          d = minf(d, dist[idx-1]          + 1.0)
			if z > 0:          d = minf(d, dist[(z-1)*res+x]    + 1.0)
			if x > 0 and z > 0:         d = minf(d, dist[(z-1)*res+x-1] + 1.414)
			if x < res-1 and z > 0:     d = minf(d, dist[(z-1)*res+x+1] + 1.414)
			dist[idx] = d

	# Chamfer pass 2: bottom-right → top-left
	for z in range(res-1, -1, -1):
		for x in range(res-1, -1, -1):
			var idx := z * res + x
			var d := dist[idx]
			if x < res-1:      d = minf(d, dist[idx+1]          + 1.0)
			if z < res-1:      d = minf(d, dist[(z+1)*res+x]    + 1.0)
			if x < res-1 and z < res-1: d = minf(d, dist[(z+1)*res+x+1] + 1.414)
			if x > 0 and z < res-1:     d = minf(d, dist[(z+1)*res+x-1] + 1.414)
			dist[idx] = d

	# ── FIX: Blur 3×3 para suavizar escalones del Chamfer ──
	# Solo se suaviza el canal de distancia (no la máscara de lago).
	# Los píxeles de tierra (dist=0) no se propagan → la costa no se "erosiona".
	var dist_b: PackedFloat32Array = dist.duplicate()
	for z in range(1, res-1):
		for x in range(1, res-1):
			if dist[z * res + x] == 0.0:
				continue    # tierra: no tocar
			var s: float = 0.0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					s += dist[(z+dz)*res + (x+dx)]
			dist_b[z * res + x] = s / 9.0

	# ── max_dist 60u → gradiente de distancia más amplio ──
	var dist_map := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var max_dist_px: float = 60.0 / scale
	var terrain_h_range: float = 30.0  # rango de normalización de altura

	for z in range(res):
		for x in range(res):
			var idx := z * res + x
			var d: float = clampf(dist_b[idx] / max_dist_px, 0.0, 1.0)
			var g: float = 0.0 if is_lake_arr[idx] == 1 else 1.0
			# B channel: terrain height normalizada (0 = sea_level, 1 = terrain_h_range)
			var wx: float = (float(x) + 0.5) * scale
			var wz: float = (float(z) + 0.5) * scale
			var th: float = 0.0
			if _world.has_method("get_height"): th = _world.get_height(wx, wz)
			var b: float = clampf((th - sl) / terrain_h_range, 0.0, 1.0)
			dist_map.set_pixel(x, z, Color(d, g, b, 1.0))

	var tex := ImageTexture.create_from_image(dist_map)
	if _shader_material:
		_shader_material.set_shader_parameter("ocean_mask",      tex)
		_shader_material.set_shader_parameter("mask_world_size", float(gs))
		_shader_material.set_shader_parameter("terrain_height_range", terrain_h_range)

	if OS.is_debug_build():
		var op: int = 0
		for z in range(res):
			for x in range(res):
				if dist_map.get_pixel(x, z).g > 0.5: op += 1
		print("[🌊 Ocean] Máscara RGBA %dx%d. Océano: %.1f%%" % [res, res, float(op)/float(res*res)*100.0])

func _process(delta: float) -> void:
	if _state_transition < 1.0:
		_state_transition = minf(_state_transition + delta * STATE_TRANSITION_SPEED, 1.0)
		_update_wave_intensity()

func _physics_process(delta: float) -> void:
	if wave_manager:
		wave_manager.update(delta)
		if _shader_material and wave_manager.field_texture:
			_shader_material.set_shader_parameter("wave_field", wave_manager.field_texture)

func _connect_weather() -> void:
	if not _ws:
		var main = get_node_or_null("/root/Main")
		if main: _ws = main.get_node_or_null("WeatherSystem")
	if _ws and _ws.has_signal("weather_changed"):
		if not _ws.is_connected("weather_changed", _on_weather_changed):
			_ws.connect("weather_changed", _on_weather_changed)

func _on_weather_changed(is_raining: bool) -> void:
	if is_raining:
		var ri: float = 1.0
		if _ws and _ws.has_method("get_rain_intensity"): ri = _ws.get_rain_intensity()
		if   ri > 0.7: set_sea_state(SeaState.ROUGH)
		elif ri > 0.3: set_sea_state(SeaState.MODERATE)
		else:          set_sea_state(SeaState.LIGHT_CHOP)
	else:
		set_sea_state(SeaState.LIGHT_CHOP)

# ═══════════════════════════════════════════════════════════════
#  API Pública
# ═══════════════════════════════════════════════════════════════

func get_wave_height(world_x: float, world_z: float) -> float:
	if not waves: return sea_level
	return sea_level + waves.get_height(Vector2(world_x, world_z), _get_game_time())

func get_wave_displacement(world_x: float, world_z: float) -> Vector3:
	if not waves: return Vector3.ZERO
	return waves.get_displacement(Vector2(world_x, world_z), _get_game_time())

func get_wave_normal(world_x: float, world_z: float) -> Vector3:
	if not waves: return Vector3.UP
	return waves.get_normal(Vector2(world_x, world_z), _get_game_time())

func get_wave_steepness(world_x: float, world_z: float) -> float:
	if not waves: return 0.0
	return waves.get_steepness_at(Vector2(world_x, world_z), _get_game_time())

func is_ocean_at(world_x: float, world_z: float) -> bool:
	if _world and _world.has_method("is_water_at"):
		var iw: bool = _world.is_water_at(world_x, world_z)
		if not iw: return false
		if _world.has_method("is_lake_at"): return not _world.is_lake_at(world_x, world_z)
		return iw
	return false

func set_sea_state(new_state: SeaState) -> void:
	if new_state == _target_sea_state: return
	_target_sea_state = new_state
	_state_transition = 0.0
	if OS.is_debug_build():
		print("[🌊 Ocean] Sea state → %s" % ["CALM","LIGHT_CHOP","MODERATE","ROUGH","STORM","HURRICANE"][new_state])

func get_current_intensity() -> float:
	return waves.intensity if waves else 1.0

func _get_game_time() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

func _update_wave_intensity() -> void:
	var cp: Dictionary = SEA_STATE_PARAMS.get(current_sea_state, {})
	var tp: Dictionary = SEA_STATE_PARAMS.get(_target_sea_state, {})
	var ls  := lerpf(cp.get("wave_scale",1.0), tp.get("wave_scale",1.0), _state_transition)
	waves.intensity = ls
	if _shader_material: _shader_material.set_shader_parameter("wave_intensity", ls)
	var lf := lerpf(cp.get("foam_amount",0.0), tp.get("foam_amount",0.0), _state_transition)
	if _shader_material: _shader_material.set_shader_parameter("storm_foam", lf)
	if _state_transition >= 1.0:
		current_sea_state = _target_sea_state
		sea_state_changed.emit(current_sea_state)

# ═══════════════════════════════════════════════════════════════
#  Initialize
# ═══════════════════════════════════════════════════════════════

func initialize(world_ref: Node3D = null) -> void:
	if world_ref:
		_world = world_ref
		if "sea_level" in _world: sea_level    = _world.sea_level
		if "grid_size"  in _world: _grid_size_f = float(_world.grid_size)

	if _world_plane:
		_world_plane.position = Vector3(_grid_size_f * 0.5, sea_level, _grid_size_f * 0.5)
		if _world_plane.mesh is PlaneMesh:
			var pm := _world_plane.mesh as PlaneMesh
			pm.size = Vector2(_grid_size_f * 1.15, _grid_size_f * 1.15)
			var ns := clampi(int(_grid_size_f / 3.5), 150, 450) # Misma fórmula optimizada
			pm.subdivide_width = ns; pm.subdivide_depth = ns

	if _horizon_plane:
		_horizon_plane.position = Vector3(_grid_size_f * 0.5, sea_level - 0.30, _grid_size_f * 0.5)
		if _horizon_plane.mesh is PlaneMesh:
			(_horizon_plane.mesh as PlaneMesh).size = Vector2(_grid_size_f * 12.0, _grid_size_f * 12.0)

	_generate_ocean_mask()
	if _shader_material:
		_shader_material.set_shader_parameter("wave_intensity",  waves.intensity)
		_shader_material.set_shader_parameter("mask_world_size", _grid_size_f)
	_apply_shore_params()
	_setup_wave_manager()
	_connect_weather()

func _setup_wave_manager() -> void:
	if not wave_manager:
		wave_manager = IslandWaveManager.new()
	wave_manager.target_wave_count = wave_count
	wave_manager.spawn_radius_min = wave_spawn_radius_min
	wave_manager.spawn_radius_max = wave_spawn_radius_max

	# Extract island centers in world coordinates
	var centers: Array[Vector2] = []
	if _world and _world.has_method("get_island_centers_world"):
		centers = _world.get_island_centers_world()
	elif _world and "_island_gen" in _world:
		var ig = _world._island_gen
		if ig and "islands" in ig:
			for island in ig.islands:
				var c: Vector2 = island.get("center", Vector2(0.5, 0.5))
				centers.append(Vector2(c.x * _grid_size_f, c.y * _grid_size_f))
	if centers.is_empty():
		centers.append(Vector2(_grid_size_f * 0.5, _grid_size_f * 0.5))

	var height_fn := Callable()
	if _world and _world.has_method("get_height"):
		height_fn = Callable(_world, "get_height")

	wave_manager.setup(centers, _grid_size_f, sea_level, height_fn)

	if _shader_material and wave_manager.field_texture:
		_shader_material.set_shader_parameter("wave_field", wave_manager.field_texture)

	if OS.is_debug_build():
		print("[🌊 Ocean] Wave manager: %d islas, %d olas target" % [centers.size(), wave_count])

func serialize() -> Dictionary:
	return {
		"sea_state": current_sea_state,
		"intensity": waves.intensity if waves else 1.0,
		"shore_wave_amplitude": shore_wave_amplitude,
		"shore_influence_radius": shore_influence_radius,
		"shore_fade_distance": shore_fade_distance,
		"foam_intensity": foam_intensity,
		"crest_foam_subtle": crest_foam_subtle,
		"wave_count": wave_count,
	}

func deserialize(data: Dictionary) -> void:
	current_sea_state = (data.get("sea_state", SeaState.MODERATE)) as SeaState
	_target_sea_state = current_sea_state
	_state_transition = 1.0
	if waves: waves.intensity = data.get("intensity", 1.0)
	if _shader_material: _shader_material.set_shader_parameter("wave_intensity", waves.intensity)
	shore_wave_amplitude = data.get("shore_wave_amplitude", 6.0)
	shore_influence_radius = data.get("shore_influence_radius", 60.0)
	shore_fade_distance = data.get("shore_fade_distance", 1.8)
	foam_intensity = data.get("foam_intensity", 1.0)
	crest_foam_subtle = data.get("crest_foam_subtle", 0.06)
	wave_count = data.get("wave_count", 120)
	_apply_shore_params()
