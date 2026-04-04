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
var _heights: Array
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

	if OS.is_debug_build():
		print("[World] 🎲 Seed: %d" % master_seed)

	await _emit_progress("Generando islas...", 0.03)
	_island_gen = _IslandGeneratorClass.new()
	_island_gen.generate(master_seed) # usa ISLAND_COUNT (5 islas)

	# ── Generar cayos / micro-islas alrededor del jugador ───────────────
	_island_gen.generate_cays(master_seed)
	_log_cay_distances()

	await _emit_progress("Configurando ruido...", 0.05)
	var _t0 := Time.get_ticks_msec()
	_setup_noise()
	_generate_peaks()
	_generate_river_paths()
	_heights = _generate_heightmap()
	if OS.is_debug_build():
		print("[PERF] 🗺️ Alturas y Ruido: %d ms" % (Time.get_ticks_msec() - _t0))

	await _emit_progress("Buscando campamento...", 0.15)
	var _t1 := Time.get_ticks_msec()
	_find_valid_camp_position()
	if OS.is_debug_build():
		print("[PERF] 🏕️ Campamento: %d ms" % (Time.get_ticks_msec() - _t1))

	_terrain_node = _make_container("Terrain")
	_water_node = _make_container("Water")
	_forest_node = _make_container("Forest")

	await _emit_progress("Construyendo terreno...", 0.25)
	var _t2 := Time.get_ticks_msec()
	await _build_terrain_mesh()
	if OS.is_debug_build():
		print("[PERF] 🧱 Terreno mesh: %d ms" % (Time.get_ticks_msec() - _t2))

	await _emit_progress("Clasificando agua...", 0.48)
	_classify_water()

	await _emit_progress("Construyendo agua...", 0.50)
	var _t3 := Time.get_ticks_msec()
	_build_lake()
	if OS.is_debug_build():
		print("[PERF] 💧 Lagos mesh: %d ms" % (Time.get_ticks_msec() - _t3))

	await _emit_progress("Detectando celdas edificables...", 0.55)
	var _t4 := Time.get_ticks_msec()
	_detect_flat_cells()
	if OS.is_debug_build():
		print("[PERF] 🏗️ Celdas planas: %d ms" % (Time.get_ticks_msec() - _t4))

	await _emit_progress("Plantando bayas...", 0.58)
	var _t5 := Time.get_ticks_msec()
	_place_berry_bushes()
	if OS.is_debug_build():
		print("[PERF] 🫐 Bayas: %d ms" % (Time.get_ticks_msec() - _t5))

	await _emit_progress("Ubicando zonas de ciervos...", 0.62)
	var _t6 := Time.get_ticks_msec()
	_place_deer_zones()
	if OS.is_debug_build():
		print("[PERF] 🦌 Ciervos: %d ms" % (Time.get_ticks_msec() - _t6))

	await _emit_progress("Generando yacimientos minerales...", 0.70)
	var _t6b := Time.get_ticks_msec()
	_place_mineral_deposits()
	if OS.is_debug_build():
		print("[PERF] ⛏️ Yacimientos: %d ms" % (Time.get_ticks_msec() - _t6b))

	await _emit_progress("Generando campamentos bandidos...", 0.76)
	_spawn_bandit_camps()

	await _emit_progress("Generando minimapa...", 0.80)
	var _t7 := Time.get_ticks_msec()
	await _generate_minimap_image()
	if OS.is_debug_build():
		print("[PERF] 🗺️ Minimapa: %d ms" % (Time.get_ticks_msec() - _t7))

	await _emit_progress("¡Mundo listo!", 1.0)

	var _total_ms: int = Time.get_ticks_msec() - _gen_start
	print("═══════════════════════════════════════")
	print("  ⏱️ TOTAL GENERACIÓN: %.1f segundos" % (float(_total_ms) / 1000.0))
	print("═══════════════════════════════════════")

func generate_deferred_flora() -> void:
	"""Stub — la vegetación decorativa se maneja por nodos separados."""
	pass

