extends Node3D
## ═══════════════════════════════════════════════════════════
##  WeatherSystem.gd — Sistema de clima real
##  Lluvia visual con GPUParticles3D + modificación de ambiente
##  La probabilidad de lluvia depende de la estación:
##  - Primavera: 40% (lluvias frecuentes para sembrar)
##  - Verano: 15% (seco y caluroso)
##  - Otoño: 35% (moderada)
##  - Invierno: 10% (seco frío, poca lluvia)
##  La lluvia se decide por día usando hash determinístico.
##  Puede empezar/parar a lo largo del día con transiciones.
## ═══════════════════════════════════════════════════════════

signal weather_changed(is_raining: bool)

## ═══ CONFIGURACIÓN ═══
const RAIN_CHANCE_PER_SEASON: Dictionary = {
	0: 0.40,   # SPRING: lluvias frecuentes
	1: 0.15,   # SUMMER: seco
	2: 0.35,   # AUTUMN: moderada
	3: 0.10,   # WINTER: poca
}

## Horas típicas en que puede empezar/parar la lluvia
const RAIN_START_HOURS: Array[float] = [4.0, 8.0, 13.0, 18.0]
const RAIN_DURATION_HOURS: Dictionary = {
	0: {"min": 3.0, "max": 8.0},   # Primavera: lluvias largas
	1: {"min": 1.0, "max": 3.0},   # Verano: chubascos cortos
	2: {"min": 2.0, "max": 6.0},   # Otoño: moderada
	3: {"min": 1.0, "max": 4.0},   # Invierno: cortas
}

## Partículas
const RAIN_AREA_SIZE: float = 60.0       # Radio de cobertura (balance visual/rendimiento)
const RAIN_HEIGHT: float = 30.0          # Altura donde se generan las gotas
const RAIN_PARTICLE_COUNT: int = 4000    # 4000 gotas bonitas (optimizado con ALPHA_SCISSOR)
const RAIN_SPEED: float = 25.0           # Velocidad de caída
const RAIN_FADE_SPEED: float = 2.0       # Velocidad del fade in/out

## ═══ ESTADO ═══
var is_raining: bool = false
var is_snowing: bool = false
var _rain_intensity: float = 0.0    # 0.0 = sin lluvia, 1.0 = lluvia completa
var _snow_intensity: float = 0.0    # 0.0 = sin nieve, 1.0 = nevada completa
var _target_intensity: float = 0.0  # Hacia dónde animar (lluvia)
var _target_snow_intensity: float = 0.0  # Hacia dónde animar (nieve)
var _rain_start_hour: float = -1.0  # Hora de inicio de lluvia hoy
var _rain_end_hour: float = -1.0    # Hora de fin de lluvia hoy
var _today_can_rain: bool = false   # Si hoy toca lluvia
var _today_can_snow: bool = false   # Si hoy toca nieve (invierno)
var _current_day: int = -1

## ═══ NIEVE CONFIG ═══
const SNOW_CHANCE_WINTER: float = 0.65    # 65% de probabilidad de nieve en invierno
const SNOW_PARTICLE_COUNT: int = 3000     # Copos de nieve
const SNOW_SPEED: float = 4.0             # Caída lenta y suave
const SNOW_FADE_SPEED: float = 1.5        # Fade más lento que la lluvia
const SNOW_AREA_SIZE: float = 55.0        # Radio de cobertura
const SNOW_HEIGHT: float = 25.0           # Altura de generación

## Nodos internos
var _particles: GPUParticles3D = null
var _splash_particles: GPUParticles3D = null
var _snow_particles: GPUParticles3D = null
var _gm: Node = null
var _env: WorldEnvironment = null
var _camera_ref: Camera3D = null

## Colores originales del cielo (para restaurar)
var _original_fog_density: float = 0.0
var _original_ambient_energy: float = 0.0
var _saved_env: bool = false


func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_gm = svc.game_manager
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	
	# Buscar WorldEnvironment
	var main = get_node_or_null("/root/Main")
	if main:
		_env = main.get_node_or_null("WorldEnvironment")
	
	# Crear sistemas de partículas
	_create_rain_particles()
	_create_splash_particles()
	_create_snow_particles()
	
	# Conectar señales
	if _gm:
		_gm.connect("hour_changed", _on_hour_changed)
		_gm.connect("day_changed", _on_day_changed)
		# Evaluar día actual inmediatamente
		_plan_rain_for_day(_gm.day)


