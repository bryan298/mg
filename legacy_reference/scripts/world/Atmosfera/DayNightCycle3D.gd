extends Node

var _sun: DirectionalLight3D = null
var _env: WorldEnvironment = null
var _gm: Node = null
var _sky_mat: ProceduralSkyMaterial = null

## ── Modificadores de luz ─────────────────────────────────────────────
## Este nodo es el ÚNICO que escribe la luz del entorno. El clima y la estación
## ya no escriben el Environment directo (se pisaban cada 4 cuadros): dejan acá
## multiplicadores y tintes, y se aplican sobre el ciclo día/noche.
var weather_ambient_mult: float = 1.0
var weather_ambient_tint: Color = Color.WHITE
var weather_ambient_tint_weight: float = 0.0
var weather_fog_tint: Color = Color.WHITE
var weather_fog_tint_weight: float = 0.0
var season_sun_tint: Color = Color.WHITE
var season_sun_mult: float = 1.0
var season_ambient_tint: Color = Color.WHITE
var season_ambient_tint_weight: float = 0.0
var season_fog_tint: Color = Color.WHITE
var season_fog_tint_weight: float = 0.0
var season_vfog_density: float = -1.0       ## < 0: sin cambio

const DAWN: float = 5.5
const SUNRISE: float = 7.0
const NOON: float = 12.0
const AFTERNOON: float = 16.0
const SUNSET: float = 19.0
const DUSK: float = 20.5
const MIDNIGHT: float = 0.0

const SUN_COLORS: Dictionary = {
	"pre_dawn":  Color(0.30, 0.20, 0.42),
	"dawn":      Color(1.00, 0.62, 0.36),
	"morning":   Color(1.00, 0.88, 0.70),
	"noon":      Color(1.00, 0.95, 0.86),
	"afternoon": Color(1.00, 0.88, 0.70),
	"sunset":    Color(1.00, 0.66, 0.40),
	"dusk":      Color(0.45, 0.30, 0.48),
	"night":     Color(0.20, 0.25, 0.45),
}

const SUN_ENERGY: Dictionary = {
	"pre_dawn":  0.45,   ## sigue la luna: con 0,08 la madrugada se oscurecía de golpe
	"dawn":      1.3,
	"morning":   2.6,
	"noon":      3.1,
	"afternoon": 2.7,
	"sunset":    1.6,
	"dusk":      0.4,
	"night":     0.85,   ## luna: la noche se lee, azulada
}

const SKY_TOP: Dictionary = {
	"pre_dawn":  Color(0.08, 0.08, 0.20),
	"dawn":      Color(0.25, 0.35, 0.62),
	"morning":   Color(0.35, 0.58, 0.88),
	"noon":      Color(0.32, 0.55, 0.92),
	"afternoon": Color(0.38, 0.58, 0.85),
	"sunset":    Color(0.35, 0.38, 0.58),
	"dusk":      Color(0.12, 0.12, 0.28),
	"night":     Color(0.08, 0.10, 0.22),
}

const SKY_HORIZON: Dictionary = {
	"pre_dawn":  Color(0.18, 0.14, 0.25),
	"dawn":      Color(0.90, 0.55, 0.30),
	"morning":   Color(0.70, 0.82, 0.95),
	"noon":      Color(0.72, 0.85, 0.98),
	"afternoon": Color(0.78, 0.80, 0.90),
	"sunset":    Color(0.72, 0.65, 0.55),
	"dusk":      Color(0.30, 0.20, 0.35),
	"night":     Color(0.12, 0.12, 0.22),
}

# Colores horizonte del suelo — DEBEN coincidir con el fog del océano
# a la distancia para crear una transición invisible cielo↔agua
const GROUND_HORIZON: Dictionary = {
	"pre_dawn":  Color(0.12, 0.12, 0.22),
	"dawn":      Color(0.52, 0.42, 0.38),
	"morning":   Color(0.45, 0.65, 0.82),
	"noon":      Color(0.42, 0.65, 0.88),
	"afternoon": Color(0.45, 0.62, 0.80),
	"sunset":    Color(0.45, 0.45, 0.50),
	"dusk":      Color(0.14, 0.14, 0.28),
	"night":     Color(0.06, 0.08, 0.18),
}