func _log_cay_distances() -> void:
	"""Log de cayos con distancias reales en coordenadas de mundo (metros)."""
	var gs: int = grid_size
	var player_center_v2: Vector2 = _island_gen.islands[0].center
	var player_world := Vector2(player_center_v2.x * float(gs), player_center_v2.y * float(gs))

	print("═══════════════════════════════════════")
	print("  📏 DISTANCIAS DE CAYOS (en metros / unidades Godot)")
	print("  Centro jugador (mundo): (%.1f, %.1f)" % [player_world.x, player_world.y])
	print("─────────────────────────────────────────")

	var cays: Array[Dictionary] = _island_gen.cay_islands
	for i in range(cays.size()):
		var cay: Dictionary = cays[i]
		var cay_world := Vector2(cay.center.x * float(gs), cay.center.y * float(gs))
		var dist_world: float = player_world.distance_to(cay_world)
		# Radio en metros: radio normalizado * grid_size (aproximado)
		var radius_meters: float = cay.radius * float(gs) * 0.25 # ajuste empírico
		print(
			"  🪸 Cayo #%d → mundo=(%.1f, %.1f) | dist=%.1fm | radio~%.1fm | agresión=%.2f" % [
				i + 1,
				cay_world.x, cay_world.y,
				dist_world,
				radius_meters,
				cay.aggression,
			]
		)
	print("═══════════════════════════════════════")


func _emit_progress(phase: String, percent: float) -> void:
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("update_phase"):
		lo.update_phase(phase, percent)
	await get_tree().process_frame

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

func _generate_heightmap() -> Array:
	var heights: Array = []
	var gs: int = grid_size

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

	for z in range(gs + 1):
		var row: Array = []
		var fz: float = float(z)
		for x in range(gs + 1):
			var fx: float = float(x)
			# ── Quick ocean check: ¿alguna isla cerca? ──
			# Si ninguna isla está a <250 celdas, es océano profundo.
			# Ahorra 4 noise calls + todo el cómputo de terreno (~46% de celdas).
			var any_near := false
			for i in range(island_count):
				if absf(fx - _island_wx_cache[i]) < 250.0 and absf(fz - _island_wz_cache[i]) < 250.0:
					any_near = true
					break
			if any_near:
				row.append(_compute_height(x, z))
			else:
				row.append(-14.0)
		heights.append(row)
	return heights

func _compute_height(x: int, z: int) -> float:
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
	var nearest_dist_raw: float = 99.0   # dist sin smoothstep de la isla más cercana
	var nearest_radius_raw: float = 0.0  # radio de la isla más cercana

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
		var edge_m := edge_dist * 175.0  # metros aprox desde el borde de la isla
		if edge_m > 80.0 or nearest_radius_raw < 0.01:
			return -14.0  # Océano profundo, lejos de cualquier isla
		# ══ ZONA DE CORAL EXTERIOR (60m de ancho) ══
		var shelf_noise := _detail_noise.get_noise_2d(xw * 2.5, zw * 2.5) * 0.12
		if edge_m < 60.0:
			# Coral: -0.5m cerca del borde → -6.0m lejos
			# La curva hermite hace que la primera mitad sea suave
			# y la segunda mitad se hunda más rápido.
			var t := edge_m / 60.0
			var blend := t * t * (3.0 - 2.0 * t)  # hermite smooth
			return lerpf(sea_level - 0.5 + shelf_noise, sea_level - 6.0 + shelf_noise, blend)
		else:
			# Drop-off: -6.0m → -14.0m
			var t := clampf((edge_m - 60.0) / 18.0, 0.0, 1.0)
			var blend := smoothstep(0.0, 1.0, t)
			return lerpf(sea_level - 6.0 + shelf_noise, -14.0, blend)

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
		var h_before: float = h
		h = maxf(h, sea_level + island_mask * 5.0)
		if h > h_before + 0.5 and OS.is_debug_build():
			pass

	if is_cay:
		h = maxf(h, sea_level + island_mask * 5.0)

	if island_mask < 0.55:
		var beach_in := smoothstep(0.01, beach_width * 0.5, island_mask)
		var beach_out := smoothstep(0.55, beach_width, island_mask)
		var beach := beach_in * beach_out
		var dune := _detail_noise.get_noise_2d(xw * 3.0 + 999.0, zw * 3.0 + 999.0) * 0.4
		h = lerpf(h, sea_level + 0.5 + dune, beach * 0.9)

	# ── Transición playa → agua (dentro de la isla, últimos metros) ──
	# Solo baja la playa a nivel del agua en el borde extremo de la isla.
	if island_mask < 0.15 and not is_cay:
		var shelf_noise := _detail_noise.get_noise_2d(xw * 2.5, zw * 2.5) * 0.12
		var t := island_mask / 0.15
		var blend := smoothstep(0.0, 1.0, t)
		h = lerpf(sea_level - 0.5 + shelf_noise, h, blend)

	# ── Garantía FINAL para cayos ────────────────────────────────────
	# El coastal profile puede arrastrar los bordes del cayo a h=-10m.
	# Los cayos son islotes — no tienen plataforma continental.
	# Esta garantía es el ÚLTIMO paso antes del return.
	if is_cay:
		h = maxf(h, sea_level + island_mask * 4.0)

	return h

