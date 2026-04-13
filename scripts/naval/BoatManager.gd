extends Node3D
## BoatManager — Gestor central del sistema naval.
## Registra todos los barcos, gestiona las colas de astillero por muelle,
## procesa misiones y es el punto de entrada para órdenes desde el HUD.
##
## Se añade como hijo de Main scene (igual que BuildingManager, FarmManager, etc.)
## y se expone en Services como "boat_manager".

# ── Dependencias ──────────────────────────────────────────────────────────────
var _gm: Node = null
var _bm: Node = null
var _world: Node3D = null
var _event_log: Node = null
var _island_generator = null  ## IslandGenerator (ref desde WorldGenerator)

# ── Estado central ─────────────────────────────────────────────────────────────
## Todos los barcos activos del jugador.
var boats: Array[BoatInstance] = []

## Una ShipyardQueue por muelle construido. Clave: BuildingInstance (por referencia).
var _shipyard_queues: Dictionary = {}

## Estados de las 4 islas AI (ids 1–4). id=0 → isla del jugador, se omite.
var _island_states: Dictionary = {}   ## { island_id: int → IslandState }

## Contador de IDs únicos para barcos.
var _next_boat_id: int = 1

## Barco actualmente seleccionado por el jugador (null = ninguno).
var selected_boat: BoatInstance = null

# ── Señales ───────────────────────────────────────────────────────────────────
signal boat_spawned(boat: BoatInstance)
signal boat_sunk(boat: BoatInstance)
signal boat_selected(boat: BoatInstance)
signal boat_deselected()
signal island_state_changed(island_id: int)
signal mission_completed(boat: BoatInstance, reward: Dictionary)

# ── Inicialización ─────────────────────────────────────────────────────────────

func _ready() -> void:
	# Inyección de dependencias via Services (mismo patrón del proyecto)
	var svc := get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {
			"_gm": "game_manager",
			"_bm": "building_manager",
			"_world": "world_generator",
			"_event_log": "event_log",
		})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_bm = get_node_or_null("/root/Main/BuildingManager")
		_world = get_tree().get_first_node_in_group("world")
		_event_log = get_node_or_null("/root/EventLog")

func initialize() -> void:
	"""Llamar desde Main._ready() después de que el mundo esté generado."""
	_init_island_states()
	_connect_building_manager()

func _init_island_states() -> void:
	"""Crear IslandState para cada isla AI a partir de IslandGenerator presets."""
	if not _world:
		push_error("[BoatManager] Sin referencia al mundo — island states no inicializados")
		return

	var ig = _world.get("_island_gen") if "island_generator" not in _world else _world.get("island_generator")
	if not ig:
		# Intentar acceso directo al campo público
		ig = _world.get("island_gen")
	if not ig:
		push_warning("[BoatManager] No se encontró IslandGenerator en el mundo")
		return

	_island_generator = ig
	var grid_size: int = _world.get("grid_size") if "grid_size" in _world else 1000

	var presets: Array = ig.islands if "islands" in ig else []
	for preset in presets:
		var island_id: int = preset.get("id", -1)
		if island_id <= 0:
			continue  # id=0 es la isla del jugador
		var state := IslandState.from_preset(preset, grid_size)
		_connect_island_signals(state)
		_island_states[island_id] = state

	if OS.is_debug_build():
		print("[BoatManager] 🗺️ %d islas AI registradas" % _island_states.size())

func _connect_island_signals(state: IslandState) -> void:
	state.island_conquered.connect(_on_island_conquered)
	state.island_attacked.connect(func(id, dmg): island_state_changed.emit(id))
	state.relation_changed.connect(func(id, _r): island_state_changed.emit(id))
	state.island_discovered.connect(_on_island_discovered)

func _connect_building_manager() -> void:
	if not _bm:
		return
	if _bm.has_signal("building_placed"):
		_bm.building_placed.connect(_on_building_placed)

# ── Process ───────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	# Usar real delta (sin time_scale) para construcción — los barcos no deben
	# acelerarse si el jugador usa velocidad x2.
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)

	# Tick de todas las colas de astillero
	for queue: ShipyardQueue in _shipyard_queues.values():
		queue.tick(real_delta)

	# Tick de misiones de barcos activos
	for boat in boats:
		_tick_boat_mission(boat, delta)

