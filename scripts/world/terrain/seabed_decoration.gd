extends Node3D

## ═══════════════════════════════════════════════════════════════════
##  SeabedDecoration — Arrecife coralino espectacular
##
##  Genera un ecosistema submarino completo en la plataforma costera:
##   - Corales ramificados (branching coral) con múltiples ramas
##   - Corales cerebro (brain coral) — esferas achatadas
##   - Corales abanico (fan coral) — planos verticales
##   - Anémonas de mar — cilindros con tentáculos
##   - Estrellas de mar — formas planas en el fondo
##   - Erizos de mar — esferas puntiagudas
##   - Rocas coralinas cubiertas de algas
##   - Algas y kelp (cilindros altos con ondulación)
##   - Conchas y caracoles dispersos
##
##  Todo en MultiMesh para eficiencia máxima.
##  Clustering natural: los corales crecen en clusters densos.
## ═══════════════════════════════════════════════════════════════════

@export_group("General")
@export var terrain_path: NodePath
@export var decoration_seed: int = 0

@export_group("Corales")
@export_range(80, 2000) var coral_count: int = 900
@export var coral_spacing: float = 1.2

@export_group("Vida Marina")
@export_range(20, 500) var starfish_count: int = 120
@export var starfish_spacing: float = 4.0
@export_range(20, 400) var urchin_count: int = 80
@export var urchin_spacing: float = 5.0
@export_range(10, 200) var shell_count: int = 150
@export var shell_spacing: float = 3.0

@export_group("Rocas y Algas")
@export_range(30, 800) var rock_count: int = 400
@export var rock_spacing: float = 3.0
@export_range(50, 1500) var seaweed_count: int = 700
@export var seaweed_spacing: float = 1.0

@export_group("Zona del Shelf")
## Profundidad mínima bajo el nivel del mar para colocar objetos
@export var min_depth: float = 3.0
## Profundidad máxima (después del drop-off ya no hay shelf)
@export var max_depth: float = 25.0

@export_group("Streaming")
@export var stream_distance: float = 280.0

# ── State ─────────────────────────────────────────────────────────
var _terrain: Node
var _rng: RandomNumberGenerator
var _spawned := false
var _base_seed: int = 0

var _island_data: Dictionary = {}
var _island_visuals: Dictionary = {}
var _loaded_islands: Dictionary = {}

var _stream_timer: float = 0.0
const STREAM_CHECK_INTERVAL: float = 1.0

var _gen_thread: Thread = null
var _gen_pending: Dictionary = {}
var _gen_ready: Array[int] = []
var _gen_mutex: Mutex = Mutex.new()
var _heightmap_ref: PackedFloat32Array = PackedFloat32Array()
var _hw_cache: int = 0
var _grid_size_cache: int = 0
var _cell_size_cache: float = 1.0
var _sea_level_cache: float = 0.0

# ── Meshes ────────────────────────────────────────────────────────
var _coral_meshes: Array[Mesh] = []
var _rock_meshes: Array[Mesh] = []
var _seaweed_meshes: Array[Mesh] = []
var _starfish_meshes: Array[Mesh] = []
var _urchin_meshes: Array[Mesh] = []
var _shell_meshes: Array[Mesh] = []

