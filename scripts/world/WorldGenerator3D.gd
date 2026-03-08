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

# ── Assets ────────────────────────────────────────────────
var _tree_scenes:      Array[PackedScene] = []
var _pine_scenes:      Array[PackedScene] = []
var _rock_scenes:      Array[PackedScene] = []
var _stone_scenes:     Array[PackedScene] = []
var _bush_scenes:      Array[PackedScene] = []
var _stump_scenes:     Array[PackedScene] = []
var _log_scenes:       Array[PackedScene] = []
var _lily_scenes:      Array[PackedScene] = []
var _bridge_scenes:    Array[PackedScene] = []
var _campfire_scene:   PackedScene = null
var _canoe_scene:      PackedScene = null
var _tent_scene:       PackedScene = null

# ── Fog of War ────────────────────────────────────────────
var _fog_mesh: MeshInstance3D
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
var _forest_noise:    FastNoiseLite   # Densidad del bosque
var _river_noise:     FastNoiseLite   # Meandro del río
var _moisture_noise:  FastNoiseLite   # Humedad → color del suelo

var _center: Vector3
var _lakes: Array[Dictionary] = []
var _river_seed: int = 0

# ── Gameplay data ────────────────────────────────────────
var berry_patches: Array[Dictionary] = []  # [{center: Vector3, bushes: [Node3D], berries: int}]
var _minimap_image: Image
var _minimap_texture: ImageTexture
const MINIMAP_RES: int = 200


func _ready() -> void:
	# Seed basado en tiempo real — garantiza mapa diferente cada vez
	var master_seed: int = int(Time.get_unix_time_from_system() * 1000) % 2147483647
	seed(master_seed)
	print("[World] 🎲 Seed: %d" % master_seed)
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
	var cx: float = world_size
	var cz: float = world_size
	for offset in [5, -5, 10, -10, 15, -15, 20, -20]:
		if not _is_water(cx + offset, cz + offset):
			_center = Vector3(cx + offset, 0, cz + offset)
			return
	print("[World] ⚠️ No se encontró posición ideal para el campamento")


# ════════════════════════════════════════════════════════════
#  NOISE SETUP
# ════════════════════════════════════════════════════════════

func _setup_noise() -> void:
	# Terreno base — ondulado suave, escala media
	_height_noise = _make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.005, 5)

	# Crestas — hace que las montañas sean más nítidas
	_ridge_noise  = _make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.009, 4)

	# Micro bumps — imperfecciones en el suelo
	_micro_noise  = _make_noise(FastNoiseLite.TYPE_SIMPLEX,        randi(), 0.04,  2)

	# Bioma — transiciones lentas y amplias
	_biome_noise  = _make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.003, 3)

	# Bosque — parches irregulares
	_forest_noise = _make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.007, 4)

	# Río — meandro lento
	_river_noise  = _make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, _river_seed, 0.01, 3)

	# Humedad
	_moisture_noise = _make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.006, 3)


