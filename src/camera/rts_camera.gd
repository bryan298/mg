class_name RtsCamera
extends Node3D
## Cámara del jugador: un pivote en el suelo y la cámara colgada de un brazo.
##
##   W A S D      mover (más rápido cuanto más lejos)
##   Q / E        girar; botón del medio y arrastrar, girar libre
##   rueda        acercar y alejar; el ángulo baja de cerca (a ras, como Manor Lords)
##                y sube de lejos (casi desde arriba, para planear)
## Sigue el relieve, no entra bajo el terreno ni sale de la isla, y usa tiempo real:
## funciona en pausa y a cualquier velocidad del juego.
## Desenfoque de profundidad (tilt-shift) según el zoom: el estilo diorama de las
## referencias. El ángulo y el desenfoque por zoom son puros (`pitch_for`, `dof_for`).

const MIN_ZOOM: float = 10.0
const MAX_ZOOM: float = 170.0
## De cerca la cámara se acuesta hasta mostrar el horizonte (cielo, estrellas y la bruma
## sobre el mar, como las referencias); de lejos mira casi desde arriba, para jugar.
## Con 24° y FOV 45 el borde de arriba quedaba 1,5° bajo el horizonte: nunca había cielo.
const PITCH_NEAR: float = 13.0
const PITCH_FAR: float = 64.0
const FOV: float = 45.0               ## vertical, en grados
const ROT_SPEED: float = 1.8          ## rad/s con Q/E
const MOUSE_ROT: float = 0.005
const EDGE_MARGIN: float = 30.0       ## metros dentro del mundo

var terrain: TerrainData = null
var atmosphere: Atmosphere = null   ## para ajustar el alcance de las sombras al zoom
var yaw: float = 0.0
var keys_locked := false   ## la portada y la pausa (8-dic): las teclas no mueven la cámara (lee el teclado directo, no por eventos)
var zoom: float = 55.0
var target_zoom: float = 55.0
var dof_enabled: bool = true
## Seguir a alguien (la carta del aldeano): devuelve dónde está, o Vector3.INF si ya no está.
## Moverse con el teclado lo corta (avisa con `follow_stopped`).
var follow: Callable = Callable()
signal follow_stopped
var camera: Camera3D = null
var _attrs: CameraAttributesPractical = null
var _rotating := false
var _last_us: int = 0
var _ground_y: float = 0.0

func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camara"
	camera.fov = FOV
	camera.near = 0.3
	camera.far = 4000.0
	_attrs = CameraAttributesPractical.new()
	camera.attributes = _attrs
	add_child(camera)
	camera.current = true
	_last_us = Time.get_ticks_usec()
	Game.camera = camera

# ── Guardar y cargar (SaveFlow, sección "camara") ───────────────────────────

func save_state() -> Dictionary:
	return {"centro": [snappedf(position.x, 0.01), snappedf(position.z, 0.01)], "giro": yaw, "zoom": target_zoom}

func load_state(d: Dictionary) -> void:
	var c := SaveGame.vec2(d, "centro", Vector2(position.x, position.z))
	yaw = SaveGame.num(d, "giro", yaw)
	var y := terrain.ground_height(c.x, c.y) if terrain else position.y
	focus(Vector3(c.x, y, c.y), clampf(SaveGame.num(d, "zoom", target_zoom), MIN_ZOOM, MAX_ZOOM))

func stop_follow() -> void:
	if not follow.is_valid(): return
	follow = Callable()
	follow_stopped.emit()

