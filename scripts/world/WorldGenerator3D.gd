extends Node3D
## ═══════════════════════════════════════════════════════════
##  WorldGenerator3D.gd — Generador estilo Farthest Frontier
##  Biomas reales · Terreno con colinas · Río serpenteante
##  Sin decoración genérica — solo lo que tiene sentido
## ═══════════════════════════════════════════════════════════

@export var world_size: int = 250
@export var tree_count: int = 8000
@export var rock_count: int = 500
@export var hill_height: float = 8.0
@export var river_enabled: bool = true
@export var render_distance: float = 180.0  # Distancia máxima de visibilidad

# ── Assets (usados por WorldAssets/WorldVegetation helpers) ──
@warning_ignore("unused_private_class_variable")
var _tree_scenes:      Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _pine_scenes:      Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _rock_scenes:      Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _stone_scenes:     Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _bush_scenes:      Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _stump_scenes:     Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _log_scenes:       Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _lily_scenes:      Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _bridge_scenes:    Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _campfire_scene:   PackedScene = null
@warning_ignore("unused_private_class_variable")
var _canoe_scene:      PackedScene = null
@warning_ignore("unused_private_class_variable")
var _tent_scene:       PackedScene = null
@warning_ignore("unused_private_class_variable")
var _grass_scenes:     Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _flower_scenes:    Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _mushroom_scenes:  Array[PackedScene] = []
@warning_ignore("unused_private_class_variable")
var _plant_scenes:     Array[PackedScene] = []

# ── Fog of War (usados por WorldMapFog helper) ───────────
@warning_ignore("unused_private_class_variable")
var _fog_mesh: MeshInstance3D
@warning_ignore("unused_private_class_variable")
var _fog_image: Image
var _fog_texture: ImageTexture
@warning_ignore("unused_private_class_variable")
var _fog_dirty: bool = false  # Marca si hay cambios pendientes de enviar a GPU
var _fog_update_timer: float = 0.0
const FOG_RES: int = 200
const FOG_REVEAL_RADIUS: int = 12

# ── Contenedores ──────────────────────────────────────────
var _terrain_node:    Node3D
var _water_node:      Node3D
var _forest_node:     Node3D
var _rocks_node:      Node3D
var _flora_node:      Node3D
var _camp_node:       Node3D

# ── Noise layers ──────────────────────────────────────────
var _height_noise:    FastNoiseLite   # Forma general del terreno
var _ridge_noise:     FastNoiseLite   # Crestas y valles pronunciados
var _micro_noise:     FastNoiseLite   # Detalle fino de superficie
var _biome_noise:     FastNoiseLite   # Qué bioma hay donde
@warning_ignore("unused_private_class_variable")
var _forest_noise:    FastNoiseLite   # Densidad del bosque
var _river_noise:     FastNoiseLite   # Meandro del río
var _moisture_noise:  FastNoiseLite   # Humedad → color del suelo
@warning_ignore("unused_private_class_variable")
var _lake_noise:      FastNoiseLite   # Deformación orgánica de lagos
@warning_ignore("unused_private_class_variable")
var _tributary_noise: FastNoiseLite   # Meandro de tributarios
var _tributaries: Array[Dictionary] = []  # [{start_z, end_z, side, seed}]

var _center: Vector3
var _lakes: Array[Dictionary] = []
var _river_seed: int = 0
var _water_helper: WorldWater = null
var _veg_helper: WorldVegetation = null
var _map_helper: WorldMapFog = null
var _terrain_helper: WorldTerrain = null
var _assets_helper: WorldAssets = null
var _noise_helper: WorldNoise = null


# ── Gameplay data ────────────────────────────────────────
var berry_patches: Array[Dictionary] = []  # [{center: Vector3, bushes: [Node3D], berries: int}]
@warning_ignore("unused_private_class_variable")
var _minimap_image: Image
var _minimap_texture: ImageTexture
const MINIMAP_RES: int = 300

# ── Caché de agua espacial (O(1) lookups) ───────────────────
const WATER_GRID_RES: float = 2.0  # 1 celda = 2×2 unidades
var _water_grid: PackedByteArray  # 0 = tierra, 1 = agua
var _water_grid_w: int = 0
var _water_grid_h: int = 0
var _water_grid_ready: bool = false