func _make_noise(type: int, seed: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = octaves
	return n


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

func _build_terrain_mesh() -> void:
	var ws: float = world_size * 2.0
	var res: int = 100  # Balance calidad/rendimiento (100 = 40K tris)
	var step: float = ws / float(res)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for gx in range(res):
		for gz in range(res):
			var x0: float = gx * step
			var z0: float = gz * step
			var x1: float = x0 + step
			var z1: float = z0 + step

			var p: Array[Vector3] = [
				Vector3(x0, get_height(x0, z0), z0),
				Vector3(x1, get_height(x1, z0), z0),
				Vector3(x0, get_height(x0, z1), z1),
				Vector3(x1, get_height(x1, z1), z1),
			]
			var col: Array[Color] = [
				_get_ground_color(x0, z0),
				_get_ground_color(x1, z0),
				_get_ground_color(x0, z1),
				_get_ground_color(x1, z1),
			]

			var n1: Vector3 = (p[1]-p[0]).cross(p[2]-p[0]).normalized()
			st.set_normal(n1)
			st.set_color(col[0]); st.add_vertex(p[0])
			st.set_color(col[1]); st.add_vertex(p[1])
			st.set_color(col[2]); st.add_vertex(p[2])

			var n2: Vector3 = (p[3]-p[1]).cross(p[2]-p[1]).normalized()
			st.set_normal(n2)
			st.set_color(col[1]); st.add_vertex(p[1])
			st.set_color(col[3]); st.add_vertex(p[3])
			st.set_color(col[2]); st.add_vertex(p[2])

	var mi := MeshInstance3D.new()
	mi.name = "GroundMesh"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	_terrain_node.add_child(mi)
	mi.create_trimesh_collision()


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

func _build_river() -> void:
	var ws: float = world_size * 2.0
	var segs: int = 80
	var step: float = ws / float(segs)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(segs):
		var z0: float = i * step
		var z1: float = (i + 1) * step
		var x0: float = _get_river_x(z0)
		var x1: float = _get_river_x(z1)
		var hw0: float = _get_river_width(z0) * 0.5
		var hw1: float = _get_river_width(z1) * 0.5
		var y: float = 0.05

		var a := Vector3(x0 - hw0, y, z0)
		var b := Vector3(x0 + hw0, y, z0)
		var c := Vector3(x1 - hw1, y, z1)
		var d := Vector3(x1 + hw1, y, z1)
		st.set_normal(Vector3.UP)
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)

	var mi := MeshInstance3D.new()
	mi.name = "RiverMesh"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.48, 0.72, 0.92)
	mat.roughness = 0.04
	mat.metallic = 0.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.18, 0.38)
	mat.emission_energy_multiplier = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	_water_node.add_child(mi)

	# Riberas de arena/grava
	_build_riverbanks(segs, step)

func _build_riverbanks(segs: int, step: float) -> void:
	for side in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var z0: float = i * step
			var z1: float = (i + 1) * step
			var x0: float = _get_river_x(z0)
			var x1: float = _get_river_x(z1)
			var hw0: float = _get_river_width(z0) * 0.5
			var hw1: float = _get_river_width(z1) * 0.5
			var bw: float = randf_range(2.5, 4.5)
			var inner0 := Vector3(x0 + hw0 * side, 0.025, z0)
			var outer0 := Vector3(x0 + (hw0 + bw) * side, 0.025, z0)
			var inner1 := Vector3(x1 + hw1 * side, 0.025, z1)
			var outer1 := Vector3(x1 + (hw1 + bw) * side, 0.025, z1)
			st.set_normal(Vector3.UP)
			st.add_vertex(inner0); st.add_vertex(outer0); st.add_vertex(inner1)
			st.add_vertex(outer0); st.add_vertex(outer1); st.add_vertex(inner1)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.58, 0.50, 0.34)
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		_water_node.add_child(mi)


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
	"""API pública: verifica si hay agua (lago o río) en esta posición"""
	return _is_water(x, z)

func _is_water(x: float, z: float) -> bool:
	if river_enabled and _is_river(x, z): return true
	return _is_lake(x, z)


func get_nearest_water(pos: Vector3) -> Vector3:
	"""Encontrar la ORILLA de agua más cercana (no el centro)."""
	var best_water: Vector3 = pos
	var best_dist: float = INF
	# Buscar lagos — retornar punto en la orilla, no el centro
	for lake in _lakes:
		var d: float = pos.distance_to(lake.center)
		if d < best_dist:
			best_dist = d
			# Calcular punto en la orilla: dirección del centro al aldeano
			var dir: Vector3 = (pos - lake.center).normalized()
			dir.y = 0
			if dir.length_squared() < 0.01:
				dir = Vector3(1, 0, 0)
			# Punto justo fuera del lago (radio + 2 unidades)
			best_water = lake.center + dir * (lake.radius + 2.0)
			best_water.y = get_height(best_water.x, best_water.z)
	# Si no hay lagos cercanos, buscar río
	if best_dist > 50.0 and river_enabled:
		for dx in range(-30, 31, 5):
			for dz in range(-30, 31, 5):
				var tx: float = pos.x + dx
				var tz: float = pos.z + dz
				if _is_river(tx, tz):
					var d: float = pos.distance_to(Vector3(tx, 0.0, tz))
					if d < best_dist:
						best_dist = d
						# Buscar tierra firme cerca del punto de río
						for offset in [Vector3(3,0,0), Vector3(-3,0,0), Vector3(0,0,3), Vector3(0,0,-3)]:
							var shore: Vector3 = Vector3(tx, 0, tz) + offset
							if not _is_river(shore.x, shore.z):
								best_water = shore
								best_water.y = get_height(shore.x, shore.z)
								break
	return best_water

