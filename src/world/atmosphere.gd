class_name Atmosphere
extends Node3D
## Cielo, sol, luna, niebla y el "look" del juego (estilo diorama de docs/referencias/).
##
## Se arma una vez (WorldEnvironment + sol + luna) y en cada cuadro sigue la hora del
## reloj: el sol sale al este a las 6 y se pone al oeste a las 20, con luz naranja al
## amanecer y al atardecer, cálida al mediodía y azul de luna de noche. El cielo, la luz
## ambiente y la niebla acompañan, y el clima (WeatherState, que avanza el nodo Weather)
## los cambia: la tormenta apaga el sol, la nevada blanquea lo lejano, la niebla matinal
## llena lo bajo y el rayo enciende todo un instante. Acá solo se dibuja: el clima no se
## decide acá. Lo que se calcula por hora (`light_at`, `storm_mix`, el sol de cada
## estación, la luna) es puro, con tests.

## Sol bajo todo el día (como las referencias de la fase 0): cada faceta queda bien
## iluminada o en sombra y las sombras son largas. Con 62° el mediodía aplanaba todo.
const SUN_MAX_ALT: float = 40.0      ## grados sobre el horizonte al mediodía (en primavera y otoño)
const SUN_MIN_LIGHT_ALT: float = 8.0 ## altura mínima del sol para la luz (amanecer y atardecer)
const MIST_TOP: float = 5.0          ## m sobre el mar hasta donde llega la niebla matinal
const MIST_DENSITY: float = 0.06     ## (con 0,12 hasta 7 m el lago quedaba tapado, opaco como barro)
const MIST_HAZE: float = 0.0022      ## y la bruma de lejos: lo lejano se borra en blanco
const MIST_COL := Color(0.93, 0.94, 0.96)
const CLOUD_SPEED := Vector2(1.6, 1.1)   ## m/s de juego: las sombras de las nubes cruzan despacio

var weather: WeatherState = null              ## el clima de ahora (lo pasa Main; lo avanza Weather)
var env: Environment = null
var sun: DirectionalLight3D = null
var moon: DirectionalLight3D = null
var sky_mat: ProceduralSkyMaterial = null
var terrain_material: ShaderMaterial = null   ## sombras de nubes (lo pasa Main)
var water_material: ShaderMaterial = null     ## destellos y bruma del horizonte (lo pasa Main)
var grass_material: ShaderMaterial = null     ## nubes y contraluz del pasto (lo pasa Main)
var lake_material: ShaderMaterial = null      ## el cielo que reflejan los lagos (lo pasa Main)
var night_amount := 0.0   ## 0 de día … 1 de noche (para lo que se apaga de noche)
var _cloud := Vector2.ZERO
var _night_luts: Array = []   ## LUT de la noche por paso (NightGrade.STEPS + 1; el 0 es el día, sin LUT)
var _lut_step := -1

func build() -> void:
	for c in get_children(): c.queue_free()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.04
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	# Las estrellas: un panorama que el cielo suma (se encienden con la noche)
	sky_mat.sky_cover = ImageTexture.create_from_image(NightGrade.star_image(7))
	sky_mat.sky_cover_modulate = Color(1, 1, 1, 0)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Las sombras se rellenan mitad con el cielo y mitad con un color frío por hora: con
	# solo el cielo, al atardecer (durazno) las sombras quedaban pardas y la imagen barrosa;
	# frías (el complemento del sol naranja) hacen brillar la luz, como las referencias
	env.ambient_light_sky_contribution = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# ACES: más contraste y color que AgX (que dejaba todo lavado, pastel)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.78
	# Oclusión ambiental: los rincones y las bases de las cosas se asientan en el suelo
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	# Brillo suave en las luces fuertes (sol en el agua, ventanas de noche)
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.95
	# Niebla de distancia: perspectiva aérea, las colinas lejanas se aclaran
	env.fog_enabled = true
	env.fog_light_energy = 1.0
	env.fog_density = 0.00035
	env.fog_aerial_perspective = 0.25
	# Poca niebla sobre el cielo: con 0.5 todo el cielo quedaba crema; así queda azul
	# arriba de la franja de bruma del horizonte
	env.fog_sky_affect = 0.2
	# Color y contraste normales (12-dic, el usuario: "low poly serio"; con 1,12 y 1,1, que eran para parecerse a las
	# referencias del 2-dic, el pasto quedaba lima y la paja limón): el tono lo da la corrección del día (DayGrade)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.0
	# La noche azul: un LUT por paso, armados una vez (~10 ms cada uno). El paso 0 (pleno día) también lleva el suyo:
	# la corrección del día (DayGrade), que va debajo de todos los de la noche
	_night_luts = []
	for i in range(0, NightGrade.STEPS + 1):
		_night_luts.append(NightGrade.lut(float(i) / NightGrade.STEPS))
	_lut_step = -1
	var we := WorldEnvironment.new()
	we.name = "Ambiente"
	we.environment = env
	add_child(we)

	sun = _light("Sol", 1.9, true)
	moon = _light("Luna", 0.0, true)
	moon.light_color = Color(0.74, 0.82, 1.0)

