extends Node
## ═══════════════════════════════════════════════════════════
##  DayNightCycle3D.gd — Ciclo día/noche cinematográfico
##  Controla: DirectionalLight3D, WorldEnvironment, Sky,
##  God rays, Glow, Niebla volumétrica, Sun disk.
##  Se sincroniza con GameManager3D.hour (0-24)
## ═══════════════════════════════════════════════════════════

var _sun: DirectionalLight3D = null
var _env: WorldEnvironment = null
var _gm: Node = null
var _sky_mat: ProceduralSkyMaterial = null

# ── Configuración de horas ──
const DAWN: float = 5.5       # Cielo empieza a cambiar
const SUNRISE: float = 7.0    # Sol sale del horizonte
const NOON: float = 12.0      # Mediodía
const AFTERNOON: float = 16.0 # Tarde (sol empieza a bajar)
const SUNSET: float = 19.0    # Atardecer
const DUSK: float = 20.5      # Anochecer completo
const MIDNIGHT: float = 0.0

# ═══════════════════════════════════════════════════════════
#  PALETAS DE COLOR (cinematográficas)
# ═══════════════════════════════════════════════════════════

# ── Sol ──
const SUN_COLORS: Dictionary = {
	"pre_dawn":  Color(0.30, 0.20, 0.42),    # Morado suave antes del alba
	"dawn":      Color(1.00, 0.65, 0.35),     # Naranja dorado
	"morning":   Color(1.00, 0.92, 0.78),     # Blanco cálido
	"noon":      Color(1.00, 0.97, 0.92),     # Blanco brillante
	"afternoon": Color(1.00, 0.94, 0.82),     # Dorado suave
	"sunset":    Color(1.00, 0.78, 0.55),     # Dorado cálido pálido
	"dusk":      Color(0.45, 0.30, 0.48),     # Rosado-morado suave
	"night":     Color(0.20, 0.25, 0.45),     # Azul lunar
}

# ── Energía del sol ──
const SUN_ENERGY: Dictionary = {
	"pre_dawn":  0.08,
	"dawn":      1.2,
	"morning":   2.2,
	"noon":      2.8,
	"afternoon": 2.2,
	"sunset":    1.0,
	"dusk":      0.4,
	"night":     0.15,     # Luz de luna — visible
}

# ── Cielo top ──
const SKY_TOP: Dictionary = {
	"pre_dawn":  Color(0.08, 0.08, 0.20),
	"dawn":      Color(0.25, 0.35, 0.62),
	"morning":   Color(0.35, 0.58, 0.88),
	"noon":      Color(0.32, 0.55, 0.92),
	"afternoon": Color(0.38, 0.58, 0.85),
	"sunset":    Color(0.35, 0.38, 0.58),        # Azul con toque cálido sutil
	"dusk":      Color(0.12, 0.12, 0.28),
	"night":     Color(0.08, 0.10, 0.22),        # Azul oscuro pero VISIBLE
}

# ── Cielo horizonte ──
const SKY_HORIZON: Dictionary = {
	"pre_dawn":  Color(0.18, 0.14, 0.25),
	"dawn":      Color(0.90, 0.55, 0.30),     # Naranja suave
	"morning":   Color(0.70, 0.82, 0.95),
	"noon":      Color(0.72, 0.85, 0.98),
	"afternoon": Color(0.78, 0.80, 0.90),
	"sunset":    Color(0.72, 0.65, 0.55),      # Beige cálido sutil
	"dusk":      Color(0.30, 0.20, 0.35),
	"night":     Color(0.12, 0.12, 0.22),      # Más claro
}

# ── Suelo horizonte (reflejo del cielo en el suelo) ──
const GROUND_HORIZON: Dictionary = {
	"pre_dawn":  Color(0.10, 0.08, 0.15),
	"dawn":      Color(0.60, 0.35, 0.20),
	"morning":   Color(0.50, 0.60, 0.68),
	"noon":      Color(0.52, 0.62, 0.72),
	"afternoon": Color(0.55, 0.58, 0.65),
	"sunset":    Color(0.48, 0.42, 0.35),
	"dusk":      Color(0.20, 0.15, 0.25),
	"night":     Color(0.10, 0.10, 0.18),     # Más claro
}