func _build_lakes() -> void:
	for lake in _lakes:
		var lc: Vector3 = lake.center
		var lr: float = lake.radius
		var segs: int = 56

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var a0: float = float(i) / float(segs) * TAU
			var a1: float = float(i+1) / float(segs) * TAU
			var r0: float = lr + _micro_noise.get_noise_2d(cos(a0)*8, sin(a0)*8) * lr * 0.28
			var r1: float = lr + _micro_noise.get_noise_2d(cos(a1)*8, sin(a1)*8) * lr * 0.28
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(lc.x, 0.05, lc.z))
			st.add_vertex(Vector3(lc.x + cos(a0)*r0, 0.05, lc.z + sin(a0)*r0))
			st.add_vertex(Vector3(lc.x + cos(a1)*r1, 0.05, lc.z + sin(a1)*r1))
		var mi := MeshInstance3D.new()
		mi.name = "Lake"
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.42, 0.65, 0.90)
		mat.roughness = 0.04
		mat.metallic = 0.4
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.05, 0.18, 0.38)
		mat.emission_energy_multiplier = 0.3
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		_water_node.add_child(mi)

		# Lirios
		if not _lily_scenes.is_empty():
			for _l in range(randi_range(4, 10)):
				var ang: float = randf() * TAU
				var rd: float = randf_range(1.5, lr * 0.65)
				var lily: Node3D = _pick(_lily_scenes).instantiate()
				lily.position = Vector3(lc.x + cos(ang)*rd, 0.06, lc.z + sin(ang)*rd)
				lily.rotation.y = randf() * TAU
				lily.scale = Vector3.ONE * randf_range(0.9, 1.4)
				_water_node.add_child(lily)


# ════════════════════════════════════════════════════════════
#  BOSQUES — basados en bioma
# ════════════════════════════════════════════════════════════

