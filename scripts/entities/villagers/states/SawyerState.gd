class_name SawyerState
extends VillagerState
##    8. De paso recoger leña del almacén al volver

enum Phase {
	SEARCH_STORAGE,
	WALK_TO_STORAGE,
	PICKUP_WOOD,
	WALK_TO_MILL,
	DEPOSIT_WOOD,
	SAWING,
	IDLE_AT_MILL,
	PICKUP_PLANKS,
	WALK_TO_DEPOSIT,
	DEPOSIT_PLANKS,
}

var phase: Phase = Phase.SEARCH_STORAGE
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_storage = null
var _alert_sent: bool = false

const CRAFT_TIME: float = 5.0
const INPUT_WOOD: int = 2
const OUTPUT_PLANKS: int = 3
const WALK_TIMEOUT: float = 40.0
const CARRY_AMOUNT: int = 2
const TRANSPORT_CARRY: int = 10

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
		Phase.PICKUP_PLANKS: return "SAWYER_LOAD_PLANKS"
		Phase.WALK_TO_DEPOSIT: return "SAWYER_TRANSPORT"
		Phase.DEPOSIT_PLANKS: return "SAWYER_UNLOAD_PLANKS"
	return "SAWYER"

func get_state_enum() -> int:
	match phase:
		Phase.SAWING:
			return villager.State.CRAFT_WORKING
		Phase.IDLE_AT_MILL:
			return villager.State.IDLE
		_:
			return villager.State.CRAFT_FETCHING

func enter() -> void:
	_craft_timer = 0.0
	_idle_timer = 0.0
	_walk_timer = 0.0
	_target_storage = null
	_alert_sent = false

	if villager.inventory.get("planks", 0) > 0:
		phase = Phase.WALK_TO_DEPOSIT
		_target_storage = _find_storehouse()
		if _target_storage != null:
			villager._target_pos = _target_storage.position
		else:
			villager.inventory.erase("planks")
			phase = Phase.SEARCH_STORAGE
	elif villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_MILL
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	elif _mill_planks_full():
		phase = Phase.PICKUP_PLANKS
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
	# El inventario se PRESERVA — el aldeano conserva los recursos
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
		Phase.PICKUP_PLANKS:   return _phase_pickup_planks()
		Phase.WALK_TO_DEPOSIT: return _phase_walk_to_deposit(delta)
		Phase.DEPOSIT_PLANKS:  return _phase_deposit_planks()
	return null

func _phase_search() -> VillagerState:
	if _mill_planks_full():
		phase = Phase.PICKUP_PLANKS
		villager._target_pos = villager.workplace_ref.position
		return null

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
		if _mill_has_enough_wood():
			phase = Phase.SAWING
			_craft_timer = 0.0
			villager._target_pos = villager.workplace_ref.position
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

