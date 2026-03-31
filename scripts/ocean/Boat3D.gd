extends CharacterBody3D
class_name Boat3D

## ═══════════════════════════════════════════════════════════════════
##  Boat3D — Embarcación flotante con física de olas Gerstner
##
##  Características:
##   • Flotación suave usando OceanManager.get_wave_height() y get_wave_normal()
##   • Navegación por OceanNavMesh (capa 2) vía NavigationAgent3D
##   • Modo IDLE: bobbing en el muelle
##   • Modo SAILING: viaje autónomo a destino (cayo)
##   • Embarque/desembarque del jugador (señal + área de trigger)
##   • Serialización básica (posición + destino)
## ═══════════════════════════════════════════════════════════════════

# ── Configuración exportable ─────────────────────────────────────────
@export var sail_speed:      float = 8.0    ## Velocidad de crucero en m/s
@export var turn_speed:      float = 2.5    ## Velocidad de giro en rad/s
@export var float_lerp:      float = 6.0    ## Suavidad de seguimiento de altura
@export var tilt_lerp:       float = 3.0    ## Suavidad de inclinación a normal de ola
@export var max_tilt_deg:    float = 15.0   ## Inclinación máxima permitida en grados
@export var bob_amplitude:   float = 0.08   ## Amplitud extra de bobbing en idle
@export var bob_frequency:   float = 0.6    ## Frecuencia de bobbing en idle (Hz)
@export var arrival_dist:    float = 5.0    ## Distancia al destino para considerar llegada
@export var dock_radius:     float = 4.0    ## Radio del área de embarque

# ── Estado interno ────────────────────────────────────────────────────
enum BoatState { IDLE, SAILING, DOCKING }
var _state:          BoatState = BoatState.IDLE
var _target_pos:     Vector3   = Vector3.ZERO
var _dock_pos:       Vector3   = Vector3.ZERO   ## Posición de muelle en la isla
var _has_player:     bool      = false           ## Jugador abordo
var _bob_timer:      float     = 0.0
var _cay_id:         int       = -1             ## Destino: id del cayo

# ── Servicios ────────────────────────────────────────────────────────
var _ocean:  Node = null   ## OceanManager
var _world:  Node = null   ## WorldGenerator3D
var _nav_agent: NavigationAgent3D = null

# ── Señales ─────────────────────────────────────────────────────────
signal player_boarded(boat: Boat3D)
signal player_disembarked(boat: Boat3D)
signal arrived_at_destination(boat: Boat3D, cay_id: int)

# ── Nodos hijos ──────────────────────────────────────────────────────
var _mesh_pivot:   Node3D  = null   ## Pivot para inclinación de ola
var _board_area:   Area3D  = null   ## Zona de embarque/desembarque

# ── Log helper ───────────────────────────────────────────────────────
func _blog(msg: String) -> void:
	if OS.is_debug_build():
		print("[Boat3D] ", msg)

# ─────────────────────────────────────────────────────────────────────
func _ready() -> void:
	name = "Boat3D"
	add_to_group("boats")

	# ── Colisión: capa 8 (barcos), máscara → toca tierra (capa 3) ──
	collision_layer = 128
	collision_mask  = 4   ## Mismo que aldeanos — evita hundirse en terrain

	# ── Servicios (patrón del proyecto) ──────────────────────────────
	var svc := get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_ocean": "ocean_manager", "_world": "world_generator"})
	if not _ocean:
		_ocean = get_tree().get_first_node_in_group("ocean_manager")
		if not _ocean:
			_ocean = get_node_or_null("/root/Main/OceanManager")
	if not _world:
		_world = get_tree().get_first_node_in_group("world")

	# ── Visual: pivot para inclinar el casco sin mover el CharacterBody ──
	_mesh_pivot = Node3D.new()
	_mesh_pivot.name = "MeshPivot"
	add_child(_mesh_pivot)
	_build_boat_mesh()

	# ── NavigationAgent3D en capa OCÉANO (bit 1 = layer 2) ───────────
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name            = "OceanNavAgent"
	_nav_agent.navigation_layers = 2            ## 0b10 = capa 2 (océano)
	_nav_agent.path_desired_distance  = 2.0
	_nav_agent.target_desired_distance = arrival_dist
	_nav_agent.avoidance_enabled = false
	add_child(_nav_agent)

	# ── Área de embarque ──────────────────────────────────────────────
	_build_board_area()

	# ── Colocar en la superficie del agua inmediatamente ─────────────
	await get_tree().process_frame
	_snap_to_ocean()

	_blog("🚢 Inicializado | pos:(%.0f,%.1f,%.0f) | navLayer:2" % [
		global_position.x, global_position.y, global_position.z])