func _ready() -> void:
	# Seed basado en tiempo real — garantiza mapa diferente cada vez
	var master_seed: int = int(Time.get_unix_time_from_system() * 1000) % 2147483647
	seed(master_seed)
	print("[World] 🎲 Seed: %d" % master_seed)
	_water_helper = WorldWater.new(self)
	_veg_helper = WorldVegetation.new(self)
	_map_helper = WorldMapFog.new(self)
	_terrain_helper = WorldTerrain.new(self)
	_assets_helper = WorldAssets.new(self)
	_noise_helper = WorldNoise.new(self)
	_river_seed = randi()
	_center = Vector3(world_size, 0, world_size)
	add_to_group("world")

	_setup_noise()

	# Buscar posición de campamento NO en agua
	_find_valid_camp_position()

	_terrain_node = _make_container("Terrain")
	_water_node   = _make_container("Water")
	_forest_node  = _make_container("Forest")
	_rocks_node   = _make_container("Rocks")
	_flora_node   = _make_container("Flora")
	_camp_node    = _make_container("Camp")

	_load_assets()
	_plan_lakes()
	_build_terrain_mesh()
	if river_enabled:
		_build_river()
	_build_lakes()
	_plant_forests()
	_scatter_rocks()
	_scatter_flora()
	_place_river_details()
	_build_camp()
	_place_berry_bushes()
	#_setup_fog_of_war()  # Fog reactiva — flush en _process()  # DESACTIVADO TEMPORALMENTE
	_generate_minimap_image()
	_build_water_grid()  # Caché O(1) para is_water_at()
	
	# ── OPTIMIZACIÓN: Visibility Range (LOD) ──
	_apply_lod_to_container(_forest_node, render_distance)
	_apply_lod_to_container(_rocks_node, render_distance * 0.7)
	_apply_lod_to_container(_flora_node, render_distance * 0.5)
	_apply_lod_to_container(_water_node, render_distance * 0.85)
	
	var total: int = _forest_node.get_child_count() + _rocks_node.get_child_count()
	print("[World] ✅ objetos:%d árboles:%d rocas:%d bayas:%d" % [
		total, _forest_node.get_child_count(), _rocks_node.get_child_count(),
		berry_patches.size()])

# ════════════════════════════════════════════════════════════
#  POSICIÓN DEL CAMPAMENTO
# ════════════════════════════════════════════════════════════

func _find_valid_camp_position() -> void:
	"""Buscar posición para el campamento lejos del agua y bordes."""
	var ws: float = world_size * 2.0
	var min_water_dist: float = 35.0  # Mínimo 35 unidades del agua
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
		print("[World] 🏕️ Campamento en (%.0f, %.0f) score=%.2f" % [_center.x, _center.z, best_score])
	else:
		print("[World] ⚠️ Campamento en posición por defecto")


# ════════════════════════════════════════════════════════════
func _setup_noise() -> void: _noise_helper.setup_noise()



# ════════════════════════════════════════════════════════════
#  ALTURA — corazón del generador
# ════════════════════════════════════════════════════════════

func get_height(x: float, z: float) -> float:
	# Capa 1: terreno suave base — amplitud mayor
	var h: float = _height_noise.get_noise_2d(x, z) * 0.8

	# Capa 2: crestas — "ridge noise" = 1 - |n|, da picos filosos
	var ridge: float = 1.0 - abs(_ridge_noise.get_noise_2d(x, z))
	ridge = ridge * ridge * ridge  # cubo para picos más dramáticos
	h += ridge * 0.7

	# Capa 3: detalle medio — ondulaciones visibles
	h += _micro_noise.get_noise_2d(x, z) * 0.12

	# Normalizar a [0, 1] con más rango dinámico
	h = clampf((h + 0.3) * 0.65, 0.0, 1.0)

	# Curva de potencia: más valles bajos y picos altos
	h = h * h * (3.0 - 2.0 * h)  # smoothstep — mantiene valles planos, picos pronunciados

	# Escalar a hill_height
	h *= hill_height

	# ── Aplanar zonas de agua ──
	if river_enabled:
		var rx: float = _get_river_x(z)
		var dist_r: float = abs(x - rx)
		var rw: float = _get_river_width(z) * 0.5
		if dist_r < rw + 10.0:
			var t: float = clampf((dist_r - rw) / 10.0, 0.0, 1.0)
			h *= t * t

		# Aplanar tributarios
		for trib in _tributaries:
			if z < trib.start_z - 5 or z > trib.end_z + 5: continue
			var tx: float = _get_tributary_x(trib, clampf(z, trib.start_z, trib.end_z))
			var tw: float = _get_tributary_width(trib, clampf(z, trib.start_z, trib.end_z)) * 0.5
			var dt: float = abs(x - tx)
			if dt < tw + 7.0:
				var t: float = clampf((dt - tw) / 7.0, 0.0, 1.0)
				h *= t * t

	# Aplanar lagos org\u00e1nicos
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

enum Biome { MEADOW, FOREST, HIGHLANDS, WETLAND, PINE_FOREST }