func _light(n: String, energy: float, shadows: bool) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = n
	l.light_energy = energy
	l.shadow_enabled = shadows
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	l.directional_shadow_max_distance = 320.0   ## lo ajusta set_shadow_range según el zoom
	l.directional_shadow_blend_splits = true
	l.shadow_blur = 1.4
	l.light_angular_distance = 1.2
	add_child(l)
	return l

## La hora que se ve, distinta de la del juego (8-dic: la portada, a la hora dorada, sin cambiar la hora de la partida
## de fondo); -1: la del reloj.
var hour_override := -1.0

func _process(delta: float) -> void:
	if env == null: return
	apply_hour(hour_override if hour_override >= 0.0 else Clock.hour)
	var rain := weather.rain if weather else 0.0
	var gale := weather.gale if weather else 0.0
	_cloud += CLOUD_SPEED * delta * (1.0 + 2.5 * rain + 3.0 * gale)   # con tormenta o vendaval las nubes corren
	if terrain_material:
		terrain_material.set_shader_parameter("cloud_offset", _cloud)
		terrain_material.set_shader_parameter("cloud_shadow", 0.22 + 0.2 * rain)
	if grass_material:
		grass_material.set_shader_parameter("cloud_offset", _cloud)
		grass_material.set_shader_parameter("cloud_shadow", 0.22 + 0.2 * rain)
		# Contraluz de las hojas: el sol que pasa por las puntas (más dorado al atardecer)
		var glow := sun.light_color * (sun.light_energy * 0.22 if sun.visible else 0.0)
		grass_material.set_shader_parameter("sun_glow", Color(glow.r, glow.g, glow.b))
		grass_material.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
		grass_material.set_shader_parameter("night", night_amount)

## Alcance de las sombras según el zoom de la cámara: de cerca más nítidas, de lejos
## alcanzan todo lo que se ve sin dibujar sombras de más.
func set_shadow_range(zoom: float) -> void:
	var d := clampf(zoom * 3.2, 70.0, 420.0)
	if sun: sun.directional_shadow_max_distance = d
	if moon: moon.directional_shadow_max_distance = d

