extends Node3D

@export var move_speed: float = 40.0
@export var zoom_speed: float = 3.0
@export var rotate_speed: float = 0.004
@export var key_rotate_speed: float = 1.5
@export var min_zoom: float = 8.0
@export var max_zoom: float = 100.0

@onready var gimbal: Node3D = $Gimbal
@onready var camera: Camera3D = $Gimbal/Camera3D

var _zoom_target: float = 30.0
var _is_rotating: bool = false

var _world_center: Vector2    = Vector2(250, 250)
var _map_size:     float      = 500.0     ## actualizado desde world.grid_size en _ready()
var _cam_margin:   float      = 30.0     ## metros de margen en los bordes del mapa
var _world:        Node       = null
const TERRAIN_CLEARANCE: float = 3.0

## Ángulo de la cámara según el zoom (estilo Manor Lords): de cerca baja casi a la
## altura de los ojos y se ve el horizonte; de lejos sube para leer el mapa.
## Antes era fijo en 50° y la escena se veía como un plano visto desde arriba.
const PITCH_NEAR_DEG: float = 16.0
const PITCH_FAR_DEG: float = 58.0
const PITCH_CURVE: float = 1.6            ## >1: el ángulo se mantiene bajo más tiempo al alejarse

func _ready() -> void:
	if camera:
		_zoom_target = camera.position.z

	await get_tree().process_frame
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if _world:
		# Usar el tamaño real del mapa (no un radio de isla)
		var gs: float = float(_world.get("grid_size") if "grid_size" in _world else _world.world_size * 2)
		_map_size    = gs
		_world_center = Vector2(gs * 0.5, gs * 0.5)
		var center: Vector3 = _world.get_center()
		position.x = center.x
		position.z = center.z

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_target = max(min_zoom, _zoom_target - zoom_speed)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_target = min(max_zoom, _zoom_target + zoom_speed)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_is_rotating = event.pressed

	if event is InputEventMouseMotion and _is_rotating:
		rotation.y -= event.relative.x * rotate_speed

func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)

	var move_dir := Vector3.ZERO

	if Input.is_action_pressed("camera_forward"):
		move_dir -= transform.basis.z
	if Input.is_action_pressed("camera_back"):
		move_dir += transform.basis.z
	if Input.is_action_pressed("camera_left"):
		move_dir -= transform.basis.x
	if Input.is_action_pressed("camera_right"):
		move_dir += transform.basis.x

	move_dir.y = 0
	if move_dir.length() > 0:
		move_dir = move_dir.normalized()

	var speed_mult: float = remap(_zoom_target, min_zoom, max_zoom, 0.6, 2.0)
	position += move_dir * move_speed * speed_mult * real_delta

	if Input.is_key_pressed(KEY_Q):
		rotation.y += key_rotate_speed * real_delta
	if Input.is_key_pressed(KEY_E):
		rotation.y -= key_rotate_speed * real_delta

	if camera:
		camera.position.z = lerp(camera.position.z, _zoom_target, 6.0 * real_delta)
		var zt: float = clampf((camera.position.z - min_zoom) / (max_zoom - min_zoom), 0.0, 1.0)
		var pitch: float = lerpf(PITCH_NEAR_DEG, PITCH_FAR_DEG, pow(zt, PITCH_CURVE))
		if gimbal:
			gimbal.rotation.x = -deg_to_rad(pitch)

	# ── Clamp rectangular: cubre todo el mapa incluyendo cayos ──────
	# Antes: clamp circular radio=170m (solo cubría la isla principal)
	# Ahora: toda la cuadrícula con _cam_margin de margen en bordes
	position.x = clampf(position.x, _cam_margin, _map_size - _cam_margin)
	position.z = clampf(position.z, _cam_margin, _map_size - _cam_margin)

	# Height tracking — funciona tanto en tierra como en océano
	# (en agua get_height devuelve sea_level ≈ 0, cámara queda a 3m sobre el mar)
	if _world and _world.has_method("get_height"):
		var terrain_h: float = _world.get_height(position.x, position.z)
		var min_y: float = terrain_h + TERRAIN_CLEARANCE
		position.y = lerpf(position.y, min_y, 5.0 * real_delta)