func _get_biome(x: float, z: float) -> Biome:
	var b: float = _biome_noise.get_noise_2d(x, z)
	var m: float = _moisture_noise.get_noise_2d(x, z)
	var h: float = get_height(x, z)

	if h > hill_height * 0.72: return Biome.HIGHLANDS
	if m > 0.20 and b < 0.0:   return Biome.WETLAND
	if b > 0.25:                return Biome.PINE_FOREST
	if b > 0.0:                 return Biome.FOREST
	return Biome.MEADOW


func _get_ground_color(x: float, z: float) -> Color:
	var biome: Biome = _get_biome(x, z)
	var h: float = get_height(x, z)
	var m: float = _micro_noise.get_noise_2d(x * 3, z * 3) * 0.15  # ↑ Más variación (antes 0.05)
	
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

	# Ribera arenosa
	if river_enabled:
		var rx: float = _get_river_x(z)
		var rw: float = _get_river_width(z) * 0.5
		var dr: float = abs(x - rx)
		if dr < rw + 6.0:
			var t: float = clampf(1.0 - (dr - rw) / 6.0, 0.0, 0.8)
			c = c.lerp(Color(0.62, 0.52, 0.34), t)

		# Ribera de tributarios
		for trib in _tributaries:
			if z < trib.start_z or z > trib.end_z: continue
			var tx: float = _get_tributary_x(trib, z)
			var tw: float = _get_tributary_width(trib, z) * 0.5
			var dt: float = abs(x - tx)
			if dt < tw + 4.0:
				var t: float = clampf(1.0 - (dt - tw) / 4.0, 0.0, 0.6)
				c = c.lerp(Color(0.58, 0.48, 0.32), t)

	# Ribera de lagos orgánicos
	var lake_sd: float = _lake_shore_distance(x, z)
	if lake_sd < 8.0:
		var t: float = clampf(1.0 - lake_sd / 8.0, 0.0, 0.75)
		c = c.lerp(Color(0.58, 0.48, 0.32), t)

	return c


# ════════════════════════════════════════════════════════════
#  TERRENO MESH
# ════════════════════════════════════════════════════════════

func _build_terrain_mesh() -> void: _terrain_helper.build_terrain_mesh()

# ════════════════════════════════════════════════════════════
#  RÍO
# ════════════════════════════════════════════════════════════

func _get_river_x(z: float) -> float:
	var ws: float = world_size * 2.0
	# Posición base al 30-40% del ancho
	var base: float = ws * 0.35
	# Múltiples capas de meandro para curvas S naturales
	# Capa 1: curvas amplias y lentas (meandros grandes)
	var big_curve: float = _river_noise.get_noise_1d(z * 0.008) * ws * 0.22
	# Capa 2: curvas medianas
	var med_curve: float = _river_noise.get_noise_1d(z * 0.025 + 500.0) * ws * 0.10
	# Capa 3: ondulaciones pequeñas
	var small_wiggle: float = _river_noise.get_noise_1d(z * 0.06 + 1200.0) * ws * 0.04
	# Capa 4: micro-variación
	var micro: float = _river_noise.get_noise_1d(z * 0.15 + 2000.0) * ws * 0.015
	var result: float = base + big_curve + med_curve + small_wiggle + micro
	# Mantener dentro del mapa con margen
	return clampf(result, 15.0, ws - 15.0)

func _get_river_width(z: float) -> float:
	# Anchura variable 2–4.5 unidades (río más delgado y natural)
	return 3.0 + _river_noise.get_noise_1d(z * 1.2 + 400.0) * 1.5

func _is_river(x: float, z: float) -> bool:
	return abs(x - _get_river_x(z)) < _get_river_width(z) * 0.5 + 0.8

func _is_tributary(x: float, z: float) -> bool:
	for trib in _tributaries:
		if z < trib.start_z or z > trib.end_z: continue
		var tx: float = _get_tributary_x(trib, z)
		var tw: float = _get_tributary_width(trib, z)
		if abs(x - tx) < tw * 0.5 + 0.4: return true
	return false

func _get_tributary_x(trib: Dictionary, z: float) -> float:
	var t: float = (z - trib.start_z) / (trib.end_z - trib.start_z)
	# Interpolar desde el origen hasta el río principal con curva
	var river_x: float = _get_river_x(trib.end_z)
	var base_x: float = lerp(trib.origin_x, river_x, t * t)  # curva cuadrática
	# Meandro suave — escalar con el tamaño del mapa
	var ws: float = world_size * 2.0
	var wiggle: float = _tributary_noise.get_noise_1d(z * 0.04 + trib.seed * 100.0) * ws * 0.04 * (1.0 - t)
	return base_x + wiggle

