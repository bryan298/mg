extends Node3D

@export var world_size: int = 700 # grid=1000 × cell_size=1.0 = 1000m de mundo real
@export var render_distance: float = 180.0

@export_group("Terreno")
@export var max_height: float = 28.0
@export var relief_scale: float = 1.0
@export_range(1, 8) var peak_count: int = 4
@export var sea_level: float = 0.0
@export_range(0.02, 0.5) var beach_width: float = 0.18

@export_group("Ríos")
@export_range(0, 5) var river_count: int = 1
@export var river_width: float = 0.04
@export var river_depth: float = 3.0

@export_group("Zona Central")
@export_range(0.0, 0.6) var flat_zone_radius: float = 0.35
@export var flat_zone_height: float = 3.5
@export_range(0.0, 0.8) var inner_plateau_radius: float = 0.65
@export var inner_plateau_min_height: float = 2.5

var grid_size: int:
	get: return world_size * 2
var cell_size: float = 1.0 # 1 unidad = 1 metro

var master_seed: int = 0
var _actual_seed: int
var _heights: PackedFloat32Array
var _hw: int = 0  # ancho del buffer flat = grid_size + 1
var _island_masks: PackedFloat32Array # island_mask por celda (0=ocean, 1=interior)
var _flat_cells: Array[Vector2i] = []
var _center: Vector3
var _peaks: Dictionary = {} # island_id -> Array of [px, pz, height, radius]
var _rivers: Dictionary = {} # island_id -> Array of river data

const _IslandGeneratorClass = preload("res://scripts/world/IslandGenerator.gd")
var _island_gen: IslandGenerator = null

var _terrain_node: Node3D
var _water_node: Node3D
var _forest_node: Node3D

var _base_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _mountain_noise: FastNoiseLite
var _coast_noise: FastNoiseLite
var _warp_noise: FastNoiseLite
var _erosion_noise: FastNoiseLite
var _forest_noise: FastNoiseLite

const BIOME_DEEP_WATER := Color(0.08, 0.28, 0.62)
const BIOME_WATER := Color(0.18, 0.55, 0.88)
const BIOME_SAND := Color(0.70, 0.62, 0.40)
const BIOME_GRASS := Color(0.15, 0.45, 0.08)
const BIOME_GRASS_DARK := Color(0.10, 0.35, 0.05)
const BIOME_FOREST := Color(0.06, 0.28, 0.04)
const BIOME_ROCK := Color(0.45, 0.44, 0.42)
const BIOME_ROCK_DARK := Color(0.35, 0.33, 0.30)
const BIOME_SNOW := Color(0.92, 0.92, 0.95)

var berry_patches: Array[Dictionary] = []
var deer_zones: Array[Dictionary] = []
var mineral_deposits: Array[Dictionary] = []
var minimap_image: Image
var _minimap_texture: ImageTexture
const MINIMAP_RES: int = 200

var fog_mesh: MeshInstance3D
var fog_image: Image
var _fog_texture: ImageTexture
var fog_dirty: bool = false
var fog_update_timer: float = 0.0
const FOG_RES: int = 200
const FOG_REVEAL_RADIUS: int = 12

const _WorldMapFogClass = preload("res://scripts/world/helpers/WorldMapFog.gd")
var _map_helper = null

func _ready() -> void:
	_center = Vector3(world_size, 0, world_size)
	_map_helper = _WorldMapFogClass.new(self )
	add_to_group("world")

func generate_world() -> void:
	"""Generación del mundo. Llamar desde Main.gd con await."""
	var _gen_start: int = Time.get_ticks_msec()

	if master_seed == 0:
		master_seed = int(Time.get_unix_time_from_system() * 1000) % 2147483647
	_actual_seed = master_seed
	seed(master_seed)

	await _emit_progress("Generando mundo...", 0.05)

	_island_gen = _IslandGeneratorClass.new()
	_island_gen.generate(master_seed)
	_island_gen.generate_cays(master_seed)
	_log_cay_distances()

	var _t := Time.get_ticks_msec()
	_setup_noise()
	_generate_peaks()
	_generate_river_paths()
	print("[PERF] Noise + peaks + rivers: %d ms" % (Time.get_ticks_msec() - _t))

	_update_loading_bar("Generando terreno...", 0.15)
	_t = Time.get_ticks_msec()
	_heights = _generate_heightmap()
	print("[PERF] Heightmap: %d ms" % (Time.get_ticks_msec() - _t))

	_t = Time.get_ticks_msec()
	_find_valid_camp_position()
	print("[PERF] Camp position: %d ms" % (Time.get_ticks_msec() - _t))

	_terrain_node = Node3D.new()
	_terrain_node.name = "Terrain"
	_water_node = Node3D.new()
	_water_node.name = "Water"
	_forest_node = Node3D.new()
	_forest_node.name = "Forest"

	_update_loading_bar("Clasificando agua...", 0.35)
	_t = Time.get_ticks_msec()
	_classify_water()
	print("[PERF] Classify water: %d ms" % (Time.get_ticks_msec() - _t))

	_update_loading_bar("Construyendo terreno...", 0.55)
	_t = Time.get_ticks_msec()
	_build_terrain_mesh()
	print("[PERF] Terrain mesh: %d ms" % (Time.get_ticks_msec() - _t))

	_t = Time.get_ticks_msec()
	_build_lake()
	print("[PERF] Lake mesh: %d ms" % (Time.get_ticks_msec() - _t))

	_update_loading_bar("Construyendo océano...", 0.70)
	_t = Time.get_ticks_msec()
	_build_ocean()
	print("[PERF] Ocean: %d ms" % (Time.get_ticks_msec() - _t))

	_t = Time.get_ticks_msec()
	_detect_flat_cells()
	print("[PERF] Flat cells: %d ms" % (Time.get_ticks_msec() - _t))

	_update_loading_bar("Poblando mundo...", 0.85)
	_t = Time.get_ticks_msec()
	_place_berry_bushes()
	print("[PERF] Berry bushes: %d ms" % (Time.get_ticks_msec() - _t))

	_t = Time.get_ticks_msec()
	_place_deer_zones()
	print("[PERF] Deer zones: %d ms" % (Time.get_ticks_msec() - _t))

	_t = Time.get_ticks_msec()
	_place_mineral_deposits()
	print("[PERF] Mineral deposits: %d ms" % (Time.get_ticks_msec() - _t))

	_t = Time.get_ticks_msec()
	_spawn_bandit_camps()
	print("[PERF] Bandit camps: %d ms" % (Time.get_ticks_msec() - _t))

	_update_loading_bar("Generando minimapa...", 0.92)
	_t = Time.get_ticks_msec()
	_generate_minimap_image()
	print("[PERF] Minimap: %d ms" % (Time.get_ticks_msec() - _t))

	await _emit_progress("¡Mundo listo!", 1.0)
	print("[PERF] await yields (loading screen): %d ms" % _total_yield_ms)
	print("[PERF] ══ TOTAL generate_world(): %d ms ══" % (Time.get_ticks_msec() - _gen_start))

	# Add all containers to scene tree NOW (first render on game start)
	add_child(_terrain_node)
	add_child(_water_node)
	add_child(_forest_node)

func generate_deferred_flora() -> void:
	"""Stub — la vegetación decorativa se maneja por nodos separados."""
	pass

func _log_cay_distances() -> void:
	pass


var _total_yield_ms: int = 0

func _emit_progress(phase: String, percent: float) -> void:
	var _yt := Time.get_ticks_msec()
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("update_phase"):
		lo.update_phase(phase, percent)
	await get_tree().process_frame
	_total_yield_ms += Time.get_ticks_msec() - _yt

func _update_loading_bar(phase: String, percent: float) -> void:
	"""Update loading UI and force an immediate render (no yield, ~1ms)."""
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("update_phase"):
		lo.update_phase(phase, percent)
	RenderingServer.force_draw(true, 0.0)

func _setup_noise() -> void:
	_base_noise = _make_noise(_actual_seed, 0.012, 4, 2.1, 0.48) # 6→4 octavas (low-poly)
	_base_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise = _make_noise(_actual_seed + 17, 0.06, 3, 2.0, 0.45) # 4→3
	_mountain_noise = _make_noise(_actual_seed + 100, 0.035, 3, 2.2, 0.52) # 5→3
	_coast_noise = _make_noise(_actual_seed + 200, 0.008, 2, 2.0, 0.5)
	_warp_noise = _make_noise(_actual_seed + 333, 0.022, 2, 2.0, 0.5) # 3→2
	_erosion_noise = _make_noise(_actual_seed + 555, 0.045, 2, 2.0, 0.5) # 3→2
	_forest_noise = _make_noise(_actual_seed + 777, 0.007, 3, 2.0, 0.5) # 4→3

