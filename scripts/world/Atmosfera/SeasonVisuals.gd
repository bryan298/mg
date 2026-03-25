extends Node
## SeasonVisuals — Transiciones visuales fluidas entre estaciones.
## Modifica materiales de árboles, iluminación y partículas según la estación.

var _gm: Node = null
var _tree_deco: Node = null
var _day_night: Node = null
var _env: WorldEnvironment = null
var _sun: DirectionalLight3D = null

## ── Estado de la transición ────────────────────────────────────
var _current_season: int = 0
var _season_progress: float = 0.0
var _visual_mix: float = 0.0
var _target_mix: float = 0.0
const TRANSITION_SPEED: float = 0.4

## ── Colores de follaje por estación ───────────────────────────
const FOLIAGE_COLORS: Dictionary = {
	0: [Color(0.45, 0.72, 0.32), Color(0.55, 0.78, 0.35)],
	1: [Color(0.30, 0.65, 0.20), Color(0.38, 0.70, 0.25)],
	2: [Color(0.85, 0.50, 0.15), Color(0.90, 0.65, 0.20)],
	3: [Color(0.40, 0.35, 0.28), Color(0.50, 0.45, 0.35)],
}

const PINE_TINTS: Dictionary = {
	0: Color(0.35, 0.55, 0.30),
	1: Color(0.25, 0.50, 0.22),
	2: Color(0.30, 0.45, 0.25),
	3: Color(0.40, 0.50, 0.42),
}

## ── Colores del terreno (grass_decoration tint) ──────────────
const GRASS_TINTS: Dictionary = {
	0: Color(0.55, 0.78, 0.38),
	1: Color(0.48, 0.72, 0.30),
	2: Color(0.65, 0.55, 0.30),
	3: Color(0.75, 0.78, 0.82),
}

## ── Ajustes de iluminación estacional ─────────────────────────
const SEASON_SUN_TINT: Dictionary = {
	0: Color(1.00, 0.97, 0.90),
	1: Color(1.00, 0.95, 0.85),
	2: Color(1.00, 0.88, 0.72),
	3: Color(0.82, 0.88, 0.98),
}
const SEASON_SUN_ENERGY_MULT: Dictionary = {
	0: 1.0,
	1: 1.10,
	2: 0.90,
	3: 0.70,
}
const SEASON_AMBIENT_TINT: Dictionary = {
	0: Color(0.78, 0.82, 0.70),
	1: Color(0.82, 0.80, 0.68),
	2: Color(0.75, 0.68, 0.55),
	3: Color(0.68, 0.72, 0.82),
}
const SEASON_FOG_TINT: Dictionary = {
	0: Color(0.72, 0.80, 0.70),
	1: Color(0.78, 0.82, 0.75),
	2: Color(0.65, 0.58, 0.48),
	3: Color(0.75, 0.78, 0.85),
}
const SEASON_FOG_DENSITY: Dictionary = {
	0: 0.005,
	1: 0.003,
	2: 0.006,
	3: 0.008,
}

## ── Partículas de hojas cayendo (otoño) ──────────────────────
var _leaf_particles: GPUParticles3D = null
const LEAF_PARTICLE_COUNT: int = 800
const LEAF_AREA_SIZE: float = 50.0
const LEAF_HEIGHT: float = 18.0

## ── Nieve acumulada ──────────────────────────────────────────
var _snow_coverage: float = 0.0
var _target_snow: float = 0.0
const SNOW_TRANSITION_SPEED: float = 0.15

var _current_leaf_fall: float = 0.0
var _target_leaf_fall: float = 0.0

var _foliage_shader: Shader = preload("res://assets/shaders/stylized_foliage.gdshader")

## ── Cached materials (para no buscar cada frame) ─────────────
var _foliage_materials: Array = []
var _pine_materials: Array = []
var _grass_materials: Array = []

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")

	var main = get_node_or_null("/root/Main")
	if main:
		_sun = main.get_node_or_null("DirectionalLight3D")
		_env = main.get_node_or_null("WorldEnvironment")
		_tree_deco = main.get_node_or_null("TreeDecoration")
		_day_night = main.get_node_or_null("DayNightCycle")

	if _gm:
		_gm.connect("season_changed", _on_season_changed)
		_current_season = _gm.season
		_visual_mix = float(_current_season)
		_target_mix = _visual_mix
		_apply_season_instant(_current_season)

	_create_leaf_particles()

	if OS.is_debug_build():
		print("[SeasonVisuals] 🌿 Sistema visual de estaciones activado")

