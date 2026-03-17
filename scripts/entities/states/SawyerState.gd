class_name SawyerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  SawyerState — Aserrador (aserradero / sawmill)
##  Ciclo realista:
##    1. Buscar almacén (storehouse) con madera
##    2. Caminar al almacén
##    3. Recoger leña (hasta 2)
##    4. Caminar de vuelta al aserradero
##    5. Depositar leña en el aserradero
##    6. Si tiene ≥2 leña → aserrar → producir 3 tablas
##    7. Repetir
## ═══════════════════════════════════════════════════════════

enum Phase {
	SEARCH_STORAGE,   # Buscar almacén con madera
	WALK_TO_STORAGE,  # Caminar al almacén
	PICKUP_WOOD,      # Recoger leña del almacén
	WALK_TO_MILL,     # Volver al aserradero con la leña
	DEPOSIT_WOOD,     # Depositar leña en el aserradero
	SAWING,           # Aserrando madera (5s)
	IDLE_AT_MILL,     # Esperando entre ciclos
}

var phase: Phase = Phase.SEARCH_STORAGE
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_storage = null
var _alert_sent: bool = false

## Constantes de producción
const CRAFT_TIME: float = 5.0     # Segundos para aserrar un lote
const INPUT_WOOD: int = 2          # Leña necesaria por lote
const OUTPUT_PLANKS: int = 3       # Tablas producidas por lote
const WALK_TIMEOUT: float = 40.0
const CARRY_AMOUNT: int = 2


func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true

func get_state_name() -> String:
	match phase:
		Phase.SEARCH_STORAGE: return "SAWYER_SEARCH"
		Phase.WALK_TO_STORAGE: return "SAWYER_FETCH"
		Phase.PICKUP_WOOD: return "SAWYER_PICKUP"
		Phase.WALK_TO_MILL: return "SAWYER_RETURN"
		Phase.DEPOSIT_WOOD: return "SAWYER_DEPOSIT"
		Phase.SAWING: return "SAWYER_SAWING"
		Phase.IDLE_AT_MILL: return "SAWYER_IDLE"
	return "SAWYER"

func get_state_enum() -> int: return villager.State.IDLE


func enter() -> void:
	_craft_timer = 0.0
	_idle_timer = 0.0
	_walk_timer = 0.0
	_target_storage = null
	_alert_sent = false

	if villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_MILL
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	elif _mill_has_enough_wood():
		phase = Phase.SAWING
		_craft_timer = 0.0
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE


func exit() -> void:
	var carried: int = villager.inventory.get("wood", 0)
	if carried > 0:
		var gm = villager._gm
		if gm: gm.add_resource("wood", carried)
		villager.inventory.erase("wood")
	_target_storage = null


func physics_update(delta: float) -> VillagerState:
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)

	match phase:
		Phase.SEARCH_STORAGE:  return _phase_search()
		Phase.WALK_TO_STORAGE: return _phase_walk_to_storage(delta)
		Phase.PICKUP_WOOD:     return _phase_pickup()
		Phase.WALK_TO_MILL:    return _phase_walk_to_mill(delta)
		Phase.DEPOSIT_WOOD:    return _phase_deposit()
		Phase.SAWING:          return _phase_saw(delta)
		Phase.IDLE_AT_MILL:    return _phase_idle(delta)
	return null


# ═══ FASE 1: Buscar almacén con madera ═══

func _phase_search() -> VillagerState:
	if _mill_has_enough_wood():
		phase = Phase.SAWING
		_craft_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
		return null

	_target_storage = _find_storehouse_with_wood()

	if _target_storage != null:
		villager._target_pos = _target_storage.position
		phase = Phase.WALK_TO_STORAGE
		_walk_timer = 0.0
		_alert_sent = false
	else:
		if not _alert_sent:
			var gm = villager._gm
			if gm:
				gm.game_notification.emit(
					"🪚 %s — sin leña en almacenes" % villager.villager_name,
					"warning")
			_alert_sent = true
		phase = Phase.IDLE_AT_MILL
		_idle_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	return null


# ═══ FASE 2: Caminar al almacén ═══

