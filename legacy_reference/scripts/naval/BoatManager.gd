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

## Barcos de las facciones (incursiones). No son del jugador: no aparecen en el muelle
## ni se guardan (una incursión en curso se pierde al cargar; el aviso sí se guarda).
var _enemy_boats: Array[BoatInstance] = []
## Rutas por agua (NavalRoutes): se arma una vez al iniciar.
var _routes: NavalRoutes = null
var _ai_rng := RandomNumberGenerator.new()

# ── Señales ───────────────────────────────────────────────────────────────────
signal boat_spawned(boat: BoatInstance)
signal boat_sunk(boat: BoatInstance)
signal boat_selected(boat: BoatInstance)
signal boat_deselected()
signal island_state_changed(island_id: int)
signal mission_completed(boat: BoatInstance, reward: Dictionary)
## Salmar: un barco llegó a explorar la isla (LighthouseSystem ubica su faro).
signal island_explored(island_id: int)
## Salmar: llegó una expedición de restauración con su combustible ("sal" | "carbon").
signal faro_expedition_arrived(island_id: int, fuel: String)
## Salmar: llegó una expedición a un faro perdido (en un cayo, sin ficha de isla).
signal lost_faro_expedition_arrived(faro_index: int, fuel: String)
## IA de facciones: una isla avisó o lanzó una incursión contra Salmar.
signal raid_warned(island_id: int)
signal raid_launched(island_id: int, boat: BoatInstance)

## Lo que lleva una expedición para restaurar un faro lejano (cabe en un mercante de 150).
const FARO_EXPEDITION_COST: Dictionary = {"wood": 50, "stone": 90}
const FARO_EXPEDITION_CHARCOAL: int = 10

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
	_ai_rng.randomize()
	_build_routes()
	if _gm and _gm.has_signal("day_changed") and not _gm.day_changed.is_connected(_on_day_ai):
		_gm.day_changed.connect(_on_day_ai)
	_connect_lighthouses.call_deferred()
	if _gm and _gm.has_signal("day_changed") and not _gm.day_changed.is_connected(_on_day_changed_trade):
		_gm.day_changed.connect(_on_day_changed_trade)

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
	if _bm.has_signal("building_destroyed") and not _bm.building_destroyed.is_connected(_on_building_destroyed):
		_bm.building_destroyed.connect(_on_building_destroyed)

## Al demoler un muelle se borra su cola y sus barcos pasan a otro muelle (o a ninguno).
func _on_building_destroyed(building: BuildingInstance) -> void:
	if building == null or building.type != "dock": return
	_shipyard_queues.erase(building)
	var other: BuildingInstance = null
	for d in _shipyard_queues.keys():
		if d != building and d.active:
			other = d
			break
	for b in boats:
		if b.home_dock == building:
			b.home_dock = other

# ── Process ───────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	# Usar real delta (sin time_scale) para construcción — los barcos no deben
	# acelerarse si el jugador usa velocidad x2. Pero con el juego en pausa el
	# astillero también se detiene (antes seguía construyendo).
	if _gm and _gm.game_speed <= 0.0:
		return
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)

	# Tick de todas las colas de astillero
	for queue: ShipyardQueue in _shipyard_queues.values():
		queue.tick(real_delta)

	# Tick de misiones de barcos activos
	for boat in boats.duplicate():
		_tick_boat_mission(boat, delta)
		if boat.state == BoatInstance.State.COMBAT:
			_tick_combat(boat, delta)
	for eb in _enemy_boats.duplicate():
		_tick_enemy(eb, delta)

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
	_sail_to(boat, target)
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
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING

	_log("⛵ %s zarpa hacia isla %s" % [boat.boat_name, island.lord_name])
	return true

## Compra con oro: el mercante zarpa con el pago y vuelve con un lote de algo que la
## isla produce (TradePricing). El oro se paga al zarpar.
func order_purchase(boat: BoatInstance, island_id: int, res: String) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_trade", false):
		_notify("⛔ %s no puede comerciar" % boat.boat_name, "warning")
		return false
	var island: IslandState = _island_states.get(island_id)
	if island == null: return false
	if not TradePricing.can_buy_from(island.relation, island.is_hostile()):
		_notify("⛔ %s no nos vende nada" % island.lord_name, "warning")
		return false
	var factor: float = float(island.trade_profile.get("produces", {}).get(res, 0.0))
	if factor <= 0.0: return false
	var amount := TradePricing.lot_size(res)
	var total := TradePricing.unit_price(res, factor, island.relation, IslandAI.is_ally(island)) * amount
	if _gm == null or not _gm.spend_resource("gold", total):
		_notify("🪙 Falta oro: %s pide %d por %d de %s" % [island.lord_name, total, amount, HUDPanelHelper.RESOURCE_NAMES.get(res, res).to_lower()], "warning")
		return false
	boat.mission_type = "purchase"
	boat.target_island_id = island_id
	boat.mission_reward = {res: amount}     # se pagó: vuelve con esto si no se hunde
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, island.world_center)
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING
	_notify("🪙 %s zarpa a comprar %d de %s a %s (%d de oro)" % [boat.boat_name, amount, HUDPanelHelper.RESOURCE_NAMES.get(res, res).to_lower(), island.lord_name, total], "info")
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
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING

	_log("⚔️ %s ataca isla de %s" % [boat.boat_name, island.lord_name])
	return true

## Diplomacia: un mercante lleva un presente. Mejora la relación según lo que vale.
func order_gift(boat: BoatInstance, island_id: int, cargo_out: Dictionary) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_trade", false):
		_notify("⛔ %s no puede llevar un presente" % boat.boat_name, "warning")
		return false
	var island: IslandState = _island_states.get(island_id)
	if not island: return false
	if not _load_cargo_from_dock(boat, cargo_out):
		return false
	boat.mission_type = "gift"
	boat.target_island_id = island_id
	boat.mission_reward = {}
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING
	_log("🎁 %s lleva un presente a %s" % [boat.boat_name, island.lord_name])
	return true