## Aplica la luz de una hora con el clima de ahora (lo usa también la sonda para sacar
## fotos a distintas horas).
func apply_hour(h: float) -> void:
	var rain := weather.rain if weather else 0.0
	var snowfall := weather.snowfall if weather else 0.0
	var flash := weather.flash if weather else 0.0
	var mist := weather.mist if weather else 0.0
	var snow := weather.snow if weather else 0.0
	# Una nevada también tapa el sol, algo menos que la lluvia (la nieve aclara)
	var L := storm_mix(light_at(h, sun_max_alt(Clock.day, h)), maxf(rain, snowfall * 0.8))
	# La luna con su fase: noches de luna llena claras, de luna nueva más oscuras
	var moon_k := moon_light(Clock.day, h)
	L.moon_energy = float(L.moon_energy) * moon_k
	var alt: float = L.sun_alt
	var az := GameClock.sun_azimuth(h)
	# Para iluminar, el sol nunca baja de SUN_MIN_LIGHT_ALT (el cielo dorado sigue igual):
	# a 5° casi todo el suelo quedaba a la sombra de las lomas y el amanecer salía pardo oscuro
	sun.rotation = Vector3(deg_to_rad(-maxf(alt, SUN_MIN_LIGHT_ALT)), az + PI * 0.5, 0.0)
	sun.light_color = L.sun_color
	sun.light_energy = L.sun_energy
	sun.visible = L.sun_energy > 0.01
	moon.rotation = Vector3(deg_to_rad(-38.0), az - PI * 0.5, 0.0)
	moon.light_energy = L.moon_energy
	moon.visible = L.moon_energy > 0.01
	sky_mat.sky_top_color = L.sky_top
	sky_mat.sky_horizon_color = L.sky_horizon
	# Debajo del horizonte el "suelo" del cielo es la misma bruma (no más oscuro): se ve más
	# allá del final del agua y lo mezcla la perspectiva aérea; oscuro hacía una franja gris
	sky_mat.ground_horizon_color = L.sky_horizon
	sky_mat.ground_bottom_color = L.sky_horizon
	# El rayo enciende el cielo y la luz ambiente un instante
	sky_mat.sky_energy_multiplier = L.sky_energy * (1.0 + flash * 2.5)
	env.ambient_light_energy = L.ambient + flash * 2.2
	env.ambient_light_color = L.ambient_color
	env.adjustment_saturation = L.saturation
	env.adjustment_contrast = L.contrast
	env.tonemap_exposure = L.exposure - 0.1 * snow   # con nieve, que no se queme a blanco
	# La niebla: la de distancia de la hora, más la bruma blanca de la niebla matinal y el
	# aire blanco de la nevada (las colinas se borran detrás de los copos). La neblina baja
	# de la tormenta queda casi solo sobre el mar (a 6 m tapaba los lagos y la costa con una
	# capa de leche); la niebla matinal sube más (MIST_TOP) y llena valles, lagos y costa
	var mist_k := clampf(mist, 0.0, 1.0) * (1.0 - rain)
	env.fog_density = L.fog_density + MIST_HAZE * mist_k + 0.0012 * snowfall
	env.fog_height = lerpf(2.5, MIST_TOP, mist_k)
	env.fog_height_density = maxf(0.045 * rain, MIST_DENSITY * mist_k)
	# La niebla es blanca, apenas teñida por la luz de la hora (durazno pleno parecía polvo)
	env.fog_light_color = (L.sky_horizon as Color).lerp(MIST_COL * float(L.sky_energy), mist_k * 0.55)
	night_amount = L.night
	RenderingServer.global_shader_parameter_set("global_night", night_amount)
	var step := NightGrade.step_of(L.night)
	if step != _lut_step and step < _night_luts.size():
		_lut_step = step
		env.adjustment_color_correction = _night_luts[step]
	sky_mat.sky_cover_modulate = Color(1, 1, 1, L.stars)
	if water_material:
		# Los destellos salen de la luz que manda a esa hora: el sol, o la luna de noche
		var by_sun: bool = L.sun_energy >= L.moon_energy
		var l: DirectionalLight3D = sun if by_sun else moon
		water_material.set_shader_parameter("glint_dir", l.global_transform.basis.z)
		water_material.set_shader_parameter("glint_col", l.light_color)
		water_material.set_shader_parameter("glint_energy", float(L.glint) * (1.0 if by_sun else moon_k))
		# La bruma es el horizonte del cielo, con su misma energía: se funden
		water_material.set_shader_parameter("mist_col", L.sky_horizon)
		water_material.set_shader_parameter("mist_energy", L.sky_energy)
		water_material.set_shader_parameter("fog_density", L.fog_density)
	if lake_material:
		lake_material.set_shader_parameter("sky_col", (L.sky_top as Color) * 0.8 * L.sky_energy)

## Qué tan alto sube el sol al mediodía según el momento del año (el GDD: "la posición
## del sol depende de la estación"): 48° a mitad del verano y 32° a mitad del invierno, con
## sombras largas y luz rasante (puro, con tests).
const SUN_ALT_SWING: float = 8.0
static func sun_max_alt(day: int, hour: float) -> float:
	var mid_summer := float(GameClock.DAYS_PER_SEASON) * 1.5
	return SUN_MAX_ALT + SUN_ALT_SWING * cos(TAU * (Seasons.year_t(day, hour) - mid_summer) / Seasons.year_days())

## La luna (puro, con tests): un ciclo de MOON_DAYS días; `moon_phase` 0 nueva … 0,5 llena;
## `moon_light` es cuánto ilumina (0,6 con luna nueva, 1 con luna llena: la noche sigue
## legible). El GDD ata la marea viva a la luna llena.
const MOON_DAYS: float = 8.0
static func moon_phase(day: int, hour: float) -> float:
	return fposmod((float(maxi(day, 1) - 1) + hour / 24.0 + MOON_DAYS * 0.5) / MOON_DAYS, 1.0)

static func moon_light(day: int, hour: float) -> float:
	var full := 0.5 - 0.5 * cos(TAU * moon_phase(day, hour))
	return lerpf(0.6, 1.0, full)