func focus(p: Vector3, z: float = -1.0) -> void:
	position = p
	_ground_y = p.y
	if z > 0.0:
		zoom = z
		target_zoom = z
	_update_camera(0.0, true)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			target_zoom = maxf(MIN_ZOOM, target_zoom * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			target_zoom = minf(MAX_ZOOM, target_zoom * 1.14)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_rotating = event.pressed
	elif event is InputEventMouseMotion and _rotating:
		yaw -= event.relative.x * MOUSE_ROT

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_us) / 1_000_000.0, 0.0, 0.1)
	_last_us = now
	# Mover
	var mv := Vector2.ZERO
	if keys_locked:
		_update_camera(dt, false)
		return
	if Input.is_action_pressed("camera_forward"): mv.y -= 1.0
	if Input.is_action_pressed("camera_back"): mv.y += 1.0
	if Input.is_action_pressed("camera_left"): mv.x -= 1.0
	if Input.is_action_pressed("camera_right"): mv.x += 1.0
	if mv != Vector2.ZERO and follow.is_valid():
		stop_follow()
	elif follow.is_valid():
		var to: Vector3 = follow.call()
		if to == Vector3.INF: stop_follow()
		else:
			var k := 1.0 - exp(-dt * 5.0)
			position.x = lerpf(position.x, to.x, k)
			position.z = lerpf(position.z, to.z, k)
	if mv != Vector2.ZERO:
		var spd := 18.0 + zoom * 0.9
		var r := mv.normalized().rotated(-yaw) * spd * dt
		position.x += r.x
		position.z += r.y
	if Input.is_key_pressed(KEY_Q): yaw += ROT_SPEED * dt
	if Input.is_key_pressed(KEY_E): yaw -= ROT_SPEED * dt
	_update_camera(dt, false)

func _update_camera(dt: float, snap: bool) -> void:
	if terrain:
		var w := terrain.world_size()
		position.x = clampf(position.x, EDGE_MARGIN, w - EDGE_MARGIN)
		position.z = clampf(position.z, EDGE_MARGIN, w - EDGE_MARGIN)
		var gy := maxf(terrain.ground_height(position.x, position.z), terrain.sea_level)
		_ground_y = gy if snap else lerpf(_ground_y, gy, clampf(dt * 6.0, 0.0, 1.0))
		position.y = _ground_y
	zoom = target_zoom if snap else lerpf(zoom, target_zoom, clampf(dt * 8.0, 0.0, 1.0))
	rotation = Vector3(0.0, yaw, 0.0)
	var pitch := deg_to_rad(pitch_for(zoom))
	camera.position = Vector3(0.0, sin(pitch) * zoom, cos(pitch) * zoom)
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	# Que no entre bajo el terreno (colinas entre la cámara y el pivote)
	if terrain:
		var cp := camera.global_position
		var floor_y := terrain.ground_height(cp.x, cp.z) + 2.0
		if cp.y < floor_y:
			camera.global_position.y = floor_y
	if atmosphere: atmosphere.set_shadow_range(zoom)
	if dof_enabled:
		var d := dof_for(zoom)
		_attrs.dof_blur_far_enabled = true
		_attrs.dof_blur_far_distance = d.far
		_attrs.dof_blur_far_transition = d.far_t
		_attrs.dof_blur_near_enabled = true
		_attrs.dof_blur_near_distance = d.near
		_attrs.dof_blur_near_transition = d.near_t
		_attrs.dof_blur_amount = d.amount
	else:
		_attrs.dof_blur_far_enabled = false
		_attrs.dof_blur_near_enabled = false

## Ángulo de la cámara para un zoom: bajo de cerca, alto de lejos.
## Cuántos grados de cielo entran arriba de la pantalla con un zoom (negativo = ninguno).
static func sky_above_horizon(z: float) -> float:
	return FOV * 0.5 - pitch_for(z)

static func pitch_for(z: float) -> float:
	var t := smoothstep(MIN_ZOOM, MAX_ZOOM * 0.75, z)
	return lerpf(PITCH_NEAR, PITCH_FAR, t)

## Desenfoque por zoom: nítido alrededor del pivote, borroso adelante y lejos (diorama).
static func dof_for(z: float) -> Dictionary:
	return {
		"far": z * 1.3, "far_t": z * 1.6,
		"near": z * 0.45, "near_t": z * 0.3,
		"amount": lerpf(0.08, 0.035, smoothstep(MIN_ZOOM, MAX_ZOOM, z)),
	}