func _resolve_gift(boat: BoatInstance, island: IslandState) -> void:
	if island:
		var total := 0
		for k in boat.cargo: total += int(boat.cargo[k])
		if island.is_conquered:
			island.loyalty = minf(island.loyalty + IslandAI.gift_loyalty_gain(total), 1.0)
			island.unrest_warned = false
			_notify("🎁 %s recibió el presente: la lealtad sube a %d%%." % [island.lord_name, int(island.loyalty * 100)], "success")
		else:
			var gain := IslandAI.gift_relation_gain(total)
			island.modify_relation(gain)
			island.intent = IslandAI.intent_of(island)
			_notify("🎁 %s recibió el presente: la relación mejora (%s)." % [island.lord_name, island.get_relation_label()], "success")
		island_state_changed.emit(island.island_id)
	boat.cargo.clear()
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

## Patrulla: un barco de guerra pasa por una isla sometida y endereza su guarnición.
func order_patrol(boat: BoatInstance, island_id: int) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_fight", false):
		_notify("⛔ %s no es un barco de guerra" % boat.boat_name, "warning")
		return false
	var island: IslandState = _island_states.get(island_id)
	if not island or not island.is_conquered: return false
	boat.mission_type = "patrol"
	boat.target_island_id = island_id
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING
	_log("⚓ %s patrulla %s" % [boat.boat_name, island.lord_name])
	return true

func _resolve_patrol(boat: BoatInstance, island: IslandState) -> void:
	if island and island.is_conquered:
		IslandAI.patrol(island)
		_notify("⚓ %s patrulló %s: la guarnición vuelve a la línea (lealtad 100%%)." % [boat.boat_name, island.lord_name], "success")
		island_state_changed.emit(island.island_id)
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

## Salmar: primer barco mercante libre en cualquier muelle.
func first_free_merchant() -> BoatInstance:
	for b in boats:
		if b.is_available() and b.data.get("can_trade", false):
			return b
	return null

## Salmar: expedición a un faro perdido en un cayo (lo lanza el Consejo).
func order_lost_faro_expedition(boat: BoatInstance, faro_index: int, pos: Vector3) -> bool:
	if not _validate_boat(boat) or not _gm: return false
	if not _gm.has_resources(FARO_EXPEDITION_COST):
		_notify("⛔ La expedición necesita %d de madera y %d de piedra en los almacenes." % [FARO_EXPEDITION_COST.wood, FARO_EXPEDITION_COST.stone], "warning")
		return false
	var council = get_tree().get_first_node_in_group("salt_council")
	var fuel: String = ""
	if (council == null or council.allows_faros()) and _gm.spend_resource("sal_de_luz", 1):
		fuel = "sal"
		SaltCouncil.record_use("faros")
	elif _gm.spend_resource("charcoal", FARO_EXPEDITION_CHARCOAL):
		fuel = "carbon"
	else:
		_notify("⛔ La expedición necesita combustible: 1 de sal-de-luz o %d de carbón." % FARO_EXPEDITION_CHARCOAL, "warning")
		return false
	for res in FARO_EXPEDITION_COST:
		_gm.spend_resource(res, int(FARO_EXPEDITION_COST[res]))
	boat.cargo = FARO_EXPEDITION_COST.duplicate()
	boat.set_meta("faro_fuel", fuel)
	boat.set_meta("lost_faro_index", faro_index)
	boat.mission_type = "lost_faro"
	boat.target_island_id = -1
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, pos)
	_sail_to(boat, pos)
	boat.state = BoatInstance.State.SAILING
	_notify("🗼 %s zarpa hacia el faro perdido" % boat.boat_name, "info")
	return true

## Salmar: un barco de guerra cañonea el campamento de bandidos más cercano al muelle.
const CAMP_BOMBARD_DAMAGE_MULT: float = 3.0

func order_attack_nearest_camp(boat: BoatInstance) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_fight", false):
		_notify("⛔ Para atacar un campamento hace falta un barco de guerra", "warning")
		return false
	var origin: Vector3 = boat.home_dock.position if boat.home_dock else Vector3.ZERO
	var best: Node3D = null
	var best_d := INF
	for camp in get_tree().get_nodes_in_group("bandit_camps"):
		if not is_instance_valid(camp) or not camp.is_alive: continue
		var d: float = origin.distance_to(camp.global_position)
		if d < best_d:
			best_d = d
			best = camp
	if best == null:
		_notify("🏝️ No hay campamentos de bandidos a la vista", "info")
		return false
	boat.set_meta("camp_target", best)
	boat.mission_type = "camp"
	boat.target_island_id = -1
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, best.global_position)
	_sail_to(boat, best.global_position)
	boat.state = BoatInstance.State.SAILING
	_notify("⚔️ %s zarpa a cañonear el campamento de los Saqueadores" % boat.boat_name, "info")
	return true

## Salmar: expedición a la Bruma (BrumaExpeditions, pilar 7). Lleva provisiones del
## granero o el campamento, navega hasta la niebla y desaparece unos días.
func order_bruma_expedition(boat: BoatInstance, length: String) -> bool:
	if not _validate_boat(boat): return false
	var bex = BrumaExpeditions.current
	if bex == null or not BrumaExpeditions.LENGTHS.has(length): return false
	var food: int = int(BrumaExpeditions.LENGTHS[length].food)
	if not _take_food(food):
		_notify("⛔ La expedición necesita %d comidas en el granero o el campamento." % food, "warning")
		return false
	var point := _bruma_point(boat)
	boat.mission_type = "bruma"
	boat.target_island_id = -1
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, point)
	_sail_to(boat, point)
	boat.state = BoatInstance.State.SAILING
	bex.begin(boat, length)
	_notify("🌫 %s zarpa hacia la Bruma (expedición %s, %d comidas)" % [boat.boat_name, length, food], "info")
	return true