func _plant_forests() -> void:
	var ws: float = world_size * 2.0
	
	# Combinar todas las escenas de árboles
	var all_scenes: Array[PackedScene] = []
	all_scenes.append_array(_tree_scenes)
	all_scenes.append_array(_pine_scenes)
	if all_scenes.is_empty(): return
	
	# ── Paso 1: Calcular posiciones y agrupar por modelo ──
	var scene_transforms: Dictionary = {}  # scene_index → Array[Transform3D]
	var placed: int = 0
	var attempts: int = 0

	while placed < tree_count and attempts < tree_count * 10:
		attempts += 1
		var x: float = randf_range(5, ws - 5)
		var z: float = randf_range(5, ws - 5)

		if _is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(_center.x, _center.z)) < 16.0: continue

		var fv: float = _forest_noise.get_noise_2d(x, z)
		var biome: Biome = _get_biome(x, z)

		var prob: float = 0.0
		match biome:
			Biome.FOREST:      prob = 0.75
			Biome.PINE_FOREST: prob = 0.80
			Biome.HIGHLANDS:   prob = 0.30
			Biome.MEADOW:      prob = 0.12
			Biome.WETLAND:     prob = 0.25

		if fv > 0.1:   prob *= 1.5
		elif fv < -0.2: prob *= 0.2
		if randf() > prob: continue

		var h: float = get_height(x, z)
		if h > hill_height * 0.85: continue

		# Elegir escena según bioma
		var use_pine: bool = (biome == Biome.PINE_FOREST or biome == Biome.HIGHLANDS) and not _pine_scenes.is_empty()
		var pool: Array[PackedScene] = _pine_scenes if use_pine else _tree_scenes
		if pool.is_empty(): pool = all_scenes
		var scene_idx: int = all_scenes.find(pool[randi() % pool.size()])

		# Crear Transform3D (rotación + escala + posición)
		var sc: float = randf_range(0.9, 1.9)
		if fv > 0.15: sc *= 1.2
		var sy: float = sc * randf_range(0.88, 1.15)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

		# Tocones (pocos, nodos individuales está ok)
		if not _stump_scenes.is_empty() and randf() < 0.06:
			var spos := Vector3(x + randf_range(-3,3), 0, z + randf_range(-3,3))
			spos.y = get_height(spos.x, spos.z)
			if not _is_water(spos.x, spos.z):
				var stump: Node3D = _pick(_stump_scenes).instantiate()
				stump.position = spos
				stump.rotation.y = randf() * TAU
				_disable_shadows(stump)
				_forest_node.add_child(stump)

		# Troncos caídos (pocos, nodos individuales ok)
		if not _log_scenes.is_empty() and randf() < 0.04 and fv > 0.15:
			var lpos := Vector3(x + randf_range(-4,4), 0, z + randf_range(-4,4))
			lpos.y = get_height(lpos.x, lpos.z)
			if not _is_water(lpos.x, lpos.z):
				var lg: Node3D = _pick(_log_scenes).instantiate()
				lg.position = lpos
				lg.rotation.y = randf() * TAU
				lg.scale = Vector3.ONE * randf_range(0.7, 1.3)
				_disable_shadows(lg)
				_forest_node.add_child(lg)

	# ── Paso 2: Crear MultiMesh por cada tipo de árbol ──
	for scene_idx in scene_transforms:
		var scene: PackedScene = all_scenes[scene_idx]
		var mesh: Mesh = _extract_mesh(scene)
		if not mesh: continue

		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh

		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = render_distance
		_forest_node.add_child(mmi)

	print("[World] 🌲 MultiMesh: %d tipos de árbol, %d instancias totales" % [
		scene_transforms.size(), placed])


# ════════════════════════════════════════════════════════════
#  ROCAS — formaciones naturales
# ════════════════════════════════════════════════════════════

func _scatter_rocks() -> void:
	var ws: float = world_size * 2.0
	var all_rocks: Array[PackedScene] = []
	all_rocks.append_array(_rock_scenes)
	all_rocks.append_array(_stone_scenes)
	if all_rocks.is_empty(): return

	# ── Paso 1: Calcular posiciones agrupadas por modelo ──
	var scene_transforms: Dictionary = {}  # scene_index → Array[Transform3D]

	# Grupos de rocas
	var groups: int = randi_range(8, 14)
	for _g in range(groups):
		var gx: float = randf_range(12, ws - 12)
		var gz: float = randf_range(12, ws - 12)
		if _is_water(gx, gz): continue
		if Vector2(gx, gz).distance_to(Vector2(_center.x, _center.z)) < 18.0: continue

		var biome: Biome = _get_biome(gx, gz)
		var base_scale: float = 1.8 if biome == Biome.HIGHLANDS else 1.0

		# Roca principal + satélites
		for _r in range(randi_range(3, 8)):
			var rx: float = gx + randf_range(-7, 7) if _r > 0 else gx
			var rz: float = gz + randf_range(-7, 7) if _r > 0 else gz
			if _is_water(rx, rz): continue

			var scene_idx: int = randi() % all_rocks.size()
			var rs: float = randf_range(0.3, 1.0) * base_scale if _r > 0 else randf_range(1.2, 2.4) * base_scale
			var rsy: float = rs * randf_range(0.7, 1.0)
			var rot := Vector3(randf_range(-0.15, 0.15), randf() * TAU, randf_range(-0.15, 0.15))
			var basis := Basis.from_euler(rot).scaled(Vector3(rs, rsy, rs))
			var xform := Transform3D(basis, Vector3(rx, get_height(rx, rz), rz))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)

	# Rocas en la ribera del río
	if river_enabled:
		for _i in range(35):
			var z: float = randf_range(8, ws - 8)
			var rw: float = _get_river_width(z) * 0.5
			var side: float = [-1.0, 1.0][randi() % 2]
			var rx: float = _get_river_x(z) + (rw + randf_range(0.5, 5.0)) * side
			if _is_water(rx, z): continue

			var scene_idx: int = randi() % all_rocks.size()
			var rs: float = randf_range(0.25, 0.75)
			var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * rs)
			var xform := Transform3D(basis, Vector3(rx, get_height(rx, z), z))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)

	# ── Paso 2: Crear MultiMesh por tipo ──
	var total_rocks: int = 0
	for scene_idx in scene_transforms:
		var scene: PackedScene = all_rocks[scene_idx]
		var mesh: Mesh = _extract_mesh(scene)
		if not mesh: continue

		var transforms: Array = scene_transforms[scene_idx]
		total_rocks += transforms.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh

		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = render_distance * 0.7
		_rocks_node.add_child(mmi)

	print("[World] 🪨 MultiMesh: %d tipos de roca, %d instancias" % [
		scene_transforms.size(), total_rocks])