# ─────────────────────────────────────────────────────────────────────
## Construye el visual del bote proceduralmente (sin asset externo).
## Aspecto de lancha medieval simple: casco + mástil + vela.
func _build_boat_mesh() -> void:
	# Casco: caja achatada
	var hull_mesh    := BoxMesh.new()
	hull_mesh.size   = Vector3(2.2, 0.6, 4.5)
	var hull_mi      := MeshInstance3D.new()
	hull_mi.mesh     = hull_mesh
	hull_mi.position = Vector3(0, 0.3, 0)
	_apply_wood_material(hull_mi)
	_mesh_pivot.add_child(hull_mi)

	# Cubierta: caja más fina, un poco más arriba
	var deck_mesh   := BoxMesh.new()
	deck_mesh.size  = Vector3(1.8, 0.15, 4.0)
	var deck_mi     := MeshInstance3D.new()
	deck_mi.mesh    = deck_mesh
	deck_mi.position = Vector3(0, 0.65, 0)
	_apply_plank_material(deck_mi)
	_mesh_pivot.add_child(deck_mi)

	# Mástil: cilindro vertical
	var mast_mesh  := CylinderMesh.new()
	mast_mesh.top_radius    = 0.06
	mast_mesh.bottom_radius = 0.08
	mast_mesh.height        = 4.5
	var mast_mi    := MeshInstance3D.new()
	mast_mi.mesh   = mast_mesh
	mast_mi.position = Vector3(0, 3.0, 0.3)
	_apply_wood_material(mast_mi)
	_mesh_pivot.add_child(mast_mi)

	# Vela: caja delgada (blanca/crema)
	var sail_mesh  := BoxMesh.new()
	sail_mesh.size = Vector3(0.05, 2.8, 2.2)
	var sail_mi    := MeshInstance3D.new()
	sail_mi.mesh   = sail_mesh
	sail_mi.position = Vector3(0, 3.8, 0.3)
	var sail_mat   := StandardMaterial3D.new()
	sail_mat.albedo_color = Color(0.95, 0.92, 0.80)
	sail_mi.material_override = sail_mat
	_mesh_pivot.add_child(sail_mi)

	# Colisión del casco
	var col_shape  := BoxShape3D.new()
	col_shape.size = Vector3(2.2, 0.8, 4.5)
	var col_body   := CollisionShape3D.new()
	col_body.shape = col_shape
	col_body.position = Vector3(0, 0.4, 0)
	add_child(col_body)

func _apply_wood_material(mi: MeshInstance3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.28, 0.14)
	mi.material_override = mat

func _apply_plank_material(mi: MeshInstance3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.38, 0.22)
	mi.material_override = mat

# ─────────────────────────────────────────────────────────────────────
func _build_board_area() -> void:
	_board_area = Area3D.new()
	_board_area.name = "BoardArea"
	_board_area.collision_layer = 0
	_board_area.collision_mask  = 2  ## Detecta capa 2 = jugador/aldeanos
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = dock_radius
	col.shape = sph
	_board_area.add_child(col)
	add_child(_board_area)
	_board_area.body_entered.connect(_on_body_entered_board_area)
	_board_area.body_exited.connect(_on_body_exited_board_area)