func _process(delta: float) -> void:
	if not _gm or _gm.game_speed <= 0.0: return
	
	# ── RAIN processing ──
	var rain_fading: bool = abs(_rain_intensity - _target_intensity) > 0.01
	if not is_raining and not rain_fading:
		if _today_can_rain and Engine.get_frames_drawn() % 30 == 0:
			var h: float = _gm.get_precise_hour()
			if h >= _rain_start_hour and h < _rain_end_hour:
				_start_rain()
	else:
		_follow_camera()
		if rain_fading:
			_rain_intensity = move_toward(_rain_intensity, _target_intensity, delta * RAIN_FADE_SPEED)
			_apply_rain_intensity(_rain_intensity)
		elif _rain_intensity != _target_intensity:
			_rain_intensity = _target_intensity
			_apply_rain_intensity(_rain_intensity)
		if _today_can_rain and Engine.get_frames_drawn() % 30 == 0:
			var h: float = _gm.get_precise_hour()
			var should_rain: bool = h >= _rain_start_hour and h < _rain_end_hour
			if not should_rain and is_raining:
				_stop_rain()
	
	# ── SNOW processing ──
	var snow_fading: bool = abs(_snow_intensity - _target_snow_intensity) > 0.01
	if not is_snowing and not snow_fading:
		if _today_can_snow and Engine.get_frames_drawn() % 30 == 0:
			var h: float = _gm.get_precise_hour()
			if h >= _rain_start_hour and h < _rain_end_hour:
				_start_snow()
	else:
		_follow_camera()
		if snow_fading:
			_snow_intensity = move_toward(_snow_intensity, _target_snow_intensity, delta * SNOW_FADE_SPEED)
			_apply_snow_intensity(_snow_intensity)
		elif _snow_intensity != _target_snow_intensity:
			_snow_intensity = _target_snow_intensity
			_apply_snow_intensity(_snow_intensity)
		if _today_can_snow and Engine.get_frames_drawn() % 30 == 0:
			var h: float = _gm.get_precise_hour()
			var should_snow: bool = h >= _rain_start_hour and h < _rain_end_hour
			if not should_snow and is_snowing:
				_stop_snow()


## ═══════════════════════════════════════════════════════════
##  PLANIFICACIÓN DE LLUVIA (determinística por seed)
## ═══════════════════════════════════════════════════════════

func _on_day_changed(day: int) -> void:
	_plan_rain_for_day(day)

func _on_hour_changed(_h: float) -> void:
	pass # La verificación de horas se hace en _process


func _plan_rain_for_day(day: int) -> void:
	"""Planificar si llueve/nieva hoy y cuándo, usando hash determinístico."""
	if day == _current_day: return
	_current_day = day
	
	# Obtener seed del mundo
	var world_seed: int = 0
	var world = get_tree().get_first_node_in_group("world")
	if world and "master_seed" in world:
		world_seed = world.master_seed
	
	var season: int = _gm.season if _gm else 0
	
	# ── Invierno: nieve en vez de lluvia ──
	_today_can_snow = false
	_today_can_rain = false
	
	if season == 3: # WINTER
		var snow_hash: int = hash(world_seed * 31 + day * 7)
		_today_can_snow = (abs(snow_hash) % 100) < int(SNOW_CHANCE_WINTER * 100)
		
		if _today_can_snow:
			var start_hash: int = hash(world_seed * 17 + day * 13)
			var start_idx: int = abs(start_hash) % RAIN_START_HOURS.size()
			_rain_start_hour = RAIN_START_HOURS[start_idx]
			var dur_hash: int = hash(world_seed * 43 + day * 11)
			var dur_frac: float = float(abs(dur_hash) % 100) / 100.0
			var duration: float = 3.0 + dur_frac * 6.0 # Nevadas largas (3-9 horas)
			_rain_end_hour = minf(_rain_start_hour + duration, 23.5)
			
			if OS.is_debug_build():
				print("[❄️ Clima] Día %d (Invierno): NIEVE de %02d:00 a %02d:00" % [
					day, int(_rain_start_hour), int(_rain_end_hour)])
		else:
			_rain_start_hour = -1.0
			_rain_end_hour = -1.0
			if is_snowing: _stop_snow()
	else:
		# Temporadas no-invierno: lluvia normal
		var rain_chance: float = RAIN_CHANCE_PER_SEASON.get(season, 0.3)
		var hash_val: int = hash(world_seed * 31 + day * 7)
		_today_can_rain = (abs(hash_val) % 100) < int(rain_chance * 100)
		
		if _today_can_rain:
			var start_hash: int = hash(world_seed * 17 + day * 13)
			var start_idx: int = abs(start_hash) % RAIN_START_HOURS.size()
			_rain_start_hour = RAIN_START_HOURS[start_idx]
			var dur: Dictionary = RAIN_DURATION_HOURS.get(season, {"min": 2.0, "max": 5.0})
			var dur_hash: int = hash(world_seed * 43 + day * 11)
			var dur_frac: float = float(abs(dur_hash) % 100) / 100.0
			var duration: float = dur["min"] + dur_frac * (dur["max"] - dur["min"])
			_rain_end_hour = minf(_rain_start_hour + duration, 23.5)
			
			if OS.is_debug_build():
				var season_names: Array = ["Primavera", "Verano", "Otoño", "Invierno"]
				print("[🌧️ Clima] Día %d (%s): lluvia de %02d:00 a %02d:00" % [
					day, season_names[season], int(_rain_start_hour), int(_rain_end_hour)])
		else:
			_rain_start_hour = -1.0
			_rain_end_hour = -1.0
			if is_raining: _stop_rain()
		# Parar nieve si cambió de estación
		if is_snowing: _stop_snow()