# ════════════════════════════════════════════════════════════
#  DETALLES DEL RÍO
# ════════════════════════════════════════════════════════════

func _place_river_details() -> void:
	if not river_enabled: return
	var ws: float = world_size * 2.0

	# Canoa
	if _canoe_scene:
		var cz: float = randf_range(ws * 0.25, ws * 0.75)
		var canoe: Node3D = _canoe_scene.instantiate()
		canoe.position = Vector3(_get_river_x(cz), 0.06, cz)
		canoe.rotation.y = randf_range(-0.4, 0.4)
		canoe.scale = Vector3.ONE * 1.3
		_water_node.add_child(canoe)

	# Puente
	if not _bridge_scenes.is_empty():
		var bz: float = randf_range(ws * 0.3, ws * 0.7)
		var bx: float = _get_river_x(bz)
		var bridge: Node3D = _pick(_bridge_scenes).instantiate()
		bridge.position = Vector3(bx, 0.0, bz)
		var nx: float = _get_river_x(bz + 2.0)
		bridge.rotation.y = atan2(nx - bx, 2.0) + PI * 0.5
		bridge.scale = Vector3.ONE * 1.6
		_water_node.add_child(bridge)


# ════════════════════════════════════════════════════════════
#  CAMPAMENTO CENTRAL
# ════════════════════════════════════════════════════════════

func _build_camp() -> void:
	var camp_y: float = get_height(_center.x, _center.z)
	
	# Fogata central (subir para que no quede enterrada)
	if _campfire_scene:
		var fire: Node3D = _campfire_scene.instantiate()
		fire.position = Vector3(_center.x, camp_y + 0.3, _center.z)
		fire.scale = Vector3.ONE * 1.8
		_camp_node.add_child(fire)

		var light := OmniLight3D.new()
		light.position = Vector3(_center.x, camp_y + 1.8, _center.z)
		light.light_color = Color(1.0, 0.62, 0.22)
		light.light_energy = 3.5
		light.omni_range = 18.0
		light.shadow_enabled = true
		_camp_node.add_child(light)
	
	# Casita roja (tent) — cerca de la fogata
	if _tent_scene:
		var tx: float = _center.x + 4
		var tz: float = _center.z - 3
		var tent: Node3D = _tent_scene.instantiate()
		tent.position = Vector3(tx, get_height(tx, tz), tz)
		tent.rotation.y = atan2(_center.x - tx, _center.z - tz)
		tent.scale = Vector3.ONE * 1.6
		_camp_node.add_child(tent)
	
	# Troncos como asientos
	if not _log_scenes.is_empty():
		for angle in [0.5, 1.7, 2.9, 4.1, 5.3]:
			var lx: float = _center.x + cos(angle) * 3.5
			var lz: float = _center.z + sin(angle) * 3.5
			var l: Node3D = _log_scenes[0].instantiate()
			l.position = Vector3(lx, get_height(lx, lz), lz)
			l.rotation.y = angle + PI * 0.5
			l.scale = Vector3.ONE * 0.7
			_disable_shadows(l)
			_camp_node.add_child(l)


