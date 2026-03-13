extends Node3D
## ═══════════════════════════════════════════════════════════
##  WorldGenerator3D.gd — Generador estilo Farthest Frontier
##  Biomas reales · Terreno con colinas · Río serpenteante
##  Sin decoración genérica — solo lo que tiene sentido
## ═══════════════════════════════════════════════════════════

@export var world_size: int = 175
@export var tree_count: int = 5000
@export var rock_count: int = 500
@export var hill_height: float = 8.0
@export var river_enabled: bool = true
@export var render_distance: float = 180.0 # Distancia máxima de visibilidad
@export var island_shape: bool = true # Forma de isla en vez de cuadrado

# ── Assets (usados por WorldAssets/WorldVegetation helpers) ──
@warning_ignore("unused_private_class_variable")
var _tree_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _pine_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _palm_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _rock_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _stone_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _bush_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _stump_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _log_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _lily_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _bridge_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _campfire_scene: PackedScene = null
@warning_ignore("unused_private_class_variable")
var _canoe_scene: PackedScene = null
@warning_ignore("unused_private_class_variable")
var _tent_scene: PackedScene = null
@warning_ignore("unused_private_class_variable")
var _grass_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _flower_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _mushroom_scenes: Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _plant_scenes: Array[PackedScene] = []

# ── Fog of War (usados por WorldMapFog helper) ───────────
@warning_ignore("unused_private_class_variable")
var _fog_mesh: MeshInstance3D
@warning_ignore("unused_private_class_variable")
var _fog_image: Image
var _fog_texture: ImageTexture
@warning_ignore("unused_private_class_variable")
var _fog_dirty: bool = false # Marca si hay cambios pendientes de enviar a GPU
var _fog_update_timer: float = 0.0
const FOG_RES: int = 200
const FOG_REVEAL_RADIUS: int = 12

# ── Contenedores ──────────────────────────────────────────
var _terrain_node: Node3D
var _water_node: Node3D
var _forest_node: Node3D
var _rocks_node: Node3D
var _flora_node: Node3D
var _camp_node: Node3D

# ── Noise layers ──────────────────────────────────────────
var _height_noise: FastNoiseLite # Forma general del terreno
var _ridge_noise: FastNoiseLite # Crestas y valles pronunciados
var _micro_noise: FastNoiseLite # Detalle fino de superficie
var _biome_noise: FastNoiseLite # Qué bioma hay donde
@warning_ignore("unused_private_class_variable")
var _forest_noise: FastNoiseLite # Densidad del bosque
var _river_noise: FastNoiseLite # Meandro del río
var _moisture_noise: FastNoiseLite # Humedad → color del suelo
@warning_ignore("unused_private_class_variable")
var _lake_noise: FastNoiseLite # Deformación orgánica de lagos
@warning_ignore("unused_private_class_variable")
var _tributary_noise: FastNoiseLite # Meandro de tributarios
var _tributaries: Array[Dictionary] = [] # [{points, seed, width_start, width_end}]

var _center: Vector3
var _lakes: Array[Dictionary] = []
var _river_seed: int = 0

# ── Río como spline paramétrico ──────────────────────────
var _river_points: PackedVector2Array = [] # Puntos de control del río
var _river_length: float = 0.0 # Longitud total de la spline
var _river_seg_lengths: PackedFloat32Array = [] # Longitud acumulada por segmento
const RIVER_SEGMENTS: int = 80 # Cantidad de puntos de control
var _water_helper: WorldWater = null
var _veg_helper: WorldVegetation = null
var _map_helper: WorldMapFog = null
var _terrain_helper: WorldTerrain = null
var _assets_helper: WorldAssets = null
var _noise_helper: WorldNoise = null


# ── Gameplay data ────────────────────────────────────────
var master_seed: int = 0 # Seed del mundo (para Save/Load)
var berry_patches: Array[Dictionary] = [] # [{center: Vector3, bushes: [Node3D], berries: int}]
@warning_ignore("unused_private_class_variable")
var _minimap_image: Image
var _minimap_texture: ImageTexture
const MINIMAP_RES: int = 300

# ── Caché de agua espacial (O(1) lookups) ───────────────────
const WATER_GRID_RES: float = 2.0 # 1 celda = 2×2 unidades
var _water_grid: PackedByteArray # 0 = tierra, 1 = agua
var _water_grid_w: int = 0
var _water_grid_h: int = 0
var _water_grid_ready: bool = false

# ── Caché de alturas (O(1) lookups con interpolación bilineal) ──
const HEIGHT_GRID_RES: float = 1.0 # 1 celda = 1×1 unidad (alta precisión)
var _height_grid: PackedFloat32Array
var _height_grid_w: int = 0
var _height_grid_h: int = 0
var _height_grid_ready: bool = false


func _ready() -> void:
	# ══ SOLO SETUP RÁPIDO — nada que dependa del seed aquí ══
	# El seed se configura en generate_world() porque Main._ready()
	# setea master_seed DESPUÉS de que este _ready() se ejecute.
	_water_helper = WorldWater.new(self )
	_veg_helper = WorldVegetation.new(self )
	_map_helper = WorldMapFog.new(self )
	_terrain_helper = WorldTerrain.new(self )
	_assets_helper = WorldAssets.new(self )
	_noise_helper = WorldNoise.new(self )
	_center = Vector3(world_size, 0, world_size)
	add_to_group("world")


