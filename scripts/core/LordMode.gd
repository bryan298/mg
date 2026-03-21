extends Node3D
## ═══════════════════════════════════════════════════════════
##  LordMode.gd — Modo primera/tercera persona estilo Manor Lords
##  Cuando se activa: aparece el Lord, cámara lo sigue,
##  WASD camina, mouse rota. El juego sigue corriendo.
##  ESC o botón 👁️ para volver al modo RTS.
## ═══════════════════════════════════════════════════════════

signal lord_mode_toggled(active: bool)

@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
@export var mouse_sensitivity: float = 0.003
@export var camera_distance: float = 2.5
@export var camera_height: float = 1.5
@export var camera_min_pitch: float = -0.4    # Máximo mirar arriba (rad)
@export var camera_max_pitch: float = 0.8     # Máximo mirar abajo (rad)

# ── Estado ──
var is_active: bool = false
var _lord_body: CharacterBody3D = null
var _lord_model: Node3D = null
var _camera_pivot: Node3D = null
var _camera: Camera3D = null
var _rts_camera: Node3D = null
var _rts_cam3d: Camera3D = null
var _world: Node = null
var _gm: Node = null
var _pitch: float = 0.3   # Ángulo vertical de la cámara
var _yaw: float = 0.0     # Ángulo horizontal
var _anim_time: float = 0.0
var _lord_created: bool = false


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")

	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")

	# Encontrar cámara RTS
	_rts_camera = get_node_or_null("/root/Main/RTSCamera")
	if _rts_camera:
		_rts_cam3d = _rts_camera.get_node_or_null("Gimbal/Camera3D")


func _unhandled_input(event: InputEvent) -> void:
	if not is_active: return

	# ESC para salir del modo Lord
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		deactivate()
		get_viewport().set_input_as_handled()
		return

	# Mouse para rotar cámara
	if event is InputEventMouseMotion:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch += event.relative.y * mouse_sensitivity
		_pitch = clampf(_pitch, camera_min_pitch, camera_max_pitch)
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_active or not _lord_body: return

	# ── Movimiento WASD ──
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y += 1
	if Input.is_key_pressed(KEY_S): input_dir.y -= 1
	if Input.is_key_pressed(KEY_A): input_dir.x += 1
	if Input.is_key_pressed(KEY_D): input_dir.x -= 1

	var is_running: bool = Input.is_key_pressed(KEY_SHIFT)
	var speed: float = run_speed if is_running else walk_speed

	# Dirección relativa a la cámara (yaw)
	var move_dir := Vector3.ZERO
	if input_dir.length() > 0:
		input_dir = input_dir.normalized()
		var forward := Vector3(-sin(_yaw), 0, -cos(_yaw))
		var right := Vector3(-cos(_yaw), 0, sin(_yaw))
		move_dir = (forward * input_dir.y + right * input_dir.x).normalized()

	# Movimiento directo (igual que aldeanos — sin move_and_slide)
	_lord_body.global_position += move_dir * speed * delta

	# Snap al terreno — misma lógica que aldeanos
	if _world and _world.has_method("get_height"):
		var terrain_y: float = _world.get_height(_lord_body.global_position.x, _lord_body.global_position.z)
		if is_finite(terrain_y):
			_lord_body.global_position.y = terrain_y

	# Rotar lord hacia dirección de movimiento
	if move_dir.length() > 0.1 and _lord_model:
		var target_angle: float = atan2(move_dir.x, move_dir.z)
		_lord_model.rotation.y = lerp_angle(_lord_model.rotation.y, target_angle, 10.0 * delta)

	# ── Animación fake (walk bob) ──
	_anim_time += delta
	if _lord_model:
		if move_dir.length() > 0.1:
			var walk_freq: float = 8.0 if is_running else 5.0
			_lord_model.position.y = abs(sin(_anim_time * walk_freq)) * 0.04
			_lord_model.rotation.z = sin(_anim_time * walk_freq * 0.5) * 0.02
		else:
			# Idle breathing
			_lord_model.position.y = sin(_anim_time * 2.0) * 0.01
			_lord_model.rotation.z = sin(_anim_time * 0.8) * 0.015

	# ── Actualizar cámara ──
	_update_camera()