# ════════════════════════════════════════════════════════════
#  ARBUSTOS DE BAYAS — Recurso de comida
# ════════════════════════════════════════════════════════════

func _place_berry_bushes() -> void:
	"""Colocar 3-5 grupos de arbustos de bayas, cada grupo con 3-4 bushes."""
	if _bush_scenes.is_empty(): return
	var ws: float = world_size * 2.0
	var group_count: int = randi_range(3, 5)
	
	for _g in range(group_count):
		# Buscar posición válida para el grupo
		var gx: float = 0; var gz: float = 0
		var found: bool = false
		for _a in range(40):
			gx = randf_range(25, ws - 25)
			gz = randf_range(25, ws - 25)
			if _is_water(gx, gz): continue
			if Vector2(gx, gz).distance_to(Vector2(_center.x, _center.z)) < 20.0: continue
			if get_height(gx, gz) > hill_height * 0.75: continue
			# No poner sobre otro grupo
			var ok: bool = true
			for other in berry_patches:
				if Vector2(gx, gz).distance_to(Vector2(other.center.x, other.center.z)) < 30.0:
					ok = false; break
			if ok:
				found = true; break
		
		if not found: continue
		
		# Crear grupo de 3-4 arbustos
		var bush_nodes: Array[Node3D] = []
		var bush_count: int = randi_range(3, 4)
		for _b in range(bush_count):
			var bx: float = gx + randf_range(-3, 3)
			var bz: float = gz + randf_range(-3, 3)
			var by: float = get_height(bx, bz)
			
			var bush: Node3D = _pick(_bush_scenes).instantiate()
			bush.position = Vector3(bx, by, bz)
			bush.rotation.y = randf() * TAU
			bush.scale = Vector3.ONE * randf_range(1.0, 1.5)
			_disable_shadows(bush)
			_forest_node.add_child(bush)
			bush_nodes.append(bush)
		
		# Datos de gameplay
		berry_patches.append({
			"center": Vector3(gx, get_height(gx, gz), gz),
			"bushes": bush_nodes,
			"berries": randi_range(80, 120),    # Bayas disponibles
			"max_berries": 120,                  # Máximo
			"regrow_timer": 0.0                  # Timer para regenerar
		})
	
	print("[World] 🫐 Parches de bayas: %d" % berry_patches.size())

func get_berry_patches() -> Array[Dictionary]:
	return berry_patches


# ════════════════════════════════════════════════════════════
#  MINIMAPA — Imagen del terreno
# ════════════════════════════════════════════════════════════

func _generate_minimap_image() -> void:
	"""Generar imagen top-down del terreno para el minimapa."""
	var ws: float = world_size * 2.0
	_minimap_image = Image.create(MINIMAP_RES, MINIMAP_RES, false, Image.FORMAT_RGB8)
	
	for px in range(MINIMAP_RES):
		for pz in range(MINIMAP_RES):
			var wx: float = (float(px) / float(MINIMAP_RES)) * ws
			var wz: float = (float(pz) / float(MINIMAP_RES)) * ws
			
			# Color según terreno
			var color: Color
			if _is_water(wx, wz):
				color = Color(0.15, 0.40, 0.65)  # Agua azul
			else:
				color = _get_ground_color(wx, wz)
				# Oscurecer bosques
				var fv: float = _forest_noise.get_noise_2d(wx, wz)
				if fv > 0.1:
					color = color.darkened(clampf((fv - 0.1) * 0.4, 0.0, 0.15))
			
			_minimap_image.set_pixel(px, pz, color)
	
	# Marcar campamento
	var cx: int = int(_center.x / ws * MINIMAP_RES)
	var cz: int = int(_center.z / ws * MINIMAP_RES)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var mpx: int = clampi(cx + dx, 0, MINIMAP_RES - 1)
			var mpz: int = clampi(cz + dz, 0, MINIMAP_RES - 1)
			_minimap_image.set_pixel(mpx, mpz, Color(1.0, 0.8, 0.2))  # Amarillo
	
	# Marcar parches de bayas
	for patch in berry_patches:
		var bpx: int = int(patch.center.x / ws * MINIMAP_RES)
		var bpz: int = int(patch.center.z / ws * MINIMAP_RES)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var mpx: int = clampi(bpx + dx, 0, MINIMAP_RES - 1)
				var mpz: int = clampi(bpz + dz, 0, MINIMAP_RES - 1)
				_minimap_image.set_pixel(mpx, mpz, Color(0.8, 0.2, 0.5))  # Rosa/berry
	
	_minimap_texture = ImageTexture.create_from_image(_minimap_image)