# ── Ambient ──
const AMBIENT_COLORS: Dictionary = {
	"pre_dawn":  Color(0.18, 0.16, 0.28),
	"dawn":      Color(0.55, 0.45, 0.38),
	"day":       Color(0.80, 0.78, 0.70),
	"afternoon": Color(0.78, 0.72, 0.62),
	"sunset":    Color(0.72, 0.65, 0.55),     # Casi neutral cálido
	"dusk":      Color(0.28, 0.25, 0.38),
	"night":     Color(0.22, 0.25, 0.40),     # Azul lunar más brillante
}
const AMBIENT_ENERGY: Dictionary = {
	"pre_dawn":  0.20,
	"dawn":      0.60,
	"day":       1.20,
	"afternoon": 1.10,
	"sunset":    0.75,
	"dusk":      0.40,
	"night":     0.45,     # Mucho más visible de noche
}

# ── Niebla estándar ──
const FOG_COLORS: Dictionary = {
	"pre_dawn":  Color(0.15, 0.13, 0.22),
	"dawn":      Color(0.75, 0.55, 0.38),     # Dorada suave
	"day":       Color(0.78, 0.84, 0.92),
	"afternoon": Color(0.80, 0.80, 0.85),
	"sunset":    Color(0.75, 0.72, 0.65),      # Casi neutral
	"dusk":      Color(0.22, 0.18, 0.30),
	"night":     Color(0.12, 0.12, 0.22),      # Azulado visible
}

# ── Niebla volumétrica (god rays) ──
const VFOG_DENSITY: Dictionary = {
	"pre_dawn":  0.003,
	"dawn":      0.008,   # God rays suaves al amanecer
	"day":       0.004,
	"afternoon": 0.005,
	"sunset":    0.005,   # Casi igual que día
	"dusk":      0.004,
	"night":     0.002,
}
const VFOG_ANISOTROPY: Dictionary = {
	"pre_dawn":  0.30,
	"dawn":      0.70,    # Direccional pero no extremo
	"day":       0.55,
	"afternoon": 0.58,
	"sunset":    0.58,    # Sutil
	"dusk":      0.35,
	"night":     0.20,
}
const VFOG_ALBEDO: Dictionary = {
	"pre_dawn":  Color(0.35, 0.30, 0.48),
	"dawn":      Color(0.90, 0.72, 0.50),     # Dorado suave
	"day":       Color(0.92, 0.92, 0.95),
	"afternoon": Color(0.92, 0.88, 0.82),
	"sunset":    Color(0.90, 0.85, 0.75),      # Casi blanco cálido
	"dusk":      Color(0.40, 0.32, 0.45),
	"night":     Color(0.25, 0.28, 0.40),      # Azul lunar
}

# ── Glow (bloom) ──
const GLOW_INTENSITY: Dictionary = {
	"pre_dawn":  0.25,
	"dawn":      0.50,
	"day":       0.40,
	"afternoon": 0.42,
	"sunset":    0.50,    # Bloom moderado
	"dusk":      0.35,
	"night":     0.30,
}
const GLOW_BLOOM: Dictionary = {
	"pre_dawn":  0.08,
	"dawn":      0.18,
	"day":       0.12,
	"afternoon": 0.14,
	"sunset":    0.18,    # Bloom suave (no abrumador)
	"dusk":      0.10,
	"night":     0.06,
}

# ── Sun disk (ProceduralSkyMaterial) ──
const SUN_DISK_SCALE: Dictionary = {
	"dawn":      1.8,     # Sol grande en el horizonte
	"morning":   1.0,
	"noon":      0.8,     # Compacto en el cénit
	"afternoon": 1.0,
	"sunset":    2.2,     # Sol enorme al atardecer
	"night":     0.0,     # Invisible
}
const SUN_DISK_ENERGY: Dictionary = {
	"dawn":      8.0,
	"morning":   6.0,
	"noon":      5.0,
	"afternoon": 6.0,
	"sunset":    8.0,     # Brillante pero no cegador
	"night":     0.0,
}

# ── Exposure / Tonemap ──
const TONEMAP_EXPOSURE: Dictionary = {
	"pre_dawn":  0.85,
	"dawn":      0.92,
	"day":       0.95,
	"afternoon": 0.95,
	"sunset":    0.92,
	"dusk":      0.88,
	"night":     0.88,     # No bajar tanto — mantener visible
}