## Gasta comida de los graneros y el campamento (nunca de las casas).
func _take_food(amount: int) -> bool:
	if _bm == null: return false
	var stores: Array = []
	var have := 0
	for b in _bm.placed_buildings:
		if b.active and b.type in ["granary", "camp"]:
			stores.append(b)
			for k in b.stored:
				if k in ResourceManager.FOOD_TYPES: have += int(b.stored[k])
	if have < amount: return false
	var left := amount
	for b in stores:
		for k in b.stored.keys():
			if left <= 0: break
			if not k in ResourceManager.FOOD_TYPES: continue
			var take: int = mini(int(b.stored[k]), left)
			b.stored[k] = int(b.stored[k]) - take
			left -= take
	if _gm and _gm.has_method("recalc_resources"): _gm.recalc_resources()
	return true

## Un punto de mar abierto hacia afuera del muelle, lejos de la isla: ahí empieza la niebla.
func _bruma_point(boat: BoatInstance) -> Vector3:
	var gs: float = float(_world.get("grid_size")) if _world and "grid_size" in _world else 500.0
	var c := Vector3(gs * 0.5, BoatPhysics.SEA_LEVEL, gs * 0.5)
	var dock: Vector3 = boat.home_dock.position if boat.home_dock else c
	var out_dir := Vector3(dock.x - c.x, 0.0, dock.z - c.z)
	var base_a: float = atan2(out_dir.z, out_dir.x) if out_dir.length() > 1.0 else randf() * TAU
	for k in 16:
		# 0, +1, −1, +2, −2… pasos de 22,5° alrededor de "hacia afuera"
		var step: int = (k + 1) / 2 * (1 if k % 2 == 1 else -1)
		var a: float = base_a + float(step) * TAU / 16.0
		var p := c + Vector3(cos(a), 0.0, sin(a)) * gs * 0.42
		if _world and _world.has_method("is_water_at") and _world.is_water_at(p.x, p.z):
			p.y = BoatPhysics.SEA_LEVEL
			return p
	return c + Vector3(cos(base_a), 0.0, sin(base_a)) * gs * 0.42

## Salmar: explorar una isla con cualquier barco libre.
func order_explore(boat: BoatInstance, island_id: int) -> bool:
	if not _validate_boat(boat): return false
	var island: IslandState = _island_states.get(island_id)
	if not island: return false
	boat.mission_type = "explore"
	boat.target_island_id = island_id
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, island.world_center)
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING
	_notify("🔭 %s zarpa a explorar la isla de %s" % [boat.boat_name, island.lord_name], "info")
	return true

## Salmar: expedición de restauración de un faro lejano. Lleva madera y piedra de los
## almacenes de la aldea y combustible: un cristal de sal-de-luz si el decreto de la
## sal lo permite y hay, si no carbón.
func order_faro_expedition(boat: BoatInstance, island_id: int) -> bool:
	if not _validate_boat(boat): return false
	if not boat.data.get("can_trade", false):
		_notify("⛔ Para restaurar un faro hace falta un barco mercante (lleva la carga).", "warning")
		return false
	var island: IslandState = _island_states.get(island_id)
	if not island or not _gm: return false
	if not _gm.has_resources(FARO_EXPEDITION_COST):
		_notify("⛔ La expedición necesita %d de madera y %d de piedra en los almacenes." % [FARO_EXPEDITION_COST.wood, FARO_EXPEDITION_COST.stone], "warning")
		return false
	var council = get_tree().get_first_node_in_group("salt_council")
	var fuel: String = ""
	if (council == null or council.allows_faros()) and _gm.spend_resource("sal_de_luz", 1):
		fuel = "sal"
		SaltCouncil.record_use("faros")
	elif _gm.spend_resource("charcoal", FARO_EXPEDITION_CHARCOAL):
		fuel = "carbon"
	else:
		_notify("⛔ La expedición necesita combustible: 1 de sal-de-luz o %d de carbón." % FARO_EXPEDITION_CHARCOAL, "warning")
		return false
	for res in FARO_EXPEDITION_COST:
		_gm.spend_resource(res, int(FARO_EXPEDITION_COST[res]))
	boat.cargo = FARO_EXPEDITION_COST.duplicate()
	boat.set_meta("faro_fuel", fuel)
	boat.mission_type = "faro"
	boat.target_island_id = island_id
	boat.mission_timer = 0.0
	boat.mission_duration = _estimate_travel_time(boat, island.world_center)
	_sail_to(boat, island.world_center)
	boat.state = BoatInstance.State.SAILING
	_notify("🗼 %s zarpa con materiales para el faro de la isla de %s" % [boat.boat_name, island.lord_name], "info")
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
	# Con la grilla de rutas: la celda de mar abierto más cercana (no un lago).
	if _routes:
		var c := _routes.nearest_water(_routes.cell_of(dock_pos), 6)
		if c.x >= 0:
			var cc := _routes.center_of(c.x, c.y)
			return Vector3(cc.x, BoatPhysics.SEA_LEVEL, cc.y)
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
	# Siguiente tramo de la ruta por agua
	if boat.move_target == Vector3.ZERO and not boat.waypoints.is_empty():
		boat.move_target = boat.waypoints.pop_front()
		return
	# Si llegó al destino, manejar la lógica de misión
	if boat.state == BoatInstance.State.SAILING and boat.move_target == Vector3.ZERO:
		_handle_arrival(boat)
	elif boat.state == BoatInstance.State.RETURNING and boat.move_target == Vector3.ZERO:
		# Llegó de vuelta al muelle: antes nadie llamaba a esto y el barco quedaba
		# RETURNING para siempre, con la carga ya descontada y sin recompensa.
		_handle_return_completed(boat)

