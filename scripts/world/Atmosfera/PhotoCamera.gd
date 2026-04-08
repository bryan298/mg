extends Node3D

## Cámara de foto para comparar el océano con la imagen de referencia.
## Presiona F9 para activar/desactivar el modo foto.
## En modo foto: WASD para mover, Q/E subir/bajar, Mouse para rotar.

var _photo_cam: Camera3D
var _original_cam: Camera3D
var _active: bool = false
var _mouse_captured: bool = false
var _yaw: float = -45.0
var _pitch: float = -25.0
const MOVE_SPEED: float = 30.0
const MOUSE_SENS: float = 0.15

func _ready() -> void:
	_photo_cam = Camera3D.new()
	_photo_cam.name = "PhotoCamera"
	_photo_cam.fov = 50.0
	_photo_cam.near = 0.5
	_photo_cam.far = 500.0
	add_child(_photo_cam)
	# Posición similar a la referencia: mirando isla desde el océano
	_photo_cam.global_position = Vector3(-40.0, 25.0, -60.0)
	_photo_cam.rotation_degrees = Vector3(_pitch, _yaw, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F9:
		_toggle_photo_mode()
		get_viewport().set_input_as_handled()

	if not _active:
		return

	if event is InputEventMouseMotion and _mouse_captured:
		_yaw -= event.relative.x * MOUSE_SENS
		_pitch -= event.relative.y * MOUSE_SENS
		_pitch = clampf(_pitch, -89.0, 89.0)
		_photo_cam.rotation_degrees = Vector3(_pitch, _yaw, 0.0)

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_captured = not _mouse_captured
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if not _active:
		return

	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= _photo_cam.global_basis.z
	if Input.is_key_pressed(KEY_S): dir += _photo_cam.global_basis.z
	if Input.is_key_pressed(KEY_A): dir -= _photo_cam.global_basis.x
	if Input.is_key_pressed(KEY_D): dir += _photo_cam.global_basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP

	var speed := MOVE_SPEED
	if Input.is_key_pressed(KEY_SHIFT): speed *= 3.0

	if dir.length() > 0.001:
		_photo_cam.global_position += dir.normalized() * speed * delta

func _toggle_photo_mode() -> void:
	_active = not _active
	if _active:
		_original_cam = get_viewport().get_camera_3d()
		_photo_cam.make_current()
		print("📸 Modo FOTO activado — WASD mover, Click derecho + mouse rotar, F9 salir")
	else:
		if _original_cam and is_instance_valid(_original_cam):
			_original_cam.make_current()
		_mouse_captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		print("📸 Modo FOTO desactivado")
