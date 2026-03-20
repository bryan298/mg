extends Node3D
## ═══════════════════════════════════════════════════════════
##  grass_decoration.gd — Césped estilo TABS con MultiMesh
##  Matas de hierba (tufts) en forma de cruz, distribuidas
##  inteligentemente por bioma. Opacas, color del terreno.
## ═══════════════════════════════════════════════════════════

@export_group("General")
@export var terrain_path: NodePath
@export_range(5000, 120000) var grass_count: int = 50000
@export var grass_seed: int = 0

@export_group("Distribución")
@export var min_height_above_sea: float = 1.0
@export var max_height_norm: float = 0.32
@export var max_slope: float = 1.2
@export var city_clear_radius: float = 0.15
@export var cluster_frequency: float = 0.018
@export_range(0.0, 1.0) var cluster_density: float = 0.55

@export_group("Forma")
@export var tuft_width: float = 0.10      # Ancho de cada hoja
@export var tuft_height_min: float = 0.06
@export var tuft_height_max: float = 0.18

@export_group("Parches Densos")
@export_range(0, 50) var patch_count: int = 25
@export_range(80, 400) var patch_grass_min: int = 120
@export_range(150, 600) var patch_grass_max: int = 280
@export var patch_radius: float = 15.0

# ── Estado ──
var _terrain: Node
var _rng: RandomNumberGenerator
var _cluster_noise: FastNoiseLite
var _density_noise: FastNoiseLite
var _spawned := false
var _grass_material: ShaderMaterial


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_spawn_grass()


func _spawn_grass() -> void:
	if _spawned: return

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("GrassDecoration: No se encontró el terreno")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("GrassDecoration: El terreno no tiene get_cell_height()")
		return

	var actual_seed := grass_seed if grass_seed != 0 else randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = actual_seed

	# Ruido para clusters (dónde crece pasto)
	_cluster_noise = FastNoiseLite.new()
	_cluster_noise.seed = actual_seed + 555
	_cluster_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cluster_noise.frequency = cluster_frequency
	_cluster_noise.fractal_octaves = 3

	# Ruido para densidad local (variación)
	_density_noise = FastNoiseLite.new()
	_density_noise.seed = actual_seed + 999
	_density_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_density_noise.frequency = 0.04

	_create_grass_material()

	# Generar posiciones
	var positions := _generate_positions()
	var patch_positions := _generate_patches()
	positions.append_array(patch_positions)

	if positions.is_empty():
		push_warning("GrassDecoration: No se generaron posiciones de césped")
		return

	# Crear MultiMesh
	_create_grass_multimesh(positions)

	_spawned = true
	print("GrassDecoration: 🌿 %d matas de césped (%d distribuidas + %d en parches)" %
		[positions.size(), positions.size() - patch_positions.size(), patch_positions.size()])


func _create_grass_material() -> void:
	_grass_material = ShaderMaterial.new()
	if ResourceLoader.exists("res://assets/shaders/grass_blade.gdshader"):
		_grass_material.shader = load("res://assets/shaders/grass_blade.gdshader")


# ═══════════════════════════════════════════════════════════
#  GENERACIÓN DE POSICIONES
# ═══════════════════════════════════════════════════════════

