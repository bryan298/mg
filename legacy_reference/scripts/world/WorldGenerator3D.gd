extends Node3D

## Emitida cuando la generación en hilo completa (o falla).
signal generation_complete

@export var world_size: int = 700 # grid=1000 × cell_size=1.0 = 1000m de mundo real
## Escala de la isla de inicio (SALMAR_GUERRA.md, fase 1): al doble, unos 600 × 700 m,
## para que entren las regiones y la aldea de un señor rival. Las partidas guardadas
## antes no tienen el dato y se regeneran con 1.0 (su relieve no cambia debajo de sus
## edificios). Las islas de las facciones y los cayos quedan como estaban.
@export var home_island_scale: float = 2.0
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

var _colorizer: BiomeColorizer
var _populator: WorldPopulator
var _terrain_builder: TerrainMeshBuilder
var _water_builder: WaterMeshBuilder

var berry_patches: Array[Dictionary]:
	get: return _populator.berry_patches if _populator else []
var deer_zones: Array[Dictionary]:
	get: return _populator.deer_zones if _populator else []
var mineral_deposits: Array[Dictionary]:
	get: return _populator.mineral_deposits if _populator else []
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
	_colorizer = BiomeColorizer.new(self)
	_map_helper = _WorldMapFogClass.new(self)
	add_to_group("world")

## Hilo de generación (cálculos puros en background)
var _gen_thread: Thread = null

func generate_world() -> void:
	"""Lanza la generación en un Thread y aguarda la señal de completado."""
	if master_seed == 0:
		master_seed = int(Time.get_unix_time_from_system() * 1000) % 2147483647
	_actual_seed = master_seed

	_report_progress("Generando mundo...", 0.05)

	_gen_thread = Thread.new()
	_gen_thread.start(_threaded_generate)
	await generation_complete
	_gen_thread.wait_to_finish()
	_gen_thread = null

	# Operaciones de SceneTree — solo en main thread
	add_child(_terrain_node)
	add_child(_water_node)
	add_child(_forest_node)
	# Insertar nodos de flora/fauna/campamentos que el thread preparó
	if _populator:
		_populator.spawn_scene_nodes()

## Si se cierra el juego mientras el mundo se genera, esperar al hilo antes de que
## el motor libere todo: si no, el Thread se destruye corriendo y el juego revienta
## (señal 11) en vez de cerrarse. Pasaba al cerrar la ventana durante la carga.
func _exit_tree() -> void:
	if _gen_thread != null and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
		_gen_thread = null