func _build_terrain_mesh() -> void:
	var gs: int = grid_size
	var chunk_count: int = 6
	@warning_ignore("integer_division")
	var cells_per_chunk: int = gs / chunk_count

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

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

			for lz in range(start_z, end_z):
				for lx in range(start_x, end_x):
					var h00: float = _heights[lz][lx]
					var h10: float = _heights[lz][lx + 1]
					var h01: float = _heights[lz + 1][lx]
					var h11: float = _heights[lz + 1][lx + 1]

					var max_h := maxf(maxf(h00, h10), maxf(h01, h11))
					var min_h := minf(minf(h00, h10), minf(h01, h11))
					
					# Generamos terreno visible: sobre el agua + shelf costero completo
					# Extendido a -7.0 para que el fondo del arrecife profundo sea visible
					if max_h < sea_level - 7.0:
						continue

					has_land = true

					# ── FIX: Eliminar triángulos azules en la costa ──
					# Detección ampliada: celdas costeras (mixtas) Y celdas
					# someras cercanas a la costa reciben color de arena.
					var is_coastal_cell := max_h >= sea_level and min_h < sea_level
					var is_near_coast := false
					
					# Si la celda está bajo el agua pero es somera, verificar
					# si tiene tierra cerca (vecinos con h >= sea_level)
					if not is_coastal_cell and max_h < sea_level and max_h >= sea_level - 1.5:
						for dz in [-2, -1, 0, 1, 2]:
							for dx in [-2, -1, 0, 1, 2]:
								var nx: int = lx + dx
								var nz: int = lz + dz
								if nx >= 0 and nx <= gs and nz >= 0 and nz <= gs:
									if _heights[nz][nx] >= sea_level:
										is_near_coast = true
										break
							if is_near_coast: break
					
					if is_coastal_cell:
						# Celda de transición: subir vértices submarinos
						var clamp_y: float = sea_level - 0.15
						h00 = maxf(h00, clamp_y)
						h10 = maxf(h10, clamp_y)
						h01 = maxf(h01, clamp_y)
						h11 = maxf(h11, clamp_y)

					var v0 := Vector3(float(lx), h00, float(lz))
					var v1 := Vector3(float(lx + 1), h10, float(lz))
					var v2 := Vector3(float(lx), h01, float(lz + 1))
					var v3 := Vector3(float(lx + 1), h11, float(lz + 1))

					# COLOR: celdas costeras y near-coast usan arena, no azul
					var ch00 := h00; var ch10 := h10
					var ch01 := h01; var ch11 := h11
					if is_coastal_cell or is_near_coast:
						ch00 = maxf(ch00, sea_level)
						ch10 = maxf(ch10, sea_level)
						ch01 = maxf(ch01, sea_level)
						ch11 = maxf(ch11, sea_level)

					var avg1 := (ch00 + ch01 + ch10) / 3.0
					var face_x1 := int((float(lx) + float(lx) + float(lx + 1)) / 3.0)
					var face_z1 := int((float(lz) + float(lz + 1) + float(lz)) / 3.0)
					var c1 := _biome_color(avg1, face_x1, face_z1)
					st.set_color(c1); st.add_vertex(v0)
					st.set_color(c1); st.add_vertex(v2)
					st.set_color(c1); st.add_vertex(v1)

					var avg2 := (ch10 + ch01 + ch11) / 3.0
					var face_x2 := int((float(lx + 1) + float(lx) + float(lx + 1)) / 3.0)
					var face_z2 := int((float(lz) + float(lz + 1) + float(lz + 1)) / 3.0)
					var c2 := _biome_color(avg2, face_x2, face_z2)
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
			_terrain_node.add_child(mi)

			# Solo crear colisión para chunks cerca del jugador (ahorra ~400ms)
			var chunk_center_x: float = float(start_x + end_x) * 0.5
			var chunk_center_z: float = float(start_z + end_z) * 0.5
			var player_cx: float = _island_gen.islands[0].center.x * float(gs)
			var player_cz: float = _island_gen.islands[0].center.y * float(gs)
			var chunk_dist: float = Vector2(chunk_center_x - player_cx, chunk_center_z - player_cz).length()
			if chunk_dist < 350.0: # Solo colisión en la isla del jugador
				mi.create_trimesh_collision()

		await get_tree().process_frame

	## NavMesh de terreno eliminado de aquí.
	## NavMeshGenerator.gd construye el navmesh manualmente desde el heightmap
	## (más preciso, sin duplicar NavigationRegion3D en el árbol de escena).


	if OS.is_debug_build():
		print("[World] 🗺️ Terreno: %d chunks" % (chunk_count * chunk_count))