func _process(delta: float) -> void:
	if not _gm or _gm.game_speed <= 0.0: return
	if Engine.get_frames_drawn() % 3 != 0: return

	_update_season_progress()

	if absf(_visual_mix - _target_mix) > 0.001:
		_visual_mix = move_toward(_visual_mix, _target_mix, delta * TRANSITION_SPEED)
		_apply_visual_transition(_visual_mix)

	if absf(_snow_coverage - _target_snow) > 0.001:
		_snow_coverage = move_toward(_snow_coverage, _target_snow, delta * SNOW_TRANSITION_SPEED)
		_apply_snow_coverage(_snow_coverage)

	if absf(_current_leaf_fall - _target_leaf_fall) > 0.001:
		_current_leaf_fall = move_toward(_current_leaf_fall, _target_leaf_fall, delta * 0.2)
		_apply_leaf_fall(_current_leaf_fall)

	_update_leaf_particles()
	_follow_camera_leaves()

func _on_season_changed(new_season: int, _old_season: int) -> void:
	_current_season = new_season
	_target_mix = float(new_season)

	match new_season:
		3:
			_target_snow = 1.0
			_target_leaf_fall = 1.0
		0:
			_target_snow = 0.0
			_target_leaf_fall = 0.0
		1:
			_target_snow = 0.0
			_target_leaf_fall = 0.0
		2:
			_target_snow = 0.0
			_target_leaf_fall = 0.0

	if OS.is_debug_build():
		var names: Array = ["🌸 Primavera", "☀️ Verano", "🍂 Otoño", "❄️ Invierno"]
		print("[SeasonVisuals] Transición visual → %s" % names[new_season])

func _update_season_progress() -> void:
	"""Calcular progreso dentro de la estación actual (0.0 a 1.0)."""
	if not _gm: return
	var sd: int = (_gm.day - 1) % 28
	var season_day: int = sd % 7
	_season_progress = float(season_day) / 7.0

	if _current_season == 2:
		if _season_progress > 0.7:
			_target_snow = _season_progress * 0.2
		if _season_progress > 0.5:
			_target_leaf_fall = (_season_progress - 0.5) * 2.0
		else:
			_target_leaf_fall = 0.0
	elif _current_season == 3:
		_target_leaf_fall = 1.0
	elif _current_season == 0:
		if _season_progress < 0.4:
			_target_snow = maxf(0.0, _snow_coverage - 0.01)
		_target_leaf_fall = 0.0

## ── Aplicar transición visual (lerp entre estaciones) ────────

func _apply_visual_transition(mix: float) -> void:
	var season_a: int = clampi(int(mix), 0, 3)
	var season_b: int = clampi(season_a + 1, 0, 3)
	var t: float = mix - float(season_a)

	_apply_foliage_colors(season_a, season_b, t)
	_apply_season_lighting(season_a, season_b, t)
	_apply_grass_tint(season_a, season_b, t)

func _apply_season_instant(season: int) -> void:
	"""Aplicar estación sin transición (al cargar partida)."""
	_apply_foliage_colors(season, season, 0.0)
	_apply_season_lighting(season, season, 0.0)
	_apply_grass_tint(season, season, 0.0)
	if season == 3:
		_snow_coverage = 1.0
		_target_snow = 1.0
		_apply_snow_coverage(1.0)
		_current_leaf_fall = 1.0
		_target_leaf_fall = 1.0
		_apply_leaf_fall(1.0)

## ── Colores de follaje (árboles deciduos) ────────────────────

func _apply_foliage_colors(from_s: int, to_s: int, t: float) -> void:
	if not _tree_deco: return

	var from_colors: Array = FOLIAGE_COLORS[from_s]
	var to_colors: Array = FOLIAGE_COLORS[to_s]
	var col_a: Color = from_colors[0].lerp(to_colors[0], t)
	var col_b: Color = from_colors[1].lerp(to_colors[1], t)

	var pine_from: Color = PINE_TINTS[from_s]
	var pine_to: Color = PINE_TINTS[to_s]
	var pine_col: Color = pine_from.lerp(pine_to, t)

	for island_id in _tree_deco._island_visuals:
		var visuals: Array = _tree_deco._island_visuals[island_id]
		for mmi in visuals:
			if not is_instance_valid(mmi): continue
			var mmi_node: MultiMeshInstance3D = mmi
			var nm: String = mmi_node.name

			if nm.contains("_T_"):
				_tint_multimesh_material(mmi_node, col_a.lerp(col_b, 0.5), false)
			elif nm.contains("_P_"):
				_tint_multimesh_material(mmi_node, pine_col, true)