func _threaded_generate() -> void:
	"""Corre en Thread de fondo. Nunca toca la SceneTree directamente."""
	var gen_start: int = Time.get_ticks_msec()
	seed(master_seed)

	# ── Islas, ruido, picos, ríos ────────────────────────────────────
	_island_gen = _IslandGeneratorClass.new()
	_island_gen.generate(master_seed)
	_island_gen.generate_cays(master_seed)
	_setup_noise()
	_generate_peaks()
	_generate_river_paths()
	print("[THREAD] Noise + peaks + rivers: %d ms" % (Time.get_ticks_msec() - gen_start))

	# ── Heightmap (cálculo puro, sin SceneTree) ──────────────────────
	_report_progress("Generando terreno...", 0.15)
	var t := Time.get_ticks_msec()
	_heights = _generate_heightmap()
	print("[THREAD] Heightmap: %d ms" % (Time.get_ticks_msec() - t))

	_populator = WorldPopulator.new(self)
	t = Time.get_ticks_msec()
	_populator.find_valid_camp_position()
	print("[THREAD] Camp position: %d ms" % (Time.get_ticks_msec() - t))

	# ── Preparar contenedores (sin add_child — se hace en main thread) ──
	_terrain_node = Node3D.new()
	_terrain_node.name = "Terrain"
	_water_node = Node3D.new()
	_water_node.name = "Water"
	_forest_node = Node3D.new()
	_forest_node.name = "Forest"

	# ── Clasificación de agua ────────────────────────────────────────
	_report_progress("Clasificando agua...", 0.35)
	t = Time.get_ticks_msec()
	_classify_water()
	print("[THREAD] Classify water: %d ms" % (Time.get_ticks_msec() - t))

	# ── Meshes (construidos en buffer, add_child se hace en main thread) ──
	_report_progress("Construyendo terreno...", 0.50)
	t = Time.get_ticks_msec()
	_build_terrain_mesh()
	print("[THREAD] Terrain mesh: %d ms" % (Time.get_ticks_msec() - t))

	_report_progress("Construyendo cuerpos de agua...", 0.62)
	t = Time.get_ticks_msec()
	_build_lake()
	print("[THREAD] Lake mesh: %d ms" % (Time.get_ticks_msec() - t))

	_report_progress("Construyendo océano...", 0.68)
	t = Time.get_ticks_msec()
	_build_ocean()
	print("[THREAD] Ocean: %d ms" % (Time.get_ticks_msec() - t))

	# ── Pobladores ───────────────────────────────────────────────────
	_report_progress("Analizando terreno plano...", 0.75)
	t = Time.get_ticks_msec()
	_populator.detect_flat_cells()
	print("[THREAD] Flat cells: %d ms" % (Time.get_ticks_msec() - t))

	_report_progress("Colocando flora y fauna...", 0.80)
	t = Time.get_ticks_msec()
	_populator.place_berry_bushes()
	print("[THREAD] Berry bushes: %d ms" % (Time.get_ticks_msec() - t))

	_report_progress("Colocando fauna salvaje...", 0.84)
	t = Time.get_ticks_msec()
	_populator.place_deer_zones()
	print("[THREAD] Deer zones: %d ms" % (Time.get_ticks_msec() - t))

	_report_progress("Colocando minerales...", 0.88)
	t = Time.get_ticks_msec()
	_populator.place_mineral_deposits()
	print("[THREAD] Mineral deposits: %d ms" % (Time.get_ticks_msec() - t))

	_report_progress("Colocando campamentos bandidos...", 0.91)
	t = Time.get_ticks_msec()
	_populator.spawn_bandit_camps()
	print("[THREAD] Bandit camps: %d ms" % (Time.get_ticks_msec() - t))

	# ── Minimapa ─────────────────────────────────────────────────────
	_report_progress("Generando minimapa...", 0.95)
	t = Time.get_ticks_msec()
	_generate_minimap_image()
	print("[THREAD] Minimap: %d ms" % (Time.get_ticks_msec() - t))

	print("[THREAD] ══ TOTAL _threaded_generate(): %d ms ══" % (Time.get_ticks_msec() - gen_start))

	# Señalizar al main thread que terminamos (call_deferred = thread-safe)
	_report_progress("¡Mundo listo!", 1.0)
	call_deferred("_on_generation_done")

func _on_generation_done() -> void:
	"""Llamado por call_deferred desde el Thread al terminar."""
	generation_complete.emit()

func _report_progress(phase: String, percent: float) -> void:
	"""Thread-safe: actualiza la UI via call_deferred. Sin await, sin demoras."""
	call_deferred("_apply_progress", phase, percent)

func _apply_progress(phase: String, percent: float) -> void:
	"""Se ejecuta en el main thread (llamada por call_deferred)."""
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("update_phase"):
		lo.update_phase(phase, percent)

func generate_deferred_flora() -> void:
	"""Stub — la vegetación decorativa se maneja por nodos separados."""
	pass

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
			# Cada cerro es una loma con su orientación y su alargamiento (antes un cono redondo)
			var angle := rng.randf() * PI
			var stretch := rng.randf_range(1.2, 2.3)
			island_peaks.append([px, pz, height, radius * sqrt(stretch), angle, stretch])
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
var _island_scale_cache: PackedFloat64Array      ## escala de cada isla (la de inicio, home_island_scale)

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
	_island_scale_cache = PackedFloat64Array()
	for island in _island_gen.all_land:
		_island_wx_cache.append(island.center.x * float(gs))
		_island_wz_cache.append(island.center.y * float(gs))
		_island_radius_cache.append(island.get("radius", 0.90))
		_island_id_cache.append(island.get("id", 0))
		_island_type_cache.append(island.get("type", ""))
		_island_scale_cache.append(island_scale_of(island))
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
	const STEP: int = 3
	for z in range(0, w, STEP):
		var fz: float = float(z)
		var row_offset: int = z * w
		for x in range(0, w, STEP):
			var fx: float = float(x)
			var any_near := false
			for i in range(island_count):
				var reach: float = 250.0 * _island_scale_cache[i]
				if absf(fx - _island_wx_cache[i]) < reach and absf(fz - _island_wz_cache[i]) < reach:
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