func generate_world() -> void:
	"""Generación asíncrona del mundo. Llamar desde Main.gd con await.
	Cada fase cede un frame para que el LoadingOverlay se actualice."""
	
	# Bug #113 fix: inicializar seed AQUÍ (no en _ready).
	# Main._ready() setea master_seed ANTES de llamar generate_world().
	# En _ready() del WorldGenerator, master_seed todavía es 0 porque
	# los hijos se inicializan antes que el padre en Godot.
	if master_seed == 0:
		master_seed = int(Time.get_unix_time_from_system() * 1000) % 2147483647
	seed(master_seed)
	_river_seed = randi()
	if OS.is_debug_build():
		print("[World] 🎲 Seed: %d (river_seed: %d)" % [master_seed, _river_seed])
	
	await _emit_progress("Configurando ruido...", 0.02)
	_setup_noise()
	
	if river_enabled:
		await _emit_progress("Planeando río...", 0.05)
		_plan_river()

	await _emit_progress("Buscando campamento...", 0.08)
	_find_valid_camp_position()

	_terrain_node = _make_container("Terrain")
	_water_node = _make_container("Water")
	_forest_node = _make_container("Forest")
	_rocks_node = _make_container("Rocks")
	_flora_node = _make_container("Flora")
	_camp_node = _make_container("Camp")

	await _emit_progress("Cargando assets...", 0.10)
	_load_assets()
	
	await _emit_progress("Generando lagos...", 0.12)
	_plan_lakes()
	
	await _emit_progress("Construyendo terreno...", 0.18)
	_build_terrain_mesh()
	
	if river_enabled:
		await _emit_progress("Construyendo río...", 0.28)
		_build_river()
	
	await _emit_progress("Llenando lagos...", 0.33)
	_build_lakes()
	
	await _emit_progress("Plantando bosques...", 0.38)
	_plant_forests()
	
	await _emit_progress("Colocando rocas...", 0.50)
	_scatter_rocks()
	
	await _emit_progress("Esparciendo flora...", 0.55)
	_scatter_flora()
	
	await _emit_progress("Detalles del río...", 0.65)
	_place_river_details()
	
	await _emit_progress("Construyendo campamento...", 0.70)
	_build_camp()
	
	await _emit_progress("Plantando bayas...", 0.75)
	_place_berry_bushes()
	
	#_setup_fog_of_war()  # DESACTIVADO TEMPORALMENTE
	
	await _emit_progress("Generando minimapa...", 0.80)
	_generate_minimap_image()
	
	await _emit_progress("Construyendo grid de agua...", 0.82)
	_build_water_grid()
	
	await _emit_progress("Cacheando alturas...", 0.87)
	_build_height_grid()
	
	if island_shape:
		await _emit_progress("Construyendo océano...", 0.90)
		_build_ocean()
	
	await _emit_progress("Aplicando LOD...", 0.95)
	_apply_lod_to_container(_forest_node, render_distance)
	_apply_lod_to_container(_rocks_node, render_distance * 0.7)
	_apply_lod_to_container(_flora_node, render_distance * 0.5)
	_apply_lod_to_container(_water_node, render_distance * 0.85)
	
	await _emit_progress("¡Mundo listo!", 1.0)
	
	var total: int = _forest_node.get_child_count() + _rocks_node.get_child_count()
	if OS.is_debug_build():
		print("[World] ✅ objetos:%d árboles:%d rocas:%d bayas:%d" % [
		total, _forest_node.get_child_count(), _rocks_node.get_child_count(),
		berry_patches.size()])


func _emit_progress(phase: String, percent: float) -> void:
	"""Notificar al LoadingOverlay y ceder un frame para que la UI se renderice."""
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("update_phase"):
		lo.update_phase(phase, percent)
	# Ceder un frame al motor para que renderice la barra actualizada
	await get_tree().process_frame

# ════════════════════════════════════════════════════════════
#  POSICIÓN DEL CAMPAMENTO
# ════════════════════════════════════════════════════════════

func _find_valid_camp_position() -> void:
	"""Buscar posición para el campamento lejos del agua y bordes."""
	# Bug #113 fix: si _center ya fue seteado (desde save), no recalcular
	var default_center := Vector3(world_size, 0, world_size)
	if _center.distance_to(default_center) > 1.0:
		if OS.is_debug_build():
			print("[World] 🏕️ Usando centro del save: (%.0f, %.0f)" % [_center.x, _center.z])
		return
	
	var ws: float = world_size * 2.0
	var min_water_dist: float = 35.0 # Mínimo 35 unidades del agua
	var best_pos: Vector3 = Vector3(world_size, 0, world_size)
	var best_score: float = -1.0
	
	for _attempt in range(120):
		var cx: float = randf_range(ws * 0.25, ws * 0.75)
		var cz: float = randf_range(ws * 0.25, ws * 0.75)
		if get_height(cx, cz) > hill_height * 0.5: continue
		
		# Verificar distancia mínima a cualquier agua
		var too_close: bool = false
		for check_r in range(3, int(min_water_dist), 3):
			for ang_step in range(8):
				var ang: float = ang_step * TAU / 8.0
				var px: float = cx + cos(ang) * check_r
				var pz: float = cz + sin(ang) * check_r
				if _is_water(px, pz):
					if check_r < min_water_dist:
						too_close = true
						break
			if too_close: break
		
		if too_close: continue
		
		# Puntuar: preferir terreno plano y centrado
		var h: float = get_height(cx, cz)
		var dist_center: float = Vector2(cx, cz).distance_to(Vector2(ws * 0.5, ws * 0.5))
		var score: float = (1.0 - h / hill_height) - dist_center / ws * 0.3
		
		if score > best_score:
			best_score = score
			best_pos = Vector3(cx, 0, cz)
	
	_center = best_pos
	if best_score > -1.0:
		if OS.is_debug_build():
			print("[World] 🏕️ Campamento en (%.0f, %.0f) score=%.2f" % [_center.x, _center.z, best_score])
	else:
		if OS.is_debug_build():
			print("[World] ⚠️ Campamento en posición por defecto")


# ════════════════════════════════════════════════════════════
func _setup_noise() -> void: _noise_helper.setup_noise()


# ════════════════════════════════════════════════════════════
#  ISLA — máscara orgánica que hunde los bordes
# ════════════════════════════════════════════════════════════

func _island_mask(x: float, z: float) -> float:
	"""Retorna 1.0 en el centro de la isla, 0.0 en la orilla, negativo en el océano."""
	var ws: float = world_size * 2.0
	var cx: float = ws * 0.5
	var cz: float = ws * 0.5
	var island_radius: float = ws * 0.36 # ~36% del map size, evita que la isla choque y se corte con el borde del mapa
	
	# Distancia normalizada al centro [0, 1+]
	var dist: float = Vector2(x, z).distance_to(Vector2(cx, cz))
	
	# Borde orgánico con noise para costa irregular
	var coast_noise: float = _biome_noise.get_noise_2d(x * 0.8, z * 0.8) * island_radius * 0.18
	var coast_detail: float = _micro_noise.get_noise_2d(x * 2.5, z * 2.5) * island_radius * 0.06
	var effective_radius: float = island_radius + coast_noise + coast_detail
	
	# Transición suave: 1.0 dentro → 0.0 en la orilla → negativo en el océano
	var edge_width: float = 25.0 # Zona de transición (playa)
	if dist < effective_radius - edge_width:
		return 1.0
	elif dist < effective_radius:
		var t: float = (effective_radius - dist) / edge_width
		return t * t # smoothstep suave
	else:
		# Océano: hundimiento progresivo
		var ocean_depth: float = (dist - effective_radius) / (ws * 0.15)
		return -ocean_depth


