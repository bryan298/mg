extends Node
## ═══════════════════════════════════════════════════════════
##  DayNightCycle3D.gd — Ciclo día/noche visual
##  Controla: DirectionalLight3D, WorldEnvironment, Sky
##  Se sincroniza con GameManager3D.hour (0-24)
## ═══════════════════════════════════════════════════════════

var _sun: DirectionalLight3D = null
var _env: WorldEnvironment = null
var _gm: Node = null
var _sky_mat: ProceduralSkyMaterial = null

# ── Configuración de horas ──
const DAWN: float = 6.0 # Amanecer
const SUNRISE: float = 7.5 # Sol sale
const NOON: float = 12.0 # Mediodía
const SUNSET: float = 19.0 # Atardecer
const DUSK: float = 20.5 # Anochecer
const MIDNIGHT: float = 0.0

# ── Colores del sol por fase ──
const SUN_COLORS: Dictionary = {
	"dawn": Color(1.0, 0.65, 0.35),    # Naranja cálido
	"morning": Color(1.0, 0.95, 0.82), # Blanco dorado
	"noon": Color(1.0, 0.96, 0.88),    # Blanco brillante cálido
	"sunset": Color(1.0, 0.55, 0.25),  # Naranja intenso
	"dusk": Color(0.45, 0.35, 0.55),   # Morado tenue
	"night": Color(0.15, 0.18, 0.35),  # Azul oscuro
}

# ── Intensidades ──
const SUN_ENERGY: Dictionary = {
	"dawn": 1.0,
	"morning": 2.0,
	"noon": 2.5,
	"sunset": 1.2,
	"dusk": 0.4,
	"night": 0.08,
}

# ── Ambient light ──
const AMBIENT_COLORS: Dictionary = {
	"day": Color(0.82, 0.78, 0.68),    # Cálido, NO azulado
	"dawn": Color(0.60, 0.50, 0.40),
	"night": Color(0.18, 0.20, 0.35),
}
const AMBIENT_ENERGY: Dictionary = {
	"day": 1.2,
	"dawn": 0.7,
	"night": 0.30,
}

# ── Cielo ──
const SKY_TOP: Dictionary = {
	"day": Color(0.40, 0.60, 0.88),
	"dawn": Color(0.45, 0.30, 0.50),
	"night": Color(0.08, 0.10, 0.22),
}
const SKY_HORIZON: Dictionary = {
	"day": Color(0.75, 0.82, 0.92),
	"dawn": Color(0.90, 0.55, 0.30),
	"night": Color(0.12, 0.14, 0.25),
}

# ── Niebla ──
const FOG_COLORS: Dictionary = {
	"day": Color(0.78, 0.84, 0.92),
	"dawn": Color(0.80, 0.55, 0.35),
	"night": Color(0.10, 0.12, 0.22),
}


func _ready() -> void:
	await get_tree().process_frame
	
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_gm = svc.game_manager
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	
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
		print("[DayNight] Ciclo dia/noche activado")


func _process(_delta: float) -> void:
	if not _gm: return
	if _gm.game_speed <= 0.0: return
	# Throttle: actualizar iluminación cada 6 frames (~10 veces/segundo)
	# Las transiciones de luz son lo suficientemente lentas para esto
	if Engine.get_frames_drawn() % 6 != 0: return
	_update_cycle(_gm.get_precise_hour())


func _on_hour_changed(h: float) -> void:
	_update_cycle(h)