func _tint_multimesh_material(mmi: MultiMeshInstance3D, tint: Color, is_pine: bool) -> void:
	"""Aplicar tinte y cambiar a ShaderMaterial en caliente si es la primera vez."""
	if not mmi.multimesh or not mmi.multimesh.mesh: return

	var mesh: Mesh = mmi.multimesh.mesh
	for surf_idx in range(mesh.get_surface_count()):
		var mat = mesh.surface_get_material(surf_idx)
		if mat == null: continue
		
		if mat is StandardMaterial3D:
			var smat: StandardMaterial3D = mat
			var orig: Color = smat.albedo_color
			var is_leaf: bool = _is_foliage_color(orig)
			
			var shmat = ShaderMaterial.new()
			if _foliage_shader:
				shmat.shader = _foliage_shader
			shmat.set_shader_parameter("albedo_color", orig)
			
			if is_leaf:
				shmat.set_shader_parameter("season_tint", tint)
				shmat.set_shader_parameter("season_mix", 1.0)
				shmat.set_shader_parameter("leaf_fall_factor", 0.0 if is_pine else _current_leaf_fall)
			else:
				shmat.set_shader_parameter("season_mix", 0.0)
				shmat.set_shader_parameter("leaf_fall_factor", 0.0)
			
			mesh.surface_set_material(surf_idx, shmat)
		elif mat is ShaderMaterial:
			var shmat: ShaderMaterial = mat
			if shmat.get_shader_parameter("season_mix") > 0.5:
				shmat.set_shader_parameter("season_tint", tint)

func _apply_leaf_fall(fall: float) -> void:
	"""Aplicar transparencia dither a las hojas de roble."""
	if not _tree_deco: return
	for island_id in _tree_deco._island_visuals:
		var visuals: Array = _tree_deco._island_visuals[island_id]
		for mmi in visuals:
			if not is_instance_valid(mmi): continue
			if mmi.name.contains("_T_"):
				if mmi.multimesh and mmi.multimesh.mesh:
					var mesh: Mesh = mmi.multimesh.mesh
					for s in range(mesh.get_surface_count()):
						var mat = mesh.surface_get_material(s)
						if mat is ShaderMaterial and mat.get_shader_parameter("season_mix") > 0.5:
							mat.set_shader_parameter("leaf_fall_factor", fall)

func _is_foliage_color(c: Color) -> bool:
	"""Detectar si un color es follaje (verde, naranja, etc.)."""
	return c.g > 0.2 and c.r < 0.95 and c.b < 0.6

## ── Iluminación estacional ───────────────────────────────────

func _apply_season_lighting(from_s: int, to_s: int, t: float) -> void:
	if _env and _env.environment:
		var env: Environment = _env.environment
		var fog_col: Color = SEASON_FOG_TINT[from_s].lerp(SEASON_FOG_TINT[to_s], t)
		var fog_den: float = lerpf(SEASON_FOG_DENSITY[from_s], SEASON_FOG_DENSITY[to_s], t)
		env.fog_light_color = env.fog_light_color.lerp(fog_col, 0.1)
		env.volumetric_fog_density = lerpf(env.volumetric_fog_density, fog_den, 0.1)

## ── Tinte del terreno (pasto/suelo) ──────────────────────────

func _apply_grass_tint(from_s: int, to_s: int, t: float) -> void:
	var grass_deco = get_node_or_null("../GrassDecoration")
	if not grass_deco: return

	var from_col: Color = GRASS_TINTS[from_s]
	var to_col: Color = GRASS_TINTS[to_s]
	var tint: Color = from_col.lerp(to_col, t)

	for child in grass_deco.get_children():
		if child is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = child
			if mmi.multimesh and mmi.multimesh.mesh:
				var mesh: Mesh = mmi.multimesh.mesh
				for surf_idx in range(mesh.get_surface_count()):
					var mat = mesh.surface_get_material(surf_idx)
					if mat is StandardMaterial3D:
						(mat as StandardMaterial3D).albedo_color = tint

## ── Cobertura de nieve (ajuste global de materiales) ─────────

func _apply_snow_coverage(coverage: float) -> void:
	"""Mezclar terreno con blanco según cobertura de nieve."""
	if not _tree_deco: return

	var snow_white := Color(0.92, 0.93, 0.96)

	for island_id in _tree_deco._island_visuals:
		var visuals: Array = _tree_deco._island_visuals[island_id]
		for mmi in visuals:
			if not is_instance_valid(mmi): continue
			var mmi_node: MultiMeshInstance3D = mmi

			if mmi_node.name.contains("_P_") and coverage > 0.3:
				_apply_snow_to_mesh(mmi_node, snow_white, coverage * 0.3)