# ─────────────────────────────────────────────────────────────────────
func _snap_to_ocean() -> void:
	if _ocean:
		var h: float = _ocean.get_wave_height(global_position.x, global_position.z)
		global_position.y = h
	elif _world:
		global_position.y = _world.sea_level if "sea_level" in _world else 0.0

# ─────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	_bob_timer += delta
	_update_flotation(delta)

	match _state:
		BoatState.IDLE:    _process_idle(delta)
		BoatState.SAILING: _process_sailing(delta)
		BoatState.DOCKING: _process_docking(delta)

# ─────────────────────────────────────────────────────────────────────
## Actualiza la altura y orientación según las olas Gerstner.
func _update_flotation(delta: float) -> void:
	if not _ocean: return

	var wx: float = global_position.x
	var wz: float = global_position.z

	# Altura objetivo = superficie del océano
	var wave_h: float = _ocean.get_wave_height(wx, wz)

	# En IDLE: añadir bobbing sinusoidal suave encima de la ola
	if _state == BoatState.IDLE:
		wave_h += sin(_bob_timer * TAU * bob_frequency) * bob_amplitude

	# Interpolar Y suavemente
	var target_y: float = wave_h
	global_position.y = lerpf(global_position.y, target_y, float_lerp * delta)

	# Inclinación: normal de ola → rotación del pivot
	var wave_normal: Vector3 = _ocean.get_wave_normal(wx, wz)
	var target_basis: Basis = _tilt_toward_normal(wave_normal)
	if _mesh_pivot:
		var cur_euler: Vector3 = _mesh_pivot.rotation
		var tgt_euler: Vector3 = target_basis.get_euler()
		# Clampear inclinación máxima
		var max_r: float = deg_to_rad(max_tilt_deg)
		tgt_euler.x = clampf(tgt_euler.x, -max_r, max_r)
		tgt_euler.z = clampf(tgt_euler.z, -max_r, max_r)
		_mesh_pivot.rotation = Vector3(
			lerpf(cur_euler.x, tgt_euler.x, tilt_lerp * delta),
			cur_euler.y,
			lerpf(cur_euler.z, tgt_euler.z, tilt_lerp * delta)
		)

## Devuelve una Basis orientada hacia la normal de ola (sin cambiar Y del cuerpo).
func _tilt_toward_normal(normal: Vector3) -> Basis:
	if normal.is_zero_approx(): return Basis.IDENTITY
	normal = normal.normalized()
	var right: Vector3 = normal.cross(Vector3.FORWARD).normalized()
	if right.is_zero_approx(): right = Vector3.RIGHT
	var forward: Vector3 = right.cross(normal).normalized()
	return Basis(right, normal, -forward)

# ─────────────────────────────────────────────────────────────────────
func _process_idle(_delta: float) -> void:
	velocity = Vector3.ZERO

# ─────────────────────────────────────────────────────────────────────
func _process_sailing(delta: float) -> void:
	if not _nav_agent or _nav_agent.is_navigation_finished():
		_arrive()
		return

	var next_pos: Vector3 = _nav_agent.get_next_path_position()
	var dir: Vector3 = (next_pos - global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return

	dir = dir.normalized()

	# Girar el bote hacia la dirección del movimiento
	var target_angle: float = atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_angle, turn_speed * delta)

	# Mover horizontalmente — Y es controlada por _update_flotation
	velocity = dir * sail_speed
	velocity.y = 0.0

	# Avanzar (sin move_and_slide para no chocar con el piso terrestre)
	global_position.x += velocity.x * delta
	global_position.z += velocity.z * delta
	velocity = Vector3.ZERO  ## Reset para evitar acumulación