func _get_tributary_width(trib: Dictionary, z: float) -> float:
	var t: float = (z - trib.start_z) / (trib.end_z - trib.start_z)
	# Se ensancha al acercarse al río principal (0.8 → 2.5)
	return lerp(0.8, 2.5, t) + _tributary_noise.get_noise_1d(z * 1.5 + trib.seed * 50.0) * 0.4

func _build_river() -> void:
	_plan_tributaries()
	_water_helper.build_river()
func _build_riverbanks(segs: int, step: float) -> void: _water_helper.build_riverbanks(segs, step)


# ════════════════════════════════════════════════════════════
#  LAGOS
# ════════════════════════════════════════════════════════════

func _plan_tributaries() -> void:
	if not river_enabled: return
	var ws: float = world_size * 2.0
	var trib_count: int = randi_range(3, 6)  # Más tributarios para mapa grande
	for _t in range(trib_count):
		var end_z: float = randf_range(ws * 0.1, ws * 0.9)
		var river_x: float = _get_river_x(end_z)
		var side: float = [-1.0, 1.0][randi() % 2]
		var length: float = randf_range(ws * 0.08, ws * 0.20)  # Escalar con mapa
		var start_z: float = end_z - length * randf_range(0.6, 1.0)
		# Algunos tributarios vienen desde abajo
		if randf() < 0.4:
			start_z = end_z + length * randf_range(0.6, 1.0)
			var tmp: float = start_z
			start_z = end_z
			end_z = tmp
		start_z = clampf(start_z, 8, ws - 8)
		end_z = clampf(end_z, 8, ws - 8)
		if abs(end_z - start_z) < 15: continue  # Muy corto
		var origin_x: float = river_x + side * randf_range(ws * 0.06, ws * 0.18)
		origin_x = clampf(origin_x, 12, ws - 12)
		# Evitar que se superpongan
		var too_close: bool = false
		for other in _tributaries:
			if abs(end_z - other.end_z) < ws * 0.08: too_close = true; break
		if too_close: continue
		_tributaries.append({
			"start_z": minf(start_z, end_z),
			"end_z": maxf(start_z, end_z),
			"origin_x": origin_x, "side": side,
			"seed": randi()
		})
	print("[World] 🌊 Tributarios: %d" % _tributaries.size())

func _plan_lakes() -> void:
	var ws: float = world_size * 2.0
	var lake_count: int = randi_range(2, 5)  # Más lagos para mapa grande
	for _i in range(lake_count):
		for _a in range(40):
			var lx: float = randf_range(25, ws - 25)
			var lz: float = randf_range(25, ws - 25)
			var lr: float = randf_range(7, 12)
			if Vector2(lx, lz).distance_to(Vector2(_center.x, _center.z)) < 38.0: continue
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
	for _step in range(12):  # 12 iteraciones = buena precisión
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
	# O(1) lookup en caché si está disponible
	if _water_grid_ready:
		var gx: int = int(x / WATER_GRID_RES)
		var gz: int = int(z / WATER_GRID_RES)
		if gx < 0 or gz < 0 or gx >= _water_grid_w or gz >= _water_grid_h:
			return false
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
	print("[World] 💧 Water grid: %dx%d (%d celdas)" % [_water_grid_w, _water_grid_h, _water_grid_w * _water_grid_h])

func _is_water(x: float, z: float) -> bool:
	if river_enabled:
		if _is_river(x, z): return true
		if _is_tributary(x, z): return true
	return _is_lake(x, z)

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
						for offset in [Vector3(3,0,0), Vector3(-3,0,0), Vector3(0,0,3), Vector3(0,0,-3)]:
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
	return _fog_texture  # Puede ser null si fog está desactivado


#  FOG OF WAR
# ════════════════════════════════════════════════════════════

func _setup_fog_of_war() -> void: _map_helper.setup_fog_of_war()

func _reveal_fog_circle(wx: float, wz: float, radius: int) -> void: _map_helper.reveal_fog_circle(wx, wz, radius)

func reveal_at(world_x: float, world_z: float, radius: int = FOG_REVEAL_RADIUS) -> void:
	_map_helper.reveal_at(world_x, world_z, radius)

# ── Fog reactiva: actualizar solo cuando aldeanos se mueven ──
var _fog_last_positions: Dictionary = {}  # villager_name -> Vector2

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
		Biome.MEADOW:      return "meadow"
		Biome.FOREST:      return "forest"
		Biome.PINE_FOREST: return "pine_forest"
		Biome.HIGHLANDS:   return "highlands"
		Biome.WETLAND:     return "wetland"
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