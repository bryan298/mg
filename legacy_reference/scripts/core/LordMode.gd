extends Node3D

signal lord_mode_toggled(active: bool)

@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
@export var mouse_sensitivity: float = 0.003
@export var camera_distance: float = 2.5
@export var camera_height: float = 1.5
@export var camera_min_pitch: float = -0.4
@export var camera_max_pitch: float = 0.8

var is_active: bool = false
var _lord_body: CharacterBody3D = null
var _lord_model: Node3D = null
var _camera_pivot: Node3D = null
var _camera: Camera3D = null
var _rts_camera: Node3D = null
var _rts_cam3d: Camera3D = null
var _world: Node = null
var _gm: Node = null
var _pitch: float = 0.3
var _yaw: float = 0.0
var _anim_time: float = 0.0
var _lord_created: bool = false
var _anim: AnimationPlayer = null
## El señor de bloques (tools/blender/salmar_personaje_bloques.py "senor"): corona,
## túnica púrpura y oro, capa; con las animaciones del rig de los aldeanos.
const LORD_MODEL := "res://assets/characters/senor_bloques.glb"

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

	_rts_camera = get_node_or_null("/root/Main/RTSCamera")
	if _rts_camera:
		_rts_cam3d = _rts_camera.get_node_or_null("Gimbal/Camera3D")

func _unhandled_input(event: InputEvent) -> void:
	if not is_active: return

	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		deactivate()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch += event.relative.y * mouse_sensitivity
		_pitch = clampf(_pitch, camera_min_pitch, camera_max_pitch)
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if not is_active or not _lord_body: return

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y += 1
	if Input.is_key_pressed(KEY_S): input_dir.y -= 1
	if Input.is_key_pressed(KEY_A): input_dir.x += 1
	if Input.is_key_pressed(KEY_D): input_dir.x -= 1

	var is_running: bool = Input.is_key_pressed(KEY_SHIFT)
	var speed: float = run_speed if is_running else walk_speed

	var move_dir := Vector3.ZERO
	if input_dir.length() > 0:
		input_dir = input_dir.normalized()
		var forward := Vector3(-sin(_yaw), 0, -cos(_yaw))
		var right := Vector3(-cos(_yaw), 0, sin(_yaw))
		move_dir = (forward * input_dir.y + right * input_dir.x).normalized()

	_lord_body.global_position += move_dir * speed * delta

	if _world and _world.has_method("get_height"):
		var terrain_y: float = _world.get_height(_lord_body.global_position.x, _lord_body.global_position.z)
		if is_finite(terrain_y):
			_lord_body.global_position.y = terrain_y

	if move_dir.length() > 0.1 and _lord_model:
		var target_angle: float = atan2(move_dir.x, move_dir.z)
		_lord_model.rotation.y = lerp_angle(_lord_model.rotation.y, target_angle, 10.0 * delta)

	_anim_time += delta
	if _anim:
		# Animaciones de verdad: quieto, caminar o correr.
		var want := "Idle_3"
		if move_dir.length() > 0.1: want = "Run_5" if is_running else "Walking_4"
		if _anim.has_animation(want) and _anim.current_animation != want:
			_anim.play(want, 0.2)
	elif _lord_model:
		if move_dir.length() > 0.1:
			var walk_freq: float = 8.0 if is_running else 5.0
			_lord_model.position.y = abs(sin(_anim_time * walk_freq)) * 0.04
			_lord_model.rotation.z = sin(_anim_time * walk_freq * 0.5) * 0.02
		else:
			_lord_model.position.y = sin(_anim_time * 2.0) * 0.01
			_lord_model.rotation.z = sin(_anim_time * 0.8) * 0.015

	_update_camera()

func _update_camera() -> void:
	if not _camera or not _lord_body: return

	var target_pos: Vector3 = _lord_body.global_position + Vector3(0, 1.0, 0)

	var cam_offset := Vector3(
		sin(_yaw) * cos(_pitch) * camera_distance,
		sin(_pitch) * camera_distance + camera_height,
		cos(_yaw) * cos(_pitch) * camera_distance
	)

	var desired_pos: Vector3 = target_pos + cam_offset

	if _world and _world.has_method("get_height"):
		var terrain_h: float = _world.get_height(desired_pos.x, desired_pos.z)
		if is_finite(terrain_h):
			desired_pos.y = maxf(desired_pos.y, terrain_h + 1.5)

	_camera.global_position = _camera.global_position.lerp(desired_pos, 0.12)
	_camera.look_at(target_pos, Vector3.UP)

func activate() -> void:
	if is_active: return

	if not _lord_created:
		_create_lord()

	var spawn_pos := Vector3(175, 5, 175)
	if _world and _world.has_method("get_center"):
		spawn_pos = _world.get_center()
		spawn_pos.y = _world.get_height(spawn_pos.x, spawn_pos.z) + 0.1

	_lord_body.global_position = spawn_pos
	_lord_body.visible = true
	_yaw = 0.0
	_pitch = 0.3

	if _rts_cam3d:
		_rts_cam3d.current = false
	_camera.current = true

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _rts_camera:
		_rts_camera.set_process(false)
		_rts_camera.set_process_input(false)

	is_active = true
	lord_mode_toggled.emit(true)

func deactivate() -> void:
	if not is_active: return

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _rts_cam3d:
		_rts_cam3d.current = true
	if _camera:
		_camera.current = false

	if _rts_camera:
		_rts_camera.set_process(true)
		_rts_camera.set_process_input(true)

	if _lord_body:
		_lord_body.visible = false

	is_active = false
	lord_mode_toggled.emit(false)

func toggle() -> void:
	if is_active:
		deactivate()
	else:
		activate()

func _create_lord() -> void:
	_lord_body = CharacterBody3D.new()
	_lord_body.name = "LordBody"
	_lord_body.collision_layer = 2
	_lord_body.collision_mask = 0

	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.2
	col.shape = capsule
	col.position.y = 0.6
	_lord_body.add_child(col)

	var path := LORD_MODEL if ResourceLoader.exists(LORD_MODEL) else "res://assets/characters/villager_salmar.glb"
	var model_scene = load(path)
	if model_scene:
		_lord_model = model_scene.instantiate()
		_lord_model.scale = Vector3.ONE * Villager3D.MODEL_SCALE
		_lord_body.add_child(_lord_model)
		_anim = RivalUnit._find_anim(_lord_model)
		if _anim:
			for lib_name in _anim.get_animation_library_list():
				var lib := _anim.get_animation_library(lib_name)
				for an in lib.get_animation_list():
					var a := lib.get_animation(an)
					a.loop_mode = Animation.LOOP_LINEAR if an in ["Idle_3", "Walking_4", "Run_5"] else Animation.LOOP_NONE
					RivalUnit._strip_root_motion(a)
			_anim.play("Idle_3")
	else:
		_lord_model = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.4, 1.2, 0.4)
		_lord_model.mesh = box
		_lord_model.position.y = 0.6
		_lord_body.add_child(_lord_model)

	_lord_body.visible = false
	add_child(_lord_body)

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
