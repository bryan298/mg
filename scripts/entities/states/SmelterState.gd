class_name SmelterState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  SmelterState — Fundidor (fundición / smelter)
##  Ciclo con DOBLE INPUT (solo del almacén):
##    1. Buscar almacén con iron_ore
##    2. Caminar y recoger iron_ore
##    3. Buscar almacén con charcoal
##    4. Caminar y recoger charcoal
##    5. Depositar materiales en fundición
##    6. Si tiene ≥2 iron_ore + ≥1 charcoal → fundir → iron_ingot
##    7. Repetir
## ═══════════════════════════════════════════════════════════

enum Phase {
	SEARCH_STORAGE,     # Buscar almacén con material faltante
	WALK_TO_STORAGE,    # Caminar al almacén
	PICKUP_MATERIAL,    # Recoger material
	WALK_TO_SMELTER,    # Volver a la fundición
	DEPOSIT_MATERIAL,   # Depositar en fundición
	SMELTING,           # Fundiendo (8s)
	IDLE_AT_SMELTER,    # Esperando materiales
}

var phase: Phase = Phase.SEARCH_STORAGE
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_storage = null
var _fetch_type: String = ""  # Qué recurso estamos buscando
var _alert_sent: bool = false

const CRAFT_TIME: float = 8.0
const INPUT_IRON: int = 2
const INPUT_CHARCOAL: int = 1
const OUTPUT_INGOT: int = 1
const WALK_TIMEOUT: float = 40.0


func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true

func get_state_name() -> String:
	match phase:
		Phase.SEARCH_STORAGE: return "SMELTER_SEARCH"
		Phase.WALK_TO_STORAGE: return "SMELTER_FETCH"
		Phase.PICKUP_MATERIAL: return "SMELTER_PICKUP"
		Phase.WALK_TO_SMELTER: return "SMELTER_RETURN"
		Phase.DEPOSIT_MATERIAL: return "SMELTER_DEPOSIT"
		Phase.SMELTING: return "SMELTER_SMELTING"
		Phase.IDLE_AT_SMELTER: return "SMELTER_IDLE"
	return "SMELTER"

func get_state_enum() -> int: return villager.State.IDLE


func enter() -> void:
	_craft_timer = 0.0
	_idle_timer = 0.0
	_walk_timer = 0.0
	_target_storage = null
	_fetch_type = ""
	_alert_sent = false

	# Si lleva materiales, depositar primero
	if villager.inventory.get("iron_ore", 0) > 0 or villager.inventory.get("charcoal", 0) > 0:
		phase = Phase.WALK_TO_SMELTER
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	elif _smelter_has_enough():
		phase = Phase.SMELTING
		_craft_timer = 0.0
		if villager.workplace_ref != null:
			villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE


func exit() -> void:
	# Devolver materiales al pool global
	for res in ["iron_ore", "charcoal"]:
		var carried: int = villager.inventory.get(res, 0)
		if carried > 0:
			var gm = villager._gm
			if gm: gm.add_resource(res, carried)
			villager.inventory.erase(res)
	_target_storage = null


func physics_update(delta: float) -> VillagerState:
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)

	match phase:
		Phase.SEARCH_STORAGE:  return _phase_search()
		Phase.WALK_TO_STORAGE: return _phase_walk_to_storage(delta)
		Phase.PICKUP_MATERIAL: return _phase_pickup()
		Phase.WALK_TO_SMELTER: return _phase_walk_to_smelter(delta)
		Phase.DEPOSIT_MATERIAL: return _phase_deposit()
		Phase.SMELTING:        return _phase_smelt(delta)
		Phase.IDLE_AT_SMELTER: return _phase_idle(delta)
	return null


# ═══ FASE 1: Buscar almacén con material ═══

func _phase_search() -> VillagerState:
	if _smelter_has_enough():
		phase = Phase.SMELTING
		_craft_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
		return null

	# Determinar qué necesitamos buscar
	var smelter = villager.workplace_ref
	var s_iron: int = smelter.stored.get("iron_ore", 0)
	var s_char: int = smelter.stored.get("charcoal", 0)

	# Priorizar hierro, luego carbón
	if s_iron < INPUT_IRON:
		_fetch_type = "iron_ore"
	elif s_char < INPUT_CHARCOAL:
		_fetch_type = "charcoal"
	else:
		# Ya tiene suficiente, fundir
		phase = Phase.SMELTING
		_craft_timer = 0.0
		return null

	_target_storage = _find_storehouse_with(_fetch_type)

	if _target_storage != null:
		villager._target_pos = _target_storage.position
		phase = Phase.WALK_TO_STORAGE
		_walk_timer = 0.0
		_alert_sent = false
	else:
		if not _alert_sent:
			var gm = villager._gm
			var name_str: String = "hierro crudo" if _fetch_type == "iron_ore" else "carbón"
			if gm:
				gm.game_notification.emit(
					"🫕 %s — sin %s en almacenes" % [villager.villager_name, name_str],
					"warning")
			_alert_sent = true
		phase = Phase.IDLE_AT_SMELTER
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
		phase = Phase.PICKUP_MATERIAL
	return null