func _phase_walk_to_storage(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.SEARCH_STORAGE
		return null

	if _target_storage == null or not _target_storage.active:
		phase = Phase.SEARCH_STORAGE
		return null

	if villager._arrived():
		phase = Phase.PICKUP_WOOD
	return null


# ═══ FASE 3: Recoger leña ═══

func _phase_pickup() -> VillagerState:
	villager.velocity = Vector3.ZERO

	if _target_storage == null or not _target_storage.active:
		phase = Phase.SEARCH_STORAGE
		return null

	var mill_wood: int = _get_mill_wood()
	var needed: int = INPUT_WOOD - mill_wood
	var to_take: int = mini(needed, CARRY_AMOUNT)

	var stored: Dictionary = _target_storage.stored
	var available: int = stored.get("wood", 0)
	var taken: int = mini(to_take, available)

	if taken > 0:
		stored["wood"] = stored.get("wood", 0) - taken
		_target_storage.stored = stored
		villager.inventory["wood"] = villager.inventory.get("wood", 0) + taken

		var gm = villager._gm
		if gm: gm.recalc_resources()

	if villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_MILL
		_walk_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE
	return null


# ═══ FASE 4: Volver al aserradero ═══

func _phase_walk_to_mill(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.DEPOSIT_WOOD
		return null

	if villager._arrived():
		phase = Phase.DEPOSIT_WOOD
	return null


# ═══ FASE 5: Depositar leña ═══

func _phase_deposit() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var mill = villager.workplace_ref

	var carried: int = villager.inventory.get("wood", 0)
	if carried > 0 and mill != null:
		var stored: Dictionary = mill.stored
		stored["wood"] = stored.get("wood", 0) + carried
		mill.stored = stored
		villager.inventory.erase("wood")

	if _mill_has_enough_wood():
		phase = Phase.SAWING
		_craft_timer = 0.0
		# Consumir leña
		var mill_stored: Dictionary = mill.stored
		mill_stored["wood"] = mill_stored.get("wood", 0) - INPUT_WOOD
		mill.stored = mill_stored
	else:
		phase = Phase.SEARCH_STORAGE
	return null


# ═══ FASE 6: Aserrar (5 segundos) ═══

func _phase_saw(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	var efficiency: float = 1.0
	if villager.needs and villager.needs.has_method("get_work_efficiency"):
		efficiency = villager.needs.get_work_efficiency()
	var effective_time: float = CRAFT_TIME / maxf(efficiency, 0.3)

	if _craft_timer < effective_time:
		return null

	# ¡Tablas producidas!
	var gm = villager._gm
	var mill = villager.workplace_ref

	if mill != null:
		var stored: Dictionary = mill.stored
		stored["planks"] = stored.get("planks", 0) + OUTPUT_PLANKS
		mill.stored = stored

	villager.gain_skill_xp("sawyer", 1.0)

	if gm:
		gm.recalc_resources()
		gm.game_notification.emit(
			"🪚 %s produjo +%d tablas" % [villager.villager_name, OUTPUT_PLANKS],
			"info")

	# Siguiente ciclo
	if _mill_has_enough_wood():
		phase = Phase.SAWING
		_craft_timer = 0.0
		var mill_stored: Dictionary = mill.stored
		mill_stored["wood"] = mill_stored.get("wood", 0) - INPUT_WOOD
		mill.stored = mill_stored
	else:
		_alert_sent = false
		phase = Phase.SEARCH_STORAGE
	return null


# ═══ FASE 7: Esperar ═══

func _phase_idle(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	if villager._arrived():
		villager.velocity = Vector3.ZERO
	_idle_timer += delta
	if _idle_timer > 15.0:
		_idle_timer = 0.0
		_alert_sent = false
		phase = Phase.SEARCH_STORAGE
	return null


# ═══ HELPERS ═══

func _get_mill_wood() -> int:
	if villager.workplace_ref == null: return 0
	return villager.workplace_ref.stored.get("wood", 0)

func _mill_has_enough_wood() -> bool:
	return _get_mill_wood() >= INPUT_WOOD

func _find_storehouse_with_wood():
	"""Buscar el almacén (storehouse) más cercano con madera. SOLO storehouse."""
	var bm = null
	var svc = villager.get_node_or_null("/root/Services")
	if svc and "building_manager" in svc:
		bm = svc.building_manager
	if not bm:
		bm = villager.get_node_or_null("/root/Main/BuildingManager")
	if not bm or not ("placed_buildings" in bm):
		return null

	var mill_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "storehouse": continue  # SOLO almacén
		var wood: int = b.stored.get("wood", 0)
		if wood <= 0: continue
		var d: float = mill_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best
