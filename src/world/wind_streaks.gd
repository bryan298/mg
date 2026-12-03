class_name WindStreaks
extends Node3D
## Líneas de viento: trazos blancos finos y ondulados que aparecen de vez en cuando cerca
## de donde mira la cámara, cruzan con el viento dibujándose y se borran (pedido del
## usuario, 2-dic: "líneas blancas de viento onduladas, tenues y de vez en cuando", en vez
## de las hojas en partículas). Más seguidas con ráfagas; de noche casi no se ven; con el
## zoom de lejos no salen. Lee el viento de WeatherState, la noche de Atmosphere y la
## cámara del rig.

const POOL: int = 6
const AREA: float = 26.0              ## medio ancho del cuadrado donde aparecen
const MAX_ZOOM_VISIBLE: float = 95.0
const SHADER := preload("res://src/world/shaders/wind_streak.gdshader")

var weather: WeatherState = null
var atmosphere: Atmosphere = null   ## solo para saber cuánto es de noche
var rig: Node3D = null
var terrain: TerrainData = null
var _lines: Array = []        ## [{node, t, duration, speed}]
var _wait := 1.0
var _rng := RandomNumberGenerator.new()

func setup(p_weather: WeatherState, p_atmosphere: Atmosphere, p_rig: Node3D, p_terrain: TerrainData) -> void:
	weather = p_weather
	atmosphere = p_atmosphere
	rig = p_rig
	terrain = p_terrain
	_rng.seed = 77
	var mesh := strip_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mesh.surface_set_material(0, mat)
	for i in POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.extra_cull_margin = 16.0   # la forma la arma el shader: que no la descarte antes
		add_child(mi)
		_lines.append({"node": mi, "t": 1.0, "duration": 1.0, "speed": 0.0})

## La cinta: SEGMENTS tramos a lo largo (UV.x 0 … 1), dos bordes (UV.y 0 y 1).
const SEGMENTS: int = 48
static func strip_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		var u0 := float(i) / SEGMENTS
		var u1 := float(i + 1) / SEGMENTS
		var quad := [[u0, 0.0], [u1, 0.0], [u1, 1.0], [u0, 0.0], [u1, 1.0], [u0, 1.0]]
		for v in quad:
			st.set_uv(Vector2(v[0], v[1]))
			st.add_vertex(Vector3(v[0], 0.0, v[1]))
	return st.commit()

## Cada cuánto aparece una línea con este viento (segundos): tenue y de vez en cuando con
## brisa; más seguido con ráfagas.
static func interval(strength: float, rnd: float) -> float:
	var base := lerpf(3.2, 0.7, clampf((strength - 0.05) / 0.28, 0.0, 1.0))
	return base * lerpf(0.6, 1.4, rnd)

func _process(delta: float) -> void:
	if weather == null or rig == null: return
	var w: Dictionary = weather.wind
	var dir: Vector3 = w.get("dir", Vector3(0.8, 0, 0.6))
	var fade: float = 1.0 - 0.85 * atmosphere.night_amount
	for L in _lines:
		if L.t >= 1.0: continue
		L.t += delta / L.duration
		var n: MeshInstance3D = L.node
		n.global_position += dir * L.speed * delta
		n.set_instance_shader_parameter("progress", minf(L.t, 1.0))
		n.set_instance_shader_parameter("fade", fade)
		if L.t >= 1.0: n.visible = false
	var zoom: float = rig.zoom if "zoom" in rig else 50.0
	if zoom > MAX_ZOOM_VISIBLE: return
	_wait -= delta
	if _wait <= 0.0:
		_wait = interval(w.get("strength", 0.12), _rng.randf())
		spawn(rig.global_position, dir)

## Una línea nueva en algún lugar cerca de `center`, a lo largo del viento.
func spawn(center: Vector3, dir: Vector3, progress: float = 0.0) -> void:
	for L in _lines:
		if L.t < 1.0: continue
		var p := center + Vector3(_rng.randf_range(-AREA, AREA), 0.0, _rng.randf_range(-AREA, AREA))
		var ground := terrain.get_height(p.x, p.z) if terrain else center.y
		p.y = maxf(ground, 0.0) + _rng.randf_range(1.2, 4.0)
		var n: MeshInstance3D = L.node
		var yaw := atan2(-dir.z, dir.x)   # la cinta corre por su X local
		n.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, _rng.randf_range(-0.12, 0.12)), p)
		n.set_instance_shader_parameter("seed", _rng.randf())
		n.set_instance_shader_parameter("line_len", _rng.randf_range(8.0, 14.0))
		n.set_instance_shader_parameter("progress", progress)
		n.visible = true
		L.t = progress
		L.duration = _rng.randf_range(1.6, 2.4)
		L.speed = _rng.randf_range(3.0, 6.0)
		return
