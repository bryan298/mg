extends Node3D
## ═══════════════════════════════════════════════════════════
##  WorldGenerator3D.gd — Generador estilo Farthest Frontier
##  Biomas reales · Terreno con colinas · Río serpenteante
##  Sin decoración genérica — solo lo que tiene sentido
## ═══════════════════════════════════════════════════════════

@export var world_size: int = 100
@export var tree_count: int = 600
@export var rock_count: int = 80
@export var hill_height: float = 3.5
@export var river_enabled: bool = true
@export var render_distance: float = 130.0  # Distancia máxima de visibilidad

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

# ── Fog of War (usados por WorldMapFog helper) ───────────
@warning_ignore("unused_private_class_variable")
var _fog_mesh: MeshInstance3D
@warning_ignore("unused_private_class_variable")
var _fog_image: Image
var _fog_texture: ImageTexture
const FOG_RES: int = 200  # Pixeles de resolución del fog
const FOG_REVEAL_RADIUS: int = 12  # Radio de revelación en pixeles

# ── Contenedores ──────────────────────────────────────────
var _terrain_node:    Node3D
var _water_node:      Node3D
var _forest_node:     Node3D
var _rocks_node:      Node3D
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
const MINIMAP_RES: int = 200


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
	_camp_node    = _make_container("Camp")

	_load_assets()
	_plan_lakes()
	_build_terrain_mesh()
	if river_enabled:
		_build_river()
	_build_lakes()
	_plant_forests()
	_scatter_rocks()
	_place_river_details()
	_build_camp()
	_place_berry_bushes()
	#_setup_fog_of_war()  # DESACTIVADO TEMPORALMENTE
	_generate_minimap_image()
	
	# ── OPTIMIZACIÓN: Visibility Range (LOD) ──
	_apply_lod_to_container(_forest_node, render_distance)
	_apply_lod_to_container(_rocks_node, render_distance * 0.7)
	_apply_lod_to_container(_water_node, render_distance * 0.85)
	
	var total: int = _forest_node.get_child_count() + _rocks_node.get_child_count()
	print("[World] ✅ objetos:%d árboles:%d rocas:%d bayas:%d" % [
		total, _forest_node.get_child_count(), _rocks_node.get_child_count(),
		berry_patches.size()])

# ════════════════════════════════════════════════════════════
#  POSICIÓN DEL CAMPAMENTO
# ════════════════════════════════════════════════════════════

func _find_valid_camp_position() -> void:
	"""Buscar posición para el campamento que NO esté en agua."""
	var ws: float = world_size * 2.0
	for _attempt in range(60):
		var cx: float = randf_range(ws * 0.3, ws * 0.7)
		var cz: float = randf_range(ws * 0.3, ws * 0.7)
		if not _is_water(cx, cz) and get_height(cx, cz) < hill_height * 0.6:
			_center = Vector3(cx, 0, cz)
			print("[World] 🏕️ Campamento en (%.0f, %.0f)" % [cx, cz])
			return
	# Fallback: usar centro pero mover si hay agua
	var fx: float = world_size
	var fz: float = world_size
	for offset in [5, -5, 10, -10, 15, -15, 20, -20]:
		if not _is_water(fx + offset, fz + offset):
			_center = Vector3(fx + offset, 0, fz + offset)
			return
	print("[World] ⚠️ No se encontró posición ideal para el campamento")


# ════════════════════════════════════════════════════════════
func _setup_noise() -> void: _noise_helper.setup_noise()



# ════════════════════════════════════════════════════════════
#  ALTURA — corazón del generador
# ════════════════════════════════════════════════════════════