# ── API de órdenes (llamada desde DockPanel HUD) ──────────────────────────────

## Encola la construcción de un barco en el muelle dado.
## Retorna false si la cola está llena o el muelle no tiene cola registrada.
func order_boat(boat_type: String, dock: BuildingInstance) -> bool:
	var queue: ShipyardQueue = _shipyard_queues.get(dock)
	if not queue:
		push_warning("[BoatManager] order_boat: muelle sin cola registrada")
		return false
	return queue.enqueue(boat_type)

## Cancela una entrada de la cola del muelle.
func cancel_boat_order(dock: BuildingInstance, index: int) -> void:
	var queue: ShipyardQueue = _shipyard_queues.get(dock)
	if queue:
		queue.cancel(index)

## Mueve un barco a una posición en el mapa (click derecho en agua).
func order_move(boat: BoatInstance, target: Vector3) -> void:
	if not _validate_boat(boat):
		return
	boat.move_target = target
	boat.state = BoatInstance.State.SAILING
	if OS.is_debug_build():
		print("[BoatManager] 🚢 %s → mover a (%.0f, z=%.0f)" % [boat.boat_name, target.x, target.z])

## Envía un barco mercante en expedición comercial.
func order_trade_expedition(boat: BoatInstance, island_id: int, cargo_out: Dictionary) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_trade", false):
		_notify("⛔ %s no puede comerciar" % boat.boat_name, "warning")
		return false
	var island: IslandState = _island_states.get(island_id)
	if not island:
		push_warning("[BoatManager] order_trade: isla %d no registrada" % island_id)
		return false

	# Cargar cargo desde el muelle
	if not _load_cargo_from_dock(boat, cargo_out):
		return false

	boat.mission_type = "trade"
	boat.target_island_id = island_id
	boat.mission_reward = {}
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, island.world_center)
	boat.move_target = island.world_center
	boat.state = BoatInstance.State.SAILING

	_log("⛵ %s zarpa hacia isla %s" % [boat.boat_name, island.lord_name])
	return true

## Envía un barco de guerra a atacar una isla.
func order_attack_island(boat: BoatInstance, island_id: int) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_fight", false):
		_notify("⛔ %s no es un barco de guerra" % boat.boat_name, "warning")
		return false
	var island: IslandState = _island_states.get(island_id)
	if not island:
		return false

	boat.mission_type = "attack"
	boat.target_island_id = island_id
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, island.world_center)
	boat.move_target = island.world_center
	boat.state = BoatInstance.State.SAILING

	_log("⚔️ %s ataca isla de %s" % [boat.boat_name, island.lord_name])
	return true

# ── Selección de barcos (integración RTS) ─────────────────────────────────────

func select_boat(boat: BoatInstance) -> void:
	if selected_boat == boat:
		return
	if selected_boat and is_instance_valid(selected_boat.node):
		selected_boat.node.is_selected = false
	selected_boat = boat
	if boat and is_instance_valid(boat.node):
		boat.node.is_selected = true
	boat_selected.emit(boat)

func deselect_boat() -> void:
	if selected_boat and is_instance_valid(selected_boat.node):
		selected_boat.node.is_selected = false
	selected_boat = null
	boat_deselected.emit()

# ── Spawn de barcos ────────────────────────────────────────────────────────────

func _spawn_boat(boat_type: String, dock: BuildingInstance) -> BoatInstance:
	var boat := BoatInstance.new()
	boat.boat_id   = _next_boat_id
	_next_boat_id += 1
	boat.boat_type = boat_type
	boat.boat_name = _generate_boat_name(boat_type)
	boat.data      = BoatCatalog.get_boat_copy(boat_type)
	boat.hp        = boat.data.get("hp", 150)
	boat.max_hp    = boat.data.get("max_hp", 150)
	boat.home_dock = dock
	boat.state     = BoatInstance.State.DOCKED

	# Crear nodo visual Boat3D
	var boat_node := Boat3D.new()
	boat_node.boat = boat
	boat.node = boat_node
	boat_node.clicked.connect(_on_boat_node_clicked.bind(boat))
	add_child(boat_node)

	# Posicionar junto al muelle, en el agua
	var spawn_pos: Vector3 = _find_water_spawn(dock.position)
	boat_node.global_position = spawn_pos

	boats.append(boat)
	boat_spawned.emit(boat)

	var bname: String = boat.data.get("name", boat_type)
	_notify("⚓ %s '%s' listo para zarpar" % [bname, boat.boat_name], "success")
	_log("%s construido en el muelle" % boat.boat_name)
	return boat

