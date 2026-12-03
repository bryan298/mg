class_name SnowView
extends GPUParticles3D
## La nevada: copos blancos que bajan despacio, de costado con el viento y dando vueltas
## (turbulencia), alrededor de donde mira la cámara. Como la lluvia (RainView): la caja
## donde nacen crece con el zoom y la cantidad sigue a WeatherState.snowfall. Mientras
## nieva, la nieve se junta en el suelo (WeatherPlanner.snow_step): así el
## invierno entra con su tormenta y no aparece el mapa blanco de golpe.

const MAX_FLAKES: int = 6000
const HEIGHT: float = 22.0
const COLOR_DAY := Color(0.96, 0.97, 1.0, 0.75)
const COLOR_NIGHT := Color(0.55, 0.62, 0.78, 0.5)

var weather: WeatherState = null
var atmosphere: Atmosphere = null   ## solo para saber cuánto es de noche
var rig: Node3D = null
var _pm: ParticleProcessMaterial = null
var _mat: StandardMaterial3D = null

func setup(p_weather: WeatherState, p_atmosphere: Atmosphere, p_rig: Node3D) -> void:
	weather = p_weather
	atmosphere = p_atmosphere
	rig = p_rig
	amount = MAX_FLAKES
	lifetime = 10.0
	preprocess = 10.0
	local_coords = false
	visibility_aabb = AABB(Vector3(-130, -60, -130), Vector3(260, 90, 260))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pm = ParticleProcessMaterial.new()
	_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_pm.emission_box_extents = Vector3(50, 1, 50)
	_pm.direction = Vector3(0, -1, 0)
	_pm.spread = 12.0
	_pm.initial_velocity_min = 1.8
	_pm.initial_velocity_max = 2.8
	_pm.gravity = Vector3(0, -0.4, 0)
	_pm.turbulence_enabled = true      # el copo va y viene mientras cae
	_pm.turbulence_noise_strength = 1.2
	_pm.turbulence_noise_scale = 6.0
	_pm.turbulence_influence_min = 0.05
	_pm.turbulence_influence_max = 0.15
	_pm.angle_min = 0.0
	_pm.angle_max = 360.0
	_pm.angular_velocity_min = -90.0
	_pm.angular_velocity_max = 90.0
	_pm.scale_min = 0.7
	_pm.scale_max = 1.4
	process_material = _pm
	draw_pass_1 = flake_mesh()
	_mat = draw_pass_1.surface_get_material(0)
	amount_ratio = 0.0
	emitting = false
	visible = false

## Un copo: un hexágono plano de facetas (seis triángulos, el centro más claro y el borde
## que se desvanece), siempre de frente a la cámara. 0,15 m: se lee con el zoom de juego
## sin parecer papel picado (el rombo de 0,22 m se veía como cuadraditos).
static func flake_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.075
	for i in 6:
		st.set_color(Color(1, 1, 1, 1))
		st.add_vertex(Vector3.ZERO)
		st.set_color(Color(0.86, 0.9, 0.96, 0.15))
		st.add_vertex(Vector3(cos(i * TAU / 6.0), sin(i * TAU / 6.0), 0.0) * r)
		st.add_vertex(Vector3(cos((i + 1) * TAU / 6.0), sin((i + 1) * TAU / 6.0), 0.0) * r)
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = COLOR_DAY
	m.surface_set_material(0, mat)
	return m

func _process(_delta: float) -> void:
	if weather == null or rig == null or _pm == null: return
	var f := weather.snowfall
	var on := f > 0.01
	visible = on
	emitting = on
	if not on: return
	amount_ratio = f * 0.75
	if _mat: _mat.albedo_color = COLOR_DAY.lerp(COLOR_NIGHT, atmosphere.night_amount)
	var zoom: float = rig.zoom if "zoom" in rig else 60.0
	var e := clampf(zoom * 0.9, 40.0, 120.0)
	_pm.emission_box_extents = Vector3(e, 1.0, e)
	global_position = rig.global_position + Vector3(0.0, HEIGHT, 0.0)
	# El viento la lleva de costado (más que a la lluvia: el copo pesa poco)
	var w: Dictionary = weather.wind
	var d: Vector3 = w.get("dir", Vector3(0.8, 0, 0.6))
	var s: float = w.get("strength", 0.3)
	_pm.gravity = Vector3(d.x * s * 5.0, -0.4, d.z * s * 5.0)