func _update_camera() -> void:
	if not _camera or not _lord_body: return

	var target_pos: Vector3 = _lord_body.global_position + Vector3(0, 1.0, 0)

	# Calcular posición de la cámara (orbital)
	var cam_offset := Vector3(
		sin(_yaw) * cos(_pitch) * camera_distance,
		sin(_pitch) * camera_distance + camera_height,
		cos(_yaw) * cos(_pitch) * camera_distance
	)

	var desired_pos: Vector3 = target_pos + cam_offset

	# Evitar que la cámara se meta dentro del terreno
	if _world and _world.has_method("get_height"):
		var terrain_h: float = _world.get_height(desired_pos.x, desired_pos.z)
		if is_finite(terrain_h):
			desired_pos.y = maxf(desired_pos.y, terrain_h + 1.5)

	_camera.global_position = _camera.global_position.lerp(desired_pos, 0.12)
	_camera.look_at(target_pos, Vector3.UP)


# ═══════════════════════════════════════════════════════════
#  ACTIVAR / DESACTIVAR
# ═══════════════════════════════════════════════════════════

func activate() -> void:
	if is_active: return

	if not _lord_created:
		_create_lord()

	# Posicionar Lord en el centro de la aldea
	var spawn_pos := Vector3(175, 5, 175)
	if _world and _world.has_method("get_center"):
		spawn_pos = _world.get_center()
		spawn_pos.y = _world.get_height(spawn_pos.x, spawn_pos.z) + 0.1

	_lord_body.global_position = spawn_pos
	_lord_body.visible = true
	_yaw = 0.0
	_pitch = 0.3

	# Desactivar cámara RTS, activar cámara Lord
	if _rts_cam3d:
		_rts_cam3d.current = false
	_camera.current = true

	# Capturar mouse
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Desactivar input de cámara RTS
	if _rts_camera:
		_rts_camera.set_process(false)
		_rts_camera.set_process_input(false)

	is_active = true
	lord_mode_toggled.emit(true)
	print("[Lord] 👁️ Modo Lord activado")


func deactivate() -> void:
	if not is_active: return

	# Liberar mouse
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Restaurar cámara RTS
	if _rts_cam3d:
		_rts_cam3d.current = true
	if _camera:
		_camera.current = false

	# Reactivar input de cámara RTS
	if _rts_camera:
		_rts_camera.set_process(true)
		_rts_camera.set_process_input(true)

	# Ocultar lord
	if _lord_body:
		_lord_body.visible = false

	is_active = false
	lord_mode_toggled.emit(false)
	print("[Lord] 👁️ Modo Lord desactivado")


func toggle() -> void:
	if is_active:
		deactivate()
	else:
		activate()


# ═══════════════════════════════════════════════════════════
#  CREAR ENTIDAD LORD
# ═══════════════════════════════════════════════════════════

func _create_lord() -> void:
	# CharacterBody3D para física
	_lord_body = CharacterBody3D.new()
	_lord_body.name = "LordBody"
	_lord_body.collision_layer = 2
	_lord_body.collision_mask = 0  # Sin colisión con terreno (terrain snap)

	# Collision shape
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.2
	col.shape = capsule
	col.position.y = 0.6
	_lord_body.add_child(col)

	# Modelo visual (villager)
	var model_scene = load("res://assets/characters/medieval_villager.glb")
	if model_scene:
		_lord_model = model_scene.instantiate()
		_lord_model.scale = Vector3(0.5, 0.5, 0.5)
		_lord_body.add_child(_lord_model)
	else:
		# Fallback: cubo
		_lord_model = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.4, 1.2, 0.4)
		_lord_model.mesh = box
		_lord_model.position.y = 0.6
		_lord_body.add_child(_lord_model)

	_lord_body.visible = false
	add_child(_lord_body)

	# Cámara de tercera persona
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "LordCameraPivot"
	add_child(_camera_pivot)

	_camera = Camera3D.new()
	_camera.name = "LordCamera"
	_camera.fov = 65.0
	_camera.near = 0.1
	_camera.far = 500.0
	_camera_pivot.add_child(_camera)

	_lord_created = true