func _biome_color(h: float, x: int, z: int) -> Color:
	var gs: int = grid_size
	var slope := 0.0
	if x > 0 and x < gs and z > 0 and z < gs:
		var dh_x: float = float(_heights[z][x + 1]) - float(_heights[z][x - 1])
		var dh_z: float = float(_heights[z + 1][x]) - float(_heights[z - 1][x])
		slope = sqrt(dh_x * dh_x + dh_z * dh_z) / (2.0 * cell_size)

	# ── COLOR SUBMARINA — Gradiente realista de fondo marino ──────────
	if h < sea_level:
		var depth: float = sea_level - h
		# Variación orgánica con noise para romper uniformidad
		var noise_var: float = _detail_noise.get_noise_2d(float(x) * 1.5, float(z) * 1.5) * 0.08
		
		# Zona 1: Arena mojada (0-1m) — transición suave desde la playa
		const WET_SAND     := Color(0.58, 0.50, 0.32)  # arena mojada oscura
		const WET_SAND_ALT := Color(0.52, 0.45, 0.28)  # variante
		# Zona 2: Fondo coralino (1-2.5m) — arena con manchas de coral/roca
		const CORAL_SAND   := Color(0.48, 0.42, 0.30)  # arena coralina
		const CORAL_ROCK   := Color(0.42, 0.36, 0.28)  # roca coralina clara
		# Zona 3: Roca del arrecife (2.5-4m) — más oscuro, con tonos verdosos
		const REEF_ROCK    := Color(0.30, 0.30, 0.24)  # roca de arrecife
		const REEF_DARK    := Color(0.22, 0.25, 0.20)  # roca oscura con musgo
		# Zona 4: Abismo (4m+) — fondo profundo oscuro
		const ABYSS        := Color(0.06, 0.14, 0.24)  # azul profundo
		
		var base_color: Color
		if depth < 1.0:
			# Arena mojada — continuación de la playa bajo el agua
			var t := clampf(depth / 1.0, 0.0, 1.0)
			base_color = BIOME_SAND.lerp(WET_SAND, t)
		elif depth < 2.5:
			# Zona coralina — arena con tonos de roca
			var t := clampf((depth - 1.0) / 1.5, 0.0, 1.0)
			base_color = WET_SAND.lerp(CORAL_ROCK, t)
		elif depth < 4.0:
			# Arrecife profundo — roca con musgo
			var t := clampf((depth - 2.5) / 1.5, 0.0, 1.0)
			base_color = CORAL_ROCK.lerp(REEF_DARK, t)
		else:
			# Abismo — transición al fondo oscuro
			var t := clampf((depth - 4.0) / 6.0, 0.0, 1.0)
			base_color = REEF_DARK.lerp(ABYSS, t)
		
		# Aplicar variación orgánica (manchas de alga, sedimento)
		if noise_var > 0.02:
			base_color = base_color.lerp(REEF_ROCK, noise_var * 2.0)
		elif noise_var < -0.02:
			base_color = base_color.lerp(WET_SAND_ALT, absf(noise_var) * 2.0)
		
		return base_color

	# ── LÓGICA DE COLOR TERRESTRE ──
	var h_norm := clampf(h / (max_height * relief_scale), 0.0, 1.0)

	# Zona costera amplia: arena → hierba (SIN slope check)
	# Esto elimina TODAS las líneas oscuras en la costa.
	if h < sea_level + 4.0:
		var sand_t := clampf((h - sea_level) / 4.0, 0.0, 1.0)
		return BIOME_SAND.lerp(BIOME_GRASS, sand_t)

	if h_norm > 0.55:
		var snow_t := clampf((h_norm - 0.55) / 0.18, 0.0, 1.0)
		return BIOME_ROCK.lerp(BIOME_SNOW, snow_t)

	if slope > 1.5:
		return BIOME_ROCK_DARK.lerp(BIOME_ROCK, clampf(h_norm, 0.0, 1.0))

	if h_norm > 0.40:
		var rock_t := clampf((h_norm - 0.40) / 0.15, 0.0, 1.0)
		return BIOME_GRASS_DARK.lerp(BIOME_ROCK, rock_t)

	if h_norm > 0.28:
		var forest_t := clampf((h_norm - 0.28) / 0.12, 0.0, 1.0)
		return BIOME_GRASS_DARK.lerp(BIOME_FOREST, forest_t)

	var grass_variation := _detail_noise.get_noise_2d(float(x) * 2.0, float(z) * 2.0) * 0.12
	var grass_t := clampf(h_norm * 2.5 + grass_variation, 0.0, 1.0)
	return BIOME_GRASS.lerp(BIOME_GRASS_DARK, grass_t)

