class_name BoatPhysics
extends RefCounted
## Física de flotación y movimiento del barco sobre el océano.
## Cálculo con funciones seno — sincronizado visualmente con ocean.gdshader.
## Sin leer el shader en runtime: cero overhead de GPU readback.

# ── Configuración ─────────────────────────────────────────────────────────────
const SEA_LEVEL: float = 0.05   ## Debe coincidir con WaterMeshBuilder
const WAVE_HEIGHT: float = 0.15
const WAVE_FREQ_A: float = 0.8
const WAVE_FREQ_B: float = 1.2
const ROLL_AMPLITUDE: float = 0.04
const PITCH_AMPLITUDE: float = 0.025
const ROTATION_SPEED: float = 3.0  ## rad/s para orientar el barco al moverse
const ARRIVAL_THRESHOLD: float = 1.5  ## metros para considerar "llegó"

# ── Estado interno ─────────────────────────────────────────────────────────────
var _time: float = 0.0
var _tide: Node = null

## Nivel del mar de hoy: el que mueve TideSystem (marea y Crecida). Con el 0,05 fijo
## los barcos flotaban sobre la bajamar o quedaban bajo el agua en la pleamar.
func _sea_level() -> float:
	if _tide == null or not is_instance_valid(_tide):
		_tide = owner_node.get_node_or_null("/root/Main/TideSystem") if is_instance_valid(owner_node) else null
	if _tide and _tide.has_method("get_level"):
		return float(_tide.get_level()) + SEA_LEVEL
	return SEA_LEVEL

# ── Referencia al nodo Boat3D ──────────────────────────────────────────────────
## Se asigna en Boat3D._ready()
var owner_node: Node3D = null

func _init(node: Node3D) -> void:
	owner_node = node

# ── Actualización principal (llamar desde Boat3D._process) ────────────────────

## Avanza la física. `delta` en segundos. `boat` es el BoatInstance asociado.
## Retorna `true` si el barco llegó a su destino este frame.
func update(delta: float, boat: BoatInstance) -> bool:
	if not is_instance_valid(owner_node):
		return false

	_time += delta
	_apply_buoyancy(boat)
	var arrived: bool = _apply_movement(delta, boat)
	return arrived

# ── Helpers privados ───────────────────────────────────────────────────────────

func _apply_buoyancy(boat: BoatInstance) -> void:
	var pos: Vector3 = owner_node.global_position
	# Ola combinada de dos frecuencias (espeja ocean.gdshader a nivel aproximado)
	var wave_y: float = sin(_time * WAVE_FREQ_A + pos.x * 0.03) * WAVE_HEIGHT \
					  + sin(_time * WAVE_FREQ_B + pos.z * 0.04) * (WAVE_HEIGHT * 0.5)

	owner_node.position.y = _sea_level() + wave_y

	# Balanceo proporcional al HP del barco (barco dañado se hunde ligeramente)
	var hp_ratio: float = float(boat.hp) / float(maxi(boat.max_hp, 1))
	var sink_offset: float = lerpf(-0.4, 0.0, hp_ratio)  # Hasta -0.4m al hundirse
	owner_node.position.y += sink_offset

	# Roll (lateral) y pitch (proa-popa)
	owner_node.rotation.z = sin(_time * 0.6 + pos.z * 0.02) * ROLL_AMPLITUDE
	owner_node.rotation.x = sin(_time * 0.5 + pos.x * 0.025) * PITCH_AMPLITUDE

## Mueve el barco hacia move_target. Retorna true si llegó.
func _apply_movement(delta: float, boat: BoatInstance) -> bool:
	if boat.move_target == Vector3.ZERO:
		return false

	var current_pos: Vector3 = owner_node.global_position
	var target: Vector3 = boat.move_target
	target.y = current_pos.y  # Solo movimiento horizontal

	var diff: Vector3 = target - current_pos
	var dist: float = diff.length()

	if dist <= ARRIVAL_THRESHOLD:
		boat.move_target = Vector3.ZERO
		return true

	var speed: float = boat.data.get("speed", 8.0)
	var move_vec: Vector3 = diff.normalized() * speed * delta
	owner_node.position += move_vec

	# Orientar proa hacia la dirección de movimiento
	var target_angle: float = atan2(diff.x, diff.z)
	owner_node.rotation.y = lerp_angle(owner_node.rotation.y, target_angle, ROTATION_SPEED * delta)

	return false

## Rota el barco de hundimiento (para efectos visuales de muerte).
func apply_sinking_tilt(delta: float) -> void:
	if not is_instance_valid(owner_node):
		return
	owner_node.rotation.z += delta * 0.5
	owner_node.position.y -= delta * 0.3