func _handle_arrival(boat: BoatInstance) -> void:
	var island: IslandState = _island_states.get(boat.target_island_id)
	if island:
		island.discover()

	match boat.mission_type:
		"trade":    _resolve_trade(boat, island)
		"attack":   _resolve_attack(boat, island)
		"explore":  _resolve_explore(boat, island)
		"faro":     _resolve_faro(boat, island)
		"camp":     _resolve_camp(boat)
		"lost_faro": _resolve_lost_faro(boat)
		"gift":     _resolve_gift(boat, island)
		"patrol":   _resolve_patrol(boat, island)
		"purchase": _resolve_purchase(boat, island)
		"bruma":
			if BrumaExpeditions.current: BrumaExpeditions.current.enter_bruma(boat)
			boat.state = BoatInstance.State.TRADING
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
		var dkey := TradePricing.demand_key(res_type, island.trade_profile.get("demands", {}))
		var multiplier: float = island.get_demand_multiplier(dkey)
		var gold_earned: int = TradePricing.sell_total(res_type, amount, multiplier)
		reward["gold"] = reward.get("gold", 0) + gold_earned
		island.record_trade(dkey)
		if res_type == "sal_de_luz":
			# Con sal se compran alianzas: cada cristal acerca a la isla.
			island.modify_relation(TradePricing.SALT_RELATION_PER_CRYSTAL * amount)
			SaltCouncil.record_use("comercio", amount)
			Chronicle.write("comercio", "Salmar pagó con sal-de-luz a %s: %d cristal%s por %d de oro." % [
				island.lord_name if island.lord_name != "" else "una isla", amount, "" if amount == 1 else "es", gold_earned])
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
		_sail_to(boat, boat.home_dock.position)

func _resolve_purchase(boat: BoatInstance, island: IslandState) -> void:
	if island:
		island.modify_relation(0.02)       # un buen cliente cae bien
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = "purchase_return"
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

func _resolve_attack(boat: BoatInstance, island: IslandState) -> void:
	"""Llega a la isla y empieza el combate: una salva cada cannon_reload_time segundos
	(_tick_combat). Antes se resolvían 20 rondas en un solo cuadro al llegar."""
	if not island or island.is_conquered:
		boat.state = BoatInstance.State.RETURNING
		boat.mission_type = ""
		if boat.home_dock:
			_sail_to(boat, boat.home_dock.position)
		return
	boat.state = BoatInstance.State.COMBAT
	boat.volley_timer = 1.5
	var flota: String = " Su flota (%d) sale a recibirlo." % island.fleet if island.fleet > 0 else ""
	_notify("⚔️ %s abre fuego contra %s.%s" % [boat.boat_name, island.lord_name, flota], "warning")

## Se retira con menos de este porcentaje de casco.
const RETREAT_HP_RATIO: float = 0.25

func _tick_combat(boat: BoatInstance, delta: float) -> void:
	var island: IslandState = _island_states.get(boat.target_island_id)
	if island == null or island.is_conquered:
		_retreat(boat, "")
		return
	boat.volley_timer -= delta
	if boat.volley_timer > 0.0:
		return
	boat.volley_timer = float(boat.data.get("cannon_reload_time", 8.0))
	var res: Dictionary = IslandAI.apply_volley(island, int(boat.data.get("cannon_damage", 40)))
	_fx_volley(boat, island)
	if res.fleet_sunk:
		_notify("💥 %s hundió un barco de %s (le quedan %d)." % [boat.boat_name, island.lord_name, island.fleet], "success")
	island_state_changed.emit(island.island_id)
	if res.conquered:
		_retreat(boat, "")
		return
	boat.hp = maxi(boat.hp - IslandAI.return_fire(island), 0)
	if boat.hp <= 0:
		_sink_boat(boat)
	elif float(boat.hp) / float(maxi(boat.max_hp, 1)) < RETREAT_HP_RATIO:
		_retreat(boat, "🏳️ %s se retira muy dañado (casco %d/%d). %s repara su defensa cada día." % [boat.boat_name, boat.hp, boat.max_hp, island.lord_name])

func _retreat(boat: BoatInstance, msg: String) -> void:
	if msg != "":
		_notify(msg, "warning")
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

## Fogonazo en el costado del barco y piques de agua/tierra en la costa de la isla.
func _fx_volley(boat: BoatInstance, island: IslandState) -> void:
	if not is_instance_valid(boat.node): return
	var from: Vector3 = boat.node.global_position + Vector3(0, 1.2, 0)
	_flash(from, Color(1.0, 0.7, 0.35), 5.0, 0.18)
	SoundScape.at(self, "canon", from)
	var dir: Vector3 = (island.world_center - from)
	dir.y = 0.0
	var hit: Vector3 = from + dir.normalized() * minf(dir.length(), 35.0)
	_flash(hit, Color(1.0, 0.55, 0.25), 3.0, 0.3)

func _flash(pos: Vector3, col: Color, energy: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = 9.0
	add_child(l)
	l.global_position = pos
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.6
	sm.radial_segments = 8
	sm.rings = 4
	puff.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.80, 0.76, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material_override = mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.global_position = pos
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_property(puff, "scale", Vector3.ONE * 2.6, 1.6)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.6)
	tw.chain().tween_callback(func():
		if is_instance_valid(l): l.queue_free()
		if is_instance_valid(puff): puff.queue_free())

func _resolve_explore(boat: BoatInstance, island: IslandState) -> void:
	if island:
		island_explored.emit(island.island_id)
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

