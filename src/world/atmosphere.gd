class_name Atmosphere
extends Node3D
## Cielo, sol, luna, niebla y el "look" del juego (estilo diorama de docs/referencias/).
##
## Se arma una vez (WorldEnvironment + sol + luna) y en cada cuadro sigue la hora del
## reloj: el sol sale al este a las 6 y se pone al oeste a las 20, con luz naranja al
## amanecer y al atardecer, cálida al mediodía y azul de luna de noche. El cielo, la
## luz ambiente y la niebla acompañan. La nieve del terreno sigue a la estación.
## Lo que se calcula por hora (`light_at`) es puro, con tests.

const SUN_MAX_ALT: float = 62.0      ## grados sobre el horizonte al mediodía

var env: Environment = null
var sun: DirectionalLight3D = null
var moon: DirectionalLight3D = null
var sky_mat: ProceduralSkyMaterial = null
var terrain_material: ShaderMaterial = null   ## para la nieve (lo pasa Main)
var _snow := 0.0

func build() -> void:
	for c in get_children(): c.queue_free()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.04
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	# Oclusión ambiental: los rincones y las bases de las cosas se asientan en el suelo
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	# Brillo suave en las luces fuertes (sol en el agua, ventanas de noche)
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	# Niebla de distancia: perspectiva aérea, las colinas lejanas se aclaran
	env.fog_enabled = true
	env.fog_light_energy = 1.0
	env.fog_density = 0.00042
	env.fog_aerial_perspective = 0.3
	env.fog_sky_affect = 0.15
	# Un poco más de color y contraste, como las referencias
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.name = "Ambiente"
	we.environment = env
	add_child(we)

	sun = _light("Sol", 1.4, true)
	moon = _light("Luna", 0.0, true)
	moon.light_color = Color(0.62, 0.72, 1.0)

func _light(n: String, energy: float, shadows: bool) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = n
	l.light_energy = energy
	l.shadow_enabled = shadows
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	l.directional_shadow_max_distance = 320.0
	l.directional_shadow_blend_splits = true
	l.shadow_blur = 1.4
	l.light_angular_distance = 1.2
	add_child(l)
	return l

func _process(_delta: float) -> void:
	if env == null: return
	apply_hour(Clock.hour)
	var target_snow := 0.85 if Clock.season() == 3 else 0.0
	_snow = move_toward(_snow, target_snow, _delta * 0.02)
	if terrain_material: terrain_material.set_shader_parameter("snow_amount", _snow)

## Aplica la luz de una hora (lo usa también la sonda para sacar fotos a distintas horas).
func apply_hour(h: float) -> void:
	var L := light_at(h)
	var alt: float = L.sun_alt
	var az := GameClock.sun_azimuth(h)
	sun.rotation = Vector3(deg_to_rad(-maxf(alt, 2.0)), az + PI * 0.5, 0.0)
	sun.light_color = L.sun_color
	sun.light_energy = L.sun_energy
	sun.visible = L.sun_energy > 0.01
	moon.rotation = Vector3(deg_to_rad(-38.0), az - PI * 0.5, 0.0)
	moon.light_energy = L.moon_energy
	moon.visible = L.moon_energy > 0.01
	sky_mat.sky_top_color = L.sky_top
	sky_mat.sky_horizon_color = L.sky_horizon
	sky_mat.ground_horizon_color = L.sky_horizon
	sky_mat.ground_bottom_color = L.sky_horizon.darkened(0.35)
	sky_mat.sky_energy_multiplier = L.sky_energy
	env.ambient_light_energy = L.ambient
	env.fog_light_color = L.sky_horizon

## Luz de una hora: colores y energías (puro, con tests).
static func light_at(h: float) -> Dictionary:
	var e := GameClock.sun_elevation(h)          # -1 … 1
	var day := smoothstep(-0.05, 0.25, e)        # 0 noche … 1 pleno día
	var golden := (1.0 - smoothstep(0.08, 0.38, e)) * smoothstep(-0.08, 0.04, e)   # amanecer/atardecer
	var noon := Color(1.0, 0.95, 0.86)
	var gold := Color(1.0, 0.62, 0.36)
	var sun_color := noon.lerp(gold, golden)
	var sky_top := Color(0.10, 0.16, 0.32).lerp(Color(0.33, 0.55, 0.85), day)
	var sky_hor := Color(0.22, 0.28, 0.42).lerp(Color(0.72, 0.80, 0.88), day)
	sky_hor = sky_hor.lerp(Color(0.98, 0.70, 0.50), golden * 0.7)
	return {
		"sun_alt": e * SUN_MAX_ALT,
		"sun_color": sun_color,
		"sun_energy": 1.45 * day * (0.75 + 0.25 * (1.0 - golden)),
		"moon_energy": 0.55 * (1.0 - day),
		"sky_top": sky_top,
		"sky_horizon": sky_hor,
		"sky_energy": lerpf(0.55, 1.0, day),
		"ambient": lerpf(0.6, 0.85, day),
	}