## Encuentra un punto en el agua cerca del muelle para aparcar el barco.
func _find_water_spawn(dock_pos: Vector3) -> Vector3:
	# Intentar varias direcciones hasta encontrar una sobre el agua
	var offsets: Array[Vector3] = [
		Vector3(10, 0, 0), Vector3(-10, 0, 0),
		Vector3(0, 0, 10), Vector3(0, 0, -10),
		Vector3(8, 0, 8),  Vector3(-8, 0, 8),
	]
	for off in offsets:
		var candidate: Vector3 = dock_pos + off
		if _world and _world.has_method("get_height"):
			var h: float = _world.get_height(candidate.x, candidate.z)
			# Si la altura es negativa o cerca de sea_level, es agua
			if h <= BoatPhysics.SEA_LEVEL + 0.5:
				candidate.y = BoatPhysics.SEA_LEVEL
				return candidate
	# Fallback: posición del muelle + offset fijo
	return dock_pos + Vector3(12, 0, 0)

# ── Procesado de misiones ─────────────────────────────────────────────────────

func _tick_boat_mission(boat: BoatInstance, delta: float) -> void:
	if boat.state == BoatInstance.State.SUNK:
		return
	# Si llegó al destino, manejar la lógica de misión
	if boat.state == BoatInstance.State.SAILING and boat.move_target == Vector3.ZERO:
		_handle_arrival(boat)

func _handle_arrival(boat: BoatInstance) -> void:
	var island: IslandState = _island_states.get(boat.target_island_id)
	if island:
		island.discover()

	match boat.mission_type:
		"trade":    _resolve_trade(boat, island)
		"attack":   _resolve_attack(boat, island)
		"explore":  _resolve_explore(boat, island)
		_:
			boat.state = BoatInstance.State.DOCKED

func _resolve_trade(boat: BoatInstance, island: IslandState) -> void:
	if not island:
		boat.state = BoatInstance.State.RETURNING
		boat.move_target = boat.home_dock.position if boat.home_dock else Vector3.ZERO
		return

	boat.state = BoatInstance.State.TRADING

	# Calcular recompensa
	var reward: Dictionary = {}
	for res_type in boat.cargo:
		var amount: int = boat.cargo.get(res_type, 0)
		if amount <= 0:
			continue
		var multiplier: float = island.get_demand_multiplier(res_type)
		var gold_earned: int = int(float(amount) * multiplier)
		reward["gold"] = reward.get("gold", 0) + gold_earned
		island.record_trade(res_type)
		# Pequeño retorno de recursos propios de la isla
		for prod_res in island.trade_profile.get("produces", {}):
			reward[prod_res] = reward.get(prod_res, 0) + maxi(int(amount * 0.25), 1)

	boat.mission_reward = reward
	boat.cargo.clear()
	island.modify_relation(0.05)  # Mejora leve de relación al comerciar

	# Retornar al muelle
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = "trade_return"
	if boat.home_dock:
		boat.move_target = boat.home_dock.position

func _resolve_attack(boat: BoatInstance, island: IslandState) -> void:
	if not island:
		boat.state = BoatInstance.State.DOCKED
		return

	boat.state = BoatInstance.State.COMBAT
	# El daño de cañones se aplica en batches (simplificado para esta fase)
	var cannon_damage: int = boat.data.get("cannon_damage", 40)
	var garrison_counter: int = island.garrison_size
	var boat_damage_per_volley: int = maxi(garrison_counter, 5)

	# Rondas de combate hasta que alguien quede a 0
	var max_rounds: int = 20
	for _i in range(max_rounds):
		if island.defense_hp <= 0 or boat.hp <= 0:
			break
		island.apply_combat_damage(cannon_damage)
		if island.defense_hp > 0:
			boat.hp = maxi(boat.hp - boat_damage_per_volley, 0)

	if boat.hp <= 0:
		_sink_boat(boat)
	else:
		# El barco vuelve si sobrevive
		boat.state = BoatInstance.State.RETURNING
		boat.mission_type = ""
		if boat.home_dock:
			boat.move_target = boat.home_dock.position