## ═══════════════════════════════════════════════════════════
##  INICIO / FIN DE LLUVIA
## ═══════════════════════════════════════════════════════════

func _start_rain() -> void:
	if is_raining: return
	is_raining = true
	_target_intensity = 1.0
	
	# Guardar estado original del ambiente (solo una vez)
	if not _saved_env and _env and _env.environment:
		_original_fog_density = _env.environment.fog_density
		_original_ambient_energy = _env.environment.ambient_light_energy
		_saved_env = true
	
	# Activar partículas
	if _particles:
		_particles.emitting = true
	if _splash_particles:
		_splash_particles.emitting = true
	
	weather_changed.emit(true)
	
	if _gm:
		_gm.game_notification.emit( "🌧️ Ha empezado a llover", "info")
	if OS.is_debug_build():
		print("[🌧️ Clima] Lluvia iniciada")


func _stop_rain() -> void:
	if not is_raining: return
	is_raining = false
	_target_intensity = 0.0
	
	weather_changed.emit(false)
	
	if _gm:
		_gm.game_notification.emit( "☀️ Ha dejado de llover", "info")
	if OS.is_debug_build():
		print("[🌧️ Clima] Lluvia detenida")


## ═══════════════════════════════════════════════════════════
##  INTENSIDAD Y EFECTOS VISUALES
## ═══════════════════════════════════════════════════════════

func _apply_rain_intensity(intensity: float) -> void:
	"""Aplicar efectos visuales según la intensidad de lluvia."""
	
	# ── Partículas ──
	if _particles:
		# Apagar por completo si la intensidad es casi 0
		if intensity < 0.01:
			_particles.emitting = false
		else:
			if not _particles.emitting:
				_particles.emitting = true
			if _particles.process_material:
				var mat: ParticleProcessMaterial = _particles.process_material
				_particles.amount = int(RAIN_PARTICLE_COUNT * intensity)
				mat.color = Color(0.7, 0.75, 0.85, intensity * 0.5)
	
	if _splash_particles:
		if intensity < 0.01:
			_splash_particles.emitting = false
		else:
			if not _splash_particles.emitting:
				_splash_particles.emitting = true
			if _splash_particles.process_material:
				var smat: ParticleProcessMaterial = _splash_particles.process_material
				_splash_particles.amount = int(150 * intensity)
				smat.color = Color(0.8, 0.85, 0.9, intensity * 0.3)
	
	# ── Ambiente: oscurecer cielo y aumentar niebla ──
	if _env and _env.environment:
		var env: Environment = _env.environment
		# Aumentar densidad de niebla con la lluvia (efecto de visibilidad reducida)
		var base_fog: float = _original_fog_density if _saved_env else 0.0
		env.fog_density = base_fog + intensity * 0.003
		
		# Reducir ligeramente la light ambient (cielo nublado)
		if _saved_env:
			env.ambient_light_energy = lerpf(_original_ambient_energy,
				_original_ambient_energy * 0.65, intensity)


