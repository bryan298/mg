class_name CharcoalBurnerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  CharcoalBurnerState — Carbonero (horno de carbón)
##  Ciclo realista:
##    1. Buscar almacén con madera
##    2. Caminar al almacén
##    3. Recoger leña (hasta 3)
##    4. Caminar de vuelta al horno
##    5. Depositar leña en el horno
##    6. Si el horno tiene ≥3 leña → hornear → producir carbón
##    7. Repetir
## ═══════════════════════════════════════════════════════════

enum Phase {
	SEARCH_STORAGE,   # Buscar almacén con madera
	WALK_TO_STORAGE,  # Caminar al almacén
	PICKUP_WOOD,      # Recoger leña del almacén
	WALK_TO_KILN,     # Volver al horno con la leña
	DEPOSIT_WOOD,     # Depositar leña en el horno
	CRAFTING,         # Horneando carbón (6s)
	IDLE_AT_KILN,     # Esperando entre ciclos
}

var phase: Phase = Phase.SEARCH_STORAGE
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_storage = null  # Referencia al almacén objetivo
var _alert_sent: bool = false

## Constantes de producción
const CRAFT_TIME: float = 6.0     # Segundos por lote
const INPUT_WOOD: int = 3          # Leña necesaria para un lote
const OUTPUT_CHARCOAL: int = 1     # Carbón producido por lote
const WALK_TIMEOUT: float = 40.0   # Timeout para caminar
const CARRY_AMOUNT: int = 3        # Cuánta leña lleva por viaje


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
	return "CHARCOAL"

func get_state_enum() -> int: return villager.State.IDLE


func enter() -> void:
	_craft_timer = 0.0
	_idle_timer = 0.0
	_walk_timer = 0.0
	_target_storage = null
	_alert_sent = false

	# Si ya tiene leña en inventario (ciclo interrumpido), llevarla al horno
	if villager.inventory.get("wood", 0) > 0:
		phase = Phase.WALK_TO_KILN
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	# Si el horno tiene suficiente leña, hornear directamente
	elif _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE


func exit() -> void:
	# Devolver leña no depositada al pool global
	var carried: int = villager.inventory.get("wood", 0)
	if carried > 0:
		var gm = villager._gm
		if gm: gm.add_resource("wood", carried)
		villager.inventory.erase("wood")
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
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 1: Buscar almacén con madera
## ═══════════════════════════════════════════════════════════

func _phase_search() -> VillagerState:
	# Si el horno ya tiene suficiente leña, ir a hornear
	if _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
		return null

	# Buscar almacén/storehouse más cercano que tenga madera
	_target_storage = _find_storage_with_wood()

	if _target_storage != null:
		villager._target_pos = _target_storage.position
		phase = Phase.WALK_TO_STORAGE
		_walk_timer = 0.0
		_alert_sent = false
		if OS.is_debug_build():
			print("[🔥 %s] Almacén con madera encontrado → caminando" % villager.villager_name)
	else:
		# Sin almacén con madera → esperar en el horno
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

	# Verificar que el almacén sigue teniendo madera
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

	# Calcular cuánta leña necesita el horno
	var kiln_wood: int = _get_kiln_wood()
	var needed: int = INPUT_WOOD - kiln_wood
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

		# Recalcular recursos globales
		var gm = villager._gm
		if gm: gm.recalc_resources()

	if villager.inventory.get("wood", 0) > 0:
		# Tiene leña → volver al horno
		phase = Phase.WALK_TO_KILN
		_walk_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	else:
		# No había madera → buscar otro almacén
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 4: Volver al horno con la leña
## ═══════════════════════════════════════════════════════════

func _phase_walk_to_kiln(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta

	if _walk_timer > WALK_TIMEOUT:
		# Timeout: depositar en el horno aún así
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

	# Depositar leña del inventario en el horno
	var carried: int = villager.inventory.get("wood", 0)
	if carried > 0 and kiln != null:
		var stored: Dictionary = kiln.stored
		stored["wood"] = stored.get("wood", 0) + carried
		kiln.stored = stored
		villager.inventory.erase("wood")

		if OS.is_debug_build():
			print("[🔥 %s] Depositó 🪵×%d en el horno (total: %d/%d)" % [
				villager.villager_name, carried,
				stored.get("wood", 0), INPUT_WOOD])

	# ¿El horno tiene suficiente leña para hornear?
	if _kiln_has_enough_wood():
		phase = Phase.CRAFTING
		_craft_timer = 0.0

		# Consumir la leña del horno
		var kiln_stored: Dictionary = kiln.stored
		kiln_stored["wood"] = kiln_stored.get("wood", 0) - INPUT_WOOD
		kiln.stored = kiln_stored

		if OS.is_debug_build():
			print("[🔥 %s] ¡Leña suficiente! Horneando carbón..." % villager.villager_name)
	else:
		# Necesita más leña → buscar más
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 6: Hornear carbón (6 segundos)
## ═══════════════════════════════════════════════════════════

func _phase_craft(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	# Eficiencia del trabajador afecta velocidad
	var efficiency: float = 1.0
	if villager.needs and villager.needs.has_method("get_work_efficiency"):
		efficiency = villager.needs.get_work_efficiency()
	var effective_time: float = CRAFT_TIME / maxf(efficiency, 0.3)

	if _craft_timer < effective_time:
		return null  # Aún horneando

	# ¡Carbón producido!
	var gm = villager._gm
	var kiln = villager.workplace_ref

	# Depositar carbón en el horno
	if kiln != null:
		var stored: Dictionary = kiln.stored
		stored["charcoal"] = stored.get("charcoal", 0) + OUTPUT_CHARCOAL
		kiln.stored = stored

	# XP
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

	# Siguiente ciclo: ¿hay más leña en el horno?
	if _kiln_has_enough_wood():
		# ¡Puede hornear otro lote inmediatamente!
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		var kiln_stored: Dictionary = kiln.stored
		kiln_stored["wood"] = kiln_stored.get("wood", 0) - INPUT_WOOD
		kiln.stored = kiln_stored
	else:
		# Ir a buscar más leña
		_alert_sent = false
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 7: Esperar en el horno (sin leña disponible)
## ═══════════════════════════════════════════════════════════

func _phase_idle(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	if villager._arrived():
		villager.velocity = Vector3.ZERO

	_idle_timer += delta
	if _idle_timer > 15.0:
		# Reintentar buscar leña cada 15 segundos
		_idle_timer = 0.0
		_alert_sent = false
		phase = Phase.SEARCH_STORAGE
	return null


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _get_kiln_wood() -> int:
	if villager.workplace_ref == null: return 0
	return villager.workplace_ref.stored.get("wood", 0)


func _kiln_has_enough_wood() -> bool:
	return _get_kiln_wood() >= INPUT_WOOD


func _find_storage_with_wood():
	"""Buscar el almacén (storehouse) más cercano que tenga madera.
	SOLO storehouse — no camp, no otros edificios."""
	var bm = null
	var svc = villager.get_node_or_null("/root/Services")
	if svc and "building_manager" in svc:
		bm = svc.building_manager
	if not bm:
		bm = villager.get_node_or_null("/root/Main/BuildingManager")
	if not bm or not ("placed_buildings" in bm):
		return null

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
