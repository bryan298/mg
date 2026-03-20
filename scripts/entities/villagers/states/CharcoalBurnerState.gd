class_name CharcoalBurnerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  CharcoalBurnerState — Carbonero (horno de carbón)
##  Ciclo optimizado con STOCKPILE + TRANSPORTE:
##    1. Abastecer el horno hasta 80% de su capacidad de leña
##    2. Hornear lotes mientras haya ≥3 leña en el horno
##    3. Cuando el carbón llegue a 30 → llevar al almacén
##    4. De paso recoger leña del almacén al volver
## ═══════════════════════════════════════════════════════════

enum Phase {
	SEARCH_STORAGE,       # Buscar almacén con madera
	WALK_TO_STORAGE,      # Caminar al almacén
	PICKUP_WOOD,          # Recoger leña del almacén
	WALK_TO_KILN,         # Volver al horno con la leña
	DEPOSIT_WOOD,         # Depositar leña en el horno
	CRAFTING,             # Horneando carbón
	IDLE_AT_KILN,         # Esperando entre ciclos
	# Transporte de carbón al almacén
	PICKUP_CHARCOAL,      # Recoger carbón del horno
	WALK_TO_DEPOSIT,      # Caminar al almacén para depositar carbón
	DEPOSIT_CHARCOAL,     # Depositar carbón en el almacén
}

var phase: Phase = Phase.SEARCH_STORAGE
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_storage = null  # Referencia al almacén objetivo
var _alert_sent: bool = false

## Constantes de producción
const CRAFT_TIME: float = 15.0    # Segundos por lote (realista)
const INPUT_WOOD: int = 3          # Leña necesaria para un lote
const OUTPUT_CHARCOAL: int = 1     # Carbón producido por lote
const WALK_TIMEOUT: float = 40.0   # Timeout para caminar
const CARRY_AMOUNT: int = 5        # Cuánta leña lleva por viaje
const STOCKPILE_PCT: float = 0.8   # Abastecer el horno al 80% antes de hornear


func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true

func get_state_name() -> String:
	match phase:
		Phase.SEARCH_STORAGE: return "CHARCOAL_SEARCH"
		Phase.WALK_TO_STORAGE: return "CHARCOAL_FETCH"
		Phase.PICKUP_WOOD: return "CHARCOAL_PICKUP"
		Phase.WALK_TO_KILN: return "CHARCOAL_RETURN"
		Phase.DEPOSIT_WOOD: return "CHARCOAL_DEPOSIT"
		Phase.CRAFTING: return "CHARCOAL_CRAFTING"
		Phase.IDLE_AT_KILN: return "CHARCOAL_IDLE"
		Phase.PICKUP_CHARCOAL: return "CHARCOAL_LOAD"
		Phase.WALK_TO_DEPOSIT: return "CHARCOAL_TRANSPORT"
		Phase.DEPOSIT_CHARCOAL: return "CHARCOAL_UNLOAD"
	return "CHARCOAL"

func get_state_enum() -> int:
	match phase:
		Phase.CRAFTING:
			return villager.State.CRAFT_WORKING
		Phase.IDLE_AT_KILN:
			return villager.State.IDLE
		_:
			return villager.State.CRAFT_FETCHING


func enter() -> void:
	_craft_timer = 0.0
	_idle_timer = 0.0
	_walk_timer = 0.0
	_target_storage = null
	_alert_sent = false

	# Si ya tiene carbón en inventario → llevarlo al almacén
	if villager.inventory.get("charcoal", 0) > 0:
		phase = Phase.WALK_TO_DEPOSIT
		_target_storage = _find_storehouse()
		if _target_storage != null:
			villager._target_pos = _target_storage.position
		else:
			# Sin almacén → depositar donde pueda
			villager.inventory.erase("charcoal")
			phase = Phase.SEARCH_STORAGE
	# Si ya tiene leña en inventario (ciclo interrumpido), llevarla al horno
	elif villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_KILN
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	# Si el horno tiene carbón lleno → transportar primero
	elif _kiln_charcoal_full():
		phase = Phase.PICKUP_CHARCOAL
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	# Si el horno está bien abastecido de leña, hornear directo
	elif _kiln_is_stocked() and _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE


func exit() -> void:
	# Devolver recursos no depositados al pool global
	var carried_wood: int = villager.inventory.get("wood", 0)
	if carried_wood > 0:
		var gm = villager._gm
		if gm: gm.add_resource("wood", carried_wood)
		villager.inventory.erase("wood")
	var carried_charcoal: int = villager.inventory.get("charcoal", 0)
	if carried_charcoal > 0:
		var gm = villager._gm
		if gm: gm.add_resource("charcoal", carried_charcoal)
		villager.inventory.erase("charcoal")
	_target_storage = null