# ── Paletas de color ricas ─────────────────────────────────────────
const CORAL_COLORS := [
	Color(1.00, 0.40, 0.22),   # coral naranja intenso
	Color(0.95, 0.28, 0.45),   # coral rosa
	Color(0.85, 0.18, 0.55),   # coral fucsia
	Color(1.00, 0.75, 0.18),   # coral dorado
	Color(0.90, 0.55, 0.15),   # coral ámbar
	Color(0.75, 0.22, 0.18),   # coral rojo oscuro
	Color(1.00, 0.88, 0.50),   # coral crema dorado
	Color(0.60, 0.15, 0.45),   # coral púrpura
]
const SEAWEED_COLORS := [
	Color(0.08, 0.55, 0.22),   # verde mar oscuro
	Color(0.12, 0.65, 0.30),   # verde alga
	Color(0.18, 0.75, 0.40),   # verde brillante
	Color(0.06, 0.42, 0.45),   # verde teal oscuro
	Color(0.15, 0.60, 0.20),   # verde kelp
	Color(0.22, 0.72, 0.35),   # verde claro
]
const ROCK_COLORS := [
	Color(0.48, 0.44, 0.38),   # roca arena
	Color(0.40, 0.38, 0.32),   # roca oscura
	Color(0.55, 0.50, 0.40),   # roca clara
	Color(0.35, 0.33, 0.28),   # roca musgo
]
const STARFISH_COLORS := [
	Color(0.95, 0.30, 0.12),   # estrella roja-naranja
	Color(0.85, 0.18, 0.22),   # estrella roja
	Color(1.00, 0.65, 0.10),   # estrella dorada
	Color(0.90, 0.45, 0.55),   # estrella rosa
	Color(0.55, 0.20, 0.65),   # estrella púrpura
]
const URCHIN_COLORS := [
	Color(0.12, 0.08, 0.15),   # erizo negro-púrpura
	Color(0.25, 0.10, 0.18),   # erizo oscuro
	Color(0.08, 0.12, 0.08),   # erizo verde oscuro
]
const SHELL_COLORS := [
	Color(0.90, 0.85, 0.72),   # concha crema
	Color(0.78, 0.68, 0.52),   # concha arena
	Color(0.85, 0.75, 0.80),   # concha rosa perlada
	Color(0.92, 0.88, 0.80),   # concha blanca
]

# ══════════════════════════════════════════════════════════════════
#  Ready / Init
# ══════════════════════════════════════════════════════════════════

func _ready() -> void:
	# Esperar a que el WorldGenerator termine la generación en su Thread
	var wg = get_node_or_null(terrain_path)
	if wg and wg.has_signal("generation_complete"):
		if wg._heights.is_empty():
			await wg.generation_complete
	await get_tree().process_frame
	_initialize()

func _initialize() -> void:
	if _spawned: return

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("[🪸 Seabed] No se encontró el terreno en: %s" % str(terrain_path))
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("[🪸 Seabed] El terreno no tiene get_cell_height()")
		return

	_base_seed = decoration_seed
	if _base_seed == 0:
		if _terrain and "master_seed" in _terrain:
			_base_seed = _terrain.master_seed + 77777
		else:
			_base_seed = randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = _base_seed

	_heightmap_ref = _terrain._heights
	_hw_cache = _terrain._hw
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level

	_build_procedural_meshes()

	# ── Diferir generación del arrecife para no bloquear el loading ──
	# El jugador no ve el fondo marino en los primeros segundos
	_spawned = true
	get_tree().create_timer(2.0).timeout.connect(_deferred_generate_island0)

func _deferred_generate_island0() -> void:
	"""Genera el arrecife de island0 después del loading screen."""
	if not is_instance_valid(_terrain): return
	var _t_seabed := Time.get_ticks_msec()
	_generate_island_data_sync(0)
	_load_island_visuals(0)
	print("[PERF] SeabedDecoration island0 (deferred): %d ms" % (Time.get_ticks_msec() - _t_seabed))



# ══════════════════════════════════════════════════════════════════
#  Procedural Mesh Generation — Orgánico y espectacular
# ══════════════════════════════════════════════════════════════════