func _resolve_lost_faro(boat: BoatInstance) -> void:
	var idx: int = int(boat.get_meta("lost_faro_index", -1))
	var fuel: String = str(boat.get_meta("faro_fuel", "carbon"))
	var guarded := false
	for camp in get_tree().get_nodes_in_group("bandit_camps"):
		if is_instance_valid(camp) and camp.is_alive and camp.global_position.distance_to(boat.move_target if boat.move_target != Vector3.ZERO else boat.node.global_position) < 60.0:
			guarded = true
			break
	if boat.node and is_instance_valid(boat.node):
		for camp in get_tree().get_nodes_in_group("bandit_camps"):
			if is_instance_valid(camp) and camp.is_alive and camp.global_position.distance_to(boat.node.global_position) < 60.0:
				guarded = true
	if guarded:
		var back: Dictionary = {}
		for res in boat.cargo:
			back[res] = int(boat.cargo[res]) / 2
		boat.mission_reward = back
		_notify("⚔️ Los Saqueadores de la Bruma defienden el faro: destruí su campamento antes de restaurarlo. La expedición vuelve con la mitad de la carga.", "danger")
	elif idx >= 0:
		lost_faro_expedition_arrived.emit(idx, fuel)
	boat.cargo = {}
	boat.remove_meta("faro_fuel")
	boat.remove_meta("lost_faro_index")
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

func _resolve_camp(boat: BoatInstance) -> void:
	var camp = boat.get_meta("camp_target", null)
	if camp and is_instance_valid(camp) and camp.is_alive:
		var dmg: float = float(boat.data.get("cannon_damage", 40)) * CAMP_BOMBARD_DAMAGE_MULT
		camp.take_damage(dmg, null)
		if camp.is_alive:
			_notify("💥 %s cañoneó el campamento (%.0f de daño). Sigue en pie." % [boat.boat_name, dmg], "info")
	boat.remove_meta("camp_target")
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

func _resolve_faro(boat: BoatInstance, island: IslandState) -> void:
	var fuel: String = str(boat.get_meta("faro_fuel", "carbon"))
	if island and not island.is_conquered and island.relation < -0.3:
		# Isla hostil: no dejan desembarcar. Se vuelve con la mitad de la carga.
		var back: Dictionary = {}
		for res in boat.cargo:
			back[res] = int(boat.cargo[res]) / 2
		boat.mission_reward = back
		_notify("⛔ %s no deja desembarcar en su isla: la expedición vuelve con la mitad de la carga." % island.lord_name, "danger")
	elif island:
		faro_expedition_arrived.emit(island.island_id, fuel)
		island.modify_relation(0.15)
	boat.cargo = {}
	boat.remove_meta("faro_fuel")
	boat.state = BoatInstance.State.RETURNING
	boat.mission_type = ""
	if boat.home_dock:
		_sail_to(boat, boat.home_dock.position)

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
			reward_str += " %s %s×%d" % [HUDPanelHelper.RESOURCE_EMOJI.get(res, "📦"), HUDPanelHelper.RESOURCE_NAMES.get(res, res).to_lower(), reward[res]]
		_notify("⛵ %s regresó:%s" % [boat.boat_name, reward_str], "success")
		_log("%s completó misión. Recompensa:%s" % [boat.boat_name, reward_str])

	if boat.mission_type == "bruma_return" and BrumaExpeditions.current:
		BrumaExpeditions.current.on_returned(boat)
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
		SoundScape.at(self, "chapoteo", boat.node.global_position)
	boats.erase(boat)
	boat_sunk.emit(boat)
	_notify("💀 %s fue hundido" % boat.boat_name, "danger")
	_log("%s hundido en combate" % boat.boat_name)

# ── Helpers ────────────────────────────────────────────────────────────────────

## Carga del barco: primero lo que hay en el muelle, después de los almacenes de la
## aldea (TradePricing.CARGO_SOURCES; nunca las casas). Antes solo del muelle: para
## vender herramientas o lingotes había que llevarlos a mano al muelle.
func cargo_stock() -> Dictionary:
	var stock: Dictionary = {}
	var bmg = _bm
	if bmg == null: return stock
	for b in bmg.placed_buildings:
		if not b.active or not b.type in TradePricing.CARGO_SOURCES: continue
		for k in b.stored:
			if k == "reserved_food": continue
			stock[k] = int(stock.get(k, 0)) + int(b.stored[k])
	return stock

func _load_cargo_from_dock(boat: BoatInstance, cargo_request: Dictionary) -> bool:
	if not boat.home_dock:
		return false
	var capacity: int = boat.data.get("cargo_capacity", 150)
	var loaded := TradePricing.clamp_cargo(cargo_request, cargo_stock(), capacity)
	if loaded.is_empty():
		_notify("⛔ No hay en los almacenes lo que pediste cargar", "warning")
		return false
	var bmg = _bm
	var sources: Array = [boat.home_dock]
	for t in TradePricing.CARGO_SOURCES:
		if t == "dock": continue
		for b in bmg.placed_buildings:
			if b.active and b.type == t: sources.append(b)
	for res in loaded:
		var need: int = int(loaded[res])
		for b in sources:
			if need <= 0: break
			var have: int = int(b.stored.get(res, 0))
			if have <= 0: continue
			var take := mini(have, need)
			b.stored[res] = have - take
			need -= take
	if _gm: _gm.recalc_resources()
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

## Cada 3 días los mercados de las islas recuperan un envío de demanda.
const TRADE_RECOVERY_DAYS: int = 3
func _on_day_changed_trade(day: int) -> void:
	if day % TRADE_RECOVERY_DAYS != 0: return
	for st in _island_states.values():
		(st as IslandState).recover_demand()