func _make_noise(seed_val: int, freq: float, octaves: int,
				lacunarity: float, gain: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.fractal_lacunarity = lacunarity
	n.fractal_gain = gain
	return n

func _generate_peaks() -> void:
	_peaks.clear()
	for island in _island_gen.islands:
		var rng := RandomNumberGenerator.new()
		rng.seed = _actual_seed + island.id * 3571
		var island_peaks: Array = []
		for _i in range(peak_count):
			var px := 0.2 + rng.randf() * 0.6
			var pz := 0.45 + rng.randf() * 0.45
			var height := rng.randf_range(max_height * 0.5, max_height) * relief_scale
			var radius := rng.randf_range(0.07, 0.16)
			island_peaks.append([px, pz, height, radius])
		_peaks[island.id] = island_peaks

func _generate_river_paths() -> void:
	_rivers.clear()
	for island in _island_gen.islands:
		var rng := RandomNumberGenerator.new()
		rng.seed = _actual_seed + 9999 + island.id * 4219
		var island_rivers: Array = []
		for _i in range(river_count):
			var source_x := rng.randf_range(0.3, 0.7)
			var source_z := rng.randf_range(0.6, 0.95)
			var delta_x := rng.randf_range(0.25, 0.75)
			var phase := rng.randf_range(0.0, TAU)
			var freq := rng.randf_range(1.2, 2.5)
			var ampl := rng.randf_range(0.04, 0.10)
			island_rivers.append([source_x, source_z, delta_x, phase, freq, ampl, river_width, river_depth])
		_rivers[island.id] = island_rivers

## Pre-computed island positions for heightmap (avoids repeated dictionary lookups)
var _island_wx_cache: PackedFloat64Array
var _island_wz_cache: PackedFloat64Array
var _island_radius_cache: PackedFloat64Array
var _island_id_cache: PackedInt32Array
var _island_type_cache: PackedStringArray

func _generate_heightmap() -> PackedFloat32Array:
	var gs: int = grid_size
	var w: int = gs + 1
	_hw = w

	# ── Pre-compute island world positions (once, not 2M×11 times) ──
	_island_wx_cache = PackedFloat64Array()
	_island_wz_cache = PackedFloat64Array()
	_island_radius_cache = PackedFloat64Array()
	_island_id_cache = PackedInt32Array()
	_island_type_cache = PackedStringArray()
	for island in _island_gen.all_land:
		_island_wx_cache.append(island.center.x * float(gs))
		_island_wz_cache.append(island.center.y * float(gs))
		_island_radius_cache.append(island.get("radius", 0.90))
		_island_id_cache.append(island.get("id", 0))
		_island_type_cache.append(island.get("type", ""))
	var island_count: int = _island_wx_cache.size()

	_island_masks = PackedFloat32Array()
	_island_masks.resize(w * w)
	_island_masks.fill(0.0)

	var hbuf := PackedFloat32Array()
	hbuf.resize(w * w)
	hbuf.fill(-14.0)

	# ════════════════════════════════════════════════════════════════
	# PASS 1: Compute every STEP-th cell (quarter the noise calls)
	# ════════════════════════════════════════════════════════════════
	const STEP: int = 2
	for z in range(0, w, STEP):
		var fz: float = float(z)
		var row_offset: int = z * w
		for x in range(0, w, STEP):
			var fx: float = float(x)
			var any_near := false
			for i in range(island_count):
				if absf(fx - _island_wx_cache[i]) < 250.0 and absf(fz - _island_wz_cache[i]) < 250.0:
					any_near = true
					break
			if any_near:
				_compute_height_into(x, z, hbuf, row_offset + x)

	# ════════════════════════════════════════════════════════════════
	# PASS 2a: Interpolate horizontally on computed rows (z%STEP==0)
	# ════════════════════════════════════════════════════════════════
	for z in range(0, w, STEP):
		var row_off: int = z * w
		var x: int = 1
		while x < w:
			if x % STEP == 0:
				x += 1
				continue
			@warning_ignore("integer_division")
			var x0: int = (x / STEP) * STEP
			var x1: int = mini(x0 + STEP, w - 1)
			var span: int = x1 - x0
			if span <= 0:
				x += 1
				continue
			var t: float = float(x - x0) / float(span)
			hbuf[row_off + x] = lerpf(hbuf[row_off + x0], hbuf[row_off + x1], t)
			_island_masks[row_off + x] = lerpf(_island_masks[row_off + x0], _island_masks[row_off + x1], t)
			x += 1

	# ════════════════════════════════════════════════════════════════
	# PASS 2b: Interpolate vertically for all remaining rows
	# ════════════════════════════════════════════════════════════════
	var z: int = 0
	while z < w:
		if z % STEP == 0:
			z += 1
			continue
		@warning_ignore("integer_division")
		var z0: int = (z / STEP) * STEP
		var z1: int = mini(z0 + STEP, w - 1)
		var span: int = z1 - z0
		if span <= 0:
			z += 1
			continue
		var tz: float = float(z - z0) / float(span)
		var off: int = z * w
		var off0: int = z0 * w
		var off1: int = z1 * w
		for x in range(w):
			hbuf[off + x] = lerpf(hbuf[off0 + x], hbuf[off1 + x], tz)
			_island_masks[off + x] = lerpf(_island_masks[off0 + x], _island_masks[off1 + x], tz)
		z += 1

	return hbuf

func _compute_height(x: int, z: int) -> float:
	var tmp := PackedFloat32Array([0.0])
	_compute_height_into(x, z, tmp, 0)
	return tmp[0]

func _compute_height_into(x: int, z: int, buf: PackedFloat32Array, idx: int) -> void:
	"""Escribe altura en buf[idx] y mask en _island_masks."""
	var gs: int = grid_size
	var _nx := float(x) / float(gs)
	var _nz := float(z) / float(gs)

	var wx := _warp_noise.get_noise_2d(float(x), float(z)) * 18.0
	var wz := _warp_noise.get_noise_2d(float(x) + 500.0, float(z) + 500.0) * 18.0
	var xw := float(x) + wx
	var zw := float(z) + wz

	var coast_a := _coast_noise.get_noise_2d(xw * 0.7, zw * 0.7) * 0.18
	var coast_b := _coast_noise.get_noise_2d(xw * 1.5 + 300.0, zw * 1.5 + 300.0) * 0.08

	var max_mask: float = 0.0
	var nearest_id: int = 0
	var nearest_island_type: String = ""
	var nearest_mask: float = -1.0
	var nearest_island_cx: float = 0.0
	var nearest_island_cz: float = 0.0
	var nearest_dist_raw: float = 99.0 # dist sin smoothstep de la isla más cercana
	var nearest_radius_raw: float = 0.0 # radio de la isla más cercana

	var island_count: int = _island_wx_cache.size()
	for i in range(island_count):
		var cx_world := float(x) - _island_wx_cache[i]
		var cz_world := float(z) - _island_wz_cache[i]
		if absf(cx_world) > 250.0 or absf(cz_world) > 250.0:
			continue
		var old_cx := cx_world / 350.0
		var old_cz := cz_world / 350.0
		var dist := sqrt(old_cx * old_cx * 1.3 + old_cz * old_cz * 0.9) * 2.0
		var island_radius: float = _island_radius_cache[i] + coast_a + coast_b
		var mask := clampf((island_radius - dist) / 0.28, 0.0, 1.0)
		mask = mask * mask * (3.0 - 2.0 * mask)
		if mask > max_mask:
			max_mask = mask
		if mask > nearest_mask:
			nearest_mask = mask
			nearest_id = _island_id_cache[i]
			nearest_island_type = _island_type_cache[i]
			nearest_island_cx = old_cx
			nearest_island_cz = old_cz
			nearest_dist_raw = dist
			nearest_radius_raw = island_radius

	var island_mask := max_mask

	if island_mask <= 0.0:
		# Celda fuera de la isla. Generar zona de coral si está cerca del borde.
		var edge_dist := nearest_dist_raw - nearest_radius_raw
		var edge_m := edge_dist * 175.0 # metros aprox desde el borde de la isla
		if edge_m > 80.0 or nearest_radius_raw < 0.01:
			buf[idx] = -14.0
			return
		# ══ ZONA DE CORAL EXTERIOR (60m de ancho) ══
		var shelf_noise := _detail_noise.get_noise_2d(xw * 2.5, zw * 2.5) * 0.12
		if edge_m < 60.0:
			# Coral: -0.05m cerca del borde → -6.0m lejos
			# Empieza casi al nivel del mar para una transición suave sin zigzag
			var t := edge_m / 60.0
			var blend := t * t * (3.0 - 2.0 * t) # hermite smooth
			buf[idx] = lerpf(sea_level - 0.05 + shelf_noise, sea_level - 6.0 + shelf_noise, blend)
			return
		else:
			# Drop-off: -6.0m → -14.0m
			var t := clampf((edge_m - 60.0) / 18.0, 0.0, 1.0)
			var blend := smoothstep(0.0, 1.0, t)
			buf[idx] = lerpf(sea_level - 6.0 + shelf_noise, -14.0, blend)
			return

	var cx := nearest_island_cx
	var cz := nearest_island_cz

	var base := _base_noise.get_noise_2d(xw, zw)
	var detail := _detail_noise.get_noise_2d(xw, zw) * 0.35
	var h := (base + detail) * 6.0 * island_mask + 1.5

	var center_dist := Vector2(cx, cz).length() * 2.0

	var is_cay: bool = nearest_island_type == "cay"
	var plateau_factor: float = 0.0

	if not is_cay:
		plateau_factor = smoothstep(inner_plateau_radius, inner_plateau_radius * 0.3, center_dist)
		var plateau_lift := plateau_factor * inner_plateau_min_height
		h = maxf(h, lerpf(h, inner_plateau_min_height + detail * 1.5, plateau_factor * 0.85))
		h += plateau_lift * 0.35

	var local_nx := cx + 0.5
	var local_nz := cz + 0.5
	if _peaks.has(nearest_id):
		for p in _peaks[nearest_id]:
			var dx := local_nx - float(p[0])
			var dz := local_nz - float(p[1])
			var peak_dist := sqrt(dx * dx + dz * dz)
			var peak_radius: float = p[3]
			if peak_dist < peak_radius:
				var t := 1.0 - peak_dist / peak_radius
				var tt := pow(t, 1.8)
				var mn := (_mountain_noise.get_noise_2d(xw * 4.0, zw * 4.0) + 1.0) * 0.5
				var roughness := lerpf(0.65 + mn * 0.35, 1.0, tt)
				h += tt * float(p[2]) * roughness * island_mask

	var erosion := (_erosion_noise.get_noise_2d(xw * 2.5, zw * 2.5) + 1.0) * 0.5
	if not is_cay:
		var erosion_reduction := 1.0 - plateau_factor * 0.8
		var erode_strength := lerpf(0.0, 3.5, erosion * island_mask) * erosion_reduction
		h -= erode_strength * smoothstep(5.0, 12.0, h)

		var city_offset := Vector2(cx * 0.8, cz + flat_zone_radius * 0.3).length() * 2.0
		var flat_zone := smoothstep(flat_zone_radius, flat_zone_radius * 0.3, city_offset)
		h = lerpf(h, flat_zone_height, flat_zone * 0.92)

		if _rivers.has(nearest_id):
			for r in _rivers[nearest_id]:
				var src_z: float = r[1]
				if local_nz > src_z:
					continue
				var progress := 1.0 - (local_nz / src_z)
				var riv_cx: float = lerpf(float(r[0]), float(r[2]), progress)
				riv_cx += sin(local_nz * PI * float(r[4]) + float(r[3])) * float(r[6])
				riv_cx += cos(local_nz * PI * float(r[4]) * 0.7 + float(r[3]) * 1.3) * float(r[6]) * 0.5
				var d_river := absf(local_nx - riv_cx)
				var rw: float = float(r[6]) * lerpf(0.5, 1.8, progress)
				var rd: float = float(r[7]) * lerpf(0.3, 1.0, progress)
				var plateau_factor_r := smoothstep(inner_plateau_radius, inner_plateau_radius * 0.3, center_dist)
				var river_center_fade := 1.0 - plateau_factor_r * 0.9
				if d_river < rw and island_mask > 0.15:
					var rt := 1.0 - d_river / rw
					var valley := rt * rt * (3.0 - 2.0 * rt)
					h -= valley * rd * river_center_fade
					h = maxf(h, sea_level - 0.5)

	if is_cay:
		h = maxf(h, sea_level + island_mask * 5.0)

	if island_mask < 0.55:
		var beach_in := smoothstep(0.01, beach_width * 0.5, island_mask)
		var beach_out := smoothstep(0.55, beach_width, island_mask)
		var beach := beach_in * beach_out
		var dune := _detail_noise.get_noise_2d(xw * 3.0 + 999.0, zw * 3.0 + 999.0) * 0.4
		h = lerpf(h, sea_level + 0.8 + dune, beach * 0.9)

	if island_mask < 0.15 and not is_cay:
		var shelf_noise := _detail_noise.get_noise_2d(xw * 2.5, zw * 2.5) * 0.03
		var t := island_mask / 0.15
		var blend := smoothstep(0.0, 1.0, t)
		h = lerpf(sea_level + 0.1 + shelf_noise, h, blend)

	if is_cay:
		h = maxf(h, sea_level + island_mask * 4.0)

	buf[idx] = h
	_island_masks[z * _hw + x] = island_mask

func _hmap_normal(x: int, z: int) -> Vector3:
	var gx: int = clampi(x, 1, grid_size - 1)
	var gz: int = clampi(z, 1, grid_size - 1)
	var hL: float = _heights[gz * _hw + gx - 1]
	var hR: float = _heights[gz * _hw + gx + 1]
	var hU: float = _heights[(gz - 1) * _hw + gx]
	var hD: float = _heights[(gz + 1) * _hw + gx]
	return Vector3(hL - hR, 2.0, hU - hD).normalized()

func _build_terrain_mesh() -> void:
	var gs: int = grid_size
	var chunk_count: int = 6
	var step: int = 2
	@warning_ignore("integer_division")
	var cells_per_chunk: int = gs / chunk_count
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pending: Array = []
	for chunk_z in range(chunk_count):
		for chunk_x in range(chunk_count):
			var start_x: int = chunk_x * cells_per_chunk
			var start_z: int = chunk_z * cells_per_chunk
			var end_x: int = mini(start_x + cells_per_chunk, gs)
			var end_z: int = mini(start_z + cells_per_chunk, gs)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			var has_land: bool = false
			var w_om: int = gs + 1
			for lz in range(start_z, end_z, step):
				for lx in range(start_x, end_x, step):
					var rx: int = mini(lx + step, gs)
					var rz: int = mini(lz + step, gs)
					var h00: float = _heights[lz * _hw + lx]
					var h10: float = _heights[lz * _hw + rx]
					var h01: float = _heights[rz * _hw + lx]
					var h11: float = _heights[rz * _hw + rx]
					if maxf(maxf(h00, h10), maxf(h01, h11)) < sea_level - 7.0:
						continue
					has_land = true
					var om_idx: int = lz * w_om + lx
					var is_ocean: bool = om_idx >= 0 and om_idx < _ocean_mask.size() and _ocean_mask[om_idx] == 1
					var fx: float = float(lx)
					var fz: float = float(lz)
					var fs: float = float(step)
					var v0 := Vector3(fx, h00, fz)
					var v1 := Vector3(fx + fs, h10, fz)
					var v2 := Vector3(fx, h01, fz + fs)
					var v3 := Vector3(fx + fs, h11, fz + fs)
					var avg1 := (h00 + h01 + h10) / 3.0
					var c1 := _biome_color(avg1, lx, lz, is_ocean)
					st.set_color(c1); st.add_vertex(v0)
					st.set_color(c1); st.add_vertex(v2)
					st.set_color(c1); st.add_vertex(v1)
					var avg2 := (h10 + h01 + h11) / 3.0
					var c2 := _biome_color(avg2, lx, lz, is_ocean)
					st.set_color(c2); st.add_vertex(v1)
					st.set_color(c2); st.add_vertex(v2)
					st.set_color(c2); st.add_vertex(v3)
			if not has_land:
				continue
			st.generate_normals()
			var mi := MeshInstance3D.new()
			mi.name = "Terrain_%d_%d" % [chunk_x, chunk_z]
			mi.mesh = st.commit()
			if mi.mesh.get_surface_count() == 0:
				mi.free()
				continue
			mi.mesh.surface_set_material(0, mat)
			var cx_f: float = float(start_x + end_x) * 0.5
			var cz_f: float = float(start_z + end_z) * 0.5
			var pcx: float = _island_gen.islands[0].center.x * float(gs)
			var pcz: float = _island_gen.islands[0].center.y * float(gs)
			var cd: float = Vector2(cx_f - pcx, cz_f - pcz).length()
			pending.append([mi, cd])
	for entry in pending:
		_terrain_node.add_child(entry[0])
		if entry[1] < 350.0:
			entry[0].create_trimesh_collision()





func _biome_color(h: float, x: int, z: int, is_ocean: bool = true) -> Color:
	var gs: int = grid_size
	var slope := 0.0
	if x > 0 and x < gs and z > 0 and z < gs:
		var dh_x: float = _heights[z * _hw + x + 1] - _heights[z * _hw + x - 1]
		var dh_z: float = _heights[(z + 1) * _hw + x] - _heights[(z - 1) * _hw + x]
		slope = sqrt(dh_x * dh_x + dh_z * dh_z) / (2.0 * cell_size)

	# ═══ 1. BAJO EL AGUA ═══
	if h < sea_level:
		var depth: float = sea_level - h
		# Si está etiquetado como océano o físicamente al lado del agua de mar, es playa
		if is_ocean or get_ocean_dist(x, z) <= 2:
			const WET_SAND    := Color(0.58, 0.50, 0.32)   # arena húmeda dorada
			const CORAL_LIGHT := Color(0.78, 0.52, 0.38)   # coral naranja claro
			const CORAL_ROCK  := Color(0.55, 0.40, 0.30)   # coral oscuro
			const REEF_TEAL   := Color(0.18, 0.42, 0.38)   # arrecife verdoso
			const REEF_DARK   := Color(0.12, 0.28, 0.24)   # arrecife profundo
			const ABYSS       := Color(0.06, 0.14, 0.24)   # abismo azul

			if depth < 0.5:
				# Orilla: arena mojada con tono dorado
				return BIOME_SAND.lerp(WET_SAND, clampf(depth / 0.5, 0.0, 1.0))
			elif depth < 1.5:
				# Laguna poco profunda: arena → coral naranja
				return WET_SAND.lerp(CORAL_LIGHT, clampf((depth - 0.5) / 1.0, 0.0, 1.0))
			elif depth < 3.0:
				# Zona de coral: naranja → marrón rojizo
				return CORAL_LIGHT.lerp(CORAL_ROCK, clampf((depth - 1.5) / 1.5, 0.0, 1.0))
			elif depth < 5.0:
				# Arrecife: marrón → verde azulado
				return CORAL_ROCK.lerp(REEF_TEAL, clampf((depth - 3.0) / 2.0, 0.0, 1.0))
			elif depth < 8.0:
				# Arrecife profundo
				return REEF_TEAL.lerp(REEF_DARK, clampf((depth - 5.0) / 3.0, 0.0, 1.0))
			else:
				# Abismo
				return REEF_DARK.lerp(ABYSS, clampf((depth - 8.0) / 6.0, 0.0, 1.0))
		else:
			const LAKE_BED  := Color(0.28, 0.26, 0.18)
			const LAKE_DEEP := Color(0.18, 0.20, 0.14)
			if depth < 0.5:
				return BIOME_GRASS_DARK.lerp(LAKE_BED, clampf(depth / 0.5, 0.0, 1.0))
			else:
				return LAKE_BED.lerp(LAKE_DEEP, clampf((depth - 0.5) / 2.5, 0.0, 1.0))

	# ═══ 2. SOBRE EL AGUA ═══
	var h_norm := clampf(h / (max_height * relief_scale), 0.0, 1.0)
	var biome: Color

	if h_norm > 0.55:
		biome = BIOME_ROCK.lerp(BIOME_SNOW, clampf((h_norm - 0.55) / 0.18, 0.0, 1.0))
	elif slope > 1.5:
		biome = BIOME_ROCK_DARK.lerp(BIOME_ROCK, clampf(h_norm, 0.0, 1.0))
	elif h_norm > 0.40:
		biome = BIOME_GRASS_DARK.lerp(BIOME_ROCK, clampf((h_norm - 0.40) / 0.15, 0.0, 1.0))
	elif h_norm > 0.28:
		biome = BIOME_GRASS_DARK.lerp(BIOME_FOREST, clampf((h_norm - 0.28) / 0.12, 0.0, 1.0))
	else:
		var gv := _detail_noise.get_noise_2d(float(x) * 2.0, float(z) * 2.0) * 0.12
		biome = BIOME_GRASS.lerp(BIOME_GRASS_DARK, clampf(h_norm * 2.5 + gv, 0.0, 1.0))

	# ── Transición arena ──────────────────────────────────────────────────
	var w_im: int = gs + 1
	var im_idx: int = z * w_im + x
	var mask_val: float = 1.0
	if im_idx >= 0 and im_idx < _island_masks.size():
		mask_val = _island_masks[im_idx]

	# Usar ocean_dist para suavizar el borde de sierra
	var od: int = get_ocean_dist(x, z)          # 0=orilla, 255=lejos

	# Jitter con dos frecuencias distintas para romper el patrón de cuadrícula
	var jitter_a: float = _detail_noise.get_noise_2d(float(x) * 1.1, float(z) * 1.1) * 0.08
	var jitter_b: float = _base_noise.get_noise_2d(float(x) * 0.4, float(z) * 0.4) * 0.05
	var jitter: float = jitter_a + jitter_b

	# Suavizando od_t con jitter para eliminar la vista de "sierra discreta" de los enteros
	var od_t: float = clampf((float(od) / 35.0) + (jitter * 0.8), 0.0, 1.0)

	# Combinar mask y ocean_dist: tomar el MÁS RESTRICTIVO (más cercano a playa)
	# mask_t: 0=playa, 1=interior  |  od_t: 0=orilla, 1=lejos
	var mask_t: float = clampf(mask_val + jitter, 0.0, 1.0)
	var sand_t: float = minf(mask_t, od_t)   # el mínimo fuerza arena donde cualquiera de los dos lo pide

	# Curva suave doble
	sand_t = sand_t * sand_t * (3.0 - 2.0 * sand_t)
	sand_t = sand_t * sand_t * (3.0 - 2.0 * sand_t)

	return BIOME_SAND.lerp(biome, sand_t)

func _get_ground_color(x: float, z: float) -> Color:
	var gx: int = clampi(int(x), 0, grid_size)
	var gz: int = clampi(int(z), 0, grid_size)
	var h: float = get_cell_height(gx, gz)
	return _biome_color(h, gx, gz)

var _ocean_mask: PackedByteArray
var _ocean_dist: PackedByteArray # Distancia en celdas al borde del océano (255 = lejos)
var _shore_dist: PackedFloat32Array # Distancia desde costa hacia océano (pre-computada)
var _lake_cells: Dictionary = {} # Pre-calculadas en _classify_water

func get_ocean_dist(x: int, z: int) -> int:
	var w: int = grid_size + 1
	var idx: int = z * w + x
	if idx < 0 or idx >= _ocean_dist.size(): return 255
	if _ocean_mask[idx] == 1: return 0 # FIX: Las celdas de océano tienen distancia 0
	return _ocean_dist[idx]

func _classify_water() -> void:
	var gs: int = grid_size
	var w: int = gs + 1
	var total: int = w * w
	_ocean_mask = PackedByteArray()
	_ocean_mask.resize(total)
	_ocean_mask.fill(0)

	# Cola rápida con PackedInt32Array + índice de lectura
	var queue := PackedInt32Array()
	queue.resize(total) # Pre-alocar tamaño máximo
	var q_write: int = 0
	var q_read: int = 0

	# Semillas: bordes del mapa que están bajo el agua
	for i in range(w):
		if _heights[i] < sea_level:
			_ocean_mask[i] = 1; queue[q_write] = i; q_write += 1
		var bot: int = gs * w + i
		if _heights[gs * _hw + i] < sea_level and _ocean_mask[bot] == 0:
			_ocean_mask[bot] = 1; queue[q_write] = bot; q_write += 1
		var left: int = i * w
		if _heights[i * _hw] < sea_level and _ocean_mask[left] == 0:
			_ocean_mask[left] = 1; queue[q_write] = left; q_write += 1
		var right: int = i * w + gs
		if _heights[i * _hw + gs] < sea_level and _ocean_mask[right] == 0:
			_ocean_mask[right] = 1; queue[q_write] = right; q_write += 1

	# Flood-fill optimizado: sin crear arrays temporales
	while q_read < q_write:
		var idx: int = queue[q_read]; q_read += 1
		@warning_ignore("integer_division")
		var cz: int = idx / w
		var cx: int = idx % w

		# Vecino derecho
		if cx < gs:
			var ni: int = idx + 1
			if _ocean_mask[ni] == 0 and _heights[cz * _hw + cx + 1] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino izquierdo
		if cx > 0:
			var ni: int = idx - 1
			if _ocean_mask[ni] == 0 and _heights[cz * _hw + cx - 1] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino abajo
		if cz < gs:
			var ni: int = idx + w
			if _ocean_mask[ni] == 0 and _heights[(cz + 1) * _hw + cx] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino arriba
		if cz > 0:
			var ni: int = idx - w
			if _ocean_mask[ni] == 0 and _heights[(cz - 1) * _hw + cx] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1

	# Pre-calcular celdas de lago — solo cerca de islas (evita recorrer 1M celdas)
	_lake_cells.clear()
	var raw_lake_cells: Dictionary = {}
	for island in _island_gen.islands:
		var icx: int = int(island.center.x * float(gs))
		var icz: int = int(island.center.y * float(gs))
		var r: int = 250
		var lx0: int = maxi(0, icx - r)
		var lx1: int = mini(gs - 1, icx + r)
		var lz0: int = maxi(0, icz - r)
		var lz1: int = mini(gs - 1, icz + r)
		for lz in range(lz0, lz1):
			for lx in range(lx0, lx1):
				var is_lake: bool = false
				if _heights[lz * _hw + lx] < sea_level and _ocean_mask[lz * w + lx] == 0: is_lake = true
				elif _heights[lz * _hw + lx + 1] < sea_level and _ocean_mask[lz * w + lx + 1] == 0: is_lake = true
				elif _heights[(lz + 1) * _hw + lx] < sea_level and _ocean_mask[(lz + 1) * w + lx] == 0: is_lake = true
				elif _heights[(lz + 1) * _hw + lx + 1] < sea_level and _ocean_mask[(lz + 1) * w + lx + 1] == 0: is_lake = true
				if is_lake:
					raw_lake_cells[Vector2i(lx, lz)] = true

	# Filtrar micro-lagos: eliminar clusters de < MIN_LAKE_SIZE celdas
	const MIN_LAKE_SIZE: int = 60
	var visited: Dictionary = {}
	for cell in raw_lake_cells:
		if visited.has(cell): continue
		# Flood-fill para encontrar el cluster completo
		var cluster: Array[Vector2i] = []
		var ff_queue: Array[Vector2i] = [cell]
		while not ff_queue.is_empty():
			var c: Vector2i = ff_queue.pop_back()
			if visited.has(c): continue
			if not raw_lake_cells.has(c): continue
			visited[c] = true
			cluster.append(c)
			ff_queue.append(Vector2i(c.x + 1, c.y))
			ff_queue.append(Vector2i(c.x - 1, c.y))
			ff_queue.append(Vector2i(c.x, c.y + 1))
			ff_queue.append(Vector2i(c.x, c.y - 1))
		# Solo mantener lagos grandes
		if cluster.size() >= MIN_LAKE_SIZE:
			for lc in cluster:
				_lake_cells[lc] = true

	# Elevar terreno en micro-lagos eliminados para que no queden hoyos visibles
	for cell in raw_lake_cells:
		if not _lake_cells.has(cell):
			var cx: int = cell.x
			var cz: int = cell.y
			var cidx: int = cz * _hw + cx
			if cidx >= 0 and cidx < _heights.size():
				if _heights[cidx] < sea_level:
					_heights[cidx] = sea_level + 0.1

	# ═══ Pre-calcular distancia al borde oceánico (BFS) ═══
	# Técnica estándar (Valheim, etc): distancia al océano determina la franja de arena.
	const BEACH_MAX_DIST: int = 60 # Rango amplio para cubrir toda la costa
	_ocean_dist = PackedByteArray()
	_ocean_dist.resize(total)
	_ocean_dist.fill(255)
	var bdist_q := PackedInt32Array()
	bdist_q.resize(total)
	var bd_w: int = 0
	var bd_r: int = 0
	# Semillas: celdas de TIERRA adyacentes al océano (dist=0)
	for idx in range(total):
		if _ocean_mask[idx] == 1: continue # Solo celdas de tierra
		@warning_ignore("integer_division")
		var bz: int = idx / w
		var bx: int = idx % w
		var near_ocean := false
		if bx < gs and _ocean_mask[idx + 1] == 1: near_ocean = true
		elif bx > 0 and _ocean_mask[idx - 1] == 1: near_ocean = true
		elif bz < gs and _ocean_mask[idx + w] == 1: near_ocean = true
		elif bz > 0 and _ocean_mask[idx - w] == 1: near_ocean = true
		if near_ocean:
			_ocean_dist[idx] = 0
			bdist_q[bd_w] = idx; bd_w += 1
	# BFS expandir (solo por tierra)
	while bd_r < bd_w:
		var bi: int = bdist_q[bd_r]; bd_r += 1
		var bd: int = _ocean_dist[bi]
		if bd >= BEACH_MAX_DIST: continue
		@warning_ignore("integer_division")
		var bz2: int = bi / w
		var bx2: int = bi % w
		if bx2 < gs:
			var ni: int = bi + 1
			if _ocean_dist[ni] == 255 and _ocean_mask[ni] == 0:
				_ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1
		if bx2 > 0:
			var ni: int = bi - 1
			if _ocean_dist[ni] == 255 and _ocean_mask[ni] == 0:
				_ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1
		if bz2 < gs:
			var ni: int = bi + w
			if _ocean_dist[ni] == 255 and _ocean_mask[ni] == 0:
				_ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1
		if bz2 > 0:
			var ni: int = bi - w
			if _ocean_dist[ni] == 255 and _ocean_mask[ni] == 0:
				_ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1

	# ═══ Pre-calcular shore_dist: BFS desde costa HACIA océano ═══
	# Reutiliza ocean_mask ya calculada. El resultado se usa en coast gradient texture.
	_shore_dist = PackedFloat32Array()
	_shore_dist.resize(total)
	_shore_dist.fill(9999.0)
	var sq := PackedInt32Array()
	sq.resize(total)
	var sq_w: int = 0
	var sq_r: int = 0
	# Semillas: celdas de OCÉANO adyacentes a TIERRA
	for idx in range(total):
		if _ocean_mask[idx] != 1: continue
		@warning_ignore("integer_division")
		var sz2: int = idx / w
		var sx2: int = idx % w
		var near_land := false
		if sx2 < gs and _ocean_mask[idx + 1] == 0: near_land = true
		elif sx2 > 0 and _ocean_mask[idx - 1] == 0: near_land = true
		elif sz2 < gs and _ocean_mask[idx + w] == 0: near_land = true
		elif sz2 > 0 and _ocean_mask[idx - w] == 0: near_land = true
		if near_land:
			_shore_dist[idx] = 0.0
			sq[sq_w] = idx; sq_w += 1
	const MAX_SHORE_DIST: int = 120
	while sq_r < sq_w:
		var si: int = sq[sq_r]; sq_r += 1
		var sd: float = _shore_dist[si]
		if sd >= float(MAX_SHORE_DIST): continue
		@warning_ignore("integer_division")
		var sz3: int = si / w
		var sx3: int = si % w
		if sx3 < gs:
			var ni: int = si + 1
			if _shore_dist[ni] > 9000.0 and _ocean_mask[ni] == 1:
				_shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
		if sx3 > 0:
			var ni: int = si - 1
			if _shore_dist[ni] > 9000.0 and _ocean_mask[ni] == 1:
				_shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
		if sz3 < gs:
			var ni: int = si + w
			if _shore_dist[ni] > 9000.0 and _ocean_mask[ni] == 1:
				_shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
		if sz3 > 0:
			var ni: int = si - w
			if _shore_dist[ni] > 9000.0 and _ocean_mask[ni] == 1:
				_shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1

func _is_ocean_v(x: int, z: int) -> bool:
	var w: int = grid_size + 1
	if x < 0 or x >= w or z < 0 or z >= w: return true
	var idx: int = z * w + x
	if idx < 0 or idx >= _ocean_mask.size(): return true
	return _ocean_mask[idx] == 1

func is_lake_at(wx: float, wz: float) -> bool:
	var gx: int = clampi(int(wx / cell_size), 0, grid_size)
	var gz: int = clampi(int(wz / cell_size), 0, grid_size)
	var lidx: int = gz * _hw + gx
	if lidx < 0 or lidx >= _heights.size(): return false
	return _heights[lidx] < sea_level and not _is_ocean_v(gx, gz)

func _build_lake() -> void:
	var gs: int = grid_size
	var y: float = sea_level + 0.12

	var lake_cells: Dictionary = _lake_cells
	if lake_cells.is_empty():
		return

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var up := Vector3.UP
	var inv_gs: float = 1.0 / float(gs)

	# Pre-allocate estimated size
	var cell_count: int = lake_cells.size()
	vertices.resize(cell_count * 4)
	normals.resize(cell_count * 4)
	uvs.resize(cell_count * 4)
	indices.resize(cell_count * 6)
	var vi: int = 0
	var ii: int = 0

	for cell_key in lake_cells:
		var fx: float = float(cell_key.x)
		var fz: float = float(cell_key.y)
		vertices[vi] = Vector3(fx, y, fz)
		vertices[vi + 1] = Vector3(fx + 1.0, y, fz)
		vertices[vi + 2] = Vector3(fx, y, fz + 1.0)
		vertices[vi + 3] = Vector3(fx + 1.0, y, fz + 1.0)
		normals[vi] = up; normals[vi + 1] = up; normals[vi + 2] = up; normals[vi + 3] = up
		uvs[vi] = Vector2(fx * inv_gs, fz * inv_gs)
		uvs[vi + 1] = Vector2((fx + 1.0) * inv_gs, fz * inv_gs)
		uvs[vi + 2] = Vector2(fx * inv_gs, (fz + 1.0) * inv_gs)
		uvs[vi + 3] = Vector2((fx + 1.0) * inv_gs, (fz + 1.0) * inv_gs)
		indices[ii] = vi; indices[ii + 1] = vi + 2; indices[ii + 2] = vi + 1
		indices[ii + 3] = vi + 1; indices[ii + 4] = vi + 2; indices[ii + 5] = vi + 3
		vi += 4
		ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.name = "LakeWater"
	mi.mesh = arr_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("lake_water")
	if ResourceLoader.exists("res://assets/shaders/lake_water.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/lake_water.gdshader")
		arr_mesh.surface_set_material(0, mat)
	_water_node.add_child(mi)


func _generate_island_mask_texture() -> ImageTexture:
	"""Genera una textura con el island_mask para el shader del océano.
	R = island_mask (0.0 = océano puro, >0 = isla interior incluyendo lagos).
	Esto es lo que impide que el océano se renderice sobre tierra Y lagos."""
	var gs: int = grid_size
	var w: int = gs + 1
	# Resolución: 1 pixel cada 2 celdas para buena precisión en la costa
	var hm_res: int = gs / 4
	var img := Image.create(hm_res, hm_res, false, Image.FORMAT_RF)
	
	for hz in range(hm_res):
		for hx in range(hm_res):
			var src_x: int = clampi(hx * 4, 0, gs)
			var src_z: int = clampi(hz * 4, 0, gs)
			var idx: int = src_z * w + src_x
			var mask_val: float = 0.0
			if idx >= 0 and idx < _island_masks.size():
				mask_val = _island_masks[idx]
			img.set_pixel(hx, hz, Color(mask_val, 0.0, 0.0, 1.0))
	
	var tex := ImageTexture.create_from_image(img)

	return tex

func _generate_coast_gradient_texture() -> ImageTexture:
	"""Genera textura con dirección hacia costa usando _shore_dist pre-computada."""
	var gs: int = grid_size
	var w: int = gs + 1
	const MAX_COAST_DIST: int = 120

	@warning_ignore("integer_division")
	var hm_res: int = gs / 4
	var img := Image.create(hm_res, hm_res, false, Image.FORMAT_RGBA8)

	for hz in range(hm_res):
		for hx in range(hm_res):
			var src_x: int = clampi(hx * 4, 1, gs - 1)
			var src_z: int = clampi(hz * 4, 1, gs - 1)
			var idx: int = src_z * w + src_x
			var dist_here: float = _shore_dist[idx]

			if dist_here > 9000.0:
				img.set_pixel(hx, hz, Color(0.5, 0.5, 1.0, 1.0))
				continue

			# Gradiente por diferencias centrales
			var dr: float = _shore_dist[idx + 1]
			var dl: float = _shore_dist[idx - 1]
			var dd: float = _shore_dist[idx + w]
			var du: float = _shore_dist[idx - w]
			if dr > 9000.0: dr = dist_here
			if dl > 9000.0: dl = dist_here
			if dd > 9000.0: dd = dist_here
			if du > 9000.0: du = dist_here

			var gx: float = dr - dl
			var gz: float = dd - du
			var glen: float = sqrt(gx * gx + gz * gz)
			if glen > 0.001:
				gx /= glen
				gz /= glen
			else:
				gx = 0.0
				gz = 0.0

			# Negar: gradiente apunta LEJOS de costa, queremos HACIA costa
			var r_val: float = -gx * 0.5 + 0.5
			var g_val: float = -gz * 0.5 + 0.5
			var b_val: float = clampf(dist_here / float(MAX_COAST_DIST), 0.0, 1.0)
			img.set_pixel(hx, hz, Color(r_val, g_val, b_val, 1.0))

	var tex := ImageTexture.create_from_image(img)

	return tex

func _build_ocean() -> void:
	var gs: int = grid_size
	var margin: float = 300.0
	var size: float   = float(gs) + margin * 2.0

	# Use PlaneMesh instead of SurfaceTool — instant flat plane with subdivisions
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 80
	plane.subdivide_depth = 80

	# Generate shader textures
	var mask_tex := _generate_island_mask_texture()
	var coast_tex := _generate_coast_gradient_texture()

	# Ensure global shader params exist (guard against WeatherSystem double-add)
	if not RenderingServer.global_shader_parameter_get("global_wind_dir"):
		RenderingServer.global_shader_parameter_add(
			"global_wind_dir", RenderingServer.GLOBAL_VAR_TYPE_VEC3,
			Vector3(0.8, 0.0, 0.6))
	if not RenderingServer.global_shader_parameter_get("global_wind_strength"):
		RenderingServer.global_shader_parameter_add(
			"global_wind_strength", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.12)

	var mi := MeshInstance3D.new()
	mi.name = "OceanWater"
	mi.mesh = plane
	mi.position = Vector3(float(gs) * 0.5, sea_level + 0.05, float(gs) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("ocean_water")

	var mat := ShaderMaterial.new()
	var ocean_shader = load("res://assets/shaders/ocean.gdshader")
	if ocean_shader:
		mat.shader = ocean_shader
	else:
		push_error("[🪸 ERROR] Océano no cargó el archivo gdshader")

	mat.set_shader_parameter("island_mask_tex", mask_tex)
	mat.set_shader_parameter("coast_gradient_tex", coast_tex)
	mat.set_shader_parameter("mask_world_origin", Vector2(0.0, 0.0))
	mat.set_shader_parameter("mask_world_size", Vector2(float(gs), float(gs)))

	mi.material_override = mat
	_water_node.add_child(mi)



func _detect_flat_cells() -> void:
	_flat_cells.clear()
	var gs: int = grid_size
	var flat_threshold := 1.2
	var min_h := sea_level + 0.3

	# Solo buscar celdas planas cerca de islas (radio 250 celdas)
	for island in _island_gen.islands:
		var cx: int = int(island.center.x * float(gs))
		var cz: int = int(island.center.y * float(gs))
		var r: int = 250
		var x0: int = maxi(0, cx - r)
		var x1: int = mini(gs - 1, cx + r)
		var z0: int = maxi(0, cz - r)
		var z1: int = mini(gs - 1, cz + r)
		for z in range(z0, z1):
			for x in range(x0, x1):
				var h00: float = _heights[z * _hw + x]
				var h10: float = _heights[z * _hw + x + 1]
				var h01: float = _heights[(z + 1) * _hw + x]
				var h11: float = _heights[(z + 1) * _hw + x + 1]
				var min_corner := minf(minf(h00, h10), minf(h01, h11))
				var max_corner := maxf(maxf(h00, h10), maxf(h01, h11))
				if min_corner > min_h and (max_corner - min_corner) < flat_threshold:
					_flat_cells.append(Vector2i(x, z))

func _find_valid_camp_position() -> void:
	var default_center := Vector3(world_size, 0, world_size)
	if _center.distance_to(default_center) > 1.0:
		return

	var gs: int = grid_size
	var origin_x: float = _island_gen.islands[0].center.x * float(gs)
	var origin_z: float = _island_gen.islands[0].center.y * float(gs)
	var search_half: float = 120.0

	# RNG propio — garantiza el mismo campamento con el mismo seed
	var rng := RandomNumberGenerator.new()
	rng.seed = _actual_seed + 314159

	var best_pos := Vector3(origin_x, 0, origin_z)
	var best_score: float = -1.0

	for _attempt in range(200):
		var cx_w: float = origin_x + rng.randf_range(-search_half, search_half)
		var cz_w: float = origin_z + rng.randf_range(-search_half, search_half)
		cx_w = clampf(cx_w, 5.0, float(gs) - 5.0)
		cz_w = clampf(cz_w, 5.0, float(gs) - 5.0)
		var h: float = get_height(cx_w, cz_w)
		# Solo zonas bajas — NO montañas ni playas
		if h < sea_level + 1.0 or h > max_height * 0.25:
			continue

		# Verificar planitud — rechazar laderas
		var max_slope: float = 0.0
		var h_center: float = h
		for ang_step in range(8):
			var ang: float = ang_step * TAU / 8.0
			for r in [5.0, 10.0, 15.0]:
				var px: float = cx_w + cos(ang) * r
				var pz: float = cz_w + sin(ang) * r
				var h_sample: float = get_height(px, pz)
				var slope: float = absf(h_sample - h_center) / r
				max_slope = maxf(max_slope, slope)
		# Rechazar si la pendiente es > 8% (terreno irregular)
		if max_slope > 0.08:
			continue

		var too_close: bool = false
		for check_r in range(3, 30, 3):
			for ang_step in range(8):
				var ang: float = ang_step * TAU / 8.0
				var px: float = cx_w + cos(ang) * check_r
				var pz: float = cz_w + sin(ang) * check_r
				if get_height(px, pz) < sea_level:
					if check_r < 25:
						too_close = true
						break
			if too_close:
				break

		if too_close:
			continue

		var dist_center: float = Vector2(cx_w, cz_w).distance_to(Vector2(origin_x, origin_z))
		# Score: priorizar zonas PLANAS y BAJAS, cerca del centro
		var flatness_bonus: float = 1.0 - max_slope * 10.0 # más plano = mejor
		var score: float = flatness_bonus + (1.0 - h / max_height) * 0.5 - dist_center / float(gs) * 0.3
		if score > best_score:
			best_score = score
			best_pos = Vector3(cx_w, 0, cz_w)

	_center = best_pos

func _place_berry_bushes() -> void:
	berry_patches.clear()
	var gs: int = grid_size
	var bush_scene: PackedScene = null
	if ResourceLoader.exists("res://assets/kenney/plant_bushDetailed.glb"):
		bush_scene = load("res://assets/kenney/plant_bushDetailed.glb")
	elif ResourceLoader.exists("res://assets/kenney/plant_bush.glb"):
		bush_scene = load("res://assets/kenney/plant_bush.glb")

	# RNG propio — siempre el mismo resultado con el mismo master_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = _actual_seed + 888001

	var target_patches: int = 2
	var origin_x: float = _island_gen.islands[0].center.x * float(gs)
	var origin_z: float = _island_gen.islands[0].center.y * float(gs)
	var search_range: float = 160.0
	
	for _p in range(target_patches):
		for _a in range(60):
			var bx: float = rng.randf_range(origin_x - search_range, origin_x + search_range)
			var bz: float = rng.randf_range(origin_z - search_range, origin_z + search_range)
			bx = clampf(bx, 5.0, float(gs) - 5.0)
			bz = clampf(bz, 5.0, float(gs) - 5.0)
			var h: float = get_height(bx, bz)
			if h < sea_level + 1.5 or h > max_height * 0.35:
				continue

			var dist_camp: float = Vector2(bx, bz).distance_to(Vector2(_center.x, _center.z))
			if dist_camp < 20.0 or dist_camp > search_range:
				continue

			var ok: bool = true
			for other in berry_patches:
				if Vector2(bx, bz).distance_to(Vector2(other.center.x, other.center.z)) < 35.0:
					ok = false
					break
			if not ok:
				continue

			var bushes: Array = []
			if bush_scene:
				for _b in range(rng.randi_range(3, 6)):
					var bush: Node3D = bush_scene.instantiate()
					var ox: float = rng.randf_range(-3.0, 3.0)
					var oz: float = rng.randf_range(-3.0, 3.0)
					var bh: float = get_height(bx + ox, bz + oz)
					bush.position = Vector3(bx + ox, bh, bz + oz)
					bush.rotation.y = rng.randf() * TAU
					bush.scale = Vector3.ONE * rng.randf_range(0.8, 1.3)
					_forest_node.add_child(bush)
					bushes.append(bush)

			berry_patches.append({
				"center": Vector3(bx, h, bz),
				"bushes": bushes,
				"berries": rng.randi_range(80, 150)
			})
			break

func _generate_minimap_image() -> void:
	_map_helper.generate_minimap_image()

func get_minimap_texture() -> ImageTexture:
	return _minimap_texture

func get_fog_texture() -> ImageTexture:
	return _fog_texture

func reveal_at(world_x: float, world_z: float, radius: int = FOG_REVEAL_RADIUS) -> void:
	_map_helper.reveal_at(world_x, world_z, radius)

func get_height(x: float, z: float) -> float:
	if _heights.is_empty():
		return 0.0
	var gs: int = grid_size
	var fx := clampf(x, 0.0, float(gs))
	var fz := clampf(z, 0.0, float(gs))
	var gx: int = int(fx)
	var gz: int = int(fz)
	gx = clampi(gx, 0, gs - 1)
	gz = clampi(gz, 0, gs - 1)
	var tx: float = fx - float(gx)
	var tz: float = fz - float(gz)
	var h00: float = _heights[gz * _hw + gx]
	var h10: float = _heights[gz * _hw + gx + 1]
	var h01: float = _heights[(gz + 1) * _hw + gx]
	var h11: float = _heights[(gz + 1) * _hw + gx + 1]
	var h0: float = h00 + (h10 - h00) * tx
	var h1: float = h01 + (h11 - h01) * tx
	return h0 + (h1 - h0) * tz

func get_height_cached(x: float, z: float) -> float:
	return get_height(x, z)

func get_cell_height(cx: int, cz: int) -> float:
	if _heights.is_empty():
		return 0.0
	cx = clampi(cx, 0, grid_size)
	cz = clampi(cz, 0, grid_size)
	return _heights[cz * _hw + cx]

func is_water_at(x: float, z: float) -> bool:
	return get_height(x, z) < sea_level

func is_freshwater_at(x: float, z: float) -> bool:
	"""Retorna true solo para agua dulce (lagos/ríos), NO océano."""
	return is_lake_at(x, z)

func _is_water(x: float, z: float) -> bool:
	return is_water_at(x, z)

func get_center() -> Vector3:
	return _center

func is_buildable(world_pos: Vector3) -> bool:
	var x: float = world_pos.x
	var z: float = world_pos.z
	var gs: float = float(grid_size)
	if x < 3 or x > gs - 3 or z < 3 or z > gs - 3:
		return false
	if is_water_at(x, z):
		return false
	if get_height(x, z) > max_height * 0.35:
		return false
	return true

func get_biome_at(_world_pos: Vector3) -> String:
	var h: float = get_height(_world_pos.x, _world_pos.z)
	var h_norm := clampf(h / (max_height * relief_scale), 0.0, 1.0)
	if h_norm > 0.40:
		return "highlands"
	if h_norm > 0.28:
		return "forest"
	return "meadow"

func get_nearest_water(pos: Vector3) -> Vector3:
	"""Busca el agua dulce (lago) mas cercana. NO retorna oceano.
	Usa dos pasadas: primero un barrido amplio (120m) y luego uno fino (50m)."""
	var best_water: Vector3 = pos
	var best_dist: float = INF
	
	# Pasada 1: barrido amplio (120m, paso 10)
	for dx in range(-120, 121, 10):
		for dz in range(-120, 121, 10):
			var tx: float = pos.x + dx
			var tz: float = pos.z + dz
			if is_freshwater_at(tx, tz):
				var d: float = pos.distance_to(Vector3(tx, 0.0, tz))
				if d < best_dist:
					best_dist = d
					best_water = Vector3(tx, 0.0, tz)
	
	# Pasada 2: refinamiento fino alrededor del mejor candidato (si encontro algo)
	if best_dist < INF:
		var ref := best_water
		for dx in range(-10, 11, 2):
			for dz in range(-10, 11, 2):
				var tx: float = ref.x + dx
				var tz: float = ref.z + dz
				if is_freshwater_at(tx, tz):
					var d: float = pos.distance_to(Vector3(tx, 0.0, tz))
					if d < best_dist:
						best_dist = d
						best_water = Vector3(tx, 0.0, tz)
	
	# Buscar orilla (punto seco mas cercano al agua)
	if best_dist < INF:
		for offset in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
			var shore: Vector3 = best_water + offset
			if not is_freshwater_at(shore.x, shore.z):
				shore.y = get_height(shore.x, shore.z)
				return shore
	
	return pos

func get_berry_patches() -> Array[Dictionary]:
	return berry_patches

func get_deer_zones() -> Array[Dictionary]:
	return deer_zones

func get_mineral_deposits() -> Array[Dictionary]:
	return mineral_deposits

const BANDIT_CAMP_SCRIPT = preload("res://scripts/enemies/BanditCamp3D.gd")

func _spawn_bandit_camps() -> void:
	"""Instancia un BanditCamp3D en el centro de cada cayo generado."""
	if not _island_gen or _island_gen.cay_islands.is_empty():
		return

	var gs: int = grid_size
	var spawned: int = 0

	for cay in _island_gen.cay_islands:
		var wx: float = cay.center.x * float(gs)
		var wz: float = cay.center.y * float(gs)

		# Radio de sampling proporcional al tamaño real del cayo
		# (hasta 25m): cubre cayos grandes cuyo centro cae en agua.
		var cay_r_world: float = cay.get("radius", 0.15) * float(gs)
		var sample_r: float = clampf(cay_r_world * 0.35, 8.0, 25.0)
		var step: float = sample_r / 2.0 # 5 pasos por eje → grid 5×5 = 25 muestras

		var best_h: float = -999.0
		var best_x: float = wx
		var best_z: float = wz
		var dz_val: float = - sample_r
		while dz_val <= sample_r + 0.01:
			var dx_val: float = - sample_r
			while dx_val <= sample_r + 0.01:
				var sh: float = get_height(wx + dx_val, wz + dz_val)
				if sh > best_h:
					best_h = sh
					best_x = wx + dx_val
					best_z = wz + dz_val
				dx_val += step
			dz_val += step

		# Solo spawnear si hay terreno real (no océano)
		if best_h < sea_level + 0.2:
	
			continue

		var camp := Node3D.new()
		camp.set_script(BANDIT_CAMP_SCRIPT)
		camp.set("cay_id", cay.get("id", spawned))
		camp.set("aggression", cay.get("aggression", 0.6))
		camp.name = "BanditCamp_%d" % cay.get("id", spawned)
		# Asignar position ANTES de add_child → _ready() recibe posición correcta
		camp.position = Vector3(best_x, best_h, best_z)
		add_child(camp)

		spawned += 1



func _place_deer_zones() -> void:
	"""Genera puntos de spawn de ciervos en zonas boscosas/pradera de cada isla."""
	deer_zones.clear()
	var gs: int = grid_size
	var zones_per_island: int = 1

	# RNG propio — mismo resultado siempre con el mismo master_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = _actual_seed + 777777

	for island in _island_gen.islands:
		var origin_x: float = island.center.x * float(gs)
		var origin_z: float = island.center.y * float(gs)
		var search_range: float = 140.0

		for _z in range(zones_per_island):
			for _a in range(80):
				var dx: float = rng.randf_range(origin_x - search_range, origin_x + search_range)
				var dz: float = rng.randf_range(origin_z - search_range, origin_z + search_range)
				dx = clampf(dx, 5.0, float(gs) - 5.0)
				dz = clampf(dz, 5.0, float(gs) - 5.0)
				var h: float = get_height(dx, dz)

				# Solo en tierra firme, no muy alta
				if h < sea_level + 2.0 or h > max_height * 0.30:
					continue

				# Lejos del campamento (>40u) pero no demasiado lejos
				var dist_camp: float = Vector2(dx, dz).distance_to(Vector2(_center.x, _center.z))
				if dist_camp < 40.0 or dist_camp > search_range:
					continue

				# Lejos de parches de bayas (>25u)
				var too_close_berry: bool = false
				for bp in berry_patches:
					if Vector2(dx, dz).distance_to(Vector2(bp.center.x, bp.center.z)) < 25.0:
						too_close_berry = true
						break
				if too_close_berry:
					continue

				# Lejos de otras zonas de ciervos (>60u)
				var too_close_deer: bool = false
				for dz_existing in deer_zones:
					if Vector2(dx, dz).distance_to(Vector2(dz_existing.center.x, dz_existing.center.z)) < 60.0:
						too_close_deer = true
						break
				if too_close_deer:
					continue

				# Verificar que haya espacio plano (8 puntos alrededor sin agua)
				var valid_area: bool = true
				for check_i in range(8):
					var ang: float = check_i * TAU / 8.0
					var cx: float = dx + cos(ang) * 12.0
					var cz_check: float = dz + sin(ang) * 12.0
					if is_water_at(cx, cz_check):
						valid_area = false
						break
				if not valid_area:
					continue

				# Calidad basada en distancia al campamento
				var quality: int = 1
				if dist_camp > 80.0:
					quality = 3
				elif dist_camp > 55.0:
					quality = 2

				deer_zones.append({
					"center": Vector3(dx, h, dz),
					"quality": quality,
					"island_id": island.get("id", 0),
				})
				break



func _place_mineral_deposits() -> void:
	"""Genera 1 yacimiento de piedra, 1 de hierro y 1 de oro por isla.
	Cada yacimiento tiene rocas visuales procedurales."""
	mineral_deposits.clear()
	var gs: int = grid_size

	# Tipos: 0=stone, 1=iron, 2=gold
	const TYPES: Array[String] = ["stone", "iron", "gold"]
	const TYPE_COLORS: Array[Color] = [
		Color(0.55, 0.55, 0.58), # piedra gris
		Color(0.50, 0.32, 0.22), # hierro marrón-rojizo
		Color(0.82, 0.72, 0.28), # oro dorado
	]
	const TYPE_DIST_MIN: Array[float] = [25.0, 45.0, 70.0] # piedra=cerca, oro=lejos
	const TYPE_DIST_MAX: Array[float] = [80.0, 130.0, 160.0]

	var rng := RandomNumberGenerator.new()
	rng.seed = _actual_seed + 555333

	# Ángulo base aleatorio para distribuir los 3 tipos en sectores de 120°
	# Cada tipo se coloca en un tercio distinto de la isla → siempre lejos entre sí
	var base_angle: float = rng.randf() * TAU

	for island in _island_gen.islands:
		var origin_x: float = island.center.x * float(gs)
		var origin_z: float = island.center.y * float(gs)

		for type_idx in range(TYPES.size()):
			# Sector angular exclusivo: 120° por tipo
			var sector_center: float = base_angle + type_idx * (TAU / 3.0)
			var sector_half: float = TAU / 6.0 # ±60° de margen

			var placed: bool = false
			for _attempt in range(120):
				# Generar posición dentro del sector angular del tipo
				# FIX: usar origin_x/origin_z (centro de la isla) como pivot angular,
				# no _center (campamento del jugador) — diferencia crítica con múltiples islas.
				var angle: float = sector_center + rng.randf_range(-sector_half, sector_half)
				var dist: float = rng.randf_range(TYPE_DIST_MIN[type_idx], TYPE_DIST_MAX[type_idx])
				var dx: float = origin_x + cos(angle) * dist
				var dz: float = origin_z + sin(angle) * dist
				dx = clampf(dx, 5.0, float(gs) - 5.0)
				dz = clampf(dz, 5.0, float(gs) - 5.0)
				var h: float = get_height(dx, dz)

				# Solo en tierra firme, elevación media-alta
				if h < sea_level + 2.0 or h > max_height * 0.55:
					continue

				var dist_camp: float = Vector2(dx, dz).distance_to(
					Vector2(_center.x, _center.z))
				if dist_camp < TYPE_DIST_MIN[type_idx]:
					continue

				# Lejos de otros yacimientos (>60u)
				var too_close: bool = false
				for existing in mineral_deposits:
					if Vector2(dx, dz).distance_to(
						Vector2(existing.center.x, existing.center.z)) < 60.0:
						too_close = true
						break
				if too_close:
					continue

				# Verificar que no haya agua alrededor
				var valid_area: bool = true
				for check_i in range(6):
					var ang: float = check_i * TAU / 6.0
					if is_water_at(dx + cos(ang) * 8.0, dz + sin(ang) * 8.0):
						valid_area = false
						break
				if not valid_area:
					continue

				# Calidad basada en distancia al campamento
				var quality: int = 1
				if dist_camp > 100.0:
					quality = 3
				elif dist_camp > 60.0:
					quality = 2

				# ── Crear rocas visuales procedurales ──
				var rock_nodes: Array = []
				var num_rocks: int = rng.randi_range(3, 6)
				for _r in range(num_rocks):
					var rock := MeshInstance3D.new()
					var mesh := BoxMesh.new()
					var sx: float = rng.randf_range(0.4, 1.2)
					var sy: float = rng.randf_range(0.3, 0.8)
					var sz: float = rng.randf_range(0.4, 1.0)
					mesh.size = Vector3(sx, sy, sz)
					rock.mesh = mesh
					var mat := StandardMaterial3D.new()
					var base_c: Color = TYPE_COLORS[type_idx]
					mat.albedo_color = base_c.darkened(rng.randf_range(-0.1, 0.15))
					mat.roughness = 0.9
					rock.material_override = mat
					rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					var ox: float = rng.randf_range(-3.0, 3.0)
					var oz: float = rng.randf_range(-3.0, 3.0)
					var rh: float = get_height(dx + ox, dz + oz)
					rock.position = Vector3(dx + ox, rh + sy * 0.3, dz + oz)
					rock.rotation.y = rng.randf() * TAU
					rock.rotation.x = rng.randf_range(-0.15, 0.15)
					_forest_node.add_child(rock)
					rock_nodes.append(rock)

				mineral_deposits.append({
					"center": Vector3(dx, h, dz),
					"mineral_type": type_idx, # 0=stone, 1=iron, 2=gold
					"quality": quality,
					"island_id": island.get("id", 0),
					"rocks": rock_nodes,
				})
				placed = true
				break

			if not placed and OS.is_debug_build():
				push_warning("[World] ⚠️ No se pudo colocar yacimiento de %s en isla %d" % [
					TYPES[type_idx], island.get("id", 0)])



func world_to_cell(world_pos: Vector3) -> Vector2i:
	var cx := int(clampf(world_pos.x / cell_size, 0, grid_size - 1))
	var cz := int(clampf(world_pos.z / cell_size, 0, grid_size - 1))
	return Vector2i(cx, cz)

func cell_to_world(cell: Vector2i) -> Vector3:
	var wx := (float(cell.x) + 0.5) * cell_size
	var wz := (float(cell.y) + 0.5) * cell_size
	var wy := get_cell_height(cell.x, cell.y)
	return Vector3(wx, wy, wz)

func _make_container(n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	add_child(node)
	return node

func _pick(arr: Array[PackedScene]) -> PackedScene:
	return arr[randi() % arr.size()]

func _extract_mesh(scene: PackedScene) -> Mesh:
	var tmp: Node = scene.instantiate()
	var mesh: Mesh = _find_first_mesh(tmp)
	tmp.free()
	return mesh

func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh:
		return node.mesh
	for child in node.get_children():
		var m: Mesh = _find_first_mesh(child)
		if m:
			return m
	return null