func _resolve_explore(boat: BoatInstance, island: IslandState) -> void:
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		boat.move_target = boat.home_dock.position

## Llamado cuando el barco llega al muelle de vuelta.
func _handle_return_completed(boat: BoatInstance) -> void:
	var reward: Dictionary = boat.mission_reward

	# Depositar recompensa en el muelle o en recursos globales
	if _gm and not reward.is_empty():
		for res_type in reward:
			var amount: int = reward.get(res_type, 0)
			if amount > 0:
				_gm.add_resource(res_type, amount)

		mission_completed.emit(boat, reward)
		var reward_str: String = ""
		for res in reward:
			reward_str += " %s×%d" % [res, reward[res]]
		_notify("⛵ %s regresó:%s" % [boat.boat_name, reward_str], "success")
		_log("%s completó misión. Recompensa:%s" % [boat.boat_name, reward_str])

	boat.mission_reward = {}
	boat.target_island_id = -1
	boat.mission_type = ""
	boat.state = BoatInstance.State.DOCKED

# ── Hundimiento ────────────────────────────────────────────────────────────────

func _sink_boat(boat: BoatInstance) -> void:
	boat.state = BoatInstance.State.SUNK
	boat.hp = 0
	if is_instance_valid(boat.node):
		(boat.node as Boat3D).begin_sinking()
	boats.erase(boat)
	boat_sunk.emit(boat)
	_notify("💀 %s fue hundido" % boat.boat_name, "danger")
	_log("%s hundido en combate" % boat.boat_name)

# ── Helpers ────────────────────────────────────────────────────────────────────

func _load_cargo_from_dock(boat: BoatInstance, cargo_request: Dictionary) -> bool:
	if not boat.home_dock:
		return false
	var capacity: int = boat.data.get("cargo_capacity", 150)
	var total: int = 0
	var loaded: Dictionary = {}
	for res_type in cargo_request:
		var requested: int = cargo_request.get(res_type, 0)
		var available: int = boat.home_dock.stored.get(res_type, 0)
		var to_take: int = mini(requested, mini(available, capacity - total))
		if to_take > 0:
			boat.home_dock.stored[res_type] = available - to_take
			loaded[res_type] = to_take
			total += to_take
	if loaded.is_empty():
		_notify("⛔ El muelle no tiene los recursos solicitados", "warning")
		return false
	boat.cargo = loaded
	return true

func _estimate_travel_time(boat: BoatInstance, destination: Vector3) -> float:
	if not is_instance_valid(boat.node):
		return 60.0
	var dist: float = boat.node.global_position.distance_to(destination)
	var speed: float = boat.data.get("speed", 8.0)
	return dist / maxf(speed, 0.1)

func _validate_boat(boat: BoatInstance) -> bool:
	if not is_instance_valid(boat) or boat.is_empty():
		push_warning("[BoatManager] Barco inválido")
		return false
	if not boat.is_available():
		_notify("⛔ %s no está disponible ahora" % boat.boat_name, "warning")
		return false
	return true

func _generate_boat_name(boat_type: String) -> String:
	var merchant_names: Array[String] = [
		"La Paloma", "El Viento", "La Aurora", "Mar Serena",
		"El Amanecer", "La Esperanza", "Brisa del Norte",
	]
	var war_names: Array[String] = [
		"El Dragón", "Furia del Mar", "El Trueno", "La Tempestad",
		"Ira del Norte", "El Halcón", "Marea de Sangre",
	]
	var pool: Array[String] = war_names if boat_type == "warship" else merchant_names
	# Evitar nombre ya usado
	var used: Array[String] = []
	for b in boats:
		used.append(b.boat_name)
	for name in pool:
		if name not in used:
			return name
	return "Barco_%d" % _next_boat_id

func _notify(msg: String, type: String) -> void:
	if _gm and _gm.has_signal("game_notification"):
		_gm.game_notification.emit(msg, type)

func _log(msg: String) -> void:
	if _event_log and _event_log.has_method("log_event"):
		_event_log.log_event(msg, "info")