func _on_building_placed(building: BuildingInstance) -> void:
	if building.type != "dock":
		return
	var queue := ShipyardQueue.new(building, _gm)
	queue.boat_built.connect(_spawn_boat)
	_shipyard_queues[building] = queue
	if OS.is_debug_build():
		print("[BoatManager] ⚓ Muelle registrado — cola de astillero creada")

func _on_boat_node_clicked(_node: Node, boat: BoatInstance) -> void:
	# Boat3D emite clicked(self) y la conexión agrega .bind(boat): llegan 2 argumentos.
	select_boat(boat)

func _on_island_conquered(island_id: int) -> void:
	var island: IslandState = _island_states.get(island_id)
	if not island:
		return
	island_state_changed.emit(island_id)
	var tribute_str: String = ""
	for res in island.tribute:
		tribute_str += " %s×%d" % [res, island.tribute[res]]
	_notify("⚔️ ¡Isla conquistada: %s! Tributo:%s/día" % [island.lord_name, tribute_str], "success")
	_log("Isla de %s conquistada. Tributo:%s/día" % [island.lord_name, tribute_str])

func _on_island_discovered(island_id: int) -> void:
	var island: IslandState = _island_states.get(island_id)
	if island:
		_notify("🗺️ Isla descubierta: %s" % island.lord_name, "info")
		island_state_changed.emit(island_id)

# ── Tributo diario (llamado por GameManager3D._on_new_day) ────────────────────

func collect_daily_tributes() -> void:
	for island: IslandState in _island_states.values():
		if not island.is_conquered:
			continue
		# Según su lealtad: entero, a la mitad o nada (IslandAI.tribute_factor).
		var f := IslandAI.tribute_factor(island)
		for res_type in island.tribute:
			var amount: int = int(float(island.tribute.get(res_type, 0)) * f)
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

func _dock_at(x: float, z: float) -> BuildingInstance:
	for d in _shipyard_queues.keys():
		if d.active and Vector2(d.position.x, d.position.z).distance_to(Vector2(x, z)) < 1.5:
			return d
	if _bm and _bm.has_method("get_buildings_of_type"):
		for d in _bm.get_buildings_of_type("dock"):
			if d.active and Vector2(d.position.x, d.position.z).distance_to(Vector2(x, z)) < 1.5:
				return d
	return null

func deserialize(data: Dictionary) -> void:
	_next_boat_id = data.get("next_boat_id", 1)
	# Partida nueva sobre una escena ya usada: no duplicar barcos.
	for old in boats:
		if is_instance_valid(old.node):
			old.node.queue_free()
	boats.clear()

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
		var hd: Dictionary = bd.get("home_dock_pos", {})
		if not hd.is_empty():
			b.home_dock = _dock_at(float(hd.get("x", 0.0)), float(hd.get("z", 0.0)))
		if b.home_dock == null and not _shipyard_queues.is_empty():
			b.home_dock = _shipyard_queues.keys()[0]

	# Colas del astillero: se guardaban pero nunca se restauraban (se perdían los
	# barcos encargados y los materiales ya entregados).
	var queues_data: Dictionary = data.get("queues", {})
	for key in queues_data:
		var parts: PackedStringArray = str(key).split("_")
		if parts.size() < 3: continue
		var dock := _dock_at(float(parts[0]), float(parts[2]))
		if dock == null: continue
		if not _shipyard_queues.has(dock):
			_on_building_placed(dock)
		var q: ShipyardQueue = _shipyard_queues.get(dock)
		if q and q.has_method("deserialize"):
			q.deserialize(queues_data[key])

# ── Rutas por agua ─────────────────────────────────────────────────────────────

func _build_routes() -> void:
	if _world == null or not _world.has_method("get_height"): return
	var extent: float = float(_world.get("grid_size")) if "grid_size" in _world else 1400.0
	var sea: float = float(_world.get("sea_level")) if "sea_level" in _world else 0.0
	_routes = NavalRoutes.new()
	var t0 := Time.get_ticks_msec()
	# Navegable = bajo el nivel del mar con medio metro de calado.
	_routes.build(extent, func(x: float, z: float) -> bool: return _world.get_height(x, z) < sea - 0.5)
	if OS.is_debug_build():
		print("[BoatManager] 🧭 grilla de rutas %dx%d en %d ms" % [_routes.size, _routes.size, Time.get_ticks_msec() - t0])

## Manda al barco a target por una ruta de agua (rodea la tierra). Sin grilla o sin
## ruta posible, va derecho como antes.
func _sail_to(boat: BoatInstance, target: Vector3) -> void:
	boat.waypoints.clear()
	var from: Vector3 = boat.node.global_position if is_instance_valid(boat.node) else target
	if _routes:
		var path: Array[Vector3] = _routes.find_path(from, target)
		if not path.is_empty():
			for p in path:
				p.y = BoatPhysics.SEA_LEVEL
			boat.move_target = path.pop_front()
			boat.waypoints = path
			return
	boat.move_target = target

# ── IA de las facciones (IslandAI) ─────────────────────────────────────────────

func _on_day_ai(day: int) -> void:
	for st: IslandState in _island_states.values():
		var events := IslandAI.daily_tick(st, {"day": day}, _ai_rng)
		for e in events:
			_handle_ai_event(st, e, day)
		island_state_changed.emit(st.island_id)