func physics_update(delta: float) -> VillagerState:
	# Validar que el horno sigue existiendo
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)

	match phase:
		Phase.SEARCH_STORAGE:
			return _phase_search()
		Phase.WALK_TO_STORAGE:
			return _phase_walk_to_storage(delta)
		Phase.PICKUP_WOOD:
			return _phase_pickup()
		Phase.WALK_TO_KILN:
			return _phase_walk_to_kiln(delta)
		Phase.DEPOSIT_WOOD:
			return _phase_deposit()
		Phase.CRAFTING:
			return _phase_craft(delta)
		Phase.IDLE_AT_KILN:
			return _phase_idle(delta)
		Phase.PICKUP_CHARCOAL:
			return _phase_pickup_charcoal()
		Phase.WALK_TO_DEPOSIT:
			return _phase_walk_to_deposit(delta)
		Phase.DEPOSIT_CHARCOAL:
			return _phase_deposit_charcoal()
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 1: Buscar almacén con madera
## ═══════════════════════════════════════════════════════════

func _phase_search() -> VillagerState:
	# Primero: ¿el horno tiene carbón lleno? → transportar antes de hacer más
	if _kiln_charcoal_full():
		phase = Phase.PICKUP_CHARCOAL
		villager._target_pos = villager.workplace_ref.position
		return null

	# Si el horno ya está abastecido al 80%, empezar a hornear
	if _kiln_is_stocked() and _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
		_consume_kiln_wood()
		return null

	# Buscar almacén más cercano con madera
	_target_storage = _find_storage_with_wood()

	if _target_storage != null:
		villager._target_pos = _target_storage.position
		phase = Phase.WALK_TO_STORAGE
		_walk_timer = 0.0
		_alert_sent = false
		if OS.is_debug_build():
			print("[🔥 %s] Almacén con madera encontrado → caminando" % villager.villager_name)
	else:
		# Sin almacén con madera
		if _kiln_has_enough_wood():
			# Tiene algo en el horno → hornear lo que tiene
			phase = Phase.CRAFTING
			_craft_timer = 0.0
			villager._target_pos = villager.workplace_ref.position
			_consume_kiln_wood()
		else:
			# Nada — esperar en el horno
			if not _alert_sent:
				var gm = villager._gm
				if gm:
					gm.game_notification.emit(
						"🔥 %s — sin leña en almacenes cercanos" % villager.villager_name,
						"warning")
				_alert_sent = true
			phase = Phase.IDLE_AT_KILN
			_idle_timer = 0.0
			villager._target_pos = villager.workplace_ref.position
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 2: Caminar al almacén
## ═══════════════════════════════════════════════════════════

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


## ═══════════════════════════════════════════════════════════
##  FASE 3: Recoger leña del almacén
## ═══════════════════════════════════════════════════════════

func _phase_pickup() -> VillagerState:
	villager.velocity = Vector3.ZERO

	if _target_storage == null or not _target_storage.active:
		phase = Phase.SEARCH_STORAGE
		return null

	# Calcular cuánta leña llevar para abastecer el horno al 80%
	var kiln_wood: int = _get_kiln_wood()
	var wood_cap: int = _get_kiln_wood_cap()
	var stockpile_target: int = int(wood_cap * STOCKPILE_PCT)
	var needed: int = maxi(stockpile_target - kiln_wood, INPUT_WOOD)
	var to_take: int = mini(needed, CARRY_AMOUNT)

	# Tomar madera del almacén
	var stored: Dictionary = _target_storage.stored
	var available: int = stored.get("wood", 0)
	var taken: int = mini(to_take, available)

	if taken > 0:
		stored["wood"] = stored.get("wood", 0) - taken
		_target_storage.stored = stored
		villager.inventory["wood"] = villager.inventory.get("wood", 0) + taken

		if OS.is_debug_build():
			print("[🔥 %s] Recogió 🪵×%d del almacén → volviendo al horno" % [
				villager.villager_name, taken])

		var gm = villager._gm
		if gm: gm.recalc_resources()

	if villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_KILN
		_walk_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 4: Volver al horno con la leña
## ═══════════════════════════════════════════════════════════