# Colores del cielo DEBAJO del horizonte — océano profundo
# para que donde termina el plano del agua, el cielo continúe sin corte
const GROUND_BOTTOM: Dictionary = {
	"pre_dawn":  Color(0.04, 0.07, 0.18),
	"dawn":      Color(0.08, 0.16, 0.30),
	"morning":   Color(0.05, 0.18, 0.40),
	"noon":      Color(0.05, 0.18, 0.42),
	"afternoon": Color(0.06, 0.18, 0.38),
	"sunset":    Color(0.10, 0.15, 0.28),
	"dusk":      Color(0.04, 0.06, 0.16),
	"night":     Color(0.02, 0.04, 0.12),
}

const AMBIENT_COLORS: Dictionary = {
	"pre_dawn":  Color(0.20, 0.20, 0.34),
	"dawn":      Color(0.52, 0.50, 0.58),
	"day":       Color(0.60, 0.68, 0.82),
	"afternoon": Color(0.62, 0.66, 0.78),
	"sunset":    Color(0.58, 0.52, 0.62),
	"dusk":      Color(0.26, 0.25, 0.40),
	"night":     Color(0.20, 0.24, 0.40),
}
const AMBIENT_ENERGY: Dictionary = {
	"pre_dawn":  0.45,
	"dawn":      0.38,
	"day":       0.55,
	"afternoon": 0.52,
	"sunset":    0.40,
	"dusk":      0.34,
	"night":     0.70,
}

const FOG_COLORS: Dictionary = {
	"pre_dawn":  Color(0.15, 0.13, 0.22),
	"dawn":      Color(0.75, 0.55, 0.38),
	"day":       Color(0.78, 0.84, 0.92),
	"afternoon": Color(0.80, 0.80, 0.85),
	"sunset":    Color(0.75, 0.72, 0.65),
	"dusk":      Color(0.22, 0.18, 0.30),
	"night":     Color(0.12, 0.12, 0.22),
}

const VFOG_DENSITY: Dictionary = {
	"pre_dawn":  0.003,
	"dawn":      0.008,
	"day":       0.004,
	"afternoon": 0.005,
	"sunset":    0.005,
	"dusk":      0.004,
	"night":     0.002,
}
const VFOG_ANISOTROPY: Dictionary = {
	"pre_dawn":  0.30,
	"dawn":      0.70,
	"day":       0.55,
	"afternoon": 0.58,
	"sunset":    0.58,
	"dusk":      0.35,
	"night":     0.20,
}
const VFOG_ALBEDO: Dictionary = {
	"pre_dawn":  Color(0.35, 0.30, 0.48),
	"dawn":      Color(0.90, 0.72, 0.50),
	"day":       Color(0.92, 0.92, 0.95),
	"afternoon": Color(0.92, 0.88, 0.82),
	"sunset":    Color(0.90, 0.85, 0.75),
	"dusk":      Color(0.40, 0.32, 0.45),
	"night":     Color(0.25, 0.28, 0.40),
}

const GLOW_INTENSITY: Dictionary = {
	"pre_dawn":  0.25,
	"dawn":      0.50,
	"day":       0.40,
	"afternoon": 0.42,
	"sunset":    0.50,
	"dusk":      0.35,
	"night":     0.30,
}
const GLOW_BLOOM: Dictionary = {
	"pre_dawn":  0.08,
	"dawn":      0.18,
	"day":       0.12,
	"afternoon": 0.14,
	"sunset":    0.18,
	"dusk":      0.10,
	"night":     0.06,
}

const SUN_DISK_SCALE: Dictionary = {
	"dawn":      1.8,
	"morning":   1.0,
	"noon":      0.8,
	"afternoon": 1.0,
	"sunset":    2.2,
	"night":     0.0,
}
const SUN_DISK_ENERGY: Dictionary = {
	"dawn":      8.0,
	"morning":   6.0,
	"noon":      5.0,
	"afternoon": 6.0,
	"sunset":    8.0,
	"night":     0.0,
}

const TONEMAP_EXPOSURE: Dictionary = {
	"pre_dawn":  0.90,
	"dawn":      1.00,
	"day":       1.00,
	"afternoon": 1.00,
	"sunset":    1.02,
	"dusk":      1.0,
	"night":     1.2,
}

const SATURATION: Dictionary = {
	"pre_dawn":  0.88,
	"dawn":      1.02,
	"day":       0.94,
	"afternoon": 0.96,
	"sunset":    1.04,
	"dusk":      0.95,
	"night":     0.90,
}