func _build_ocean() -> void:
	"""Crear un plano de agua grande debajo de la isla."""
	var ws: float = world_size * 2.0
	var ocean_size: float = ws * 10.0 # Océano MASIVO para ocultar bordes del mundo
	
	var mi := MeshInstance3D.new()
	mi.name = "OceanPlane"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(ocean_size, ocean_size)
	mesh.subdivide_width = 4
	mesh.subdivide_depth = 4
	mi.mesh = mesh
	mi.position = Vector3(ws * 0.5, -0.15, ws * 0.5) # Ligeramente bajo el nivel de agua
	mi.extra_cull_margin = 10000.0 # Previene que el océano desaparezca al mover la cámara (Frustum Culling)
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.28, 0.52) # Azul océano profundo, OPACO
	mat.roughness = 0.04
	mat.metallic = 0.35
	# SIN transparencia — el océano tapa todo lo que hay debajo
	mat.emission_enabled = true
	mat.emission = Color(0.03, 0.12, 0.28)
	mat.emission_energy_multiplier = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_node.add_child(mi)
	if OS.is_debug_build():
		print("[World] 🏝️ Isla construida — radio=%.0f océano=%.0f" % [ws * 0.42, ocean_size])


# ════════════════════════════════════════════════════════════
#  ALTURA — corazón del generador
# ════════════════════════════════════════════════════════════

func get_height(x: float, z: float) -> float:
	# Capa 1: terreno suave base — amplitud mayor
	var h: float = _height_noise.get_noise_2d(x, z) * 0.8

	# Capa 2: crestas — "ridge noise" = 1 - |n|, da picos filosos
	var ridge: float = 1.0 - abs(_ridge_noise.get_noise_2d(x, z))
	ridge = ridge * ridge * ridge # cubo para picos más dramáticos
	h += ridge * 0.7

	# Capa 3: detalle medio — ondulaciones visibles
	h += _micro_noise.get_noise_2d(x, z) * 0.12

	# Normalizar a [0, 1] con más rango dinámico
	h = clampf((h + 0.3) * 0.65, 0.0, 1.0)

	# Curva de potencia: más valles bajos y picos altos
	h = h * h * (3.0 - 2.0 * h) # smoothstep — mantiene valles planos, picos pronunciados

	# Escalar a hill_height
	h *= hill_height

	# ── Máscara de Isla: hundir bordes bajo el agua ──
	if island_shape:
		var imask: float = _island_mask(x, z)
		if imask <= 0.0:
			return maxf(imask * 2.0, -3.0) # Máximo -3 bajo el agua, evita NaN
		h *= imask

	# ── Aplanar zonas de agua (SOLO fuera del océano) ──
	if h > 0.0 and river_enabled and not _river_points.is_empty():
		var dist_r: float = _get_river_dist(x, z)
		var rt: float = _get_nearest_river_t(x, z)
		var rw: float = _get_river_width_at_t(rt) * 0.5
		if dist_r < rw + 10.0:
			var t: float = clampf((dist_r - rw) / 10.0, 0.0, 1.0)
			h *= t * t

		# Aplanar tributarios
		for trib in _tributaries:
			var info: Dictionary = _get_nearest_trib_info(trib, x, z)
			if info.dist >= INF: continue
			var tw: float = _get_trib_width(trib, info.t) * 0.5
			if info.dist < tw + 7.0:
				var t: float = clampf((info.dist - tw) / 7.0, 0.0, 1.0)
				h *= t * t

	# Aplanar lagos orgánicos (SOLO fuera del océano)
	if h > 0.0:
		var shore_d: float = _lake_shore_distance(x, z)
		if shore_d < 10.0:
			var t: float = clampf(shore_d / 10.0, 0.0, 1.0)
			h *= t * t

	# ── Aplanar campamento central ──
	var dc_sq: float = Vector2(x, z).distance_squared_to(Vector2(_center.x, _center.z))
	if dc_sq < 484.0: # 22 * 22
		h *= clampf(sqrt(dc_sq) / 22.0, 0.0, 1.0)

	return h


# ════════════════════════════════════════════════════════════
#  BIOMA — decide color y tipo de vegetación
# ════════════════════════════════════════════════════════════

enum Biome {MEADOW, FOREST, HIGHLANDS, WETLAND, PINE_FOREST}

func _get_biome(x: float, z: float) -> Biome:
	var b: float = _biome_noise.get_noise_2d(x, z)
	var m: float = _moisture_noise.get_noise_2d(x, z)
	var h: float = get_height(x, z)

	if h > hill_height * 0.72: return Biome.HIGHLANDS
	if m > 0.20 and b < 0.0: return Biome.WETLAND
	if b > 0.25: return Biome.PINE_FOREST
	if b > 0.0: return Biome.FOREST
	return Biome.MEADOW