# ═══ FASE 3: Recoger material ═══

func _phase_pickup() -> VillagerState:
	villager.velocity = Vector3.ZERO
	if _target_storage == null or not _target_storage.active:
		phase = Phase.SEARCH_STORAGE
		return null

	var needed: int = INPUT_IRON if _fetch_type == "iron_ore" else INPUT_CHARCOAL
	var smelter_has: int = villager.workplace_ref.stored.get(_fetch_type, 0)
	var to_take: int = needed - smelter_has

	var stored: Dictionary = _target_storage.stored
	var available: int = stored.get(_fetch_type, 0)
	var taken: int = mini(to_take, available)

	if taken > 0:
		stored[_fetch_type] = stored.get(_fetch_type, 0) - taken
		_target_storage.stored = stored
		villager.inventory[_fetch_type] = villager.inventory.get(_fetch_type, 0) + taken
		var gm = villager._gm
		if gm: gm.recalc_resources()

	if villager.inventory.get(_fetch_type, 0) > 0:
		phase = Phase.WALK_TO_SMELTER
		_walk_timer = 0.0
		villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH_STORAGE
	return null


# ═══ FASE 4: Volver a fundición ═══

func _phase_walk_to_smelter(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta
	if _walk_timer > WALK_TIMEOUT:
		phase = Phase.DEPOSIT_MATERIAL
		return null
	if villager._arrived():
		phase = Phase.DEPOSIT_MATERIAL
	return null


# ═══ FASE 5: Depositar materiales ═══

func _phase_deposit() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var smelter = villager.workplace_ref

	# Depositar todo del inventario
	for res in ["iron_ore", "charcoal"]:
		var carried: int = villager.inventory.get(res, 0)
		if carried > 0 and smelter != null:
			var stored: Dictionary = smelter.stored
			stored[res] = stored.get(res, 0) + carried
			smelter.stored = stored
			villager.inventory.erase(res)

	if _smelter_has_enough():
		phase = Phase.SMELTING
		_craft_timer = 0.0
		# Consumir materiales
		var smelt_stored: Dictionary = smelter.stored
		smelt_stored["iron_ore"] = smelt_stored.get("iron_ore", 0) - INPUT_IRON
		smelt_stored["charcoal"] = smelt_stored.get("charcoal", 0) - INPUT_CHARCOAL
		smelter.stored = smelt_stored
	else:
		# Necesita más material
		phase = Phase.SEARCH_STORAGE
	return null


# ═══ FASE 6: Fundir (8 segundos) ═══

func _phase_smelt(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	var efficiency: float = 1.0
	if villager.needs and villager.needs.has_method("get_work_efficiency"):
		efficiency = villager.needs.get_work_efficiency()
	var effective_time: float = CRAFT_TIME / maxf(efficiency, 0.3)

	if _craft_timer < effective_time:
		return null

	# ¡Lingote producido!
	var gm = villager._gm
	var smelter = villager.workplace_ref

	if smelter != null:
		var stored: Dictionary = smelter.stored
		stored["iron_ingot"] = stored.get("iron_ingot", 0) + OUTPUT_INGOT
		smelter.stored = stored

	villager.gain_skill_xp("smelter_worker", 1.0)

	if gm:
		gm.recalc_resources()
		gm.game_notification.emit(
			"🫕 %s fundió +%d lingote de hierro" % [villager.villager_name, OUTPUT_INGOT],
			"info")

	# Siguiente ciclo
	if _smelter_has_enough():
		phase = Phase.SMELTING
		_craft_timer = 0.0
		var smelt_stored: Dictionary = smelter.stored
		smelt_stored["iron_ore"] = smelt_stored.get("iron_ore", 0) - INPUT_IRON
		smelt_stored["charcoal"] = smelt_stored.get("charcoal", 0) - INPUT_CHARCOAL
		smelter.stored = smelt_stored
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

func _smelter_has_enough() -> bool:
	if villager.workplace_ref == null: return false
	var s: Dictionary = villager.workplace_ref.stored
	return s.get("iron_ore", 0) >= INPUT_IRON and s.get("charcoal", 0) >= INPUT_CHARCOAL


func _find_storehouse_with(res_type: String):
	"""Buscar almacén (storehouse) más cercano con el recurso. SOLO storehouse."""
	var bm = null
	var svc = villager.get_node_or_null("/root/Services")
	if svc and "building_manager" in svc:
		bm = svc.building_manager
	if not bm:
		bm = villager.get_node_or_null("/root/Main/BuildingManager")
	if not bm or not ("placed_buildings" in bm):
		return null

	var smelter_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "storehouse": continue
		var amount: int = b.stored.get(res_type, 0)
		if amount <= 0: continue
		var d: float = smelter_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best