# ── Callbacks de señales ───────────────────────────────────────────────────────

func _on_building_placed(building: BuildingInstance) -> void:
	if building.type != "dock":
		return
	var queue := ShipyardQueue.new(building, _gm)
	queue.boat_built.connect(_spawn_boat)
	_shipyard_queues[building] = queue
	if OS.is_debug_build():
		print("[BoatManager] ⚓ Muelle registrado — cola de astillero creada")

func _on_boat_node_clicked(boat: BoatInstance) -> void:
	select_boat(boat)

func _on_island_conquered(island_id: int) -> void:
	var island: IslandState = _island_states.get(island_id)
	if not island:
		return
	island_state_changed.emit(island_id)
	var tribute_str: String = ""
	for res in island.tribute:
		tribute_str += " %s×%d" % [res, island.tribute[res]]
	_notify("⚔️ ¡Isla de %s conquistada! Tributo:%s/día" % [island.lord_name, tribute_str], "success")
	_log("Isla de %s conquistada. Tributo:%s/día" % [island.lord_name, tribute_str])

func _on_island_discovered(island_id: int) -> void:
	var island: IslandState = _island_states.get(island_id)
	if island:
		_notify("🗺️ ¡Isla de %s descubierta!" % island.lord_name, "info")
		island_state_changed.emit(island_id)

# ── Tributo diario (llamado por GameManager3D._on_new_day) ────────────────────

func collect_daily_tributes() -> void:
	for island: IslandState in _island_states.values():
		if not island.is_conquered:
			continue
		for res_type in island.tribute:
			var amount: int = island.tribute.get(res_type, 0)
			if amount > 0 and _gm:
				_gm.add_resource(res_type, amount)

# ── Consultas públicas ────────────────────────────────────────────────────────

func get_island(island_id: int) -> IslandState:
	return _island_states.get(island_id)

func get_all_islands() -> Array:
	return _island_states.values()

func get_discovered_islands() -> Array:
	var result: Array = []
	for island in _island_states.values():
		if island.is_discovered:
			result.append(island)
	return result

func get_queue_for_dock(dock: BuildingInstance) -> ShipyardQueue:
	return _shipyard_queues.get(dock)

func get_boats_at_dock(dock: BuildingInstance) -> Array[BoatInstance]:
	var result: Array[BoatInstance] = []
	for b in boats:
		if b.home_dock == dock:
			result.append(b)
	return result

# ── Serialización ─────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var boats_data: Array = []
	for b in boats:
		boats_data.append(b.serialize())

	var queues_data: Dictionary = {}
	for dock in _shipyard_queues:
		if is_instance_valid(dock.node):
			var key: String = "%d_%.0f_%.0f" % [dock.position.x, dock.position.y, dock.position.z]
			queues_data[key] = _shipyard_queues[dock].serialize()

	var islands_data: Dictionary = {}
	for island_id in _island_states:
		islands_data[str(island_id)] = _island_states[island_id].serialize()

	return {
		"boats": boats_data,
		"queues": queues_data,
		"islands": islands_data,
		"next_boat_id": _next_boat_id,
	}

func deserialize(data: Dictionary) -> void:
	_next_boat_id = data.get("next_boat_id", 1)

	# Restaurar estados de islas
	var islands_data: Dictionary = data.get("islands", {})
	for key in islands_data:
		var island_id: int = int(key)
		var state := IslandState.deserialize(islands_data[key])
		_connect_island_signals(state)
		_island_states[island_id] = state

	# Los barcos se restauran SIN nodo visual por ahora
	# (el jugador verá los barcos al reiniciar la partida)
	var boats_data: Array = data.get("boats", [])
	for bd in boats_data:
		var b := BoatInstance.deserialize(bd)
		if b.is_empty():
			continue
		boats.append(b)
		# Re-spawn visual
		var boat_node := Boat3D.new()
		boat_node.boat = b
		b.node = boat_node
		boat_node.clicked.connect(_on_boat_node_clicked.bind(b))
		add_child(boat_node)
		var saved_pos: Dictionary = bd.get("position", {})
		boat_node.global_position = Vector3(
			saved_pos.get("x", 0), saved_pos.get("y", BoatPhysics.SEA_LEVEL),
			saved_pos.get("z", 0))