func _generate_positions() -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level
	var mh: float = _terrain.max_height
	var rs: float = _terrain.relief_scale

	var attempts := 0
	var max_attempts := grass_count * 5

	while positions.size() < grass_count and attempts < max_attempts:
		attempts += 1

		var wx: float = _rng.randf_range(3.0 * cs, float(gs - 3) * cs)
		var wz: float = _rng.randf_range(3.0 * cs, float(gs - 3) * cs)
		var gx: int = clampi(int(wx / cs), 1, gs - 1)
		var gz: int = clampi(int(wz / cs), 1, gs - 1)

		# Altura
		var h: float = _terrain.get_height(wx, wz)
		if h < sea + min_height_above_sea:
			continue
		var h_norm: float = clampf(h / (mh * rs), 0.0, 1.0)
		if h_norm > max_height_norm:
			continue

		# Pendiente
		var h_l: float = _terrain.get_cell_height(gx - 1, gz)
		var h_r: float = _terrain.get_cell_height(gx + 1, gz)
		var h_u: float = _terrain.get_cell_height(gx, gz - 1)
		var h_d: float = _terrain.get_cell_height(gx, gz + 1)
		var slope: float = sqrt(pow((h_r - h_l) / (2.0 * cs), 2) + pow((h_d - h_u) / (2.0 * cs), 2))
		if slope > max_slope:
			continue

		# Distancia al centro
		var nx: float = float(gx) / float(gs)
		var nz: float = float(gz) / float(gs)
		if Vector2(nx - 0.5, nz - 0.5).length() * 2.0 < city_clear_radius:
			continue

		# Cluster check
		var cv: float = (_cluster_noise.get_noise_2d(wx, wz) + 1.0) * 0.5
		if cv < cluster_density:
			continue

		# Lagos
		if _terrain.has_method("is_lake_at") and _terrain.is_lake_at(wx, wz):
			continue

		# Densidad local — algunas áreas tienen más césped que otras
		var local_density: float = (_density_noise.get_noise_2d(wx, wz) + 1.0) * 0.5
		if _rng.randf() > local_density * 0.8 + 0.2:
			continue

		# Escala variable según posición
		var height_scale: float = _rng.randf_range(tuft_height_min, tuft_height_max)
		# Hojas más cortas en zonas altas, más altas en valles
		height_scale *= lerpf(1.2, 0.6, h_norm / max_height_norm)

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": _rng.randf() * TAU,
			"height": height_scale,
			"scale": _rng.randf_range(0.8, 1.2),
		})

	return positions


func _generate_patches() -> Array[Dictionary]:
	var patch_grass: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level
	var mh: float = _terrain.max_height
	var rs: float = _terrain.relief_scale

	for _p in range(patch_count):
		var center_x: float = 0.0
		var center_z: float = 0.0
		var found: bool = false

		for _attempt in range(60):
			var wx: float = _rng.randf_range(8.0 * cs, float(gs - 8) * cs)
			var wz: float = _rng.randf_range(8.0 * cs, float(gs - 8) * cs)
			var h: float = _terrain.get_height(wx, wz)
			var h_norm: float = clampf(h / (mh * rs), 0.0, 1.0)
			if h < sea + min_height_above_sea or h_norm > max_height_norm:
				continue
			var nx: float = (wx / cs) / float(gs)
			var nz: float = (wz / cs) / float(gs)
			if Vector2(nx - 0.5, nz - 0.5).length() * 2.0 < city_clear_radius:
				continue
			# Preferir zonas planas para parches densos
			var gx: int = clampi(int(wx / cs), 1, gs - 1)
			var gz: int = clampi(int(wz / cs), 1, gs - 1)
			var h_l: float = _terrain.get_cell_height(gx - 1, gz)
			var h_r: float = _terrain.get_cell_height(gx + 1, gz)
			var slope: float = absf(h_r - h_l) / (2.0 * cs)
			if slope > 0.8:
				continue
			center_x = wx
			center_z = wz
			found = true
			break

		if not found:
			continue

		var count: int = _rng.randi_range(patch_grass_min, patch_grass_max)
		for _g in range(count):
			var angle: float = _rng.randf() * TAU
			var dist: float = sqrt(_rng.randf()) * patch_radius
			var wx: float = center_x + cos(angle) * dist
			var wz: float = center_z + sin(angle) * dist

			var h: float = _terrain.get_height(wx, wz)
			if h < sea + 0.5:
				continue
			if _terrain.has_method("is_lake_at") and _terrain.is_lake_at(wx, wz):
				continue

			patch_grass.append({
				"pos": Vector3(wx, h, wz),
				"rot_y": _rng.randf() * TAU,
				"height": _rng.randf_range(tuft_height_min * 0.9, tuft_height_max * 0.85),
				"scale": _rng.randf_range(0.7, 1.1),
			})

	return patch_grass