func _get_ground_color(x: float, z: float) -> Color:
	var biome: Biome = _get_biome(x, z)
	var h: float = get_height(x, z)
	var m: float = _micro_noise.get_noise_2d(x * 3, z * 3) * 0.15 # ↑ Más variación (antes 0.05)
	
	# Noise para manchas de tierra/suelo desnudo
	var dirt_noise: float = _forest_noise.get_noise_2d(x * 1.5, z * 1.5)
	var detail_noise: float = _micro_noise.get_noise_2d(x * 8, z * 8) * 0.08

	# Paleta de base por bioma — colores más vivos y contrastados
	var c: Color
	match biome:
		Biome.MEADOW:
			var spring_green := Color(0.45, 0.68, 0.22)
			var warm_green := Color(0.55, 0.72, 0.25)
			var yellow_green := Color(0.60, 0.65, 0.30)
			c = spring_green.lerp(warm_green, clampf(m + 0.5, 0, 1))
			# Manchas de pasto más seco/amarillento
			if dirt_noise > 0.2:
				c = c.lerp(yellow_green, (dirt_noise - 0.2) * 0.8)
		Biome.FOREST:
			var dark_green := Color(0.18, 0.38, 0.10)
			var forest_green := Color(0.28, 0.48, 0.16)
			var earthy := Color(0.35, 0.30, 0.18)
			c = dark_green.lerp(forest_green, clampf(m + 0.5, 0, 1))
			# Suelo de bosque: hojarasca/tierra
			if dirt_noise > 0.15:
				c = c.lerp(earthy, (dirt_noise - 0.15) * 0.6)
		Biome.PINE_FOREST:
			var pine_dark := Color(0.15, 0.32, 0.12)
			var pine_green := Color(0.22, 0.42, 0.18)
			var pine_earth := Color(0.32, 0.28, 0.16)
			c = pine_dark.lerp(pine_green, clampf(m + 0.5, 0, 1))
			if dirt_noise > 0.1:
				c = c.lerp(pine_earth, (dirt_noise - 0.1) * 0.5)
		Biome.WETLAND:
			var wet_dark := Color(0.25, 0.42, 0.18)
			var wet_green := Color(0.35, 0.55, 0.22)
			var muddy := Color(0.38, 0.35, 0.22)
			c = wet_dark.lerp(wet_green, clampf(m + 0.5, 0, 1))
			if dirt_noise < -0.1:
				c = c.lerp(muddy, abs(dirt_noise + 0.1) * 0.7)
		Biome.HIGHLANDS:
			var highland_dry := Color(0.50, 0.48, 0.30)
			var highland_rock := Color(0.55, 0.50, 0.38)
			var rocky := Color(0.48, 0.44, 0.36)
			c = highland_dry.lerp(highland_rock, clampf(m + 0.5, 0, 1))
			c = c.lerp(rocky, clampf(dirt_noise * 0.5 + 0.3, 0.0, 0.5))
		_:
			c = Color(0.42, 0.62, 0.23)
	
	# Micro-detalle adicional para romper monotonía
	c.r += detail_noise
	c.g += detail_noise
	c.b += detail_noise * 0.5

	# Cimas rocosas — gris/marrón si muy alto
	if h > hill_height * 0.75:
		var t: float = clampf((h - hill_height * 0.75) / (hill_height * 0.25), 0.0, 1.0)
		var rock_col := Color(0.48, 0.44, 0.36).lerp(Color(0.55, 0.52, 0.42), m + 0.5)
		c = c.lerp(rock_col, t * 0.8)

	# Costa arenosa (amarillo playa) en alturas bajas y en el agua poco profunda
	if h > -1.0 and h < 0.7:
		var sand_t: float = 1.0
		if h > 0.2:
			sand_t = clampf(1.0 - ((h - 0.2) / 0.5), 0.0, 1.0)
		# Variación en la arena
		var sand_col := Color(0.82, 0.76, 0.48).lerp(Color(0.85, 0.80, 0.55), m + 0.5)
		c = c.lerp(sand_col, sand_t * 0.95)

	# Ribera arenosa (ríos) SOLO si no estamos ya en la playa
	if h > 0.3 and river_enabled and not _river_points.is_empty():
		var dist_r: float = _get_river_dist(x, z)
		var rt: float = _get_nearest_river_t(x, z)
		var rw: float = _get_river_width_at_t(rt) * 0.5
		if dist_r < rw + 6.0:
			var t: float = clampf(1.0 - (dist_r - rw) / 6.0, 0.0, 0.8)
			c = c.lerp(Color(0.62, 0.52, 0.34), t)

		# Ribera de tributarios
		for trib in _tributaries:
			var info: Dictionary = _get_nearest_trib_info(trib, x, z)
			if info.dist >= INF: continue
			var tw: float = _get_trib_width(trib, info.t) * 0.5
			if info.dist < tw + 4.0:
				var t: float = clampf(1.0 - (info.dist - tw) / 4.0, 0.0, 0.6)
				c = c.lerp(Color(0.58, 0.48, 0.32), t)

	# Ribera de lagos orgánicos
	var lake_sd: float = _lake_shore_distance(x, z)
	if lake_sd < 8.0:
		var t: float = clampf(1.0 - lake_sd / 8.0, 0.0, 0.75)
		c = c.lerp(Color(0.58, 0.48, 0.32), t)

	# Playa costera de la isla
	if island_shape:
		var imask: float = _island_mask(x, z)
		if imask < 0.6 and imask > -0.1:
			var beach_t: float = clampf(1.0 - imask / 0.6, 0.0, 0.9)
			var sand := Color(0.76, 0.68, 0.50)
			var wet_sand := Color(0.58, 0.50, 0.38)
			var beach_col: Color = sand.lerp(wet_sand, clampf(1.0 - imask * 3.0, 0.0, 1.0))
			c = c.lerp(beach_col, beach_t)

	return c


# ════════════════════════════════════════════════════════════
#  TERRENO MESH
# ════════════════════════════════════════════════════════════

func _build_terrain_mesh() -> void: _terrain_helper.build_terrain_mesh()

# ════════════════════════════════════════════════════════════
#  RÍO
# ════════════════════════════════════════════════════════════

# ════════════════════════════════════════════════════════════
#  RÍO — Sistema de Spline Paramétrico
# ════════════════════════════════════════════════════════════

func _plan_river() -> void:
	"""Genera la spline del río: entra por un borde, sale por otro con ángulo aleatorio."""
	var ws: float = world_size * 2.0
	# Ángulo aleatorio: 0 = vertical (N→S), hasta ±60° diagonal
	var angle: float = randf_range(-PI / 3.0, PI / 3.0)
	var flow_dir := Vector2(sin(angle), cos(angle)).normalized()
	var perp_dir := Vector2(-flow_dir.y, flow_dir.x) # Perpendicular al flujo
	
	# Punto de entrada y salida en bordes del mapa
	var center_2d := Vector2(ws * 0.5, ws * 0.5)
	# Desplazar el centro del río ligeramente para que no siempre cruce el medio exacto
	var lateral_offset: float = randf_range(-ws * 0.12, ws * 0.12)
	var river_center := center_2d + perp_dir * lateral_offset
	
	# Calcular longitud: diagonal del mapa
	var half_diag: float = ws * 0.75
	var start_pt := river_center - flow_dir * half_diag
	var end_pt := river_center + flow_dir * half_diag
	
	# Generar puntos de control con meandros
	_river_points.clear()
	for i in range(RIVER_SEGMENTS + 1):
		var t: float = float(i) / float(RIVER_SEGMENTS)
		var base_pt: Vector2 = start_pt.lerp(end_pt, t)
		
		# Meandros perpendiculares al flujo (múltiples capas de noise)
		# Con river_noise.frequency = 1.0, los inputs directos ya varian bien
		var param: float = t * 100.0  # Rango 0-100
		# Big S-curves: 2-3 grandes meandros a lo largo del río
		var big_curve: float = _river_noise.get_noise_1d(param * 0.03) * ws * 0.20
		# Curvas medianas: 5-7 ondulaciones
		var med_curve: float = _river_noise.get_noise_1d(param * 0.07 + 500.0) * ws * 0.09
		# Ondulaciones pequeñas
		var small_wiggle: float = _river_noise.get_noise_1d(param * 0.15 + 1200.0) * ws * 0.035
		# Micro-irregularidades
		var micro: float = _river_noise.get_noise_1d(param * 0.35 + 2000.0) * ws * 0.012
		var offset: float = big_curve + med_curve + small_wiggle + micro
		
		# Suavizar bordes (reducir meandros cerca de los bordes del mapa)
		var edge_fade: float = 1.0
		if t < 0.15: edge_fade = t / 0.15
		elif t > 0.85: edge_fade = (1.0 - t) / 0.15
		offset *= edge_fade
		
		var pt: Vector2 = base_pt + perp_dir * offset
		# Clamp dentro del mapa
		pt.x = clampf(pt.x, 8.0, ws - 8.0)
		pt.y = clampf(pt.y, 8.0, ws - 8.0)
		_river_points.append(pt)
	
	# Precalcular longitudes acumuladas para lookup rápido
	_river_seg_lengths.clear()
	_river_length = 0.0
	_river_seg_lengths.append(0.0)
	for i in range(1, _river_points.size()):
		_river_length += _river_points[i].distance_to(_river_points[i - 1])
		_river_seg_lengths.append(_river_length)
	
	if OS.is_debug_build():
		print("[World] 🏞️ Río planeado: ángulo=%.1f° longitud=%.0f puntos=%d" % [
		rad_to_deg(angle), _river_length, _river_points.size()])