func _get_ground_color(x: float, z: float) -> Color:
	var gx: int = clampi(int(x), 0, grid_size)
	var gz: int = clampi(int(z), 0, grid_size)
	var h: float = get_cell_height(gx, gz)
	return _biome_color(h, gx, gz)

var _ocean_mask: PackedByteArray
var _lake_cells: Dictionary = {} # Pre-calculadas en _classify_water

func _classify_water() -> void:
	var _t0_water := Time.get_ticks_msec()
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
		if _heights[0][i] < sea_level:
			_ocean_mask[i] = 1; queue[q_write] = i; q_write += 1
		var bot: int = gs * w + i
		if _heights[gs][i] < sea_level and _ocean_mask[bot] == 0:
			_ocean_mask[bot] = 1; queue[q_write] = bot; q_write += 1
		var left: int = i * w
		if _heights[i][0] < sea_level and _ocean_mask[left] == 0:
			_ocean_mask[left] = 1; queue[q_write] = left; q_write += 1
		var right: int = i * w + gs
		if _heights[i][gs] < sea_level and _ocean_mask[right] == 0:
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
			if _ocean_mask[ni] == 0 and _heights[cz][cx + 1] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino izquierdo
		if cx > 0:
			var ni: int = idx - 1
			if _ocean_mask[ni] == 0 and _heights[cz][cx - 1] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino abajo
		if cz < gs:
			var ni: int = idx + w
			if _ocean_mask[ni] == 0 and _heights[cz + 1][cx] < sea_level:
				_ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino arriba
		if cz > 0:
			var ni: int = idx - w
			if _ocean_mask[ni] == 0 and _heights[cz - 1][cx] < sea_level:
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
				if _heights[lz][lx] < sea_level and _ocean_mask[lz * w + lx] == 0: is_lake = true
				elif _heights[lz][lx + 1] < sea_level and _ocean_mask[lz * w + lx + 1] == 0: is_lake = true
				elif _heights[lz + 1][lx] < sea_level and _ocean_mask[(lz + 1) * w + lx] == 0: is_lake = true
				elif _heights[lz + 1][lx + 1] < sea_level and _ocean_mask[(lz + 1) * w + lx + 1] == 0: is_lake = true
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
			if cz < _heights.size() and cx < _heights[0].size():
				if _heights[cz][cx] < sea_level:
					_heights[cz][cx] = sea_level + 0.1

	if OS.is_debug_build():
		print("[PERF] 🌊 Clasificación agua: %d ms (lagos: %d celdas)" % [Time.get_ticks_msec() - _t0_water, _lake_cells.size()])