func _follow_camera() -> void:
	"""Mover el emisor de lluvia para que siga a la cámara."""
	if not _camera_ref or not is_instance_valid(_camera_ref):
		_camera_ref = get_viewport().get_camera_3d()
	if not _camera_ref: return
	
	# Posicionar encima de la cámara
	var cam_pos: Vector3 = _camera_ref.global_position
	global_position = Vector3(cam_pos.x, RAIN_HEIGHT, cam_pos.z)


## ═══════════════════════════════════════════════════════════
##  CREAR PARTÍCULAS DE LLUVIA
## ═══════════════════════════════════════════════════════════

func _create_rain_particles() -> void:
	"""Crear GPUParticles3D para gotas de lluvia."""
	_particles = GPUParticles3D.new()
	_particles.name = "RainParticles"
	_particles.amount = RAIN_PARTICLE_COUNT
	_particles.lifetime = RAIN_HEIGHT / RAIN_SPEED  # Tiempo que tarda en caer
	_particles.emitting = false
	_particles.one_shot = false
	_particles.explosiveness = 0.0
	_particles.randomness = 0.3
	_particles.visibility_aabb = AABB(
		Vector3(-RAIN_AREA_SIZE, -RAIN_HEIGHT, -RAIN_AREA_SIZE),
		Vector3(RAIN_AREA_SIZE * 2, RAIN_HEIGHT * 2, RAIN_AREA_SIZE * 2)
	)
	# Las gotas no proyectan/reciben sombras
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	# Material de proceso (física de las partículas)
	var process_mat := ParticleProcessMaterial.new()
	process_mat.direction = Vector3(0, -1, 0)
	process_mat.spread = 3.0  # Casi vertical, ligera inclinación
	process_mat.initial_velocity_min = RAIN_SPEED * 0.85
	process_mat.initial_velocity_max = RAIN_SPEED * 1.15
	process_mat.gravity = Vector3(0, -2.0, 0)  # Poca gravedad extra (ya caen rápido)
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_mat.emission_box_extents = Vector3(RAIN_AREA_SIZE, 0.5, RAIN_AREA_SIZE)
	process_mat.damping_min = 0.0
	process_mat.damping_max = 0.0
	# Color semi-transparente azulado
	process_mat.color = Color(0.7, 0.75, 0.85, 0.5)
	_particles.process_material = process_mat
	
	# Mesh de cada gota: línea vertical fina (QuadMesh estirado)
	var drop_mesh := QuadMesh.new()
	drop_mesh.size = Vector2(0.02, 0.6)  # Muy delgada, ligeramente larga
	
	# Material visual optimizado: ALPHA_SCISSOR en vez de transparencia real
	# ALPHA_SCISSOR es MUCHO más rápido que TRANSPARENCY_ALPHA porque
	# no necesita sorting ni blending costoso por pixel
	var visual_mat := StandardMaterial3D.new()
	visual_mat.albedo_color = Color(0.65, 0.72, 0.85, 0.6)
	visual_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	visual_mat.alpha_scissor_threshold = 0.1
	visual_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visual_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	visual_mat.no_depth_test = true  # Skip z-buffer (gotas no necesitan profundidad exacta)
	visual_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual_mat.render_priority = -1  # Renderizar primero (antes de objetos sólidos)
	drop_mesh.material = visual_mat
	
	_particles.draw_pass_1 = drop_mesh
	add_child(_particles)