func _apply_snow_to_mesh(mmi: MultiMeshInstance3D, snow_color: Color, amount: float) -> void:
	"""Aclarar materiales para simular acumulación de nieve."""
	if not mmi.multimesh or not mmi.multimesh.mesh: return
	var mesh: Mesh = mmi.multimesh.mesh
	for surf_idx in range(mesh.get_surface_count()):
		var mat = mesh.surface_get_material(surf_idx)
		if mat is StandardMaterial3D:
			var smat: StandardMaterial3D = mat
			var current: Color = smat.albedo_color
			smat.albedo_color = current.lerp(snow_color, amount * 0.15)
		elif mat is ShaderMaterial:
			var shmat: ShaderMaterial = mat
			var current = shmat.get_shader_parameter("season_tint")
			if typeof(current) == TYPE_COLOR:
				shmat.set_shader_parameter("season_tint", (current as Color).lerp(snow_color, amount * 0.15))

## ── Partículas de hojas cayendo (otoño) ──────────────────────

func _create_leaf_particles() -> void:
	_leaf_particles = GPUParticles3D.new()
	_leaf_particles.name = "LeafParticles"
	_leaf_particles.amount = LEAF_PARTICLE_COUNT
	_leaf_particles.lifetime = 6.0
	_leaf_particles.emitting = false
	_leaf_particles.visibility_aabb = AABB(
		Vector3(-LEAF_AREA_SIZE, -5, -LEAF_AREA_SIZE),
		Vector3(LEAF_AREA_SIZE * 2, LEAF_HEIGHT + 10, LEAF_AREA_SIZE * 2))
	_leaf_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 25.0
	mat.gravity = Vector3(0.5, -1.5, 0.3)
	mat.initial_velocity_min = 0.3
	mat.initial_velocity_max = 1.0
	mat.angular_velocity_min = -60.0
	mat.angular_velocity_max = 60.0
	mat.damping_min = 1.0
	mat.damping_max = 4.0
	mat.turbulence_enabled = true
	mat.turbulence_noise_strength = 3.0
	mat.turbulence_noise_speed_random = 0.8
	mat.turbulence_noise_scale = 4.0
	mat.turbulence_influence_min = 0.4
	mat.turbulence_influence_max = 0.8
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(LEAF_AREA_SIZE, 1.0, LEAF_AREA_SIZE)
	mat.scale_min = 0.06
	mat.scale_max = 0.18
	mat.color = Color(0.88, 0.55, 0.18, 0.85)
	_leaf_particles.process_material = mat

	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.3, 0.3)

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.90, 0.55, 0.15, 0.9)
	leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	leaf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leaf_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	leaf_mat.no_depth_test = true
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mesh.material = leaf_mat

	_leaf_particles.draw_pass_1 = leaf_mesh
	_leaf_particles.position.y = LEAF_HEIGHT
	add_child(_leaf_particles)

func _update_leaf_particles() -> void:
	if not _leaf_particles: return

	var should_emit: bool = _current_season == 2
	if should_emit and not _leaf_particles.emitting:
		_leaf_particles.emitting = true
		_leaf_particles.amount = LEAF_PARTICLE_COUNT
	elif not should_emit and _leaf_particles.emitting:
		_leaf_particles.amount = int(LEAF_PARTICLE_COUNT * 0.2)
		if _current_season != 2:
			_leaf_particles.emitting = false

func _follow_camera_leaves() -> void:
	if not _leaf_particles or not _leaf_particles.emitting: return
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var cam_pos: Vector3 = cam.global_position
	_leaf_particles.global_position = Vector3(cam_pos.x, LEAF_HEIGHT, cam_pos.z)

## ── Serialización ────────────────────────────────────────────

func serialize() -> Dictionary:
	return {
		"current_season": _current_season,
		"visual_mix": _visual_mix,
		"snow_coverage": _snow_coverage,
	}

func deserialize(data: Dictionary) -> void:
	_current_season = data.get("current_season", 0)
	_visual_mix = data.get("visual_mix", 0.0)
	_target_mix = _visual_mix
	_snow_coverage = data.get("snow_coverage", 0.0)
	_target_snow = _snow_coverage
	_apply_season_instant(_current_season)