# ── Ajustes de imagen ──
const SATURATION: Dictionary = {
	"pre_dawn":  0.92,
	"dawn":      1.12,    # Colores vibrantes pero no exagerados
	"day":       1.08,
	"afternoon": 1.10,
	"sunset":    1.10,    # Sutil, no exagerado
	"dusk":      1.02,
	"night":     0.95,    # Casi normal — no desaturar mucho
}


func _ready() -> void:
	await get_tree().process_frame

	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")

	# Buscar nodos en el árbol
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
		# Aplicar estado inicial
		_update_cycle(_gm.hour)

	if OS.is_debug_build():
		print("[DayNight] ☀️ Ciclo día/noche cinematográfico activado")


func _process(_delta: float) -> void:
	if not _gm: return
	if _gm.game_speed <= 0.0: return
	# Actualizar iluminación cada 4 frames (~15 veces/segundo para transiciones suaves)
	if Engine.get_frames_drawn() % 4 != 0: return
	_update_cycle(_gm.get_precise_hour())


func _on_hour_changed(h: float) -> void:
	_update_cycle(h)


# ═══════════════════════════════════════════════════════════
#  CICLO PRINCIPAL — Interpolación por fases
# ═══════════════════════════════════════════════════════════

func _update_cycle(h: float) -> void:
	if h < 0: h = 0.0
	if h >= 24.0: h -= 24.0

	# Determinar fase y progreso [0, 1]
	var from_key: String
	var to_key: String
	var t: float
	var sun_angle: float
	var sun_y_rotation: float = -30.0  # Dirección base del sol

	if h >= DAWN and h < SUNRISE:
		# Pre-dawn → Dawn (sol apareciendo en horizonte)
		t = (h - DAWN) / (SUNRISE - DAWN)
		from_key = "pre_dawn"
		to_key = "dawn"
		sun_angle = lerpf(-12.0, 5.0, t)
	elif h >= SUNRISE and h < 9.0:
		# Dawn → Morning (sol subiendo)
		t = (h - SUNRISE) / (9.0 - SUNRISE)
		from_key = "dawn"
		to_key = "morning"
		sun_angle = lerpf(5.0, 30.0, t)
	elif h >= 9.0 and h < NOON:
		# Morning → Noon
		t = (h - 9.0) / (NOON - 9.0)
		from_key = "morning"
		to_key = "noon"
		sun_angle = lerpf(30.0, 55.0, t)
	elif h >= NOON and h < AFTERNOON:
		# Noon → Afternoon
		t = (h - NOON) / (AFTERNOON - NOON)
		from_key = "noon"
		to_key = "afternoon"
		sun_angle = lerpf(55.0, 40.0, t)
	elif h >= AFTERNOON and h < SUNSET:
		# Afternoon → Sunset
		t = (h - AFTERNOON) / (SUNSET - AFTERNOON)
		from_key = "afternoon"
		to_key = "sunset"
		sun_angle = lerpf(40.0, 8.0, t)
	elif h >= SUNSET and h < DUSK:
		# Sunset → Dusk (sol desapareciendo)
		t = (h - SUNSET) / (DUSK - SUNSET)
		from_key = "sunset"
		to_key = "dusk"
		sun_angle = lerpf(8.0, -12.0, t)
	else:
		# Night (dusk→midnight→pre_dawn)
		from_key = "night"
		to_key = "night"
		t = 0.0
		sun_angle = -18.0

	# Smoothstep para transiciones más naturales
	var st: float = t * t * (3.0 - 2.0 * t)

	# ── Control de Luces Dinámicas (Fogatas/Antorchas) ──
	if h >= SUNSET or h < DAWN:
		get_tree().call_group("group_fires", "ignite")
	else:
		get_tree().call_group("group_fires", "extinguish")

	# ═══════ APLICAR SOL ═══════
	if _sun:
		_sun.light_color = _lerp_color_from_dict(SUN_COLORS, from_key, to_key, st)
		_sun.light_energy = _lerp_float_from_dict(SUN_ENERGY, from_key, to_key, st)

		var sun_rot: Vector3 = _sun.rotation_degrees
		sun_rot.x = -sun_angle  # Negativo porque mira hacia abajo
		sun_rot.y = sun_y_rotation
		_sun.rotation_degrees = sun_rot

		# Sombras
		var energy_ratio: float = clampf(_sun.light_energy / 2.5, 0.0, 1.0)
		_sun.shadow_opacity = lerpf(0.10, 0.70, energy_ratio)

		# Optimización: Apagar sombras de noche
		var is_night: bool = from_key == "night" and to_key == "night"
		var is_deep_dusk: bool = from_key == "dusk" and st > 0.8
		if is_night or is_deep_dusk:
			if _sun.shadow_enabled: _sun.shadow_enabled = false
		else:
			if not _sun.shadow_enabled: _sun.shadow_enabled = true

	# ═══════ APLICAR ENVIRONMENT ═══════
	if _env and _env.environment:
		var env: Environment = _env.environment

		# Ambient
		env.ambient_light_color = _lerp_ambient_color(from_key, to_key, st)
		env.ambient_light_energy = _lerp_ambient_energy(from_key, to_key, st)

		# Fog estándar
		env.fog_light_color = _lerp_color_from_dict(FOG_COLORS, from_key, to_key, st)

		# Fog volumétrico (god rays)
		env.volumetric_fog_density = _lerp_float_from_dict(VFOG_DENSITY, from_key, to_key, st)
		env.volumetric_fog_anisotropy = _lerp_float_from_dict(VFOG_ANISOTROPY, from_key, to_key, st)
		env.volumetric_fog_albedo = _lerp_color_from_dict(VFOG_ALBEDO, from_key, to_key, st)

		# Glow (bloom)
		env.glow_intensity = _lerp_float_from_dict(GLOW_INTENSITY, from_key, to_key, st)
		env.glow_bloom = _lerp_float_from_dict(GLOW_BLOOM, from_key, to_key, st)

		# Tonemap exposure
		env.tonemap_exposure = _lerp_tonemap(from_key, to_key, st)

		# Ajustes de imagen
		env.adjustment_saturation = _lerp_float_from_dict(SATURATION, from_key, to_key, st)

		# Background
		var sky_top_col: Color = _lerp_color_from_dict(SKY_TOP, from_key, to_key, st)
		env.background_color = sky_top_col.darkened(0.2)

	# ═══════ APLICAR CIELO ═══════
	if _sky_mat:
		_sky_mat.sky_top_color = _lerp_color_from_dict(SKY_TOP, from_key, to_key, st)
		_sky_mat.sky_horizon_color = _lerp_color_from_dict(SKY_HORIZON, from_key, to_key, st)
		_sky_mat.ground_bottom_color = _lerp_color_from_dict(SKY_TOP, from_key, to_key, st).darkened(0.5)
		_sky_mat.ground_horizon_color = _lerp_color_from_dict(GROUND_HORIZON, from_key, to_key, st)

		# Sun disk — tamaño y energía
		var sun_scale: float = _lerp_sun_disk(SUN_DISK_SCALE, from_key, to_key, st)
		var sun_energy: float = _lerp_sun_disk(SUN_DISK_ENERGY, from_key, to_key, st)

		# ProceduralSkyMaterial no tiene sun_disk_scale directamente,
		# pero podemos controlar sun_angle_max y sun_curve
		_sky_mat.sun_angle_max = clampf(sun_scale * 2.0, 0.1, 10.0)
		_sky_mat.sun_curve = clampf(0.15 / maxf(sun_scale, 0.01), 0.01, 1.0)


# ═══════════════════════════════════════════════════════════
#  HELPERS DE INTERPOLACIÓN
# ═══════════════════════════════════════════════════════════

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


# ── Mapeo de claves de fase a claves de diccionario ──
# Algunos diccionarios no tienen todas las fases, estos helpers mapean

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


# ── Getters seguros con fallback ──

func _get_color(dict: Dictionary, key: String) -> Color:
	if dict.has(key):
		return dict[key]
	# Fallback keys
	if dict.has("day"): return dict["day"]
	if dict.has("noon"): return dict["noon"]
	return Color.WHITE

func _get_float(dict: Dictionary, key: String) -> float:
	if dict.has(key):
		return dict[key]
	if dict.has("day"): return dict["day"]
	if dict.has("noon"): return dict["noon"]
	return 1.0