func _create_splash_particles() -> void:
	"""Crear partículas de salpicaduras en el suelo."""
	_splash_particles = GPUParticles3D.new()
	_splash_particles.name = "SplashParticles"
	_splash_particles.amount = 150
	_splash_particles.lifetime = 0.4
	_splash_particles.emitting = false
	_splash_particles.one_shot = false
	_splash_particles.explosiveness = 0.0
	_splash_particles.randomness = 0.5
	_splash_particles.visibility_aabb = AABB(
		Vector3(-RAIN_AREA_SIZE, -5, -RAIN_AREA_SIZE),
		Vector3(RAIN_AREA_SIZE * 2, 10, RAIN_AREA_SIZE * 2)
	)
	_splash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	var splash_mat := ParticleProcessMaterial.new()
	splash_mat.direction = Vector3(0, 1, 0)  # Hacia arriba (salpicadura)
	splash_mat.spread = 60.0
	splash_mat.initial_velocity_min = 1.0
	splash_mat.initial_velocity_max = 3.0
	splash_mat.gravity = Vector3(0, -8.0, 0)
	splash_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	splash_mat.emission_box_extents = Vector3(RAIN_AREA_SIZE, 0.1, RAIN_AREA_SIZE)
	splash_mat.color = Color(0.8, 0.85, 0.9, 0.3)
	splash_mat.scale_min = 0.5
	splash_mat.scale_max = 1.5
	_splash_particles.process_material = splash_mat
	
	# Mini-quad para salpicadura
	var splash_mesh := QuadMesh.new()
	splash_mesh.size = Vector2(0.08, 0.08)
	
	var splash_visual := StandardMaterial3D.new()
	splash_visual.albedo_color = Color(0.75, 0.8, 0.9, 0.4)
	splash_visual.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	splash_visual.alpha_scissor_threshold = 0.1
	splash_visual.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	splash_visual.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	splash_visual.cull_mode = BaseMaterial3D.CULL_DISABLED
	splash_visual.no_depth_test = true
	splash_mesh.material = splash_visual
	
	_splash_particles.draw_pass_1 = splash_mesh
	
	# Posicionar a nivel del suelo (relativo al nodo padre que está en RAIN_HEIGHT)
	_splash_particles.position.y = -RAIN_HEIGHT + 1.0  # Justo un poco arriba del suelo
	add_child(_splash_particles)


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA
## ═══════════════════════════════════════════════════════════

func is_raining_now() -> bool:
	"""Para que otros sistemas sepan si está lloviendo en tiempo real."""
	return is_raining

func get_rain_intensity() -> float:
	"""Intensidad actual de lluvia 0.0 - 1.0."""
	return _rain_intensity

func will_rain_today() -> bool:
	"""Si está planificado que llueva hoy."""
	return _today_can_rain

func get_rain_hours() -> Dictionary:
	"""Horas de lluvia programadas para hoy."""
	if not _today_can_rain: return {}
	return {"start": _rain_start_hour, "end": _rain_end_hour}

func get_snow_intensity() -> float:
	"""Intensidad actual de nieve 0.0 - 1.0."""
	return _snow_intensity

func will_snow_today() -> bool:
	"""Si está planificado que nieve hoy."""
	return _today_can_snow

func get_precipitation_type() -> String:
	"""Tipo de precipitación actual."""
	if is_snowing: return "snow"
	if is_raining: return "rain"
	return "none"


## ═══════════════════════════════════════════════════════════
##  NIEVE — Partículas y control
## ═══════════════════════════════════════════════════════════

func _create_snow_particles() -> void:
	"""Crear GPUParticles3D para copos de nieve."""
	_snow_particles = GPUParticles3D.new()
	_snow_particles.name = "SnowParticles"
	_snow_particles.amount = SNOW_PARTICLE_COUNT
	_snow_particles.lifetime = SNOW_HEIGHT / SNOW_SPEED * 1.5
	_snow_particles.emitting = false
	_snow_particles.visibility_aabb = AABB(
		Vector3(-SNOW_AREA_SIZE, -2, -SNOW_AREA_SIZE),
		Vector3(SNOW_AREA_SIZE * 2, SNOW_HEIGHT + 5, SNOW_AREA_SIZE * 2))
	
	# Material de partículas de nieve
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 10.0  # Más concentrado que lluvia, pero con drift
	mat.gravity = Vector3(0, -SNOW_SPEED, 0)  # Caída lenta
	mat.initial_velocity_min = 0.5
	mat.initial_velocity_max = 1.5
	mat.angular_velocity_min = -30.0  # Rotación de copos
	mat.angular_velocity_max = 30.0
	mat.damping_min = 1.0  # Resistencia del aire — flotante
	mat.damping_max = 3.0
	# Turbulencia — movimiento errático lateral (drift)
	mat.turbulence_enabled = true
	mat.turbulence_noise_strength = 2.0
	mat.turbulence_noise_speed_random = 0.5
	mat.turbulence_noise_scale = 6.0
	mat.turbulence_influence_min = 0.3
	mat.turbulence_influence_max = 0.6
	# Emisión desde un box grande
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(SNOW_AREA_SIZE, 1.0, SNOW_AREA_SIZE)
	# Scale: copos de nieve más grandes
	mat.scale_min = 0.04
	mat.scale_max = 0.12
	# Fade out al final
	mat.color = Color(1.0, 1.0, 1.0, 0.9)
	
	_snow_particles.process_material = mat
	
	# Mesh de los copos (esfera aplastada = copo)
	var draw_pass := SphereMesh.new()
	draw_pass.radius = 0.12
	draw_pass.height = 0.06  # Aplastado = forma de copo
	draw_pass.radial_segments = 4
	draw_pass.rings = 2
	
	var flake_mat := StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.95, 0.97, 1.0, 0.85)
	flake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake_mat.no_depth_test = true
	draw_pass.material = flake_mat
	
	_snow_particles.draw_pass_1 = draw_pass
	_snow_particles.position.y = SNOW_HEIGHT
	add_child(_snow_particles)