func _handle_ai_event(st: IslandState, e: Dictionary, day: int) -> void:
	match e.type:
		"fleet_built":
			if st.is_discovered and st.is_hostile():
				_log("⚓ %s botó otro barco de guerra (flota: %d)." % [st.lord_name, st.fleet])
		"raid_warning":
			# El pescador que ve armarse la flota sabe de quién es: el aviso descubre la isla.
			st.discover()
			raid_warned.emit(st.island_id)
			_bell()
			_notify("🏴 Velas negras: %s prepara una incursión contra Salmar. Zarpan mañana." % _faction_name(st), "danger")
			_offer_appeasement(st, day)
		"raid_launch":
			_launch_raid(st, int(e.get("size", 3)))
		"tribute_demand":
			_tribute_dialog(st, e.get("cost", {}))
		"unrest":
			_notify("⚠️ Disturbios en %s: la lealtad está en %d%% y el tributo llega a la mitad. Mandá una patrulla o un presente." % [st.lord_name, int(st.loyalty * 100)], "warning")
		"rebellion":
			_notify("🔥 ¡%s se rebeló! Echó a la guarnición de Salmar y vuelve a ser enemiga." % st.lord_name, "danger")
		"ally_gift":
			var res: String = str(e.get("res", "wood"))
			var amt: int = int(e.get("amount", 30))
			var left: int = _gm.add_resource(res, amt) if _gm else amt
			_notify("🤝 %s mandó un cargamento de regalo: %d de %s." % [st.lord_name, amt - left, res], "success")

func _faction_name(st: IslandState) -> String:
	return st.lord_name if st.is_discovered and st.lord_name != "" else "Una isla desconocida"

## Ante el aviso: un emisario con regalos puede disuadirlos.
func _offer_appeasement(st: IslandState, day: int) -> void:
	var cost: Dictionary = IslandAI.tribute_demand(st, day)
	var opts: Array = []
	opts.append({"label": "Prepararse para la defensa", "hint": "Que vengan: la milicia y las empalizadas los esperan.",
		"action": func(): pass})
	if _gm and _gm.has_resources(cost):
		opts.append({"label": "Mandar un emisario con %s" % _cost_text(cost), "hint": "Suspenden la incursión y la relación mejora.",
			"action": func():
				if _pay(cost):
					st.raid_prepared = false
					st.raid_cooldown = IslandAI.RAID_COOLDOWN_DAYS
					st.modify_relation(0.15)
					st.intent = IslandAI.intent_of(st)
					_notify("🕊️ %s aceptó el presente: no habrá incursión." % _faction_name(st), "success")
					island_state_changed.emit(st.island_id)})
	if DisplayServer.get_name() != "headless":
		opts.reverse()   # con pantalla, primero la opción de pagar
	DecisionDialog.ask(get_tree(), "Velas negras en el horizonte",
		"Un pescador vio armarse una flota en %s. Si nadie hace nada, mañana desembarcan." % _faction_name(st),
		opts, "Teodric, vigía de la costa")

func _tribute_dialog(st: IslandState, cost: Dictionary) -> void:
	var opts: Array = []
	opts.append({"label": "Negarse", "hint": "La relación empeora y preparan una incursión.",
		"action": func():
			st.modify_relation(-0.1)
			if st.fleet > 0 and st.raid_cooldown == 0:
				st.raid_prepared = true
				_notify("🏴 %s no aceptó la negativa: prepara una incursión." % _faction_name(st), "danger")
			st.intent = IslandAI.intent_of(st)
			island_state_changed.emit(st.island_id)})
	if _gm and _gm.has_resources(cost):
		opts.append({"label": "Pagar %s" % _cost_text(cost), "hint": "Paz por unos días y mejor relación.",
			"action": func():
				if _pay(cost):
					st.modify_relation(0.2)
					st.raid_cooldown = maxi(st.raid_cooldown, IslandAI.RAID_COOLDOWN_DAYS)
					st.intent = IslandAI.intent_of(st)
					island_state_changed.emit(st.island_id)})
	if DisplayServer.get_name() != "headless":
		opts.reverse()
	DecisionDialog.ask(get_tree(), "%s exige tributo" % _faction_name(st),
		"Su emisario dice que el mar es de quien lo navega, y que su flota (%d barcos) puede pasar a cobrarlo." % st.fleet,
		opts, "Emisario de %s" % _faction_name(st))

func _pay(cost: Dictionary) -> bool:
	if _gm == null or not _gm.has_resources(cost): return false
	for k in cost:
		_gm.spend_resource(k, int(cost[k]))
	return true

static func _cost_text(cost: Dictionary) -> String:
	var icons := {"wood": "🪵", "stone": "🪨", "bread": "🍞", "smoked_meat": "🥓"}
	var parts: Array[String] = []
	for k in cost: parts.append("%d %s" % [int(cost[k]), icons.get(k, k)])
	return ", ".join(parts)

# ── Incursiones ────────────────────────────────────────────────────────────────

const RAIDER_HP: int = 220
const INTERCEPT_RANGE: float = 45.0
const INTERCEPT_RELOAD: float = 6.0

func _launch_raid(st: IslandState, size: int) -> void:
	if _world == null: return
	var svc := get_node_or_null("/root/Services")
	var bman = svc.bandit_manager if svc and "bandit_manager" in svc else get_node_or_null("/root/Main/BanditManager")
	var player_c: Vector3 = _world.get_center() if _world.has_method("get_center") else Vector3.ZERO
	var beach := Vector3.ZERO
	if bman and bman.has_method("_find_beach_toward"):
		beach = bman._find_beach_toward(player_c, st.world_center)
	if beach == Vector3.ZERO:
		beach = player_c
	var start: Vector3 = st.world_center
	if _routes:
		var c := _routes.nearest_water(_routes.cell_of(st.world_center))
		if c.x >= 0:
			var cc := _routes.center_of(c.x, c.y)
			start = Vector3(cc.x, BoatPhysics.SEA_LEVEL, cc.y)
	# Los aliados con flota pueden salirle al cruce y achicar la partida.
	for ally: IslandState in _island_states.values():
		if ally == st or not IslandAI.is_ally(ally) or ally.fleet <= 0: continue
		if _ai_rng.randf() < 0.45:
			size = maxi(size - 2, 1)
			_notify("🤝⚓ La flota de %s salió al cruce de las velas negras: llegan menos asaltantes (%d)." % [ally.lord_name, size], "success")
			break
	var eb := BoatInstance.new()
	eb.boat_id = -(_next_boat_id)
	_next_boat_id += 1
	eb.boat_type = "warship"
	eb.boat_name = "Velas negras de %s" % _faction_name(st)
	eb.data = BoatCatalog.get_boat_copy("warship")
	eb.hp = RAIDER_HP
	eb.max_hp = RAIDER_HP
	eb.enemy = true
	eb.faction_island_id = st.island_id
	eb.mission_type = "raid"
	eb.cargo = {"raiders": size}
	eb.mission_reward = {"beach": beach}
	var node := Boat3D.new()
	node.boat = eb
	eb.node = node
	add_child(node)
	node.global_position = start
	eb.state = BoatInstance.State.SAILING
	_sail_to(eb, beach)
	_enemy_boats.append(eb)
	raid_launched.emit(st.island_id, eb)
	_bell()
	_notify("🏴⛵ ¡%s zarpó con %d asaltantes rumbo a Salmar! Un barco de guerra puede interceptarlo." % [eb.boat_name, size], "danger")