func get_minimap_texture() -> ImageTexture:
	return _minimap_texture

func get_fog_texture() -> ImageTexture:
	return _fog_texture  # Puede ser null si fog está desactivado


#  FOG OF WAR
# ════════════════════════════════════════════════════════════

func _setup_fog_of_war() -> void:
	var ws: float = world_size * 2.0
	
	# Crear imagen negra (no explorado)
	_fog_image = Image.create(FOG_RES, FOG_RES, false, Image.FORMAT_L8)
	_fog_image.fill(Color.BLACK)
	
	# Revelar zona del campamento al inicio
	_reveal_fog_circle(_center.x, _center.z, FOG_REVEAL_RADIUS + 5)
	
	_fog_texture = ImageTexture.create_from_image(_fog_image)
	
	# Shader OPACO — usa discard para zonas reveladas
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D fog_map : filter_linear;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
	           mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.0; a *= 0.5; }
	return v;
}

void fragment() {
	float revealed = texture(fog_map, UV).r;
	
	// Si está completamente revelado, descartar (transparente)
	if (revealed > 0.98) {
		discard;
	}
	
	// Nubes animadas sobre la niebla
	vec2 cloud_uv = UV * 6.0 + vec2(TIME * 0.015, TIME * 0.01);
	float clouds = fbm(cloud_uv);
	float cloud2 = fbm(cloud_uv * 1.3 + vec2(TIME * -0.008, 0.02));
	float cloud_val = mix(clouds, cloud2, 0.5);
	
	// Color: negro denso con variación de nubes oscuras
	ALBEDO = vec3(cloud_val * 0.08, cloud_val * 0.05, cloud_val * 0.10);
	
	// Borde suave: semi-transparente solo en los bordes de lo revelado
	if (revealed > 0.3) {
		ALPHA = clamp((1.0 - revealed) / 0.7, 0.0, 1.0);
	} else {
		ALPHA = 1.0;  // Completamente opaco
	}
}
"""
	
	# Plano grande — cubre toda la vista incluso con ángulo de cámara
	var plane := PlaneMesh.new()
	plane.size = Vector2(ws * 1.5, ws * 1.5)
	
	_fog_mesh = MeshInstance3D.new()
	_fog_mesh.name = "FogOfWar"
	_fog_mesh.mesh = plane
	_fog_mesh.position = Vector3(ws / 2.0, 12.0, ws / 2.0)  # Alto: sobre todo
	_fog_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("fog_map", _fog_texture)
	mat.render_priority = 100  # Renderizar después de todo
	_fog_mesh.material_override = mat
	
	add_child(_fog_mesh)

func _reveal_fog_circle(wx: float, wz: float, radius: int) -> void:
	"""Revelar un círculo en el fog dado coordenadas del mundo."""
	if _fog_image == null: return
	var ws: float = world_size * 2.0
	var px: int = int(wx / ws * FOG_RES)
	var pz: int = int(wz / ws * FOG_RES)
	
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			if dx * dx + dz * dz > radius * radius: continue
			var fx: int = clampi(px + dx, 0, FOG_RES - 1)
			var fz: int = clampi(pz + dz, 0, FOG_RES - 1)
			# Gradiente suave en los bordes
			var dist: float = sqrt(float(dx * dx + dz * dz)) / float(radius)
			var intensity: float = clampf(1.0 - dist * dist, 0.0, 1.0)
			var current: float = _fog_image.get_pixel(fx, fz).r
			if intensity > current:
				_fog_image.set_pixel(fx, fz, Color(intensity, intensity, intensity))

func reveal_at(world_x: float, world_z: float, radius: int = FOG_REVEAL_RADIUS) -> void:
	"""Llamar desde aldeanos para revelar niebla."""
	if _fog_image == null or _fog_texture == null: return
	_reveal_fog_circle(world_x, world_z, radius)
	_fog_texture.update(_fog_image)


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

func _load_assets() -> void:
	var kp: String = "res://assets/kenney/"

	_load_list(kp, _tree_scenes, [
		"tree_default.glb","tree_detailed.glb","tree_fat.glb","tree_oak.glb",
		"tree_blocks.glb","tree_plateau.glb","tree_simple.glb","tree_small.glb",
		"tree_tall.glb","tree_thin.glb","tree_default_dark.glb","tree_detailed_dark.glb",
		"tree_oak_dark.glb","tree_default_fall.glb","tree_detailed_fall.glb",
		"tree_oak_fall.glb","tree_blocks_fall.glb","tree_fat_fall.glb",
	])
	_load_list(kp, _pine_scenes, [
		"tree_pineDefaultA.glb","tree_pineDefaultB.glb",
		"tree_pineRoundA.glb","tree_pineRoundB.glb","tree_pineRoundC.glb",
		"tree_pineRoundD.glb","tree_pineRoundE.glb","tree_pineRoundF.glb",
		"tree_pineTallA.glb","tree_pineTallB.glb","tree_pineTallC.glb",
		"tree_pineTallD.glb","tree_pineTallA_detailed.glb",
		"tree_pineSmallA.glb","tree_pineSmallB.glb","tree_pineSmallC.glb",
		"tree_cone.glb","tree_cone_dark.glb","tree_cone_fall.glb",
	])
	_load_list(kp, _rock_scenes, [
		"rock_largeA.glb","rock_largeB.glb","rock_largeC.glb",
		"rock_largeD.glb","rock_largeE.glb","rock_largeF.glb",
		"rock_smallA.glb","rock_smallB.glb","rock_smallC.glb",
		"rock_smallD.glb","rock_smallE.glb","rock_smallF.glb",
		"rock_tallA.glb","rock_tallB.glb","rock_tallC.glb",
	])
	_load_list(kp, _stone_scenes, [
		"stone_largeA.glb","stone_largeB.glb","stone_largeC.glb",
		"stone_smallA.glb","stone_smallB.glb","stone_smallC.glb",
	])
	_load_list(kp, _stump_scenes, [
		"stump_old.glb","stump_oldTall.glb","stump_round.glb",
		"stump_roundDetailed.glb","stump_square.glb",
	])
	_load_list(kp, _log_scenes, [
		"log.glb","log_large.glb","log_stack.glb","log_stackLarge.glb",
	])
	_load_list(kp, _lily_scenes, [
		"lily_large.glb","lily_small.glb",
	])
	_load_list(kp, _bridge_scenes, [
		"bridge_wood.glb","bridge_stone.glb",
	])
	_campfire_scene = _try_load(kp + "campfire_stones.glb")
	_canoe_scene    = _try_load(kp + "canoe.glb")
	_tent_scene     = _try_load(kp + "tent_detailedOpen.glb")
	_load_list(kp, _bush_scenes, [
		"plant_bush.glb","plant_bushDetailed.glb","plant_bushLarge.glb",
		"plant_bushSmall.glb",
	])


func _load_list(base: String, target: Array[PackedScene], names: Array) -> void:
	for n in names:
		var s: PackedScene = _try_load(base + n)
		if s: target.append(s)

func _try_load(path: String) -> PackedScene:
	if ResourceLoader.exists(path): return load(path)
	return null