func _start_snow() -> void:
	"""Iniciar nevada."""
	if is_snowing: return
	is_snowing = true
	_target_snow_intensity = 1.0
	if _snow_particles:
		_snow_particles.emitting = true
	
	# Guardar valores originales del ambiente
	if _env and _env.environment and not _saved_env:
		_original_fog_density = _env.environment.fog_density
		_original_ambient_energy = _env.environment.ambient_light_energy
		_saved_env = true
	
	if OS.is_debug_build():
		print("[❄️ Clima] Nevada iniciada")
	if _gm and _gm.has_signal("game_notification"):
		_gm.game_notification.emit("❄️ Ha empezado a nevar", "info")


func _stop_snow() -> void:
	"""Detener nevada con fade."""
	if not is_snowing: return
	is_snowing = false
	_target_snow_intensity = 0.0
	
	if OS.is_debug_build():
		print("[❄️ Clima] Nevada terminando...")


func _apply_snow_intensity(intensity: float) -> void:
	"""Aplicar intensidad de nieve al ambiente."""
	if _snow_particles:
		if intensity <= 0.01:
			_snow_particles.emitting = false
		else:
			_snow_particles.emitting = true
			# Escalar cantidad de partículas con intensidad
			_snow_particles.amount = int(SNOW_PARTICLE_COUNT * intensity)
	
	if _env and _env.environment and _saved_env:
		var env: Environment = _env.environment
		# Niebla blanca/grisácea durante nevar (más leve que lluvia)
		var snow_fog := Color(0.75, 0.78, 0.82)
		env.fog_light_color = env.fog_light_color.lerp(snow_fog, intensity * 0.5)
		env.fog_density = lerpf(_original_fog_density, _original_fog_density + 0.008, intensity)
		
		# Ambient ligeramente más brillante (reflejo de nieve)
		env.ambient_light_energy = lerpf(_original_ambient_energy, _original_ambient_energy + 0.15, intensity)
		# Tinte blanco en el ambient
		var snow_ambient := Color(0.7, 0.72, 0.78)
		env.ambient_light_color = env.ambient_light_color.lerp(snow_ambient, intensity * 0.3)
	
	# Restaurar si intensidad = 0
	if intensity <= 0.01 and _saved_env and _env and _env.environment:
		_env.environment.fog_density = _original_fog_density
		_env.environment.ambient_light_energy = _original_ambient_energy
		if not is_raining:
			_saved_env = false


## ═══ Serialización ═══

func serialize() -> Dictionary:
	return {
		"is_raining": is_raining,
		"is_snowing": is_snowing,
		"rain_intensity": _rain_intensity,
		"snow_intensity": _snow_intensity,
		"today_can_rain": _today_can_rain,
		"today_can_snow": _today_can_snow,
		"rain_start_hour": _rain_start_hour,
		"rain_end_hour": _rain_end_hour,
		"current_day": _current_day,
	}

func deserialize(data: Dictionary) -> void:
	_today_can_rain = data.get("today_can_rain", false)
	_today_can_snow = data.get("today_can_snow", false)
	_rain_start_hour = data.get("rain_start_hour", -1.0)
	_rain_end_hour = data.get("rain_end_hour", -1.0)
	_current_day = data.get("current_day", -1)
	
	var was_raining: bool = data.get("is_raining", false)
	if was_raining:
		_start_rain()
		_rain_intensity = data.get("rain_intensity", 1.0)
		_target_intensity = _rain_intensity
		_apply_rain_intensity(_rain_intensity)
	
	var was_snowing: bool = data.get("is_snowing", false)
	if was_snowing:
		_start_snow()
		_snow_intensity = data.get("snow_intensity", 1.0)
		_target_snow_intensity = _snow_intensity
		_apply_snow_intensity(_snow_intensity)