func _make_material(col: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	mat.emission_enabled = true
	mat.emission = col.lightened(0.3)
	mat.emission_energy_multiplier = 0.15
	return mat

func _build_procedural_meshes() -> void:
	_coral_meshes.clear()
	_rock_meshes.clear()
	_seaweed_meshes.clear()
	_starfish_meshes.clear()
	_urchin_meshes.clear()
	_shell_meshes.clear()

	# ═══════════════════════════════════════════════════════════
	#  CORALES — 8 tipos variados
	# ═══════════════════════════════════════════════════════════

	# Tipo 0: Coral ramificado alto (branching) — cilindro principal + cono
	var branch_main := CylinderMesh.new()
	branch_main.top_radius = 0.04; branch_main.bottom_radius = 0.10
	branch_main.height = 0.9; branch_main.radial_segments = 5; branch_main.rings = 1
	_coral_meshes.append(branch_main)

	# Tipo 1: Coral ramificado bajo y ancho
	var branch_wide := CylinderMesh.new()
	branch_wide.top_radius = 0.08; branch_wide.bottom_radius = 0.14
	branch_wide.height = 0.5; branch_wide.radial_segments = 6; branch_wide.rings = 1
	_coral_meshes.append(branch_wide)

	# Tipo 2: Coral cerebro (brain coral) — esfera achatada con textura
	var brain := SphereMesh.new()
	brain.radius = 0.35; brain.height = 0.28
	brain.radial_segments = 8; brain.rings = 5
	_coral_meshes.append(brain)

	# Tipo 3: Coral abanico (fan coral) — cilindro muy plano y ancho
	var fan := CylinderMesh.new()
	fan.top_radius = 0.40; fan.bottom_radius = 0.05
	fan.height = 0.55; fan.radial_segments = 7; fan.rings = 1
	_coral_meshes.append(fan)

	# Tipo 4: Coral en pilar (pillar coral) — cilindro grueso
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.12; pillar.bottom_radius = 0.16
	pillar.height = 1.1; pillar.radial_segments = 6; pillar.rings = 2
	_coral_meshes.append(pillar)

	# Tipo 5: Coral cuerno de ciervo (staghorn) — cono largo y delgado
	var staghorn := CylinderMesh.new()
	staghorn.top_radius = 0.0; staghorn.bottom_radius = 0.08
	staghorn.height = 0.75; staghorn.radial_segments = 4; staghorn.rings = 1
	_coral_meshes.append(staghorn)

	# Tipo 6: Anémona de mar — cilindro corto y grueso con top ancho
	var anemone := CylinderMesh.new()
	anemone.top_radius = 0.25; anemone.bottom_radius = 0.10
	anemone.height = 0.30; anemone.radial_segments = 8; anemone.rings = 1
	_coral_meshes.append(anemone)

	# Tipo 7: Coral bola grande (massive coral)
	var massive := SphereMesh.new()
	massive.radius = 0.50; massive.height = 0.45
	massive.radial_segments = 8; massive.rings = 5
	_coral_meshes.append(massive)

	# ═══════════════════════════════════════════════════════════
	#  ROCAS SUBMARINAS — 4 tamaños
	# ═══════════════════════════════════════════════════════════

	var rock_xs := SphereMesh.new()
	rock_xs.radius = 0.15; rock_xs.height = 0.18
	rock_xs.radial_segments = 4; rock_xs.rings = 2
	_rock_meshes.append(rock_xs)

	var rock_s := SphereMesh.new()
	rock_s.radius = 0.28; rock_s.height = 0.35
	rock_s.radial_segments = 5; rock_s.rings = 3
	_rock_meshes.append(rock_s)

	var rock_m := SphereMesh.new()
	rock_m.radius = 0.50; rock_m.height = 0.60
	rock_m.radial_segments = 5; rock_m.rings = 3
	_rock_meshes.append(rock_m)

	var rock_l := SphereMesh.new()
	rock_l.radius = 0.80; rock_l.height = 0.90
	rock_l.radial_segments = 6; rock_l.rings = 3
	_rock_meshes.append(rock_l)

	# ═══════════════════════════════════════════════════════════
	#  ALGAS — 4 tipos: kelp alto, alga media, hierba baja, musgo
	# ═══════════════════════════════════════════════════════════

	# Kelp alto (tall seaweed)
	var kelp := CylinderMesh.new()
	kelp.top_radius = 0.03; kelp.bottom_radius = 0.06
	kelp.height = 1.4; kelp.radial_segments = 3; kelp.rings = 2
	_seaweed_meshes.append(kelp)

	# Alga media
	var seaweed_med := CylinderMesh.new()
	seaweed_med.top_radius = 0.04; seaweed_med.bottom_radius = 0.06
	seaweed_med.height = 0.7; seaweed_med.radial_segments = 4; seaweed_med.rings = 1
	_seaweed_meshes.append(seaweed_med)

	# Hierba marina baja (sea grass)
	var sea_grass := CylinderMesh.new()
	sea_grass.top_radius = 0.015; sea_grass.bottom_radius = 0.04
	sea_grass.height = 0.35; sea_grass.radial_segments = 3; sea_grass.rings = 1
	_seaweed_meshes.append(sea_grass)

	# Musgo de roca (rock moss) — plano y ancho
	var moss := CylinderMesh.new()
	moss.top_radius = 0.18; moss.bottom_radius = 0.20
	moss.height = 0.06; moss.radial_segments = 6; moss.rings = 1
	_seaweed_meshes.append(moss)

	# ═══════════════════════════════════════════════════════════
	#  ESTRELLAS DE MAR — 2 tipos
	# ═══════════════════════════════════════════════════════════

	# Estrella plana — cilindro muy achatado con 5 "puntas" (simuladas por baja poly)
	var star_a := CylinderMesh.new()
	star_a.top_radius = 0.15; star_a.bottom_radius = 0.18
	star_a.height = 0.04; star_a.radial_segments = 5; star_a.rings = 1
	_starfish_meshes.append(star_a)

	# Estrella más grande
	var star_b := CylinderMesh.new()
	star_b.top_radius = 0.22; star_b.bottom_radius = 0.25
	star_b.height = 0.05; star_b.radial_segments = 5; star_b.rings = 1
	_starfish_meshes.append(star_b)

	# ═══════════════════════════════════════════════════════════
	#  ERIZOS DE MAR — bolas puntiagudas
	# ═══════════════════════════════════════════════════════════

	var urchin_a := SphereMesh.new()
	urchin_a.radius = 0.10; urchin_a.height = 0.12
	urchin_a.radial_segments = 4; urchin_a.rings = 3
	_urchin_meshes.append(urchin_a)

	var urchin_b := SphereMesh.new()
	urchin_b.radius = 0.16; urchin_b.height = 0.18
	urchin_b.radial_segments = 5; urchin_b.rings = 3
	_urchin_meshes.append(urchin_b)

	# ═══════════════════════════════════════════════════════════
	#  CONCHAS — formas variadas
	# ═══════════════════════════════════════════════════════════

	# Concha tipo almeja — medio cilindro achatado
	var clam := CylinderMesh.new()
	clam.top_radius = 0.0; clam.bottom_radius = 0.12
	clam.height = 0.08; clam.radial_segments = 6; clam.rings = 1
	_shell_meshes.append(clam)

	# Caracol — cono pequeño (espiral simulado)
	var snail := CylinderMesh.new()
	snail.top_radius = 0.0; snail.bottom_radius = 0.08
	snail.height = 0.14; snail.radial_segments = 5; snail.rings = 1
	_shell_meshes.append(snail)

	# Concha plana grande
	var flat_shell := CylinderMesh.new()
	flat_shell.top_radius = 0.06; flat_shell.bottom_radius = 0.16
	flat_shell.height = 0.04; flat_shell.radial_segments = 7; flat_shell.rings = 1
	_shell_meshes.append(flat_shell)

# ══════════════════════════════════════════════════════════════════
#  Process
# ══════════════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if not _spawned: return
	_stream_timer += _delta
	if _stream_timer >= STREAM_CHECK_INTERVAL:
		_stream_timer = 0.0
		_update_streaming()
	_gen_mutex.lock()
	var completed := _gen_ready.duplicate()
	_gen_ready.clear()
	_gen_mutex.unlock()
	for island_id in completed:
		if not _loaded_islands.has(island_id):
			_load_island_visuals(island_id)

func _exit_tree() -> void:
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()

# ══════════════════════════════════════════════════════════════════
#  Heightmap helpers
# ══════════════════════════════════════════════════════════════════

func _get_h(x: int, z: int) -> float:
	if _hw_cache <= 0: return -20.0
	var idx: int = z * _hw_cache + x
	if idx < 0 or idx >= _heightmap_ref.size(): return -20.0
	return _heightmap_ref[idx]

# ══════════════════════════════════════════════════════════════════
#  Data Generation — Con clustering natural
# ══════════════════════════════════════════════════════════════════

func _generate_island_data_sync(island_id: int) -> void:
	var shelf_cells := _find_shelf_cells(island_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 9871

	# Generar clusters de corales primero
	var coral_clusters := _generate_clustered_positions(rng, shelf_cells, coral_count, coral_spacing)
	var rock_positions := _generate_positions(rng, shelf_cells, rock_count, rock_spacing, false)
	var seaweed_positions := _generate_positions(rng, shelf_cells, seaweed_count, seaweed_spacing, true)
	var starfish_pos := _generate_positions(rng, shelf_cells, starfish_count, starfish_spacing, false)
	var urchin_pos := _generate_positions(rng, shelf_cells, urchin_count, urchin_spacing, false)
	var shell_pos := _generate_positions(rng, shelf_cells, shell_count, shell_spacing, false)

	_island_data[island_id] = {
		"corals":   coral_clusters,
		"rocks":    rock_positions,
		"seaweed":  seaweed_positions,
		"starfish": starfish_pos,
		"urchins":  urchin_pos,
		"shells":   shell_pos,
	}

func _request_island_generation(island_id: int) -> void:
	_gen_mutex.lock()
	if _gen_pending.has(island_id):
		_gen_mutex.unlock()
		return
	if _island_data.has(island_id):
		_gen_mutex.unlock()
		if not _loaded_islands.has(island_id):
			_load_island_visuals(island_id)
		return
	_gen_pending[island_id] = true
	_gen_mutex.unlock()
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	_gen_thread = Thread.new()
	_gen_thread.start(_thread_generate.bind(island_id))

func _thread_generate(island_id: int) -> void:
	var shelf_cells := _find_shelf_cells(island_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 9871

	var data := {
		"corals":   _generate_clustered_positions(rng, shelf_cells, coral_count, coral_spacing),
		"rocks":    _generate_positions(rng, shelf_cells, rock_count, rock_spacing, false),
		"seaweed":  _generate_positions(rng, shelf_cells, seaweed_count, seaweed_spacing, true),
		"starfish": _generate_positions(rng, shelf_cells, starfish_count, starfish_spacing, false),
		"urchins":  _generate_positions(rng, shelf_cells, urchin_count, urchin_spacing, false),
		"shells":   _generate_positions(rng, shelf_cells, shell_count, shell_spacing, false),
	}
	_gen_mutex.lock()
	_island_data[island_id] = data
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()


func _find_shelf_cells(island_id: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var island_gen = _terrain.get("_island_gen")
	var island_center := Vector2(0.5, 0.5)
	if island_gen and island_id < island_gen.islands.size():
		island_center = island_gen.islands[island_id].center

	var gs: int = _grid_size_cache
	var sea: float = _sea_level_cache
	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var half: int = 300

	# STEP=3: escanear cada 3 celdas (9× menos iteraciones)
	for z in range(maxi(2, cz_grid - half), mini(gs - 2, cz_grid + half), 3):
		for x in range(maxi(2, cx_grid - half), mini(gs - 2, cx_grid + half), 3):
			var h: float = _get_h(x, z)
			var depth: float = sea - h
			if depth < min_depth or depth > max_depth: continue
			var local_cx := (float(x) - float(cx_grid)) / 350.0
			var local_cz := (float(z) - float(cz_grid)) / 350.0
			if Vector2(local_cx, local_cz).length() * 2.0 > 1.6: continue
			# Chequeo rápido: 4 cardinales a dist 5 (en vez de loop 5×5)
			var has_land := false
			if _get_h(x - 5, z) >= sea: has_land = true
			elif _get_h(x + 5, z) >= sea: has_land = true
			elif _get_h(x, z - 5) >= sea: has_land = true
			elif _get_h(x, z + 5) >= sea: has_land = true
			if has_land:
				cells.append(Vector2i(x, z))
	return cells

## Genera posiciones en CLUSTERS — los corales crecen en grupos naturales
func _generate_clustered_positions(rng: RandomNumberGenerator, shelf_cells: Array[Vector2i],
		count: int, spacing: float) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	if shelf_cells.is_empty(): return positions

	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache

	# Paso 1: Generar centros de cluster (30% de los corales son centros)
	var cluster_count := maxi(6, count / 10)
	var cluster_centers: Array[Vector3] = []
	var cluster_attempts := 0
	while cluster_centers.size() < cluster_count and cluster_attempts < cluster_count * 20:
		cluster_attempts += 1
		var idx := rng.randi_range(0, shelf_cells.size() - 1)
		var cell: Vector2i = shelf_cells[idx]
		var gx := cell.x + rng.randi_range(-3, 3)
		var gz := cell.y + rng.randi_range(-3, 3)
		if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2: continue
		var h: float = _terrain.get_cell_height(gx, gz)
		var depth: float = sea - h
		if depth < min_depth or depth > max_depth: continue
		var wx := float(gx) * cs
		var wz := float(gz) * cs
		# Separación mínima entre clusters
		var too_close := false
		for cc in cluster_centers:
			if (wx - cc.x) * (wx - cc.x) + (wz - cc.z) * (wz - cc.z) < 64.0: # 8m entre clusters
				too_close = true; break
		if too_close: continue
		cluster_centers.append(Vector3(wx, h, wz))

	# Paso 2: Generar corales alrededor de los centros de cluster
	var attempts := 0
	while positions.size() < count and attempts < count * 15:
		attempts += 1
		# 70% cerca de un cluster, 30% disperso
		var wx: float; var wz: float; var h: float
		if rng.randf() < 0.70 and not cluster_centers.is_empty():
			var cc: Vector3 = cluster_centers[rng.randi_range(0, cluster_centers.size() - 1)]
			var cluster_radius := rng.randf_range(1.0, 6.0)
			var angle := rng.randf() * TAU
			wx = cc.x + cos(angle) * cluster_radius
			wz = cc.z + sin(angle) * cluster_radius
			var gx := int(wx / cs)
			var gz := int(wz / cs)
			if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2: continue
			h = _terrain.get_cell_height(gx, gz)
			var depth: float = sea - h
			if depth < min_depth or depth > max_depth: continue
		else:
			var idx := rng.randi_range(0, shelf_cells.size() - 1)
			var cell: Vector2i = shelf_cells[idx]
			var gx := cell.x + rng.randi_range(-2, 2)
			var gz := cell.y + rng.randi_range(-2, 2)
			if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2: continue
			h = _terrain.get_cell_height(gx, gz)
			var depth: float = sea - h
			if depth < min_depth or depth > max_depth: continue
			wx = float(gx) * cs
			wz = float(gz) * cs

		# Verificar spacing
		var too_close := false
		for i in range(maxi(0, positions.size() - 60), positions.size()):
			var op: Vector3 = positions[i]["pos"]
			if (wx - op.x) * (wx - op.x) + (wz - op.z) * (wz - op.z) < spacing * spacing:
				too_close = true; break
		if too_close: continue

		var depth: float = sea - h
		positions.append({
			"pos":   Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"scale": rng.randf_range(0.5, 1.8),
			"type":  rng.randi_range(0, 999),
			"depth": depth,
		})
	return positions

func _generate_positions(rng: RandomNumberGenerator, shelf_cells: Array[Vector2i],
		count: int, spacing: float, is_seaweed: bool) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	if shelf_cells.is_empty(): return positions

	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache
	var attempts := 0

	while positions.size() < count and attempts < count * 15:
		attempts += 1
		var idx := rng.randi_range(0, shelf_cells.size() - 1)
		var cell: Vector2i = shelf_cells[idx]
		var gx := cell.x + rng.randi_range(-2, 2)
		var gz := cell.y + rng.randi_range(-2, 2)
		if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2: continue

		var h: float = _terrain.get_cell_height(gx, gz)
		var depth: float = sea - h
		if depth < min_depth or depth > max_depth: continue

		if not is_seaweed:
			var sx := absf(_terrain.get_cell_height(gx+1, gz) - _terrain.get_cell_height(gx-1, gz)) / (2.0 * cs)
			var sz := absf(_terrain.get_cell_height(gx, gz+1) - _terrain.get_cell_height(gx, gz-1)) / (2.0 * cs)
			if sqrt(sx*sx + sz*sz) > 0.8: continue

		var wx := float(gx) * cs
		var wz := float(gz) * cs

		var too_close := false
		for i in range(maxi(0, positions.size() - 50), positions.size()):
			var op: Vector3 = positions[i]["pos"]
			if (wx-op.x)*(wx-op.x) + (wz-op.z)*(wz-op.z) < spacing * spacing:
				too_close = true; break
		if too_close: continue

		positions.append({
			"pos":   Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"scale": rng.randf_range(0.55, 1.6),
			"type":  rng.randi_range(0, 999),
			"depth": depth,
		})
	return positions

# ══════════════════════════════════════════════════════════════════
#  Visuals / MultiMesh
# ══════════════════════════════════════════════════════════════════

func _load_island_visuals(island_id: int) -> void:
	if _loaded_islands.has(island_id): return
	if not _island_data.has(island_id): return
	var data: Dictionary = _island_data[island_id]
	var visuals: Array[Node] = []

	# Corales (8 tipos)
	for m_idx in range(_coral_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Coral_%d" % [island_id, m_idx],
			_coral_meshes[m_idx], data["corals"],
			m_idx, _coral_meshes.size(), CORAL_COLORS, false
		)
		if mmi: visuals.append(mmi)

	# Rocas submarinas (4 tamaños)
	for m_idx in range(_rock_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_SubRock_%d" % [island_id, m_idx],
			_rock_meshes[m_idx], data["rocks"],
			m_idx, _rock_meshes.size(), ROCK_COLORS, false
		)
		if mmi: visuals.append(mmi)

	# Algas (4 tipos)
	for m_idx in range(_seaweed_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Seaweed_%d" % [island_id, m_idx],
			_seaweed_meshes[m_idx], data["seaweed"],
			m_idx, _seaweed_meshes.size(), SEAWEED_COLORS, true
		)
		if mmi: visuals.append(mmi)

	# Estrellas de mar
	for m_idx in range(_starfish_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Starfish_%d" % [island_id, m_idx],
			_starfish_meshes[m_idx], data["starfish"],
			m_idx, _starfish_meshes.size(), STARFISH_COLORS, false
		)
		if mmi: visuals.append(mmi)

	# Erizos de mar
	for m_idx in range(_urchin_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Urchin_%d" % [island_id, m_idx],
			_urchin_meshes[m_idx], data["urchins"],
			m_idx, _urchin_meshes.size(), URCHIN_COLORS, false
		)
		if mmi: visuals.append(mmi)

	# Conchas y caracoles
	for m_idx in range(_shell_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Shell_%d" % [island_id, m_idx],
			_shell_meshes[m_idx], data["shells"],
			m_idx, _shell_meshes.size(), SHELL_COLORS, false
		)
		if mmi: visuals.append(mmi)

	_island_visuals[island_id] = visuals
	_loaded_islands[island_id] = true

func _unload_island_visuals(island_id: int) -> void:
	if not _island_visuals.has(island_id): return
	for node in _island_visuals[island_id]:
		if is_instance_valid(node): node.queue_free()
	_island_visuals.erase(island_id)
	_loaded_islands.erase(island_id)

func _create_multimesh(group_name: String, mesh: Mesh,
		all_positions: Array, mesh_idx: int, total_types: int,
		colors: Array, is_seaweed: bool) -> MultiMeshInstance3D:
	if mesh == null: return null
	var filtered: Array[Dictionary] = []
	for p in all_positions:
		if int(p["type"]) % total_types == mesh_idx:
			filtered.append(p)
	if filtered.is_empty(): return null

	var col_idx := mesh_idx % colors.size()
	var mat := _make_material(colors[col_idx])

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = filtered.size()

	for i in range(filtered.size()):
		var d: Dictionary = filtered[i]
		var sy: float = d["scale"]
		if is_seaweed:
			sy *= lerpf(0.7, 1.8, clampf(d.get("depth", 0.5) / max_depth, 0.0, 1.0))
		var t := Transform3D()
		t = t.scaled(Vector3(d["scale"], sy, d["scale"]))
		t = t.rotated(Vector3.UP, d["rot_y"])
		t.origin = d["pos"]
		mm.set_instance_transform(i, t)

	# Asignar material único
	var mesh_copy := mesh.duplicate() as Mesh
	mesh_copy.surface_set_material(0, mat)
	mm.mesh = mesh_copy

	var mmi := MultiMeshInstance3D.new()
	mmi.name = group_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 120.0
	mmi.visibility_range_end_margin = 20.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	return mmi

# ══════════════════════════════════════════════════════════════════
#  Streaming
# ══════════════════════════════════════════════════════════════════

func _update_streaming() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var island_gen = _terrain.get("_island_gen")
	if island_gen == null: return
	var cam_pos := cam.global_position
	for island in island_gen.islands:
		var island_id: int = island.id
		var gs: float = float(_terrain.grid_size)
		var cs: float = _cell_size_cache
		var wc := Vector3(island.center.x * gs * cs, 0, island.center.y * gs * cs)
		var dist: float = Vector2(cam_pos.x - wc.x, cam_pos.z - wc.z).length()
		if dist < stream_distance and not _loaded_islands.has(island_id):
			_request_island_generation(island_id)
		elif dist > stream_distance * 1.35 and _loaded_islands.has(island_id):
			if island_id != 0:
				_unload_island_visuals(island_id)

# ══════════════════════════════════════════════════════════════════
#  Clear
# ══════════════════════════════════════════════════════════════════

func _clear() -> void:
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	for island_id in _island_visuals:
		for node in _island_visuals[island_id]:
			if is_instance_valid(node): node.queue_free()
	_island_visuals.clear()
	_island_data.clear()
	_loaded_islands.clear()
	_gen_pending.clear()
	_gen_ready.clear()
	for child in get_children():
		child.queue_free()
	_spawned = false