func _phase_walk_to_kiln(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.DEPOSIT_WOOD
		return null

	if villager._arrived():
		phase = Phase.DEPOSIT_WOOD
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 5: Depositar leña en el horno
## ═══════════════════════════════════════════════════════════

func _phase_deposit() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var kiln = villager.workplace_ref

	var carried: int = villager.inventory.get("wood", 0)
	if carried > 0 and kiln != null:
		var stored: Dictionary = kiln.stored
		stored["wood"] = stored.get("wood", 0) + carried
		kiln.stored = stored
		villager.inventory.erase("wood")

		if OS.is_debug_build():
			print("[🔥 %s] Depositó 🪵×%d en el horno (total: %d/%d)" % [
				villager.villager_name, carried,
				stored.get("wood", 0), _get_kiln_wood_cap()])

	# ¿El horno está abastecido al 80%?
	if _kiln_is_stocked() and _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		_consume_kiln_wood()
		if OS.is_debug_build():
			print("[🔥 %s] ¡Horno abastecido! Horneando carbón..." % villager.villager_name)
	elif _kiln_has_enough_wood() and _find_storage_with_wood() == null:
		# No hay más madera pero tiene algo → hornear
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		_consume_kiln_wood()
	else:
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 6: Hornear carbón (15 segundos)
## ═══════════════════════════════════════════════════════════

func _phase_craft(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	var efficiency: float = 1.0
	if villager.needs and villager.needs.has_method("get_work_efficiency"):
		efficiency = villager.needs.get_work_efficiency()
	var effective_time: float = CRAFT_TIME / maxf(efficiency, 0.3)

	if _craft_timer < effective_time:
		return null  # Aún horneando

	# ¡Carbón producido!
	var gm = villager._gm
	var kiln = villager.workplace_ref

	if kiln != null:
		var stored: Dictionary = kiln.stored
		stored["charcoal"] = stored.get("charcoal", 0) + OUTPUT_CHARCOAL
		kiln.stored = stored

	villager.gain_skill_xp("charcoal_burner", 1.0)

	if gm:
		gm.recalc_resources()
		gm.game_notification.emit(
			"🔥 %s produjo +%d carbón" % [villager.villager_name, OUTPUT_CHARCOAL],
			"info")

	if OS.is_debug_build():
		print("[🔥 %s] +%d carbón → stock: %d" % [
			villager.villager_name, OUTPUT_CHARCOAL,
			kiln.stored.get("charcoal", 0) if kiln else 0])

	# ¿Horno lleno de carbón? → transportar al almacén
	if _kiln_charcoal_full():
		phase = Phase.PICKUP_CHARCOAL
		return null

	# ¿Hay más leña para otro lote?
	if _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		_consume_kiln_wood()
	else:
		_alert_sent = false
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 7: Esperar en el horno (sin leña)
## ═══════════════════════════════════════════════════════════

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


## ═══════════════════════════════════════════════════════════
##  FASE 8: Recoger carbón del horno para transportar
## ═══════════════════════════════════════════════════════════

func _phase_pickup_charcoal() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var kiln = villager.workplace_ref
	if kiln == null:
		phase = Phase.SEARCH_STORAGE
		return null

	# Tomar todo el carbón del horno
	var charcoal: int = kiln.stored.get("charcoal", 0)
	if charcoal > 0:
		var to_take: int = mini(charcoal, CARRY_AMOUNT * 2)  # Puede cargar más carbón
		kiln.stored["charcoal"] = charcoal - to_take
		villager.inventory["charcoal"] = villager.inventory.get("charcoal", 0) + to_take

		if OS.is_debug_build():
			print("[🔥 %s] Recogió �ite×%d carbón del horno → llevando al almacén" % [
				villager.villager_name, to_take])

	# Buscar almacén donde depositar
	_target_storage = _find_storehouse()
	if _target_storage != null:
		villager._target_pos = _target_storage.position
		phase = Phase.WALK_TO_DEPOSIT
		_walk_timer = 0.0
	else:
		# Sin almacén → devolver al horno
		var carried: int = villager.inventory.get("charcoal", 0)
		if carried > 0 and kiln != null:
			kiln.stored["charcoal"] = kiln.stored.get("charcoal", 0) + carried
			villager.inventory.erase("charcoal")
		phase = Phase.IDLE_AT_KILN
		_idle_timer = 0.0
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 9: Caminar al almacén con carbón
## ═══════════════════════════════════════════════════════════

func _phase_walk_to_deposit(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.DEPOSIT_CHARCOAL
		return null

	if _target_storage == null or not _target_storage.active:
		# Almacén desapareció → buscar otro
		_target_storage = _find_storehouse()
		if _target_storage == null:
			phase = Phase.SEARCH_STORAGE
			return null
		villager._target_pos = _target_storage.position

	if villager._arrived():
		phase = Phase.DEPOSIT_CHARCOAL
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 10: Depositar carbón en el almacén + recoger leña de paso
## ═══════════════════════════════════════════════════════════

func _phase_deposit_charcoal() -> VillagerState:
	villager.velocity = Vector3.ZERO

	if _target_storage == null or not _target_storage.active:
		# Sin almacén → devolver carbón al global
		var leftover: int = villager.inventory.get("charcoal", 0)
		if leftover > 0:
			var gm = villager._gm
			if gm: gm.add_resource("charcoal", leftover)
			villager.inventory.erase("charcoal")
		phase = Phase.SEARCH_STORAGE
		return null

	# Depositar carbón en el almacén
	var carried: int = villager.inventory.get("charcoal", 0)
	if carried > 0:
		var stored: Dictionary = _target_storage.stored
		var charcoal_cap: int = _target_storage.data.get("storage", {}).get("charcoal", 500)
		var current: int = stored.get("charcoal", 0)
		var space: int = charcoal_cap - current
		var deposited: int = mini(carried, space)

		if deposited > 0:
			stored["charcoal"] = current + deposited
			_target_storage.stored = stored
			villager.inventory["charcoal"] = carried - deposited
			if villager.inventory.get("charcoal", 0) <= 0:
				villager.inventory.erase("charcoal")

			if OS.is_debug_build():
				print("[🔥 %s] Depositó �ite×%d carbón en el almacén" % [
					villager.villager_name, deposited])

		var gm = villager._gm
		if gm: gm.recalc_resources()

	# ¡Aprovecha el viaje! Recoge leña del almacén de paso
	var kiln_wood: int = _get_kiln_wood()
	var wood_cap: int = _get_kiln_wood_cap()
	var stockpile_target: int = int(wood_cap * STOCKPILE_PCT)
	var wood_needed: int = maxi(stockpile_target - kiln_wood, 0)

	if wood_needed > 0 and _target_storage != null:
		var wood_available: int = _target_storage.stored.get("wood", 0)
		var to_take: int = mini(mini(wood_needed, CARRY_AMOUNT), wood_available)
		if to_take > 0:
			_target_storage.stored["wood"] = _target_storage.stored.get("wood", 0) - to_take
			villager.inventory["wood"] = villager.inventory.get("wood", 0) + to_take
			var gm = villager._gm
			if gm: gm.recalc_resources()

			if OS.is_debug_build():
				print("[🔥 %s] De paso recogió 🪵×%d del almacén → optimizando viaje" % [
					villager.villager_name, to_take])

	# Si recogió leña → volver al horno con ella
	if villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_KILN
		_walk_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	else:
		# Sin leña disponible → buscar en otro lugar
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _get_kiln_wood() -> int:
	if villager.workplace_ref == null: return 0
	return villager.workplace_ref.stored.get("wood", 0)


func _get_kiln_wood_cap() -> int:
	"""Capacidad máxima de leña del horno (del catálogo)."""
	if villager.workplace_ref == null: return 30
	var storage: Dictionary = villager.workplace_ref.data.get("storage", {})
	return storage.get("wood", 30)


func _get_kiln_charcoal_cap() -> int:
	"""Capacidad máxima de carbón del horno (del catálogo)."""
	if villager.workplace_ref == null: return 30
	var storage: Dictionary = villager.workplace_ref.data.get("storage", {})
	return storage.get("charcoal", 30)


func _kiln_has_enough_wood() -> bool:
	return _get_kiln_wood() >= INPUT_WOOD


func _kiln_is_stocked() -> bool:
	"""¿El horno tiene al menos 80% de su capacidad de leña?"""
	var cap: int = _get_kiln_wood_cap()
	var target: int = int(cap * STOCKPILE_PCT)
	return _get_kiln_wood() >= target


func _kiln_charcoal_full() -> bool:
	"""¿El horno está lleno de carbón?"""
	var cap: int = _get_kiln_charcoal_cap()
	return villager.workplace_ref.stored.get("charcoal", 0) >= cap


func _consume_kiln_wood() -> void:
	"""Consumir leña del horno para un lote de producción."""
	var kiln = villager.workplace_ref
	if kiln == null: return
	var kiln_stored: Dictionary = kiln.stored
	kiln_stored["wood"] = kiln_stored.get("wood", 0) - INPUT_WOOD
	kiln.stored = kiln_stored


func _find_storage_with_wood():
	"""Buscar el almacén (storehouse) más cercano que tenga madera.
	SOLO storehouse — no camp, no otros edificios."""
	var bm = _get_building_manager()
	if not bm: return null

	var kiln_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "storehouse": continue  # SOLO almacén
		var wood: int = b.stored.get("wood", 0)
		if wood <= 0: continue
		var d: float = kiln_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d

	return best


func _find_storehouse():
	"""Buscar el almacén (storehouse) más cercano para depositar carbón."""
	var bm = _get_building_manager()
	if not bm: return null

	var kiln_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "storehouse": continue
		var d: float = kiln_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d

	return best


func _get_building_manager():
	var svc = villager.get_node_or_null("/root/Services")
	if svc and "building_manager" in svc:
		return svc.building_manager
	return villager.get_node_or_null("/root/Main/BuildingManager")
