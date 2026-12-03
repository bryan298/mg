class_name RainView
extends GPUParticles3D
## La lluvia (referencia docs/referencias/fase0/lluvia.jpg): trazos finos, claros y
## semitransparentes que caen inclinados por el viento alrededor de donde mira la cámara.
## La caja donde nacen crece con el zoom (de lejos cubre lo que se ve) y la cantidad
## sigue a WeatherState.rain (amount_ratio: no reinicia las partículas).

const MAX_DROPS: int = 7000
const HEIGHT: float = 24.0      ## m sobre el pivote de la cámara donde nacen

var weather: WeatherState = null
var atmosphere: Atmosphere = null   ## solo para saber cuánto es de noche
var rig: Node3D = null
var _pm: ParticleProcessMaterial = null
var _mat: StandardMaterial3D = null
const COLOR_DAY := Color(0.86, 0.89, 0.93, 0.26)
const COLOR_NIGHT := Color(0.42, 0.48, 0.6, 0.12)   ## de noche, tenue: claros saturaban la imagen

func setup(p_weather: WeatherState, p_atmosphere: Atmosphere, p_rig: Node3D) -> void:
	weather = p_weather
	atmosphere = p_atmosphere
	rig = p_rig
	amount = MAX_DROPS
	lifetime = 1.25
	preprocess = 1.25
	local_coords = false
	visibility_aabb = AABB(Vector3(-130, -60, -130), Vector3(260, 90, 260))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pm = ParticleProcessMaterial.new()
	_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_pm.emission_box_extents = Vector3(50, 1, 50)
	_pm.direction = Vector3(0, -1, 0)
	_pm.spread = 3.0
	_pm.initial_velocity_min = 20.0
	_pm.initial_velocity_max = 25.0
	_pm.gravity = Vector3(0, -6, 0)
	_pm.particle_flag_align_y = true   # el trazo sigue la caída (inclinado por el viento)
	_pm.scale_min = 0.7
	_pm.scale_max = 1.3
	process_material = _pm
	draw_pass_1 = streak_mesh()
	_mat = draw_pass_1.surface_get_material(0)
	amount_ratio = 0.0
	emitting = false
	visible = false

## Un trazo: dos cintas cruzadas de 2,5 cm × 1,5 m a lo largo de Y (se ve de cualquier
## lado), sin luz, claro y semitransparente.
static func streak_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.0125
	var h := 0.75
	for axis in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var a: Vector3 = -axis * w
		var b: Vector3 = axis * w
		for v in [a + Vector3(0, -h, 0), b + Vector3(0, -h, 0), b + Vector3(0, h, 0),
				a + Vector3(0, -h, 0), b + Vector3(0, h, 0), a + Vector3(0, h, 0)]:
			st.add_vertex(v)
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.86, 0.89, 0.93, 0.26)
	m.surface_set_material(0, mat)
	return m

func _process(_delta: float) -> void:
	if weather == null or rig == null or _pm == null: return
	var r := weather.rain
	var on := r > 0.01
	visible = on
	emitting = on
	if not on: return
	amount_ratio = r
	if _mat: _mat.albedo_color = COLOR_DAY.lerp(COLOR_NIGHT, atmosphere.night_amount)
	var zoom: float = rig.zoom if "zoom" in rig else 60.0
	var e := clampf(zoom * 0.9, 40.0, 120.0)
	_pm.emission_box_extents = Vector3(e, 1.0, e)
	global_position = rig.global_position + Vector3(0.0, HEIGHT, 0.0)
	# El viento inclina la lluvia
	var w: Dictionary = weather.wind
	var d: Vector3 = w.get("dir", Vector3(0.8, 0, 0.6))
	var s: float = w.get("strength", 0.3)
	_pm.gravity = Vector3(d.x * s * 22.0, -6.0, d.z * s * 22.0)
	_pm.direction = Vector3(d.x * s * 0.8, -1.0, d.z * s * 0.8).normalized()