## Escala de una isla: la del jugador crece con home_island_scale; el resto, 1.
func island_scale_of(island: Dictionary) -> float:
	return home_island_scale if String(island.get("type", "")) == "player" else 1.0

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
	var nearest_scale: float = 1.0

	var island_count: int = _island_wx_cache.size()
	for i in range(island_count):
		var cx_world := float(x) - _island_wx_cache[i]
		var cz_world := float(z) - _island_wz_cache[i]
		var isc: float = _island_scale_cache[i]
		if absf(cx_world) > 250.0 * isc or absf(cz_world) > 250.0 * isc:
			continue
		var old_cx := cx_world / (350.0 * isc)
		var old_cz := cz_world / (350.0 * isc)
		var dist := sqrt(old_cx * old_cx * IslandGenerator.MASK_ELIPSE_X + old_cz * old_cz * IslandGenerator.MASK_ELIPSE_Z) * 2.0
		var island_radius: float = _island_radius_cache[i] + coast_a + coast_b
		var mask := clampf((island_radius - dist) / IslandGenerator.MASK_FALLOFF_WIDTH, 0.0, 1.0)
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
			nearest_scale = isc

	var island_mask := max_mask

	if island_mask <= 0.0:
		# Celda fuera de la isla. Generar zona de coral si está cerca del borde.
		var edge_dist := nearest_dist_raw - nearest_radius_raw
		var edge_m := edge_dist * 175.0 * nearest_scale # metros aprox desde el borde de la isla
		if edge_m > 80.0 or nearest_radius_raw < 0.01:
			buf[idx] = -14.0
			return
		# ══ ZONA DE CORAL EXTERIOR (60m de ancho) ══
		# Ruido suave bidireccional para relieve natural sin dientes de sierra
		var shelf_noise := _detail_noise.get_noise_2d(xw * 2.5, zw * 2.5) * 0.12
		var reef_rough := _detail_noise.get_noise_2d(xw * 5.0 + 300.0, zw * 5.0 + 300.0) * 0.25
		if edge_m < 60.0:
			# Arrecife: -0.05m en borde → -9.0m profundo, transición suave hermite
			var t := edge_m / 60.0
			var blend := t * t * (3.0 - 2.0 * t) # hermite smooth
			var base_depth := lerpf(sea_level - 0.05, sea_level - 9.0, blend)
			# Irregularidad rocosa moderada (solo en zona media del arrecife)
			var rough_f := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.85, 1.0, t))
			base_depth += shelf_noise + reef_rough * rough_f
			# Nunca sobre el agua
			buf[idx] = minf(base_depth, sea_level - 0.05)
			return
		else:
			# Drop-off: -9.0m → -18.0m
			var t := clampf((edge_m - 60.0) / 18.0, 0.0, 1.0)
			var blend := smoothstep(0.0, 1.0, t)
			buf[idx] = lerpf(sea_level - 9.0 + shelf_noise, -18.0, blend)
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
			# Loma: distancia rotada y estirada a lo largo de su eje (p[4] ángulo, p[5] estiramiento)
			var ang: float = float(p[4]) if p.size() > 4 else 0.0
			var st: float = float(p[5]) if p.size() > 5 else 1.0
			var ca := cos(ang)
			var sa := sin(ang)
			var ax := dx * ca + dz * sa
			var az := (-dx * sa + dz * ca) * st
			# Planta irregular: el ruido deforma la distancia (no un círculo perfecto)
			var warp := _mountain_noise.get_noise_2d(xw * 1.3 + 77.0, zw * 1.3 - 41.0) * 0.28
			var peak_dist := sqrt(ax * ax + az * az) * (1.0 + warp)
			var peak_radius: float = p[3]
			if peak_dist < peak_radius:
				var t := 1.0 - peak_dist / peak_radius
				# Perfil en S (laderas que arrancan suaves y cima redondeada) en vez de la
				# potencia que dibujaba un cono con punta.
				var dome := t * t * (3.0 - 2.0 * t)
				# Crestas y quebradas: ruido "ridged" (1 − |n|), más fuerte a media ladera
				var ridged := 1.0 - absf(_mountain_noise.get_noise_2d(xw * 5.5, zw * 5.5))
				ridged *= ridged
				var rough := lerpf(0.55 + ridged * 0.45, 1.0, dome * dome * dome)
				h += pow(dome, 1.25) * float(p[2]) * rough * island_mask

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
		h = lerpf(h, sea_level + 1.5 + dune, beach * 0.9)

	if island_mask < 0.15 and not is_cay:
		# Ruido suave para la laguna interior costera
		var shelf_noise := _detail_noise.get_noise_2d(xw * 2.5, zw * 2.5) * 0.03
		var t := island_mask / 0.15
		var blend := smoothstep(0.0, 1.0, t)
		h = lerpf(sea_level + 0.6 + shelf_noise, h, blend)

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
	if not _terrain_builder:
		_terrain_builder = TerrainMeshBuilder.new(self)
	_terrain_builder.build()