func _ready() -> void:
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

	if _env and _env.environment:
		var sky = _env.environment.sky
		if sky and sky.sky_material is ProceduralSkyMaterial:
			_sky_mat = sky.sky_material

	if _gm:
		_gm.connect("hour_changed", _on_hour_changed)
		_update_cycle(_gm.hour)

	# Agregar cámara de foto (F9 para activar)
	var photo_script = load("res://scripts/world/Atmosfera/PhotoCamera.gd")
	if photo_script:
		var photo_node = Node3D.new()
		photo_node.name = "PhotoCamera"
		photo_node.set_script(photo_script)
		if main:
			main.add_child(photo_node)
		else:
			add_child(photo_node)

func _process(_delta: float) -> void:
	if not _gm: return
	if _gm.game_speed <= 0.0: return
	if Engine.get_frames_drawn() % 4 != 0: return
	_update_cycle(_gm.get_precise_hour())

func _on_hour_changed(h: float) -> void:
	_update_cycle(h)

func _update_cycle(h: float) -> void:
	if h < 0: h = 0.0
	if h >= 24.0: h -= 24.0

	var from_key: String
	var to_key: String
	var t: float
	var sun_angle: float
	var sun_y_rotation: float = -30.0

	if h >= DAWN and h < SUNRISE:
		t = (h - DAWN) / (SUNRISE - DAWN)
		from_key = "pre_dawn"
		to_key = "dawn"
		sun_angle = lerpf(-12.0, 5.0, t)
	elif h >= SUNRISE and h < 9.0:
		t = (h - SUNRISE) / (9.0 - SUNRISE)
		from_key = "dawn"
		to_key = "morning"
		sun_angle = lerpf(5.0, 30.0, t)
	elif h >= 9.0 and h < NOON:
		t = (h - 9.0) / (NOON - 9.0)
		from_key = "morning"
		to_key = "noon"
		sun_angle = lerpf(30.0, 55.0, t)
	elif h >= NOON and h < AFTERNOON:
		t = (h - NOON) / (AFTERNOON - NOON)
		from_key = "noon"
		to_key = "afternoon"
		sun_angle = lerpf(55.0, 40.0, t)
	elif h >= AFTERNOON and h < SUNSET:
		t = (h - AFTERNOON) / (SUNSET - AFTERNOON)
		from_key = "afternoon"
		to_key = "sunset"
		sun_angle = lerpf(40.0, 8.0, t)
	elif h >= SUNSET and h < DUSK:
		t = (h - SUNSET) / (DUSK - SUNSET)
		from_key = "sunset"
		to_key = "dusk"
		sun_angle = lerpf(8.0, -12.0, t)
	else:
		from_key = "night"
		to_key = "night"
		t = 0.0
		sun_angle = -18.0

	var st: float = t * t * (3.0 - 2.0 * t)

	if h >= SUNSET or h < DAWN:
		get_tree().call_group("group_fires", "ignite")
	else:
		get_tree().call_group("group_fires", "extinguish")

	if _sun:
		_sun.light_color = _lerp_color_from_dict(SUN_COLORS, from_key, to_key, st) * season_sun_tint
		_sun.light_energy = _lerp_float_from_dict(SUN_ENERGY, from_key, to_key, st) * season_sun_mult * lerpf(1.0, weather_ambient_mult, 0.6)

		# Con el sol bajo el horizonte esta luz es la LUNA: alta y del otro lado. Antes
		# seguía al sol por debajo del horizonte, iluminaba desde abajo y la noche
		# quedaba negra aunque la "luna" tuviera energía.
		var light_angle: float = sun_angle
		var light_y: float = sun_y_rotation
		if sun_angle < 0.0:
			light_angle = 38.0
			light_y = sun_y_rotation + 160.0
		var sun_rot: Vector3 = _sun.rotation_degrees
		sun_rot.x = -light_angle
		sun_rot.y = light_y
		_sun.rotation_degrees = sun_rot

		var energy_ratio: float = clampf(_sun.light_energy / 2.5, 0.0, 1.0)
		_sun.shadow_opacity = lerpf(0.10, 0.70, energy_ratio)

		var is_night: bool = from_key == "night" and to_key == "night"
		var is_deep_dusk: bool = from_key == "dusk" and st > 0.8
		if is_night or is_deep_dusk:
			if _sun.shadow_enabled: _sun.shadow_enabled = false
		else:
			if not _sun.shadow_enabled: _sun.shadow_enabled = true

		# ── Actualizar océano con dirección real del sol + marea ──
		_update_ocean(sun_angle, sun_y_rotation, _sun.light_color, _sun.light_energy, h)

	if _env and _env.environment:
		var env: Environment = _env.environment

		var amb_col: Color = _lerp_ambient_color(from_key, to_key, st)
		amb_col = amb_col.lerp(amb_col * season_ambient_tint, season_ambient_tint_weight)
		amb_col = amb_col.lerp(weather_ambient_tint, weather_ambient_tint_weight)
		env.ambient_light_color = amb_col
		env.ambient_light_energy = _lerp_ambient_energy(from_key, to_key, st) * weather_ambient_mult

		var fog_col: Color = _lerp_color_from_dict(FOG_COLORS, from_key, to_key, st)
		fog_col = fog_col.lerp(season_fog_tint, season_fog_tint_weight)
		fog_col = fog_col.lerp(weather_fog_tint, weather_fog_tint_weight)
		env.fog_light_color = fog_col

		var vfog: float = _lerp_float_from_dict(VFOG_DENSITY, from_key, to_key, st)
		if season_vfog_density >= 0.0:
			vfog = lerpf(vfog, season_vfog_density, 0.5)
		env.volumetric_fog_density = vfog
		env.volumetric_fog_anisotropy = _lerp_float_from_dict(VFOG_ANISOTROPY, from_key, to_key, st)
		env.volumetric_fog_albedo = _lerp_color_from_dict(VFOG_ALBEDO, from_key, to_key, st)

		env.glow_intensity = _lerp_float_from_dict(GLOW_INTENSITY, from_key, to_key, st)
		env.glow_bloom = _lerp_float_from_dict(GLOW_BLOOM, from_key, to_key, st)

		env.tonemap_exposure = _lerp_tonemap(from_key, to_key, st)

		env.adjustment_saturation = _lerp_float_from_dict(SATURATION, from_key, to_key, st)

		var sky_top_col: Color = _lerp_color_from_dict(SKY_TOP, from_key, to_key, st)
		env.background_color = sky_top_col.darkened(0.2)

	if _sky_mat:
		_sky_mat.sky_top_color = _lerp_color_from_dict(SKY_TOP, from_key, to_key, st)
		_sky_mat.sky_horizon_color = _lerp_color_from_dict(SKY_HORIZON, from_key, to_key, st)
		_sky_mat.ground_bottom_color = _lerp_color_from_dict(GROUND_BOTTOM, from_key, to_key, st)
		_sky_mat.ground_horizon_color = _lerp_color_from_dict(GROUND_HORIZON, from_key, to_key, st)

		var sun_scale: float = _lerp_sun_disk(SUN_DISK_SCALE, from_key, to_key, st)
		var _sun_energy: float = _lerp_sun_disk(SUN_DISK_ENERGY, from_key, to_key, st)

		_sky_mat.sun_angle_max = clampf(sun_scale * 2.0, 0.1, 10.0)
		_sky_mat.sun_curve = clampf(0.15 / maxf(sun_scale, 0.01), 0.01, 1.0)