func _phase_walk_to_storage(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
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

func _phase_walk_to_mill(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
		_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.DEPOSIT_WOOD
		return null

	if villager._arrived():
		phase = Phase.DEPOSIT_WOOD
	return null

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
		var mill_stored: Dictionary = mill.stored
		mill_stored["wood"] = mill_stored.get("wood", 0) - INPUT_WOOD
		mill.stored = mill_stored
	else:
		phase = Phase.SEARCH_STORAGE
	return null

func _phase_saw(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	var efficiency: float = 1.0
	if villager.needs and villager.needs.has_method("get_work_efficiency"):
		efficiency = villager.needs.get_work_efficiency()
	var effective_time: float = CRAFT_TIME / maxf(efficiency, 0.3)

	if _craft_timer < effective_time:
		return null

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

	if _mill_planks_full():
		phase = Phase.PICKUP_PLANKS
		return null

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

func _phase_pickup_planks() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var mill = villager.workplace_ref
	if mill == null:
		phase = Phase.SEARCH_STORAGE
		return null

	var planks: int = mill.stored.get("planks", 0)
	if planks > 0:
		var to_take: int = mini(planks, TRANSPORT_CARRY)
		mill.stored["planks"] = planks - to_take
		villager.inventory["planks"] = villager.inventory.get("planks", 0) + to_take

		if OS.is_debug_build():
			pass # print("[🪚 %s] Recogió %d tablas del aserradero → llevando al almacén" % [
				# villager.villager_name, to_take])

	_target_storage = _find_storehouse()
	if _target_storage != null:
		villager._target_pos = _target_storage.position
		phase = Phase.WALK_TO_DEPOSIT
		_walk_timer = 0.0
	else:
		var carried: int = villager.inventory.get("planks", 0)
		if carried > 0 and mill != null:
			mill.stored["planks"] = mill.stored.get("planks", 0) + carried
			villager.inventory.erase("planks")
		phase = Phase.IDLE_AT_MILL
		_idle_timer = 0.0
	return null

func _phase_walk_to_deposit(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
		_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.DEPOSIT_PLANKS
		return null

	if _target_storage == null or not _target_storage.active:
		_target_storage = _find_storehouse()
		if _target_storage == null:
			phase = Phase.SEARCH_STORAGE
			return null
		villager._target_pos = _target_storage.position

	if villager._arrived():
		phase = Phase.DEPOSIT_PLANKS
	return null

func _phase_deposit_planks() -> VillagerState:
	villager.velocity = Vector3.ZERO

	if _target_storage == null or not _target_storage.active:
		var leftover: int = villager.inventory.get("planks", 0)
		if leftover > 0:
			var gm = villager._gm
			if gm: gm.add_resource("planks", leftover)
			villager.inventory.erase("planks")
		phase = Phase.SEARCH_STORAGE
		return null

	var carried: int = villager.inventory.get("planks", 0)
	if carried > 0:
		var stored: Dictionary = _target_storage.stored
		var planks_cap: int = _target_storage.data.get("storage", {}).get("planks", 500)
		var current: int = stored.get("planks", 0)
		var space: int = planks_cap - current
		var deposited: int = mini(carried, space)

		if deposited > 0:
			stored["planks"] = current + deposited
			_target_storage.stored = stored
			villager.inventory["planks"] = carried - deposited
			if villager.inventory.get("planks", 0) <= 0:
				villager.inventory.erase("planks")

			if OS.is_debug_build():
				pass # print("[🪚 %s] Depositó %d tablas en el almacén" % [
					# villager.villager_name, deposited])

		var gm = villager._gm
		if gm: gm.recalc_resources()

	var mill_wood: int = _get_mill_wood()
	var needed: int = maxi(INPUT_WOOD * 2 - mill_wood, 0)

	if needed > 0 and _target_storage != null:
		var wood_available: int = _target_storage.stored.get("wood", 0)
		var to_take: int = mini(mini(needed, CARRY_AMOUNT), wood_available)
		if to_take > 0:
			_target_storage.stored["wood"] = _target_storage.stored.get("wood", 0) - to_take
			villager.inventory["wood"] = villager.inventory.get("wood", 0) + to_take
			var gm = villager._gm
			if gm: gm.recalc_resources()

			if OS.is_debug_build():
				pass # print("[🪚 %s] De paso recogió 🪵×%d del almacén → optimizando viaje" % [
					# villager.villager_name, to_take])

	if villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_MILL
		_walk_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE
	return null

func _get_mill_wood() -> int:
	if villager.workplace_ref == null: return 0
	return villager.workplace_ref.stored.get("wood", 0)

func _get_mill_planks() -> int:
	if villager.workplace_ref == null: return 0
	return villager.workplace_ref.stored.get("planks", 0)

func _get_mill_planks_cap() -> int:
	"""Capacidad máxima de tablas del aserradero (del catálogo)."""
	if villager.workplace_ref == null: return 40
	var storage: Dictionary = villager.workplace_ref.data.get("storage", {})
	return storage.get("planks", 40)

func _mill_has_enough_wood() -> bool:
	return _get_mill_wood() >= INPUT_WOOD

func _mill_planks_full() -> bool:
	"""¿El aserradero tiene tablas al máximo? Transportar cuando ≥ 75% lleno."""
	var cap: int = _get_mill_planks_cap()
	return _get_mill_planks() >= int(cap * 0.75)

func _find_storehouse_with_wood():
	"""Buscar el almacén (storehouse) más cercano con madera. SOLO storehouse."""
	var bm = _get_building_manager()
	if not bm: return null

	var mill_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "storehouse": continue
		var wood: int = b.stored.get("wood", 0)
		if wood <= 0: continue
		var d: float = mill_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

func _find_storehouse():
	"""Buscar el almacén (storehouse) más cercano para depositar tablas."""
	var bm = _get_building_manager()
	if not bm: return null

	var mill_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "storehouse": continue
		var d: float = mill_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

func _get_building_manager():
	var svc = villager.get_node_or_null("/root/Services")
	if svc and "building_manager" in svc:
		return svc.building_manager
	return villager.get_node_or_null("/root/Main/BuildingManager")