## Luz de una hora: colores y energías (puro, con tests).
static func light_at(h: float, max_alt: float = SUN_MAX_ALT) -> Dictionary:
	var e := GameClock.sun_elevation(h)          # -1 … 1
	var day := smoothstep(-0.05, 0.25, e)        # 0 noche … 1 pleno día
	# Hora dorada desde las ~18 (y hasta las ~8): con el corte en 0.38 duraba de las 19 a
	# las 20, unos 20 s reales por día, y a las 18:36 se veía una tarde cualquiera
	var golden := (1.0 - smoothstep(0.08, 0.55, e)) * smoothstep(-0.08, 0.04, e)   # amanecer/atardecer
	# Luz cálida todo el día (referencias de la fase 0) y dorada al amanecer y al atardecer
	var noon := Color(1.0, 0.91, 0.76)
	# Dorado amarillo, no naranja: naranja sobre el verde daba marrón (la referencia de la
	# pradera mantiene los verdes amarillos a esta hora)
	var gold := Color(1.0, 0.67, 0.38)
	var sun_color := noon.lerp(gold, golden)
	# Noche azul profunda (referencia de la fase 0): la luna ilumina las caras en azul
	var sky_top := Color(0.06, 0.09, 0.24).lerp(Color(0.46, 0.62, 0.84), day)
	sky_top = sky_top.lerp(Color(0.50, 0.50, 0.78), golden * 0.55)              # lila arriba al atardecer
	var sky_hor := Color(0.20, 0.27, 0.48).lerp(Color(0.95, 0.88, 0.78), day)   # bruma crema
	sky_hor = sky_hor.lerp(Color(1.0, 0.68, 0.46), golden * 0.85)               # durazno en el horizonte
	# La noche azul (NightGrade) entra recién con el sol abajo, en la hora azul: atada a
	# `day` empezaba con el sol a 15° y le pasaba azul encima al dorado del atardecer
	var night := 1.0 - smoothstep(-0.12, 0.02, e)
	return {
		"sun_alt": e * max_alt,
		"sun_color": sun_color,
		# Más fuerte en la hora dorada: la luz llega rasante y, sin esto, el atardecer quedaba
		# barroso (la referencia brilla)
		"sun_energy": 1.9 * day * (1.0 + 0.3 * golden),
		"moon_energy": 1.5 * night,
		"sky_top": sky_top,
		"sky_horizon": sky_hor,
		"sky_energy": lerpf(0.7, 1.0, day),
		# (el relleno sube en la hora dorada: con el sol rasante casi todo queda en sombra y
		# el amanecer salía pardo oscuro)
		"ambient": lerpf(1.1, 0.5, day) + 0.45 * golden,
		"ambient_color": Color(0.42, 0.52, 0.86).lerp(Color(0.74, 0.82, 0.96), day).lerp(Color(0.58, 0.56, 0.92), golden),
		# La noche azul la hace NightGrade (después de esto): acá apenas se apaga el color
		"saturation": lerpf(0.9, 1.0, day),   # de día, normal (era 1,07: el pasto lima, la paja limón; 12-dic)
		"night": night,
		"golden": golden,
		"contrast": 1.0,   # normal (era 1,1; 12-dic)
		"exposure": 0.78 + 0.18 * golden,
		"fog_density": 0.00035,
		# Fuerza de los destellos en el agua: sol de día, la luna (más suave) de noche
		"glint": lerpf(0.7, 1.4, day),
		# Las estrellas aparecen pasado el crepúsculo, cuando el cielo ya oscureció
		"stars": smoothstep(0.55, 0.95, night),
	}

## La luz de una hora con tormenta encima (`r`: 0 nada … 1 tormenta cerrada; puro, con
## tests). Como la referencia de lluvia: sin sol directo (sombras apenas), cielo gris que
## conserva el brillo de la hora (de noche sigue oscuro), luz ambiente pareja y fría,
## colores apagados, menos contraste, niebla espesa, sin destellos en el agua ni estrellas.
static func storm_mix(L: Dictionary, r: float) -> Dictionary:
	var o := L.duplicate()
	if r <= 0.0: return o
	o.sun_energy = L.sun_energy * (1.0 - 0.82 * r)
	o.moon_energy = L.moon_energy * (1.0 - 0.75 * r)
	o.sun_color = (L.sun_color as Color).lerp(Color(0.86, 0.89, 0.93), r)
	# Gris medio, no blanco: con el gris claro del horizonte la niebla lavaba todo
	o.sky_top = (L.sky_top as Color).lerp(_gray(L.sky_top, 0.8), r)
	o.sky_horizon = (L.sky_horizon as Color).lerp(_gray(L.sky_horizon, 0.84), r)
	o.ambient = L.ambient + 0.25 * r
	o.ambient_color = (L.ambient_color as Color).lerp(Color(0.62, 0.66, 0.72), r)
	o.saturation = L.saturation * (1.0 - 0.22 * r)
	o.contrast = lerpf(L.contrast, 1.03, r)
	# La niebla espesa queda lejos: cerca el suelo sigue oscuro y con su color (referencia)
	o.fog_density = L.fog_density + 0.0016 * r
	o.glint = L.glint * (1.0 - 0.9 * r)
	o.stars = L.stars * (1.0 - r)
	return o

static func _gray(c: Color, k: float) -> Color:
	var l := c.get_luminance()
	return Color(l * 0.96 * k, l * k, l * 1.05 * k)