func _is_ocean_v(x: int, z: int) -> bool:
	var w: int = grid_size + 1
	if x < 0 or x >= w or z < 0 or z >= w: return true
	var idx: int = z * w + x
	if idx < 0 or idx >= _ocean_mask.size(): return true
	return _ocean_mask[idx] == 1

func is_lake_at(wx: float, wz: float) -> bool:
	var gx: int = clampi(int(wx / cell_size), 0, grid_size)
	var gz: int = clampi(int(wz / cell_size), 0, grid_size)
	if gz >= _heights.size() or gx >= _heights[0].size(): return false
	return _heights[gz][gx] < sea_level and not _is_ocean_v(gx, gz)

func _build_lake() -> void:
	var gs: int = grid_size
	var y: float = sea_level + 0.12
	var subdivs: int = 4

	var lake_cells: Dictionary = _lake_cells # Ya pre-calculadas en _classify_water

	if lake_cells.is_empty():
		return

	var vert_map: Dictionary = {}
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var up := Vector3.UP
	var step: float = 1.0 / float(subdivs)

	for cell_key in lake_cells:
		var cx: int = cell_key.x
		var cz: int = cell_key.y
		for sz in range(subdivs):
			for sx in range(subdivs):
				var corners: Array = [
					Vector2(float(cx) + float(sx) * step, float(cz) + float(sz) * step),
					Vector2(float(cx) + float(sx + 1) * step, float(cz) + float(sz) * step),
					Vector2(float(cx) + float(sx) * step, float(cz) + float(sz + 1) * step),
					Vector2(float(cx) + float(sx + 1) * step, float(cz) + float(sz + 1) * step),
				]
				var corner_idx: Array[int] = []
				for c in corners:
					var key := Vector2(snappedf(c.x, 0.001), snappedf(c.y, 0.001))
					if not vert_map.has(key):
						vert_map[key] = vertices.size()
						vertices.append(Vector3(c.x, y, c.y))
						normals.append(up)
						uvs.append(Vector2(c.x / float(gs), c.y / float(gs)))
					corner_idx.append(vert_map[key])
				indices.append(corner_idx[0]); indices.append(corner_idx[2]); indices.append(corner_idx[1])
				indices.append(corner_idx[1]); indices.append(corner_idx[2]); indices.append(corner_idx[3])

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
				var h00: float = _heights[z][x]
				var h10: float = _heights[z][x + 1]
				var h01: float = _heights[z + 1][x]
				var h11: float = _heights[z + 1][x + 1]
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
	await _map_helper.generate_minimap_image()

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
	var h00: float = _heights[gz][gx]
	var h10: float = _heights[gz][gx + 1]
	var h01: float = _heights[gz + 1][gx]
	var h11: float = _heights[gz + 1][gx + 1]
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
	return _heights[cz][cx]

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
			if OS.is_debug_build():
				print("[BanditCamp] ⚠️ Cayo %d sin terreno válido (h_max=%.1f, r=%.0fm) — omitido" % [cay.get("id", -1), best_h, sample_r])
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

	if OS.is_debug_build():
		print("[BanditCamp] 🏴 %d campamento(s) spawneado(s) en cayos" % spawned)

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

	if OS.is_debug_build():
		print("[World] 🦌 %d zonas de ciervos generadas" % deer_zones.size())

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

	if OS.is_debug_build():
		print("[World] ⛏️ %d yacimientos minerales generados" % mineral_deposits.size())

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
