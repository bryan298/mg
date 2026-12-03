class_name LightningView
extends MeshInstance3D
## El rayo de la tormenta eléctrica (el GDD: "tormenta eléctrica"): una línea quebrada con
## ramas que cae del cielo al suelo, blanca azulada y brillante, mientras dura el destello
## (WeatherState.flash: un golpe y un segundo parpadeo, menos de medio segundo). Cae delante
## de la cámara, a 50–130 m, para que se vea. Cada tramo es una cinta de frente a la
## cámara. La forma (bolt_path) es pura, con tests.

const COLOR := Color(0.82, 0.88, 1.0)
const TOP_H: float = 75.0         ## m sobre el suelo donde nace (en la nube)
const TRUNK_W: float = 0.7
const BRANCH_W: float = 0.35

var weather: WeatherState = null
var rig: Node3D = null
var terrain = null                ## TerrainData (para que el rayo toque el suelo)
var _mat: StandardMaterial3D = null
var _imesh: ImmediateMesh = null
var _rng := RandomNumberGenerator.new()

func setup(p_weather: WeatherState, p_rig: Node3D, p_terrain) -> void:
	weather = p_weather
	rig = p_rig
	terrain = p_terrain
	_imesh = ImmediateMesh.new()
	mesh = _imesh
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_fog = true           # la niebla de la lluvia lo apagaba: el rayo se ve a través
	_mat.albedo_color = COLOR
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 400.0
	visible = false
	Events.lightning_struck.connect(_strike)

## La forma de un rayo (pura): el tronco de `top` a `bottom` en SEGMENTS tramos que se
## desvían de costado (cada vez menos cerca del suelo, que lo atrae) y unas ramas que
## salen del tronco hacia abajo y se cortan en el aire. [tronco, rama, rama…], cada uno
## una lista de puntos.
const SEGMENTS: int = 16
static func bolt_path(seed: int, top: Vector3, bottom: Vector3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var trunk := PackedVector3Array()
	var span := top.distance_to(bottom)
	var drift := Vector3.ZERO
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var p := top.lerp(bottom, t)
		if i > 0 and i < SEGMENTS:
			# Un desvío que se va sumando (la forma grande) y un quiebre propio de cada tramo
			# (el zigzag: sin él, de lejos se veía una barra recta)
			drift += Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)) * span * 0.035 * (1.0 - t * 0.6)
			var kink := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)) * span * 0.04
			p += (drift + kink) * (1.0 - t * 0.85)     # la punta llega al lugar donde cae
		trunk.append(p)
	var out: Array = [trunk]
	for b in rng.randi_range(2, 4):
		var from := rng.randi_range(2, SEGMENTS - 5)
		var branch := PackedVector3Array([trunk[from]])
		var dir := Vector3(rng.randf_range(-1, 1), -1.2, rng.randf_range(-1, 1)).normalized()
		var p := trunk[from]
		for k in rng.randi_range(3, 6):
			dir = (dir + Vector3(rng.randf_range(-0.5, 0.5), -0.2, rng.randf_range(-0.5, 0.5))).normalized()
			p += dir * span * 0.045
			branch.append(p)
		out.append(branch)
	return out

func _strike() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or rig == null: return
	# Delante de la cámara (± 40°), entre 50 y 130 m del punto que mira: más lejos el rayo
	# quedaba casi entero fuera de la imagen
	var fwd := -cam.global_transform.basis.z
	var ang := atan2(fwd.x, fwd.z) + _rng.randf_range(-0.7, 0.7)
	var at := rig.global_position + Vector3(sin(ang), 0.0, cos(ang)) * _rng.randf_range(50.0, 130.0)
	var ground := 0.0
	if terrain != null and terrain.has_method("get_height"):
		ground = maxf(terrain.get_height(at.x, at.z), terrain.sea_level)
	var bottom := Vector3(at.x, ground, at.z)
	_build(bolt_path(_rng.randi(), bottom + Vector3(_rng.randf_range(-15, 15), TOP_H, _rng.randf_range(-15, 15)), bottom), cam.global_position)
	visible = true

## Las cintas de frente a la cámara: cada tramo, un rectángulo cuyo ancho es perpendicular
## al tramo y a la línea de vista.
func _build(path: Array, eye: Vector3) -> void:
	_imesh.clear_surfaces()
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in path.size():
		var pts: PackedVector3Array = path[n]
		var w := TRUNK_W if n == 0 else BRANCH_W
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var side := (b - a).cross(eye - a).normalized() * w * 0.5
			var wb := side * (0.5 if n > 0 and i == pts.size() - 2 else 1.0)   # la rama se afina
			for v in [a - side, a + side, b + wb, a - side, b + wb, b - wb]:
				_imesh.surface_add_vertex(v)
	_imesh.surface_end()

func _process(_delta: float) -> void:
	if not visible or weather == null: return
	var f := weather.flash
	if f < 0.04:
		visible = false
		return
	# Muy por encima de 1: con el brillo (glow) del ambiente se ve como luz, no como pintura
	_mat.albedo_color = Color(COLOR.r * 4.0 * f, COLOR.g * 4.0 * f, COLOR.b * 4.0 * f, 1.0)