func _tick_enemy(eb: BoatInstance, delta: float) -> void:
	if eb.state == BoatInstance.State.SUNK:
		_enemy_boats.erase(eb)
		return
	if eb.move_target == Vector3.ZERO and not eb.waypoints.is_empty():
		eb.move_target = eb.waypoints.pop_front()
		return
	_tick_interception(eb, delta)
	if eb.state == BoatInstance.State.SUNK or eb.move_target != Vector3.ZERO:
		return
	var st: IslandState = _island_states.get(eb.faction_island_id)
	if eb.mission_type == "raid":
		# Desembarco
		var svc := get_node_or_null("/root/Services")
		var bman = svc.bandit_manager if svc and "bandit_manager" in svc else get_node_or_null("/root/Main/BanditManager")
		var beach: Vector3 = eb.mission_reward.get("beach", Vector3.ZERO)
		if bman and bman.has_method("spawn_landing_party"):
			bman.spawn_landing_party(beach, int(eb.cargo.get("raiders", 3)), _faction_name(st) if st else "piratas")
		eb.cargo.clear()
		eb.mission_type = "raid_return"
		eb.state = BoatInstance.State.RETURNING
		if st:
			_sail_to(eb, st.world_center)
	elif eb.mission_type == "raid_return":
		# Volvió a su isla: el barco vuelve a la flota.
		if st and not st.is_conquered:
			st.fleet = mini(st.fleet + 1, IslandAI.MAX_FLEET)
		_enemy_boats.erase(eb)
		if is_instance_valid(eb.node):
			eb.node.queue_free()

## Un barco de guerra del jugador cerca de un barco de incursión le dispara (y al revés).
func _tick_interception(eb: BoatInstance, delta: float) -> void:
	if not is_instance_valid(eb.node): return
	var nearest: BoatInstance = null
	var nd := INTERCEPT_RANGE
	for b in boats:
		if b.state == BoatInstance.State.SUNK or not b.data.get("can_fight", false): continue
		if not is_instance_valid(b.node): continue
		var d: float = b.node.global_position.distance_to(eb.node.global_position)
		if d < nd:
			nd = d; nearest = b
	if nearest == null:
		return
	eb.volley_timer -= delta
	if eb.volley_timer > 0.0: return
	eb.volley_timer = INTERCEPT_RELOAD
	eb.hp -= int(nearest.data.get("cannon_damage", 40))
	nearest.hp = maxi(nearest.hp - 22, 0)
	_flash(nearest.node.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.7, 0.35), 5.0, 0.18)
	SoundScape.at(self, "canon", nearest.node.global_position)
	_flash(eb.node.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.55, 0.25), 3.0, 0.3)
	if nearest.hp <= 0:
		_sink_boat(nearest)
	if eb.hp <= 0:
		eb.state = BoatInstance.State.SUNK
		(eb.node as Boat3D).begin_sinking()
		SoundScape.at(self, "chapoteo", eb.node.global_position)
		_enemy_boats.erase(eb)
		var st: IslandState = _island_states.get(eb.faction_island_id)
		if st:
			st.modify_relation(-0.05)
		_notify("💥 %s hundió %s: la incursión no llega." % [nearest.boat_name, eb.boat_name], "success")
		var tw := create_tween()
		tw.tween_interval(6.0)
		tw.tween_callback(func(): if is_instance_valid(eb.node): eb.node.queue_free())

## La campana del pueblo: velas negras a la vista.
func _bell() -> void:
	var c: Vector3 = _world.get_center() if _world and _world.has_method("get_center") else Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	SoundScape.at(self, "campana", cam.global_position if cam else c, -2.0)

func get_enemy_boats() -> Array[BoatInstance]:
	return _enemy_boats

# ── Faros: restaurar el faro de una isla mejora la relación con su facción ──────

func _connect_lighthouses() -> void:
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	if ls and ls.has_signal("faro_lit") and not ls.faro_lit.is_connected(_on_faro_lit):
		ls.faro_lit.connect(_on_faro_lit.bind(ls))

func _on_faro_lit(i: int, _fuel: String, ls) -> void:
	if ls == null or i < 0 or i >= ls.faros.size(): return
	var st: IslandState = _island_states.get(int(ls.faros[i].get("island_id", 0)))
	if st == null or st.faro_bonus_applied: return
	st.faro_bonus_applied = true
	st.modify_relation(IslandAI.FARO_RELATION_BONUS)
	st.intent = IslandAI.intent_of(st)
	_notify("🗼 %s ve encendido su faro: la relación mejora para siempre." % _faction_name(st), "success")
	island_state_changed.emit(st.island_id)