# ═══════════════════════════════════════════════════════════
#  MULTIMESH
# ═══════════════════════════════════════════════════════════

func _create_grass_multimesh(positions: Array[Dictionary]) -> void:
	var grass_mesh: ArrayMesh = _build_tuft_mesh()

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh
	mm.instance_count = positions.size()

	for i in range(positions.size()):
		var data: Dictionary = positions[i]
		var pos: Vector3 = data["pos"]
		var rot_y: float = data["rot_y"]
		var s: float = data["scale"]
		var bh: float = data["height"]

		var t := Transform3D()
		t = t.scaled(Vector3(s, bh / tuft_height_min * s, s))
		t = t.rotated(Vector3.UP, rot_y)
		t.origin = pos
		mm.set_instance_transform(i, t)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GrassTufts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _grass_material:
		grass_mesh.surface_set_material(0, _grass_material)
	add_child(mmi)


# ═══════════════════════════════════════════════════════════
#  MESH — Tuft de 3 hojas cruzadas (estrella)
# ═══════════════════════════════════════════════════════════

func _build_tuft_mesh() -> ArrayMesh:
	"""3 hojas cruzadas a 60° — cada hoja es un quad que se estrecha.
	Vista desde arriba forma un asterisco *. Se ve como mata desde cualquier ángulo."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var w: float = tuft_width * 0.5   # Mitad del ancho
	var h: float = tuft_height_min     # Altura base
	var tip_w: float = w * 0.15        # Ancho en la punta (muy estrecho)

	# 3 hojas a 0°, 60°, 120°
	for blade_idx in range(3):
		var angle: float = float(blade_idx) * PI / 3.0
		var ca: float = cos(angle)
		var sa: float = sin(angle)

		# ── Segmento inferior (suelo → mitad) ──
		# Base ancha pegada al suelo
		var b0 := Vector3(-w * ca, 0.0, -w * sa)
		var b1 := Vector3( w * ca, 0.0,  w * sa)
		# Mitad — ligeramente más estrecho
		var m0 := Vector3(-w * 0.6 * ca, h * 0.5, -w * 0.6 * sa)
		var m1 := Vector3( w * 0.6 * ca, h * 0.5,  w * 0.6 * sa)

		_add_quad(st, b0, b1, m1, m0, 0.0, 0.5)

		# ── Segmento superior (mitad → punta) ──
		var t0 := Vector3(-tip_w * ca, h, -tip_w * sa)
		var t1 := Vector3( tip_w * ca, h,  tip_w * sa)

		_add_quad(st, m0, m1, t1, t0, 0.5, 1.0)

	return st.commit()


func _add_quad(st: SurfaceTool, bl: Vector3, br: Vector3, tr: Vector3, tl: Vector3,
		uv_y_bottom: float, uv_y_top: float) -> void:
	"""Agregar un quad (2 triángulos) con normales hacia arriba."""
	var n := Vector3(0.0, 1.0, 0.0)

	# Triángulo 1: bl → tl → br
	st.set_uv(Vector2(0.0, uv_y_bottom))
	st.set_normal(n)
	st.add_vertex(bl)

	st.set_uv(Vector2(0.0, uv_y_top))
	st.set_normal(n)
	st.add_vertex(tl)

	st.set_uv(Vector2(1.0, uv_y_bottom))
	st.set_normal(n)
	st.add_vertex(br)

	# Triángulo 2: br → tl → tr
	st.set_uv(Vector2(1.0, uv_y_bottom))
	st.set_normal(n)
	st.add_vertex(br)

	st.set_uv(Vector2(0.0, uv_y_top))
	st.set_normal(n)
	st.add_vertex(tl)

	st.set_uv(Vector2(1.0, uv_y_top))
	st.set_normal(n)
	st.add_vertex(tr)