func _update_cycle(h: float) -> void:
	"""Actualizar iluminación según la hora del día."""
	if h < 0: h = 0.0
	if h >= 24.0: h -= 24.0
	
	var phase: String
	var t: float # Progreso dentro de la fase [0, 1]
	
	if h >= DAWN and h < SUNRISE:
		phase = "dawn_to_morning"
		t = (h - DAWN) / (SUNRISE - DAWN)
	elif h >= SUNRISE and h < NOON:
		phase = "morning_to_noon"
		t = (h - SUNRISE) / (NOON - SUNRISE)
	elif h >= NOON and h < SUNSET:
		phase = "noon_to_sunset"
		t = (h - NOON) / (SUNSET - NOON)
	elif h >= SUNSET and h < DUSK:
		phase = "sunset_to_dusk"
		t = (h - SUNSET) / (DUSK - SUNSET)
	else:
		phase = "night"
		t = 0.0
		
	# ── Control de Luces Dinámicas (Fogatas/Antorchas) ──
	# Encender fuegos al atardecer, apagarlos al amanecer
	if phase == "sunset_to_dusk" or phase == "night":
		get_tree().call_group("group_fires", "ignite")
	elif phase == "dawn_to_morning" or phase == "morning_to_noon" or phase == "noon_to_sunset":
		get_tree().call_group("group_fires", "extinguish")
	
	# ── Calcular valores interpolados ──
	var sun_color: Color
	var sun_energy: float
	var ambient_color: Color
	var ambient_energy: float
	var sky_top: Color
	var sky_horizon: Color
	var fog_color: Color
	var sun_angle: float # Rotación X del sol
	
	match phase:
		"dawn_to_morning":
			sun_color = SUN_COLORS["dawn"].lerp(SUN_COLORS["morning"], t)
			sun_energy = lerpf(SUN_ENERGY["dawn"], SUN_ENERGY["morning"], t)
			ambient_color = AMBIENT_COLORS["dawn"].lerp(AMBIENT_COLORS["day"], t)
			ambient_energy = lerpf(AMBIENT_ENERGY["dawn"], AMBIENT_ENERGY["day"], t)
			sky_top = SKY_TOP["dawn"].lerp(SKY_TOP["day"], t)
			sky_horizon = SKY_HORIZON["dawn"].lerp(SKY_HORIZON["day"], t)
			fog_color = FOG_COLORS["dawn"].lerp(FOG_COLORS["day"], t)
			sun_angle = lerpf(-5.0, 25.0, t)
		
		"morning_to_noon":
			sun_color = SUN_COLORS["morning"].lerp(SUN_COLORS["noon"], t)
			sun_energy = lerpf(SUN_ENERGY["morning"], SUN_ENERGY["noon"], t)
			ambient_color = AMBIENT_COLORS["day"]
			ambient_energy = AMBIENT_ENERGY["day"]
			sky_top = SKY_TOP["day"]
			sky_horizon = SKY_HORIZON["day"]
			fog_color = FOG_COLORS["day"]
			sun_angle = lerpf(25.0, 50.0, t)
		
		"noon_to_sunset":
			sun_color = SUN_COLORS["noon"].lerp(SUN_COLORS["sunset"], t)
			sun_energy = lerpf(SUN_ENERGY["noon"], SUN_ENERGY["sunset"], t)
			ambient_color = AMBIENT_COLORS["day"].lerp(AMBIENT_COLORS["dawn"], t)
			ambient_energy = lerpf(AMBIENT_ENERGY["day"], AMBIENT_ENERGY["dawn"], t)
			sky_top = SKY_TOP["day"].lerp(SKY_TOP["dawn"], t)
			sky_horizon = SKY_HORIZON["day"].lerp(SKY_HORIZON["dawn"], t)
			fog_color = FOG_COLORS["day"].lerp(FOG_COLORS["dawn"], t)
			sun_angle = lerpf(50.0, 10.0, t)
		
		"sunset_to_dusk":
			sun_color = SUN_COLORS["sunset"].lerp(SUN_COLORS["night"], t)
			sun_energy = lerpf(SUN_ENERGY["sunset"], SUN_ENERGY["night"], t)
			ambient_color = AMBIENT_COLORS["dawn"].lerp(AMBIENT_COLORS["night"], t)
			ambient_energy = lerpf(AMBIENT_ENERGY["dawn"], AMBIENT_ENERGY["night"], t)
			sky_top = SKY_TOP["dawn"].lerp(SKY_TOP["night"], t)
			sky_horizon = SKY_HORIZON["dawn"].lerp(SKY_HORIZON["night"], t)
			fog_color = FOG_COLORS["dawn"].lerp(FOG_COLORS["night"], t)
			sun_angle = lerpf(10.0, -10.0, t)
		
		"night":
			sun_color = SUN_COLORS["night"]
			sun_energy = SUN_ENERGY["night"]
			ambient_color = AMBIENT_COLORS["night"]
			ambient_energy = AMBIENT_ENERGY["night"]
			sky_top = SKY_TOP["night"]
			sky_horizon = SKY_HORIZON["night"]
			fog_color = FOG_COLORS["night"]
			sun_angle = -15.0
	
	# ── Aplicar al sol ──
	if _sun:
		_sun.light_color = sun_color
		_sun.light_energy = sun_energy
		# Rotar el sol (eje X para altura, Y para dirección)
		var sun_rot: Vector3 = _sun.rotation_degrees
		sun_rot.x = - sun_angle # Negativo porque mira "hacia abajo"
		_sun.rotation_degrees = sun_rot
		# Sombras más suaves de noche
		_sun.shadow_opacity = lerpf(0.15, 0.65, clampf(sun_energy / 2.0, 0.0, 1.0))
		
		# Optimización GPU: Apagar proyección de sombras cuando es totalmente de noche
		if phase == "night" or (phase == "sunset_to_dusk" and t > 0.9):
			if _sun.shadow_enabled: _sun.shadow_enabled = false
		else:
			if not _sun.shadow_enabled: _sun.shadow_enabled = true
	
	# ── Aplicar al ambiente ──
	if _env and _env.environment:
		var env: Environment = _env.environment
		env.ambient_light_color = ambient_color
		env.ambient_light_energy = ambient_energy
		env.fog_light_color = fog_color
		# Background color para cuando no hay sky
		env.background_color = sky_top.darkened(0.2)
	
	# ── Aplicar al cielo ──
	if _sky_mat:
		_sky_mat.sky_top_color = sky_top
		_sky_mat.sky_horizon_color = sky_horizon
		_sky_mat.ground_bottom_color = sky_top.darkened(0.5)
		_sky_mat.ground_horizon_color = sky_horizon.darkened(0.2)