# ─────────────────────────────────────────────────────────────────────
func _process_docking(delta: float) -> void:
	var dock_flat: Vector3 = Vector3(_dock_pos.x, 0, _dock_pos.z)
	var cur_flat:  Vector3 = Vector3(global_position.x, 0, global_position.z)
	var remaining: float = cur_flat.distance_to(dock_flat)

	if remaining < 0.5:
		_state = BoatState.IDLE
		_blog("⚓ Atracado en muelle")
		return

	var dir: Vector3 = (dock_flat - cur_flat).normalized()
	var speed_factor: float = clampf(remaining / 5.0, 0.1, 1.0)
	global_position.x += dir.x * sail_speed * 0.5 * speed_factor * delta
	global_position.z += dir.z * sail_speed * 0.5 * speed_factor * delta

# ─────────────────────────────────────────────────────────────────────
func _arrive() -> void:
	_state = BoatState.IDLE
	arrived_at_destination.emit(self, _cay_id)
	_blog("🏝️ Llegó al cayo #%d" % _cay_id)

# ─────────────────────────────────────────────────────────────────────
#  API PÚBLICA
# ─────────────────────────────────────────────────────────────────────

## Navegar a un punto en el océano (posición 3D — se ignora Y).
func sail_to(destination: Vector3, cay_id: int = -1) -> void:
	if not _nav_agent:
		push_warning("[Boat3D] sail_to: NavigationAgent3D no disponible")
		return

	_cay_id   = cay_id
	_target_pos = Vector3(destination.x, global_position.y, destination.z)

	# El NavigationAgent necesita que Y sea la del NavMesh oceánico (≈ sea_level)
	var nav_target := Vector3(destination.x, 0.0, destination.z)
	_nav_agent.target_position = nav_target
	_state = BoatState.SAILING

	_blog("⛵ Navegando → cayo #%d (%.0fm,%.0fm)" % [cay_id, destination.x, destination.z])

## Volver al muelle de la isla principal.
func return_to_dock() -> void:
	if _dock_pos == Vector3.ZERO:
		push_warning("[Boat3D] return_to_dock: dock_pos no definida")
		return
	sail_to(_dock_pos, -1)
	_blog("🏠 Regresando al muelle")

## Establecer posición de atraque (llamado desde Main o WorldGenerator).
func set_dock_position(pos: Vector3) -> void:
	_dock_pos = pos

## El jugador sube al barco.
func board_player() -> void:
	if _has_player: return
	_has_player = true
	player_boarded.emit(self)
	_blog("👤 Jugador a bordo")

## El jugador baja del barco.
func disembark_player() -> void:
	if not _has_player: return
	_has_player = false
	player_disembarked.emit(self)
	_blog("👤 Jugador desembarcó")

# ─────────────────────────────────────────────────────────────────────
#  Callbacks del área de embarque
# ─────────────────────────────────────────────────────────────────────
func _on_body_entered_board_area(body: Node3D) -> void:
	## Si el "jugador" (cámara RTS + lord mode) entra, habilitar embarque.
	## En un city builder, este trigger es informativo — el HUD puede mostrar "Subir al barco".
	if body.is_in_group("player") or body.name == "Player":
		_blog("👤 Jugador cerca — puede embarcar (presiona E)")

func _on_body_exited_board_area(_body: Node3D) -> void:
	pass

# ─────────────────────────────────────────────────────────────────────
#  Serialización
# ─────────────────────────────────────────────────────────────────────
func serialize() -> Dictionary:
	return {
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"dock_pos": {"x": _dock_pos.x, "y": _dock_pos.y, "z": _dock_pos.z},
		"state": _state,
		"cay_id": _cay_id,
	}

func deserialize(data: Dictionary) -> void:
	var p: Dictionary = data.get("position", {})
	if not p.is_empty():
		global_position = Vector3(p.get("x", 0.0), p.get("y", 0.0), p.get("z", 0.0))
	var d: Dictionary = data.get("dock_pos", {})
	if not d.is_empty():
		_dock_pos = Vector3(d.get("x", 0.0), d.get("y", 0.0), d.get("z", 0.0))
	_cay_id = data.get("cay_id", -1)
	_state  = data.get("state", BoatState.IDLE) as BoatState