func _lerp_color_from_dict(dict: Dictionary, from_k: String, to_k: String, t: float) -> Color:
	var c_from: Color = _get_color(dict, from_k)
	var c_to: Color = _get_color(dict, to_k)
	return c_from.lerp(c_to, t)

func _lerp_float_from_dict(dict: Dictionary, from_k: String, to_k: String, t: float) -> float:
	var v_from: float = _get_float(dict, from_k)
	var v_to: float = _get_float(dict, to_k)
	return lerpf(v_from, v_to, t)

func _lerp_ambient_color(from_k: String, to_k: String, t: float) -> Color:
	var c_from: Color = _get_color(AMBIENT_COLORS, _map_to_ambient_key(from_k))
	var c_to: Color = _get_color(AMBIENT_COLORS, _map_to_ambient_key(to_k))
	return c_from.lerp(c_to, t)

func _lerp_ambient_energy(from_k: String, to_k: String, t: float) -> float:
	var v_from: float = _get_float(AMBIENT_ENERGY, _map_to_ambient_key(from_k))
	var v_to: float = _get_float(AMBIENT_ENERGY, _map_to_ambient_key(to_k))
	return lerpf(v_from, v_to, t)

func _lerp_tonemap(from_k: String, to_k: String, t: float) -> float:
	var v_from: float = _get_float(TONEMAP_EXPOSURE, _map_to_tonemap_key(from_k))
	var v_to: float = _get_float(TONEMAP_EXPOSURE, _map_to_tonemap_key(to_k))
	return lerpf(v_from, v_to, t)

