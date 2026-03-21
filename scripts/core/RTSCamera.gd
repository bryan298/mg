extends Node3D
## ═══════════════════════════════════════════════════════════
##  RTSCamera.gd — Cámara estilo Manor Lords
##  WASD: mover  |  Scroll: zoom  |  Click medio + arrastrar: rotar
##  Q/E: rotar   |  Solo WASD para mover (sin edge scroll)
## ═══════════════════════════════════════════════════════════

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

var _world_center: Vector2 = Vector2(175, 175)
var _island_cam_radius: float = 140.0 # Radio máximo de movimiento de cámara
var _world: Node = null                # Referencia al terreno para chequeo de altura
const TERRAIN_CLEARANCE: float = 3.0   # Altura mínima sobre el terreno

func _ready() -> void:
	if camera:
		_zoom_target = camera.position.z
	
	# Esperar un frame para que el WorldGenerator esté listo
	await get_tree().process_frame
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if _world:
		_world_center = Vector2(_world.world_size, _world.world_size) # Centro del mapa
		_island_cam_radius = _world.world_size * 2.0 * 0.34 # Limitar al radio de la isla
		# Posicionar cámara sobre el campamento
		var center: Vector3 = _world.get_center()
		position.x = center.x
		position.z = center.z

func _input(event: InputEvent) -> void:
	# ─── Zoom con scroll ───
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_target = max(min_zoom, _zoom_target - zoom_speed)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_target = min(max_zoom, _zoom_target + zoom_speed)
		# Activar/desactivar rotación con click medio
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_is_rotating = event.pressed
	
	# ─── Rotación con click medio + arrastrar ───
	if event is InputEventMouseMotion and _is_rotating:
		rotation.y -= event.relative.x * rotate_speed

func _process(delta: float) -> void:
	# Delta REAL (sin escalar) para que la cámara se mueva igual
	# sin importar Engine.time_scale
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)
	
	# ─── Movimiento WASD (solo teclado, sin edge scroll) ───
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
	
	# Velocidad más rápida si zoom está lejos
	var speed_mult: float = remap(_zoom_target, min_zoom, max_zoom, 0.6, 2.0)
	position += move_dir * move_speed * speed_mult * real_delta
	
	# ─── Rotación con Q / E ───
	if Input.is_key_pressed(KEY_Q):
		rotation.y += key_rotate_speed * real_delta
	if Input.is_key_pressed(KEY_E):
		rotation.y -= key_rotate_speed * real_delta
	
	# ─── Zoom suave ───
	if camera:
		camera.position.z = lerp(camera.position.z, _zoom_target, 6.0 * real_delta)
	
	# ─── Limitar cámara al radio de la isla (circular, no cuadrado) ───
	var cam_pos_2d := Vector2(position.x, position.z)
	var dist_from_center: float = cam_pos_2d.distance_to(_world_center)
	if dist_from_center > _island_cam_radius:
		var clamped: Vector2 = _world_center + (cam_pos_2d - _world_center).normalized() * _island_cam_radius
		position.x = clamped.x
		position.z = clamped.y
	
	# ─── Ajustar altura sobre el terreno (evitar clipping en montañas) ───
	if _world and _world.has_method("get_height"):
		var terrain_h: float = _world.get_height(position.x, position.z)
		var min_y: float = terrain_h + TERRAIN_CLEARANCE
		position.y = lerpf(position.y, min_y, 5.0 * real_delta)