func get_height(x: float, z: float) -> float:
	# Capa 1: terreno suave base
	var h: float = _height_noise.get_noise_2d(x, z) * 0.6

	# Capa 2: crestas — "ridge noise" = 1 - |n|, da picos filosos
	var ridge: float = 1.0 - abs(_ridge_noise.get_noise_2d(x, z))
	ridge = ridge * ridge  # cuadrar para picos más pronunciados
	h += ridge * 0.5

	# Capa 3: micro detalle
	h += _micro_noise.get_noise_2d(x, z) * 0.08

	# Normalizar a [0, 1] aproximadamente
	h = clampf((h + 0.4) * 0.8, 0.0, 1.0)

	# Escalar
	h *= hill_height

	# ── Aplanar zonas de agua ──
	if river_enabled:
		var rx: float = _get_river_x(z)
		var dist_r: float = abs(x - rx)
		var rw: float = _get_river_width(z) * 0.5
		if dist_r < rw + 14.0:
			var t: float = clampf((dist_r - rw) / 14.0, 0.0, 1.0)
			h *= t * t

	for lake in _lakes:
		var lc: Vector3 = lake.center
		var lr: float = lake.radius
		var test_r: float = lr + 10.0
		var d_sq: float = Vector2(x, z).distance_squared_to(Vector2(lc.x, lc.z))
		if d_sq < test_r * test_r:
			var d: float = sqrt(d_sq)
			var t: float = clampf((d - lr) / 10.0, 0.0, 1.0)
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
	var m: float = _micro_noise.get_noise_2d(x * 3, z * 3) * 0.05

	# Paleta de base por bioma
	var c: Color
	match biome:
		Biome.MEADOW:
			c = Color(0.42, 0.62, 0.23).lerp(Color(0.52, 0.70, 0.28), clampf(m + 0.5, 0, 1))
		Biome.FOREST:
			c = Color(0.25, 0.45, 0.16).lerp(Color(0.32, 0.52, 0.20), clampf(m + 0.5, 0, 1))
		Biome.PINE_FOREST:
			c = Color(0.22, 0.40, 0.18).lerp(Color(0.28, 0.46, 0.22), clampf(m + 0.5, 0, 1))
		Biome.WETLAND:
			c = Color(0.30, 0.50, 0.22).lerp(Color(0.35, 0.55, 0.25), clampf(m + 0.5, 0, 1))
		Biome.HIGHLANDS:
			c = Color(0.48, 0.50, 0.32).lerp(Color(0.58, 0.55, 0.38), clampf(m + 0.5, 0, 1))
		_:
			c = Color(0.42, 0.62, 0.23)

	# Cimas rocosas — gris/marrón si muy alto
	if h > hill_height * 0.80:
		var t: float = clampf((h - hill_height * 0.80) / (hill_height * 0.20), 0.0, 1.0)
		c = c.lerp(Color(0.52, 0.48, 0.40), t * 0.7)

	# Ribera arenosa
	if river_enabled:
		var rx: float = _get_river_x(z)
		var rw: float = _get_river_width(z) * 0.5
		var dr: float = abs(x - rx)
		if dr < rw + 9.0:
			var t: float = clampf(1.0 - (dr - rw) / 9.0, 0.0, 0.8)
			c = c.lerp(Color(0.65, 0.55, 0.36), t)

	for lake in _lakes:
		var lc: Vector3 = lake.center
		var lr: float = lake.radius
		var dl: float = Vector2(x, z).distance_to(Vector2(lc.x, lc.z))
		if dl < lr + 8.0:
			var t: float = clampf(1.0 - (dl - lr) / 8.0, 0.0, 0.75)
			c = c.lerp(Color(0.62, 0.52, 0.34), t)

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
	# Posición base al 35% del ancho para que no corte el centro
	var base: float = ws * 0.35
	# Meandro suave con dos frecuencias
	var curve: float  = _river_noise.get_noise_1d(z * 0.18) * 55.0
	var wiggle: float = _river_noise.get_noise_1d(z * 0.70 + 900.0) * 15.0
	return base + curve + wiggle

func _get_river_width(z: float) -> float:
	# Anchura variable 5–9 unidades
	return 5.5 + _river_noise.get_noise_1d(z * 1.2 + 400.0) * 2.0

func _is_river(x: float, z: float) -> bool:
	return abs(x - _get_river_x(z)) < _get_river_width(z) * 0.5 + 1.5

func _build_river() -> void: _water_helper.build_river()
func _build_riverbanks(segs: int, step: float) -> void: _water_helper.build_riverbanks(segs, step)


# ════════════════════════════════════════════════════════════
#  LAGOS
# ════════════════════════════════════════════════════════════

func _plan_lakes() -> void:
	var ws: float = world_size * 2.0
	for _i in range(randi_range(1, 3)):
		for _a in range(40):
			var lx: float = randf_range(25, ws - 25)
			var lz: float = randf_range(25, ws - 25)
			var lr: float = randf_range(9, 16)
			if Vector2(lx, lz).distance_to(Vector2(_center.x, _center.z)) < 38.0: continue
			if river_enabled and abs(lx - _get_river_x(lz)) < 28.0: continue
			var ok: bool = true
			for other in _lakes:
				if Vector2(lx, lz).distance_to(Vector2(other.center.x, other.center.z)) < 52.0:
					ok = false; break
			if ok:
				_lakes.append({"center": Vector3(lx, 0, lz), "radius": lr})
				break

func _is_lake(x: float, z: float) -> bool:
	for lake in _lakes:
		var d: float = Vector2(x, z).distance_to(Vector2(lake.center.x, lake.center.z))
		if d < lake.radius: return true
	return false

func is_water_at(x: float, z: float) -> bool:
	return _is_water(x, z)

func _is_water(x: float, z: float) -> bool:
	if river_enabled and _is_river(x, z): return true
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