func _get_river_center_at(t_global: float) -> Vector2:
	"""Obtener posición (x,z) del centro del río en t ∈ [0, river_length]."""
	t_global = clampf(t_global, 0.0, _river_length)
	# Búsqueda del segmento correcto
	for i in range(1, _river_seg_lengths.size()):
		if _river_seg_lengths[i] >= t_global:
			var seg_start: float = _river_seg_lengths[i - 1]
			var seg_len: float = _river_seg_lengths[i] - seg_start
			if seg_len < 0.001: return _river_points[i]
			var local_t: float = (t_global - seg_start) / seg_len
			return _river_points[i - 1].lerp(_river_points[i], local_t)
	return _river_points[_river_points.size() - 1]


func _get_nearest_river_t(x: float, z: float) -> float:
	"""Encontrar el t (distancia a lo largo) más cercano al punto (x,z)."""
	var pos := Vector2(x, z)
	var best_dist: float = INF
	var best_t: float = 0.0
	# Búsqueda gruesa por segmentos
	var best_seg: int = 0
	for i in range(_river_points.size()):
		var d: float = pos.distance_squared_to(_river_points[i])
		if d < best_dist:
			best_dist = d
			best_seg = i
	# Refinar: proyectar sobre los 2 segmentos adyacentes
	var start_i: int = maxi(best_seg - 1, 0)
	var end_i: int = mini(best_seg + 1, _river_points.size() - 2)
	best_dist = INF
	for i in range(start_i, end_i + 1):
		var a: Vector2 = _river_points[i]
		var b: Vector2 = _river_points[i + 1]
		var ab: Vector2 = b - a
		var ab_len_sq: float = ab.length_squared()
		if ab_len_sq < 0.001: continue
		var proj_t: float = clampf((pos - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * proj_t
		var d: float = pos.distance_squared_to(closest)
		if d < best_dist:
			best_dist = d
			var seg_start: float = _river_seg_lengths[i]
			var seg_len: float = _river_seg_lengths[i + 1] - seg_start
			best_t = seg_start + seg_len * proj_t
	return best_t


func _get_river_dist(x: float, z: float) -> float:
	"""Distancia perpendicular del punto (x,z) al centro del río."""
	if _river_points.is_empty(): return INF
	var t: float = _get_nearest_river_t(x, z)
	var center: Vector2 = _get_river_center_at(t)
	return Vector2(x, z).distance_to(center)


func _get_river_width_at_t(t: float) -> float:
	"""Anchura variable del río en función de t."""
	return 3.0 + _river_noise.get_noise_1d(t * 0.08 + 400.0) * 1.5


# ── Funciones legacy compatibles (usadas por helpers para detalles) ──
func _get_river_x(z: float) -> float:
	"""Compatibilidad: devuelve X del río para un Z dado buscando el punto más cercano en Z."""
	if _river_points.is_empty(): return world_size * 2.0 * 0.35
	var best_x: float = _river_points[0].x
	var best_dz: float = INF
	for pt in _river_points:
		var dz: float = abs(pt.y - z)
		if dz < best_dz:
			best_dz = dz
			best_x = pt.x
	return best_x

func _get_river_width(z: float) -> float:
	if _river_points.is_empty(): return 3.0
	# Encontrar t correspondiente al Z más cercano
	var best_idx: int = 0
	var best_dz: float = INF
	for i in range(_river_points.size()):
		var dz: float = abs(_river_points[i].y - z)
		if dz < best_dz:
			best_dz = dz
			best_idx = i
	return _get_river_width_at_t(_river_seg_lengths[best_idx])

func _is_river(x: float, z: float) -> bool:
	if _river_points.is_empty(): return false
	var dist: float = _get_river_dist(x, z)
	var t: float = _get_nearest_river_t(x, z)
	var hw: float = _get_river_width_at_t(t) * 0.5 + 0.8
	return dist < hw

func _get_nearest_trib_info(trib: Dictionary, x: float, z: float) -> Dictionary:
	"""Buscar distancia y t al punto más cercano de un tributario. Reutilizable."""
	var pts: PackedVector2Array = trib.get("points", PackedVector2Array())
	if pts.is_empty(): return {"dist": INF, "t": 0.0}
	var pos := Vector2(x, z)
	var best_dist_sq: float = INF
	var best_local_t: float = 0.0
	var total_pts: int = pts.size()
	for i in range(total_pts - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab: Vector2 = b - a
		var ab_len_sq: float = ab.length_squared()
		if ab_len_sq < 0.001: continue
		var proj: float = clampf((pos - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * proj
		var d: float = pos.distance_squared_to(closest)
		if d < best_dist_sq:
			best_dist_sq = d
			best_local_t = (float(i) + proj) / float(total_pts - 1)
	return {"dist": sqrt(best_dist_sq), "t": best_local_t}

func _is_tributary(x: float, z: float) -> bool:
	for trib in _tributaries:
		var info: Dictionary = _get_nearest_trib_info(trib, x, z)
		if info.dist >= INF: continue
		var tw: float = _get_trib_width(trib, info.t)
		if info.dist < tw * 0.5 + 0.4: return true
	return false

func _get_trib_width(trib: Dictionary, t: float) -> float:
	"""Anchura del tributario: angosto al inicio, ancho donde llega al río."""
	var w_start: float = trib.get("width_start", 0.6)
	var w_end: float = trib.get("width_end", 2.5)
	return lerp(w_start, w_end, t * t) + _tributary_noise.get_noise_1d(t * 50.0 + trib.seed * 50.0) * 0.3

# ── Legacy compatibility para get_height flatten ──
func _get_tributary_x(trib: Dictionary, z: float) -> float:
	var pts: PackedVector2Array = trib.get("points", PackedVector2Array())
	if pts.is_empty(): return 0.0
	var pos := Vector2(0.0, z)
	var best_x: float = pts[0].x
	var best_dist: float = INF
	for pt in pts:
		var dz: float = abs(pt.y - z)
		if dz < best_dist:
			best_dist = dz
			best_x = pt.x
	return best_x

func _get_tributary_width(trib: Dictionary, z: float) -> float:
	var pts: PackedVector2Array = trib.get("points", PackedVector2Array())
	if pts.is_empty(): return 1.0
	# Estimar t desde z
	var first_z: float = pts[0].y
	var last_z: float = pts[pts.size() - 1].y
	var range_z: float = abs(last_z - first_z)
	if range_z < 0.1: return 1.0
	var t: float = clampf(abs(z - first_z) / range_z, 0.0, 1.0)
	return _get_trib_width(trib, t)

func _build_river() -> void:
	_plan_tributaries()
	_water_helper.build_river()
func _build_riverbanks(segs: int, step: float) -> void: _water_helper.build_riverbanks(segs, step)


# ════════════════════════════════════════════════════════════
#  TRIBUTARIOS — ramificaciones del río
# ════════════════════════════════════════════════════════════

func _plan_tributaries() -> void:
	if not river_enabled: return
	if _river_points.is_empty(): return
	var ws: float = world_size * 2.0
	var trib_count: int = randi_range(3, 7)
	
	for _t in range(trib_count):
		# Elegir un punto aleatorio en el río para conectar
		var join_t: float = randf_range(0.15, 0.85) * _river_length
		var join_pt: Vector2 = _get_river_center_at(join_t)
		
		# Dirección del río en ese punto (tangente)
		var tangent_pt: Vector2 = _get_river_center_at(join_t + 2.0) - _get_river_center_at(join_t - 2.0)
		if tangent_pt.length_squared() < 0.01: continue
		tangent_pt = tangent_pt.normalized()
		
		# Perpendicular: el tributario sale hacia un lado
		var perp := Vector2(-tangent_pt.y, tangent_pt.x)
		var side: float = [-1.0, 1.0][randi() % 2]
		perp *= side
		
		# Ángulo de salida: el tributario se ramifica con curva
		var branch_dir: Vector2 = perp.rotated(randf_range(-0.4, 0.4))
		
		# Longitud del tributario
		var trib_length: float = randf_range(ws * 0.06, ws * 0.18)
		var origin_pt: Vector2 = join_pt + branch_dir * trib_length
		origin_pt.x = clampf(origin_pt.x, 10.0, ws - 10.0)
		origin_pt.y = clampf(origin_pt.y, 10.0, ws - 10.0)
		
		# Verificar que no se superponga con otros tributarios
		var too_close: bool = false
		for other in _tributaries:
			var other_pts: PackedVector2Array = other.get("points", PackedVector2Array())
			if not other_pts.is_empty():
				if join_pt.distance_to(other_pts[other_pts.size() - 1]) < ws * 0.06:
					too_close = true; break
		if too_close: continue
		
		# Generar puntos del tributario (desde el origen hasta el río)
		var trib_pts: PackedVector2Array = []
		var trib_segs: int = 25
		var trib_seed: int = randi()
		for i in range(trib_segs + 1):
			var lt: float = float(i) / float(trib_segs)
			var base: Vector2 = origin_pt.lerp(join_pt, lt * lt) # Curva cuadrática
			# Meandro perpendicular a la dirección del tributario
			var trib_perp := Vector2(-branch_dir.y, branch_dir.x)
			var wiggle: float = _tributary_noise.get_noise_1d(lt * 50.0 + trib_seed * 100.0) * ws * 0.03 * (1.0 - lt)
			var pt: Vector2 = base + trib_perp * wiggle
			pt.x = clampf(pt.x, 5.0, ws - 5.0)
			pt.y = clampf(pt.y, 5.0, ws - 5.0)
			trib_pts.append(pt)
		
		_tributaries.append({
			"points": trib_pts,
			"seed": trib_seed,
			"width_start": randf_range(0.5, 0.9),
			"width_end": randf_range(2.0, 3.0),
			# Legacy compatibility fields
			"start_z": trib_pts[0].y,
			"end_z": trib_pts[trib_pts.size() - 1].y,
			"origin_x": trib_pts[0].x,
			"side": side,
		})
	if OS.is_debug_build():
		print("[World] 🌊 Tributarios: %d" % _tributaries.size())

func _plan_lakes() -> void:
	var ws: float = world_size * 2.0
	var lake_count: int = 1 # El usuario pidió exactamente 1 lago
	for _i in range(lake_count):
		for _a in range(40):
			var lx: float = randf_range(50, ws - 50)
			var lz: float = randf_range(50, ws - 50)
			var lr: float = randf_range(9, 14)
			
			var dist_center: float = Vector2(lx, lz).distance_to(Vector2(_center.x, _center.z))
			if dist_center < 38.0: continue # No dentro del campamento
			if dist_center > ws * 0.16: continue # Forzado MUY al centro de la isla
			
			if river_enabled and abs(lx - _get_river_x(lz)) < 28.0: continue
			var ok: bool = true
			for other in _lakes:
				if Vector2(lx, lz).distance_to(Vector2(other.center.x, other.center.z)) < 52.0:
					ok = false; break
			if ok:
				# Generar 2-4 lóbulos (elipses) para forma orgánica
				var lobes: Array[Dictionary] = []
				var lobe_count: int = randi_range(2, 4)
				# Lóbulo principal (centrado)
				lobes.append({
					"ox": 0.0, "oz": 0.0,
					"rx": lr * randf_range(0.7, 1.0),
					"rz": lr * randf_range(0.5, 0.8),
					"rot": randf() * TAU
				})
				# Lóbulos adicionales — solapan con el principal
				for _l in range(lobe_count - 1):
					var lang: float = randf() * TAU
					var ldist: float = lr * randf_range(0.3, 0.7)
					lobes.append({
						"ox": cos(lang) * ldist,
						"oz": sin(lang) * ldist,
						"rx": lr * randf_range(0.4, 0.8),
						"rz": lr * randf_range(0.3, 0.6),
						"rot": randf() * TAU
					})
				_lakes.append({
					"center": Vector3(lx, 0, lz),
					"radius": lr,
					"lobes": lobes,
					"seed": randi()
				})
				break

func _get_lake_radius_at(lake: Dictionary, angle: float) -> float:
	"""Radio para construir el mesh: lanzar rayo desde el centro en 'angle',
	   encontrar el punto más lejano que esté dentro de algún lóbulo."""
	var lobes: Array = lake.get("lobes", [])
	if lobes.is_empty():
		return lake.radius
	# Buscar binariamente la distancia máxima en esta dirección
	var lo: float = 0.0
	var hi: float = lake.radius * 2.0
	for _step in range(12): # 12 iteraciones = buena precisión
		var mid: float = (lo + hi) * 0.5
		var px: float = cos(angle) * mid
		var pz: float = sin(angle) * mid
		if _point_in_lobes(px, pz, lobes):
			lo = mid
		else:
			hi = mid
	return lo

func _point_in_lobes(px: float, pz: float, lobes: Array) -> bool:
	"""Verifica si un punto (relativo al centro del lago) está dentro de algún lóbulo."""
	for lobe in lobes:
		var dx: float = px - lobe.ox
		var dz: float = pz - lobe.oz
		# Rotar al espacio local de la elipse
		var ca: float = cos(-lobe.rot)
		var sa: float = sin(-lobe.rot)
		var lx: float = dx * ca - dz * sa
		var lz: float = dx * sa + dz * ca
		# Test de elipse: (lx/rx)² + (lz/rz)² < 1
		var ex: float = lx / lobe.rx
		var ez: float = lz / lobe.rz
		if ex * ex + ez * ez < 1.0:
			return true
	return false

func _is_lake(x: float, z: float) -> bool:
	for lake in _lakes:
		var lc: Vector3 = lake.center
		var px: float = x - lc.x
		var pz: float = z - lc.z
		# Fast reject: si estamos muy lejos, skip
		if px * px + pz * pz > lake.radius * lake.radius * 4.5: continue
		var lobes: Array = lake.get("lobes", [])
		if lobes.is_empty():
			if sqrt(px * px + pz * pz) < lake.radius: return true
		elif _point_in_lobes(px, pz, lobes):
			return true
	return false

func _lake_shore_distance(x: float, z: float) -> float:
	"""Distancia mínima al borde del lago más cercano. Negativo = dentro."""
	var min_dist: float = INF
	for lake in _lakes:
		var lc: Vector3 = lake.center
		var px: float = x - lc.x
		var pz: float = z - lc.z
		var d_center: float = sqrt(px * px + pz * pz)
		if d_center > lake.radius * 3.0: continue
		var lobes: Array = lake.get("lobes", [])
		if lobes.is_empty():
			min_dist = minf(min_dist, d_center - lake.radius)
		else:
			# Distancia mínima a cualquier borde de lóbulo
			for lobe in lobes:
				var dx: float = px - lobe.ox
				var dz: float = pz - lobe.oz
				var ca: float = cos(-lobe.rot)
				var sa: float = sin(-lobe.rot)
				var lx: float = dx * ca - dz * sa
				var lz: float = dx * sa + dz * ca
				var ex: float = lx / lobe.rx
				var ez: float = lz / lobe.rz
				var ed: float = sqrt(ex * ex + ez * ez)
				# Distancia al borde de esta elipse (aproximación)
				var d_lobe: float = sqrt(dx * dx + dz * dz)
				var r_at_dir: float = d_lobe / maxf(ed, 0.01)
				var shore_d: float = d_lobe - r_at_dir
				min_dist = minf(min_dist, shore_d)
	return min_dist

func is_water_at(x: float, z: float) -> bool:
	# Fuera de la isla = agua
	if island_shape and _island_mask(x, z) <= 0.0:
		return true
	# O(1) lookup en caché si está disponible
	if _water_grid_ready:
		var gx: int = int(x / WATER_GRID_RES)
		var gz: int = int(z / WATER_GRID_RES)
		if gx < 0 or gz < 0 or gx >= _water_grid_w or gz >= _water_grid_h:
			return true # Fuera de límites = agua
		return _water_grid[gz * _water_grid_w + gx] == 1
	return _is_water(x, z)

func _build_water_grid() -> void:
	"""Precalcular grilla de agua para O(1) lookups en runtime."""
	var ws: float = world_size * 2.0
	_water_grid_w = int(ws / WATER_GRID_RES) + 1
	_water_grid_h = int(ws / WATER_GRID_RES) + 1
	_water_grid.resize(_water_grid_w * _water_grid_h)
	_water_grid.fill(0)
	
	for gz in range(_water_grid_h):
		for gx in range(_water_grid_w):
			var wx: float = gx * WATER_GRID_RES
			var wz: float = gz * WATER_GRID_RES
			if _is_water(wx, wz):
				_water_grid[gz * _water_grid_w + gx] = 1
	
	_water_grid_ready = true
	if OS.is_debug_build():
		print("[World] 💧 Water grid: %dx%d (%d celdas)" % [_water_grid_w, _water_grid_h, _water_grid_w * _water_grid_h])


func _build_height_grid() -> void:
	"""Precalcular grilla de alturas para O(1) lookups con interpolación bilineal."""
	var ws: float = world_size * 2.0
	_height_grid_w = int(ws / HEIGHT_GRID_RES) + 2 # +2 para margen de interpolación
	_height_grid_h = int(ws / HEIGHT_GRID_RES) + 2
	_height_grid.resize(_height_grid_w * _height_grid_h)
	
	for gz in range(_height_grid_h):
		for gx in range(_height_grid_w):
			var wx: float = gx * HEIGHT_GRID_RES
			var wz: float = gz * HEIGHT_GRID_RES
			_height_grid[gz * _height_grid_w + gx] = get_height(wx, wz)
	
	_height_grid_ready = true
	var mem_kb: float = (_height_grid_w * _height_grid_h * 4) / 1024.0
	if OS.is_debug_build():
		print("[World] ⛰️ Height grid: %dx%d (%.1f KB) — O(1) lookups habilitados" % [_height_grid_w, _height_grid_h, mem_kb])


func get_height_cached(x: float, z: float) -> float:
	"""Altura con interpolación bilineal desde la caché. O(1) en vez de O(n)."""
	if not _height_grid_ready:
		return get_height(x, z)
	
	var fx: float = x / HEIGHT_GRID_RES
	var fz: float = z / HEIGHT_GRID_RES
	var gx: int = int(fx)
	var gz: int = int(fz)
	
	# Clamp a los bordes
	if gx < 0 or gz < 0 or gx >= _height_grid_w - 1 or gz >= _height_grid_h - 1:
		return get_height(x, z) # Fallback para bordes
	
	# Fracciones para interpolación
	var tx: float = fx - float(gx)
	var tz: float = fz - float(gz)
	
	# 4 puntos de la celda
	var h00: float = _height_grid[gz * _height_grid_w + gx]
	var h10: float = _height_grid[gz * _height_grid_w + gx + 1]
	var h01: float = _height_grid[(gz + 1) * _height_grid_w + gx]
	var h11: float = _height_grid[(gz + 1) * _height_grid_w + gx + 1]
	
	# Interpolación bilineal
	var h0: float = h00 + (h10 - h00) * tx
	var h1: float = h01 + (h11 - h01) * tx
	return h0 + (h1 - h0) * tz

func _is_water(x: float, z: float) -> bool:
	if river_enabled:
		if _is_river(x, z): return true
		if _is_tributary(x, z): return true
	if _is_lake(x, z): return true
	
	# Si la altura es menor a 0 (costas/océano de la isla), es agua
	if get_height(x, z) < 0.0: return true
	
	return false

func get_nearest_water(pos: Vector3) -> Vector3:
	var best_water: Vector3 = pos
	var best_dist: float = INF
	for lake in _lakes:
		var d: float = pos.distance_to(lake.center)
		if d < best_dist:
			best_dist = d
			var dir: Vector3 = (pos - lake.center).normalized()
			dir.y = 0
			if dir.length_squared() < 0.01: dir = Vector3(1, 0, 0)
			best_water = lake.center + dir * (lake.radius + 2.0)
			best_water.y = get_height(best_water.x, best_water.z)
	if best_dist > 50.0 and river_enabled:
		for dx in range(-30, 31, 5):
			for dz in range(-30, 31, 5):
				var tx: float = pos.x + dx
				var tz: float = pos.z + dz
				if _is_river(tx, tz):
					var d: float = pos.distance_to(Vector3(tx, 0.0, tz))
					if d < best_dist:
						best_dist = d
						for offset in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
							var shore: Vector3 = Vector3(tx, 0, tz) + offset
							if not _is_river(shore.x, shore.z):
								best_water = shore
								best_water.y = get_height(shore.x, shore.z)
								break
	return best_water

func _build_lakes() -> void: _water_helper.build_lakes()


# ════════════════════════════════════════════════════════════
#  BOSQUES — basados en bioma
# ════════════════════════════════════════════════════════════

func _plant_forests() -> void: _veg_helper.plant_forests()

# ════════════════════════════════════════════════════════════
#  ROCAS — formaciones naturales
# ════════════════════════════════════════════════════════════

func _scatter_rocks() -> void: _veg_helper.scatter_rocks()

# ════════════════════════════════════════════════════════════
#  FLORA — Grass, Flores, Hongos
# ════════════════════════════════════════════════════════════

func _scatter_flora() -> void: _veg_helper.scatter_flora()

# ════════════════════════════════════════════════════════════
#  DETALLES DEL RÍO
# ════════════════════════════════════════════════════════════

func _place_river_details() -> void: _veg_helper.place_river_details()


# ════════════════════════════════════════════════════════════
#  CAMPAMENTO CENTRAL
# ════════════════════════════════════════════════════════════

func _build_camp() -> void: _veg_helper.build_camp()

# ════════════════════════════════════════════════════════════
#  ARBUSTOS DE BAYAS — Recurso de comida
# ════════════════════════════════════════════════════════════

func _place_berry_bushes() -> void: _veg_helper.place_berry_bushes()


func get_berry_patches() -> Array[Dictionary]:
	return berry_patches


# ════════════════════════════════════════════════════════════
#  MINIMAPA — Imagen del terreno
# ════════════════════════════════════════════════════════════

func _generate_minimap_image() -> void: _map_helper.generate_minimap_image()

func get_minimap_texture() -> ImageTexture:
	return _minimap_texture

func get_fog_texture() -> ImageTexture:
	return _fog_texture # Puede ser null si fog está desactivado


#  FOG OF WAR
# ════════════════════════════════════════════════════════════

func _setup_fog_of_war() -> void: _map_helper.setup_fog_of_war()

func _reveal_fog_circle(wx: float, wz: float, radius: int) -> void: _map_helper.reveal_fog_circle(wx, wz, radius)

func reveal_at(world_x: float, world_z: float, radius: int = FOG_REVEAL_RADIUS) -> void:
	_map_helper.reveal_at(world_x, world_z, radius)

# ── Fog reactiva: actualizar solo cuando aldeanos se mueven ──
var _fog_last_positions: Dictionary = {} # villager_name -> Vector2

# DESACTIVADO TEMPORALMENTE — Fog of War
#func _process(delta: float) -> void:
#	if _fog_image == null: return  # Fog no activa
#	
#	_fog_update_timer -= delta
#	if _fog_update_timer > 0.0: return
#	_fog_update_timer = 0.3  # Actualizar fog cada 0.3 segundos
#	
#	# Revelar fog solo para aldeanos que se movieron significativamente
#	var villagers = get_tree().get_nodes_in_group("villagers")
#	for v in villagers:
#		if not is_instance_valid(v): continue
#		if not v.is_alive: continue
#		var pos2 := Vector2(v.global_position.x, v.global_position.z)
#		var vname: String = v.villager_name if v.has_method("get") else str(v.get_instance_id())
#		
#		var last_pos: Vector2 = _fog_last_positions.get(vname, Vector2(-999, -999))
#		if pos2.distance_to(last_pos) > 3.0:  # Solo si se movió >3 unidades
#			_map_helper.reveal_at(v.global_position.x, v.global_position.z, FOG_REVEAL_RADIUS)
#			_fog_last_positions[vname] = pos2
#	
#	# Un solo flush a la GPU
#	_map_helper.flush_fog()


# ════════════════════════════════════════════════════════════
#  UTILIDADES PÚBLICAS
# ════════════════════════════════════════════════════════════

func get_center() -> Vector3:
	return _center

func is_buildable(world_pos: Vector3) -> bool:
	var x: float = world_pos.x
	var z: float = world_pos.z
	var ws: float = world_size * 2.0
	if x < 3 or x > ws - 3 or z < 3 or z > ws - 3: return false
	if _is_water(x, z): return false
	if get_height(x, z) > hill_height * 0.80: return false
	return true

func get_biome_at(world_pos: Vector3) -> String:
	match _get_biome(world_pos.x, world_pos.z):
		Biome.MEADOW: return "meadow"
		Biome.FOREST: return "forest"
		Biome.PINE_FOREST: return "pine_forest"
		Biome.HIGHLANDS: return "highlands"
		Biome.WETLAND: return "wetland"
	return "meadow"


# ════════════════════════════════════════════════════════════
#  INTERNOS
# ════════════════════════════════════════════════════════════

func _make_container(n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	add_child(node)
	return node

func _pick(arr: Array[PackedScene]) -> PackedScene:
	return arr[randi() % arr.size()]

func _extract_mesh(scene: PackedScene) -> Mesh:
	"""Extraer el Mesh de un PackedScene (GLTF/GLB)."""
	var tmp: Node = scene.instantiate()
	var mesh: Mesh = _find_first_mesh(tmp)
	tmp.free()
	return mesh

func _find_first_mesh(node: Node) -> Mesh:
	"""Buscar recursivamente el primer MeshInstance3D."""
	if node is MeshInstance3D and node.mesh:
		return node.mesh
	for child in node.get_children():
		var m: Mesh = _find_first_mesh(child)
		if m: return m
	return null

func _disable_shadows(node: Node) -> void:
	"""Desactivar sombras en todos los MeshInstance3D hijos."""
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows(child)

func _apply_lod_to_container(container: Node3D, max_dist: float) -> void:
	"""Aplicar visibility range a todos los hijos de un contenedor."""
	for child in container.get_children():
		if child is GeometryInstance3D:
			child.visibility_range_end = max_dist
			child.visibility_range_begin = 0.0
		elif child is Node3D:
			for sub in child.get_children():
				if sub is GeometryInstance3D:
					sub.visibility_range_end = max_dist
					sub.visibility_range_begin = 0.0


## ── Carga de assets ─────────────────────────────────────────

func _load_assets() -> void: _assets_helper.load_assets()