func _biome_color(h: float, x: int, z: int, is_ocean: bool = true) -> Color:
	return _colorizer.biome_color(h, x, z, is_ocean)

func _get_ground_color(x: float, z: float) -> Color:
	return _colorizer.get_ground_color(x, z)

var _water_classifier: WaterClassifier

# ── Proxies para compatibilidad (terrain mesh usa _ocean_mask directamente) ──
var _ocean_mask: PackedByteArray:
	get: return _water_classifier.ocean_mask if _water_classifier else PackedByteArray()
var _ocean_dist: PackedByteArray:
	get: return _water_classifier.ocean_dist if _water_classifier else PackedByteArray()
var _shore_dist: PackedFloat32Array:
	get: return _water_classifier.shore_dist if _water_classifier else PackedFloat32Array()
var _lake_cells: Dictionary:
	get: return _water_classifier.lake_cells if _water_classifier else {}

func get_ocean_dist(x: int, z: int) -> int:
	return _water_classifier.get_ocean_dist(x, z, grid_size)

func _classify_water() -> void:
	_water_classifier = WaterClassifier.new()
	_water_classifier.classify(_heights, _hw, grid_size, sea_level, _island_gen)

func _is_ocean_v(x: int, z: int) -> bool:
	return _water_classifier.is_ocean_v(x, z, grid_size)

func is_lake_at(wx: float, wz: float) -> bool:
	return _water_classifier.is_lake_at(wx, wz, _heights, _hw, cell_size, grid_size, sea_level)


func _build_lake() -> void:
	if not _water_builder:
		_water_builder = WaterMeshBuilder.new(self)
	_water_builder.build_lake()

func _generate_island_mask_texture() -> ImageTexture:
	if not _water_builder:
		_water_builder = WaterMeshBuilder.new(self)
	return _water_builder._generate_island_mask_texture()

func _generate_coast_gradient_texture() -> ImageTexture:
	if not _water_builder:
		_water_builder = WaterMeshBuilder.new(self)
	return _water_builder._generate_coast_gradient_texture()

func _build_ocean() -> void:
	if not _water_builder:
		_water_builder = WaterMeshBuilder.new(self)
	_water_builder.build_ocean()



func _detect_flat_cells() -> void:
	_populator.detect_flat_cells()
	_flat_cells = _populator.flat_cells

func _find_valid_camp_position() -> void:
	_populator.find_valid_camp_position()

func _place_berry_bushes() -> void:
	_populator.place_berry_bushes()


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

func _spawn_bandit_camps() -> void:
	_populator.spawn_bandit_camps()

func _place_deer_zones() -> void:
	_populator.place_deer_zones()

func _place_mineral_deposits() -> void:
	_populator.place_mineral_deposits()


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