func _lerp_sun_disk(dict: Dictionary, from_k: String, to_k: String, t: float) -> float:
	var v_from: float = _get_float(dict, _map_to_sun_disk_key(from_k))
	var v_to: float = _get_float(dict, _map_to_sun_disk_key(to_k))
	return lerpf(v_from, v_to, t)

func _map_to_ambient_key(phase: String) -> String:
	match phase:
		"pre_dawn": return "pre_dawn"
		"dawn": return "dawn"
		"morning", "noon": return "day"
		"afternoon": return "afternoon"
		"sunset": return "sunset"
		"dusk": return "dusk"
		"night": return "night"
	return "day"

func _map_to_tonemap_key(phase: String) -> String:
	match phase:
		"pre_dawn": return "pre_dawn"
		"dawn": return "dawn"
		"morning", "noon": return "day"
		"afternoon": return "afternoon"
		"sunset": return "sunset"
		"dusk": return "dusk"
		"night": return "night"
	return "day"

func _map_to_sun_disk_key(phase: String) -> String:
	match phase:
		"pre_dawn": return "night"
		"dawn": return "dawn"
		"morning": return "morning"
		"noon": return "noon"
		"afternoon": return "afternoon"
		"sunset": return "sunset"
		"dusk": return "night"
		"night": return "night"
	return "noon"

func _get_color(dict: Dictionary, key: String) -> Color:
	if dict.has(key):
		return dict[key]
	if dict.has("day"): return dict["day"]
	if dict.has("noon"): return dict["noon"]
	return Color.WHITE

func _get_float(dict: Dictionary, key: String) -> float:
	if dict.has(key):
		return dict[key]
	if dict.has("day"): return dict["day"]
	if dict.has("noon"): return dict["noon"]
	return 1.0

# ══════════════════════════════════════════════════════════════════════════════
# Océano — Sol dinámico + Marea
# ══════════════════════════════════════════════════════════════════════════════

const TIDE_AMPLITUDE: float = 0.35  # ±0.35m de variación
const TIDE_PERIOD_HOURS: float = 12.0  # Marea semidiurna

func _update_ocean(sun_angle_deg: float, sun_y_rot_deg: float,
		sun_col: Color, sun_e: float, hour: float) -> void:
	var ocean := _find_ocean_mesh()
	if not ocean: return
	var mat: ShaderMaterial = ocean.material_override as ShaderMaterial
	if not mat: return

	# ── Dirección del sol en world space (desde ángulos de rotación) ──
	var pitch: float = deg_to_rad(sun_angle_deg)
	var yaw: float = deg_to_rad(sun_y_rot_deg)
	var sun_dir := Vector3(
		cos(pitch) * sin(yaw),
		sin(pitch),
		cos(pitch) * cos(yaw)
	).normalized()
	# Si sol bajo horizonte, aplanar para que SSS no apunte hacia abajo
	if sun_dir.y < 0.0:
		sun_dir.y = 0.0
		if sun_dir.length() > 0.001:
			sun_dir = sun_dir.normalized()
		else:
			sun_dir = Vector3(0.5, 0.0, 0.5).normalized()

	mat.set_shader_parameter("sun_direction", sun_dir)
	mat.set_shader_parameter("sun_color", sun_col)
	mat.set_shader_parameter("sun_energy", clampf(sun_e / 2.8, 0.0, 1.0))

	# Pasar color del horizonte del cielo para que el fog del océano se funda
	if _sky_mat:
		mat.set_shader_parameter("horizon_color", _sky_mat.sky_horizon_color)

	# ── Marea semidiurna (2 ciclos por día) ──
	# La marea la calcula TideSystem (lógica y visual usan el mismo nivel).
	var tide = get_tree().get_first_node_in_group("tide_system")
	if tide:
		ocean.position.y = tide.get_level() + 0.05
	else:
		var tide_phase: float = hour / TIDE_PERIOD_HOURS * TAU
		var tide_offset: float = sin(tide_phase) * TIDE_AMPLITUDE
		var world = get_tree().get_first_node_in_group("world")
		if world and "sea_level" in world:
			ocean.position.y = world.sea_level + 0.05 + tide_offset

var _ocean_cache: MeshInstance3D = null

func _find_ocean_mesh() -> MeshInstance3D:
	if _ocean_cache and is_instance_valid(_ocean_cache):
		return _ocean_cache
	var nodes := get_tree().get_nodes_in_group("ocean_water")
	if nodes.size() > 0:
		_ocean_cache = nodes[0] as MeshInstance3D
		return _ocean_cache
	return null
