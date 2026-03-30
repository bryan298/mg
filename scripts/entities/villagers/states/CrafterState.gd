class_name CrafterState
extends VillagerState
## Estado genérico de producción con sistema de abastecimiento (supply).
##
## Lee la receta del BuildingData del edificio asignado:
##   recipe = {
##     "inputs":  [{ "type": "wood", "amount": 2, "sources": ["storehouse","camp"] }],
##     "output":  { "type": "planks", "amount": 3, "destinations": ["storehouse"] },
##     "craft_time": 5.0,
##     "deliver_threshold": 6,
##     "supply": { "wood": 10 },   # cuánto quiere tener localmente
##     "skill": "sawyer"
##   }
##
## Prioridades del aldeano:
## 1) Entregar output si ≥ deliver_threshold
## 2) Reabastecer si stored < supply (viajes múltiples hasta completar)
## 3) Craftear continuamente mientras haya inputs para al menos 1 ciclo
## 4) Si no hay nada en fuentes, esperar (idle)

enum Phase {
	SEARCH, # Decidir qué buscar
	WALK_TO_SOURCE, # Ir al origen del input
	PICKUP_INPUT, # Recoger materia prima
	WALK_TO_BUILDING, # Volver al edificio de producción
	DEPOSIT_INPUT, # Depositar materia en el edificio
	CRAFTING, # Timer de crafteo
	PICKUP_OUTPUT, # Recoger producto terminado del edificio
	WALK_TO_DEST, # Ir al destino de entrega
	DELIVER_OUTPUT, # Depositar producto terminado
	IDLE, # Espera falta de materia prima
}

var phase: Phase = Phase.SEARCH
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_source = null # Edificio origen del input actual
var _target_dest = null # Edificio destino para el output
var _current_input_idx: int = 0 # Índice del input que está fetcheando
var _alert_sent: bool = false

# ── Reservación de recursos ──────────────────────────────────────────────
var _reserved_source = null # Edificio donde reservamos recursos
var _reserved_type: String = "" # Tipo de recurso reservado
var _reserved_amount: int = 0 # Cantidad reservada

# ── Caché de fuentes (FIX O2: evita iterar todos los edificios cada tick) ─
var _source_cache: Dictionary = {} # inp_type → [building, ...]
var _dest_cache: Array = [] # [building, ...]
var _cache_built: bool = false

# ── Caché de supply status (FIX O1) ──────────────────────────────────────
var _cached_supply_ok: bool = false
var _supply_cache_frame: int = -999

const WALK_TIMEOUT: float = 40.0
const IDLE_TIMEOUT: float = 15.0
const LOG_TAG: String = "[⚙️ Crafter]"
const SUPPLY_CACHE_INTERVAL: int = 30 # frames entre recálculos de supply

# ── Receta cacheada (leída del building data una vez) ────────────────────
var _recipe: Dictionary = {} # inputs, output, craft_time, etc.
var _inputs: Array = [] # shortcut a _recipe.inputs
var _output: Dictionary = {} # shortcut a _recipe.output
var _craft_time: float = 10.0
var _deliver_threshold: int = 4
var _skill: String = ""
var _supply: Dictionary = {} # supply targets per input type

func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true

func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return "CRAFTER_SEARCH"
		Phase.WALK_TO_SOURCE: return "CRAFTER_RESUPPLY"
		Phase.PICKUP_INPUT: return "CRAFTER_PICKUP"
		Phase.WALK_TO_BUILDING: return "CRAFTER_RETURN"
		Phase.DEPOSIT_INPUT: return "CRAFTER_DEPOSIT"
		Phase.CRAFTING: return "CRAFTER_WORKING"
		Phase.PICKUP_OUTPUT: return "CRAFTER_LOAD"
		Phase.WALK_TO_DEST: return "CRAFTER_DELIVER_WALK"
		Phase.DELIVER_OUTPUT: return "CRAFTER_DELIVER"
		Phase.IDLE: return "CRAFTER_IDLE"
	return "CRAFTER"

# FIX M5: get_state_enum más granular — distingue deliver de fetch
func get_state_enum() -> int:
	match phase:
		Phase.CRAFTING:
			return villager.State.CRAFT_WORKING
		Phase.IDLE:
			return villager.State.IDLE
		Phase.WALK_TO_DEST, Phase.DELIVER_OUTPUT, Phase.PICKUP_OUTPUT:
			return villager.State.CRAFT_DELIVERING
		_:
			return villager.State.CRAFT_FETCHING

# ── Ciclo de vida ────────────────────────────────────────────────────────
func enter() -> void:
	_craft_timer = 0.0
	_idle_timer = 0.0
	_walk_timer = 0.0
	_target_source = null
	_target_dest = null
	_current_input_idx = 0
	_alert_sent = false
	_cache_built = false

	_load_recipe()

	# Reanudación inteligente — orden de prioridad deliberado:
	# primero depositar lo que se lleva, luego entregar output, luego craftear
	if _has_any_input_in_inv():
		# FIX L1: depositar inputs antes de evaluar output threshold
		phase = Phase.WALK_TO_BUILDING
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Reanuda con materia prima en inventario")
	else:
		var output_type: String = _output.get("type", "")
		if output_type != "" and villager.inventory.get(output_type, 0) > 0:
			_target_dest = _find_destination()
			if _target_dest:
				phase = Phase.WALK_TO_DEST
				villager._target_pos = _target_dest.position
				_log("Reanuda entrega de %s" % output_type)
			else:
				phase = Phase.SEARCH
		elif _output_threshold_reached():
			phase = Phase.PICKUP_OUTPUT
			if villager.workplace_ref:
				villager._target_pos = villager.workplace_ref.position
			_log("Output acumulado → recogiendo para entregar")
		elif _building_has_all_inputs():
			# FIX B1: NO consumir aquí; consumir al iniciar el timer de craft
			phase = Phase.CRAFTING
			_craft_timer = 0.0
			if villager.workplace_ref:
				villager._target_pos = villager.workplace_ref.position
			_log("Materia prima lista → crafteando")
		else:
			phase = Phase.SEARCH
			_log("Iniciando: buscando materias primas")

func exit() -> void:
	_unreserve_supply()
	_target_source = null
	_target_dest = null

func physics_update(delta: float) -> VillagerState:
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)

	if _recipe.is_empty():
		_load_recipe()
		if _recipe.is_empty():
			_log("⚠️ Sin receta en BuildingData — abortando")
			villager.job = "idle"
			return IdleState.new(villager)

	# Construir caché de edificios si aún no está listo (FIX O2)
	if not _cache_built:
		_rebuild_source_cache()
		_cache_built = true

	# ── Supervivencia urgente — interrumpir CUALQUIER fase ──
	if phase != Phase.CRAFTING: # No interrumpir mid-craft
		if villager.needs.thirst < Villager3D.THIRST_URGENT:
			_return_inventory_to_building()
			var water_pos: Vector3 = villager._find_water_pos()
			if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
				water_pos = villager.home_ref.position
			villager._target_pos = water_pos
			_log("🚰 Sed urgente (%.0f) → interrumpiendo para beber" % villager.needs.thirst)
			return WaterState.new(villager)
		if villager.needs.hunger < Villager3D.HUNGER_CRITICAL and villager._eat_cooldown <= 0.0:
			var eat_st = villager._try_eat()
			if eat_st != null:
				_return_inventory_to_building()
				_log("🍖 Hambre urgente (%.0f) → interrumpiendo para comer" % villager.needs.hunger)
				return eat_st

	# Actualizar supply_status del edificio (throttled, FIX O1: usar caché)
	if Engine.get_physics_frames() % SUPPLY_CACHE_INTERVAL == 0:
		_update_supply_status()

	match phase:
		Phase.SEARCH: return _phase_search()
		Phase.WALK_TO_SOURCE: return _phase_walk_to_source(delta)
		Phase.PICKUP_INPUT: return _phase_pickup_input()
		Phase.WALK_TO_BUILDING: return _phase_walk_to_building(delta)
		Phase.DEPOSIT_INPUT: return _phase_deposit_input()
		Phase.CRAFTING: return _phase_craft(delta)
		Phase.PICKUP_OUTPUT: return _phase_pickup_output(delta) # FIX B4: recibe delta
		Phase.WALK_TO_DEST: return _phase_walk_to_dest(delta)
		Phase.DELIVER_OUTPUT: return _phase_deliver_output()
		Phase.IDLE: return _phase_idle(delta)
	return null

# ── FASE 1: Decidir qué hacer ───────────────────────────────────────────
func _phase_search() -> VillagerState:
	# ── Prevención: atender necesidades ANTES de ir a buscar materias primas ──
	if villager.needs.thirst < Villager3D.THIRST_URGENT + 5.0:
		_return_inventory_to_building()
		var water_pos: Vector3 = villager._find_water_pos()
		if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
			water_pos = villager.home_ref.position
		villager._target_pos = water_pos
		return WaterState.new(villager)
	if villager.needs.hunger < Villager3D.HUNGER_CRITICAL + 5.0 and villager._eat_cooldown <= 0.0:
		var eat_st = villager._try_eat()
		if eat_st != null:
			_return_inventory_to_building()
			return eat_st

	# Re-evaluar receta si hay multi-receta (fundición hierro/oro)
	# FIX B6: solo cambiar receta si no hay trabajo en curso
	var data: Dictionary = villager.workplace_ref.data if villager.workplace_ref else {}
	if data.has("recipes") and not _has_any_input_in_inv() and _building_input_empty():
		_load_recipe()
		_rebuild_source_cache() # Reconstruir caché si cambia la receta

	# PRIORIDAD 1: entregar output acumulado
	if _output_threshold_reached():
		phase = Phase.PICKUP_OUTPUT
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Output ≥ threshold (%d) → recogiendo para entregar" % _deliver_threshold)
		return null

	# PRIORIDAD 2: reabastecer si stored < supply
	var supply_idx: int = _first_undersupplied_input_idx()
	if supply_idx >= 0:
		_current_input_idx = supply_idx
		var inp: Dictionary = _inputs[supply_idx]
		var inp_type: String = inp.get("type", "")
		var supply_target: int = _supply.get(inp_type, inp.get("amount", 1))
		var current: int = villager.workplace_ref.stored.get(inp_type, 0)
		var deficit: int = supply_target - current
		_log("Supply: %s necesita %d más (tiene %d/%d)" % [inp_type, deficit, current, supply_target])

		_target_source = _find_source_for(inp)
		if _target_source != null:
			# FIX B2: si el available efectivo es 0, tratar como sin fuente
			var available_now: int = _target_source.get_available(inp_type)
			var to_reserve: int = mini(deficit, mini(available_now, villager.max_carry))
			if to_reserve <= 0:
				_target_source = null
				# Caer en la rama "sin fuente" más abajo
			else:
				_reserve_supply(_target_source, inp_type, to_reserve)
				villager._target_pos = _target_source.position
				phase = Phase.WALK_TO_SOURCE
				_walk_timer = 0.0
				_alert_sent = false
				_log("Fuente encontrada: %s a %.0fm (reservó %d×%s)" % [
					_target_source.type,
					villager.workplace_ref.position.distance_to(_target_source.position),
					to_reserve, inp_type])
				return null

		# Sin fuente disponible o to_reserve == 0
		if _building_has_all_inputs():
			# FIX B1: consumir SOLO al iniciar el craft, no antes
			phase = Phase.CRAFTING
			_craft_timer = 0.0
			_consume_inputs()
			_log("Sin fuente pero hay inputs suficientes → crafteando")
		else:
			# ══ IDLE — no hay recursos, vagar un poco y reintentar ══
			if not _alert_sent:
				notify("⚙️ %s — sin %s disponible" % [villager.villager_name, inp_type], "warning")
				_alert_sent = true
			_log("⚠️ Sin %s en ninguna fuente → vagando 15s" % inp_type)
			_return_inventory_to_building()
			# Vagar cerca del edificio en vez de quedarse quieto
			var angle: float = randf() * TAU
			var wander_pos: Vector3 = villager.workplace_ref.position + Vector3(cos(angle), 0, sin(angle)) * randf_range(3, 8)
			if villager._world:
				wander_pos.y = villager._world.get_height(wander_pos.x, wander_pos.z)
			villager._target_pos = wander_pos
			villager.state_timer = 15.0
			return WanderingState.new(villager)
		return null

	# PRIORIDAD 3: craftear si supply está lleno y hay inputs para un ciclo
	if _building_has_all_inputs():
		# FIX B1: consumir al entrar a CRAFTING, no en SEARCH
		_consume_inputs()
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Supply completo, edificio listo → crafteando")
		return null

	# Sin supply pendiente y sin inputs — vagar y reintentar
	_log("Sin inputs ni supply pendiente → vagando 15s")
	_return_inventory_to_building()
	var angle: float = randf() * TAU
	var wander_pos: Vector3 = villager.workplace_ref.position + Vector3(cos(angle), 0, sin(angle)) * randf_range(3, 8)
	if villager._world:
		wander_pos.y = villager._world.get_height(wander_pos.x, wander_pos.z)
	villager._target_pos = wander_pos
	villager.state_timer = 15.0
	return WanderingState.new(villager)

# ── FASE 2: Caminar a la fuente ──────────────────────────────────────────
func _phase_walk_to_source(delta: float) -> VillagerState:
	if _target_source == null or not _target_source.active:
		_log("Fuente inválida/inactiva → SEARCH")
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	# FIX L3: usar get_available() consistente con _find_source_for()
	var inp_type: String = _current_input().get("type", "")
	if inp_type != "" and _target_source.get_available(inp_type) <= 0:
		_log("⚠️ Fuente %s se quedó sin %s mientras caminaba → SEARCH" % [_target_source.type, inp_type])
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func():
			phase = Phase.PICKUP_INPUT
			var itype: String = _current_input().get("type", "?")
			_log("Llegó a %s → recogiendo %s" % [_target_source.type, itype]),
		func():
			_log("TIMEOUT hacia fuente → reiniciando")
			_unreserve_supply()
			phase = Phase.SEARCH)
	return null

# ── FASE 3: Recoger materia prima (hasta completar supply) ──────────────
func _phase_pickup_input() -> VillagerState:
	villager.velocity = Vector3.ZERO

	# FIX B3: liberar reserva en TODOS los paths de salida
	if _target_source == null or not _target_source.active:
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	# FIX R1: bounds check centralizado
	if _current_input_idx >= _inputs.size():
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	var inp: Dictionary = _current_input()
	var inp_type: String = inp.get("type", "")

	# FIX B3: también liberar si inp_type está vacío
	if inp_type == "":
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	# Calcular cuánto necesita para completar el supply
	var supply_target: int = _supply.get(inp_type, inp.get("amount", 1))
	var current_stored: int = villager.workplace_ref.stored.get(inp_type, 0)
	var deficit: int = maxi(supply_target - current_stored, 0)

	# Si ya no hay déficit (otro worker lo cubrió), liberar y volver
	if deficit <= 0:
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	var available: int = _target_source.stored.get(inp_type, 0)
	var taken: int = mini(mini(deficit, available), villager.max_carry)

	# Liberar reservación (el stored real ya se decrementa al tomar)
	_unreserve_supply()

	if taken > 0:
		_target_source.stored[inp_type] = available - taken
		villager.inventory[inp_type] = villager.inventory.get(inp_type, 0) + taken
		var gm = villager._gm
		if gm: gm.recalc_resources()
		_log("✔ Recogió %d×%s del %s (deficit era %d)" % [taken, inp_type, _target_source.type, deficit])
	else:
		_log("✘ Sin %s disponible en %s" % [inp_type, _target_source.type])

	if villager.inventory.get(inp_type, 0) > 0:
		phase = Phase.WALK_TO_BUILDING
		_walk_timer = 0.0
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
	else:
		phase = Phase.SEARCH
	return null

# ── FASE 4: Volver al edificio ───────────────────────────────────────────
func _phase_walk_to_building(delta: float) -> VillagerState:
	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func(): _log("Llegó al edificio → depositando"); phase = Phase.DEPOSIT_INPUT,
		func(): phase = Phase.DEPOSIT_INPUT)
	return null

# ── FASE 5: Depositar en el edificio ─────────────────────────────────────
func _phase_deposit_input() -> VillagerState:
	villager.velocity = Vector3.ZERO

	# FIX R4: null check fuera del loop para evitar iteración inútil
	var building = villager.workplace_ref
	if building == null:
		phase = Phase.SEARCH
		return null

	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var carried: int = villager.inventory.get(t, 0)
		if carried > 0:
			building.stored[t] = building.stored.get(t, 0) + carried
			villager.inventory.erase(t)
			_log("Depositó %d×%s → edificio: %s" % [carried, t, _building_stored_str()])

	# FIX R3: recalcular recursos tras depositar
	var gm = villager._gm
	if gm: gm.recalc_resources()

	# Después de depositar, volver a SEARCH para reevaluar prioridades
	phase = Phase.SEARCH
	return null

# ── FASE 6: Craftear ─────────────────────────────────────────────────────
func _phase_craft(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	var effective_time: float = _craft_time / get_efficiency()

	if OS.is_debug_build() and int(_craft_timer) % 5 == 0 and fmod(_craft_timer, 1.0) < delta + 0.01:
		_log("⏱ Crafteando... %.0f/%.0fs" % [_craft_timer, effective_time])

	if _craft_timer < effective_time:
		return null

	# ── Producción ───────────────────────────────────────────────────
	var out_type: String = _output.get("type", "")
	var out_amount: int = _output.get("amount", 1)
	var building = villager.workplace_ref

	if building and out_type != "":
		var storage_cap: int = building.data.get("storage", {}).get(out_type, 9999)
		var before: int = building.stored.get(out_type, 0)
		var new_total: int = mini(before + out_amount, storage_cap)
		building.stored[out_type] = new_total

		# FIX L4: notificar solo si realmente se produjo algo
		var actually_produced: int = new_total - before
		if actually_produced > 0:
			villager.gain_skill_xp(_skill, 1.0)
			var gm = villager._gm
			if gm: gm.recalc_resources()
			notify("⚙️ %s produjo +%d %s" % [villager.villager_name, actually_produced, out_type], "success")
			_log("✅ Produjo +%d×%s → edificio tiene %d" % [
				actually_produced, out_type, building.stored.get(out_type, 0)])
		else:
			notify("⚙️ %s: almacén de %s lleno" % [villager.villager_name, out_type], "warning")
			_log("⚠️ Almacén lleno de %s — producción bloqueada" % out_type)

	# Después de producir: ¿entregar? ¿seguir crafteando? ¿reabastecer?
	if _output_threshold_reached():
		phase = Phase.PICKUP_OUTPUT
		_log("Threshold alcanzado → recogiendo para entregar")
	elif _building_has_all_inputs():
		# FIX B1: consumir para el SIGUIENTE ciclo solo aquí
		_consume_inputs()
		_craft_timer = 0.0
		_log("Continúa crafteando (stock local suficiente)")
	else:
		# Se acabó el stock local → volver a evaluar (puede necesitar resupply)
		_alert_sent = false
		phase = Phase.SEARCH
		_log("Stock local insuficiente → volviendo a SEARCH")
	return null

# ── FASE 7: Recoger output del edificio ──────────────────────────────────
# FIX B4: recibe delta para usar en _move_toward_target (no delta hardcodeado)
func _phase_pickup_output(delta: float) -> VillagerState:
	var building = villager.workplace_ref
	var out_type: String = _output.get("type", "")
	if building == null or out_type == "":
		phase = Phase.SEARCH
		return null

	# Asegurar que estamos en el edificio — caminar hacia él con delta real
	if not villager._arrived():
		villager._target_pos = building.position
		villager._move_toward_target(delta, villager.BASE_SPEED) # FIX B4
		return null
	villager.velocity = Vector3.ZERO

	var available: int = building.stored.get(out_type, 0)
	if available > 0:
		var to_take: int = mini(available, villager.max_carry)
		building.stored[out_type] = available - to_take
		villager.inventory[out_type] = villager.inventory.get(out_type, 0) + to_take
		_log("📦 Recogió %d×%s del edificio" % [to_take, out_type])

	_target_dest = _find_destination()
	if _target_dest:
		villager._target_pos = _target_dest.position
		phase = Phase.WALK_TO_DEST
		_walk_timer = 0.0
		_log("🚶 Hacia %s en (%.0f,%.0f,%.0f)" % [
			_target_dest.type,
			_target_dest.position.x, _target_dest.position.y, _target_dest.position.z])
	else:
		# Sin destino: devolver al edificio
		var returned: int = villager.inventory.get(out_type, 0)
		if returned > 0:
			building.stored[out_type] = building.stored.get(out_type, 0) + returned
			villager.inventory.erase(out_type)
		_log("⚠️ Sin destino para %s → esperando" % out_type)
		# FIX L2: asignar target al edificio antes de entrar en IDLE
		villager._target_pos = building.position
		phase = Phase.IDLE
		_idle_timer = 0.0
	return null

# ── FASE 8: Caminar al destino ───────────────────────────────────────────
func _phase_walk_to_dest(delta: float) -> VillagerState:
	if _target_dest == null or not _target_dest.active:
		_target_dest = _find_destination()
		if _target_dest == null:
			phase = Phase.SEARCH
			return null
		villager._target_pos = _target_dest.position

	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func(): _log("Llegó a %s → depositando output" % _target_dest.type); phase = Phase.DELIVER_OUTPUT,
		func(): phase = Phase.DELIVER_OUTPUT)
	return null

# ── FASE 9: Depositar output ──────────────────────────────────────────────
func _phase_deliver_output() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var out_type: String = _output.get("type", "")
	var carried: int = villager.inventory.get(out_type, 0)

	if carried > 0 and _target_dest != null and _target_dest.active:
		var cap_key: String = _output.get("cap_key", out_type)
		var cap: int = _target_dest.data.get("storage", {}).get(cap_key, 9999)
		var current: int = _target_dest.stored.get(out_type, 0)
		var space: int = cap - current
		var amount: int = mini(carried, space)

		if amount > 0:
			_target_dest.stored[out_type] = current + amount
			villager.inventory[out_type] = carried - amount
			if villager.inventory[out_type] <= 0:
				villager.inventory.erase(out_type)
			var gm = villager._gm
			if gm: gm.recalc_resources()
			_log("🏆 Entregó %d×%s en %s (total: %d)" % [
				amount, out_type, _target_dest.type,
				_target_dest.stored.get(out_type, 0)])
		else:
			_log("⚠️ %s lleno — no depositó %s" % [_target_dest.type, out_type])

	elif carried > 0:
		# Destino inválido — devolver al edificio
		var building = villager.workplace_ref
		if building:
			building.stored[out_type] = building.stored.get(out_type, 0) + carried
			villager.inventory.erase(out_type)

	# FIX B8: si sobran items, buscar otro destino antes de rendirse
	var remaining: int = villager.inventory.get(out_type, 0)
	if remaining > 0:
		_target_dest = _find_destination()
		if _target_dest != null:
			villager._target_pos = _target_dest.position
			phase = Phase.WALK_TO_DEST
			_walk_timer = 0.0
			_log("📦 Quedan %d×%s → buscando otro destino" % [remaining, out_type])
			return null
		else:
			# No hay más destinos — devolver al edificio y no perder items
			var building = villager.workplace_ref
			if building:
				building.stored[out_type] = building.stored.get(out_type, 0) + remaining
				villager.inventory.erase(out_type)
				var gm = villager._gm
				if gm: gm.recalc_resources()
			_log("⚠️ Sin más destinos para %d×%s → devuelto al edificio" % [remaining, out_type])

	_target_dest = null
	_alert_sent = false
	phase = Phase.SEARCH
	return null

# ── FASE 10: Espera (solo para output sin destino) ────────────────────────
func _phase_idle(delta: float) -> VillagerState:
	# FIX L2: _target_pos ya fue asignado al edificio al entrar en IDLE
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	if villager._arrived():
		villager.velocity = Vector3.ZERO

	_idle_timer += delta
	if _idle_timer > IDLE_TIMEOUT:
		_log("Timeout de espera → idle real (30s)")
		_return_inventory_to_building()
		villager.state_timer = 30.0
		return IdleState.new(villager)
	return null

# ── Helpers: receta ──────────────────────────────────────────────────────
func _load_recipe() -> void:
	## Lee la receta del BuildingData del edificio asignado.
	## Si tiene 'recipes' (array), elige la que tenga ingredientes disponibles.
	if villager.workplace_ref == null: return
	var data: Dictionary = villager.workplace_ref.data
	if data.is_empty(): return

	var active_input: Dictionary = data.get("input", {})
	var active_output: Dictionary = data.get("output", {})
	var active_craft_time: float = float(data.get("craft_time", 10.0))

	var recipes_arr: Array = data.get("recipes", [])
	if not recipes_arr.is_empty():
		var chosen: Dictionary = _pick_best_recipe(recipes_arr)
		if not chosen.is_empty():
			active_input = chosen.get("input", active_input)
			active_output = chosen.get("output", active_output)
			active_craft_time = float(chosen.get("craft_time", active_craft_time))

	var src_dict: Dictionary = data.get("input_sources", {})
	_inputs = []
	for res_type in active_input:
		var sources: Array = src_dict.get(res_type, _default_sources_for(res_type))
		_inputs.append({"type": res_type, "amount": active_input[res_type], "sources": sources})

	# FIX R2: validar output antes de asignar
	if not active_output.is_empty():
		var out_type: String = active_output.keys()[0]
		var out_amount: int = active_output.get(out_type, 0)
		if out_type != "" and out_amount > 0:
			var dest_key: String = "output_destinations"
			_output = {
				"type": out_type,
				"amount": out_amount,
				"destinations": data.get(dest_key, _default_destinations_for(out_type)),
			}
		else:
			_output = {}

	_craft_time = active_craft_time
	_deliver_threshold = int(data.get("deliver_threshold", 4))
	_skill = data.get("skill", data.get("job_type", "crafter"))

	# Cargar supply targets
	_supply = data.get("supply", {}).duplicate()
	# FIX M4: supply mínimo = 2× amount para que el aldeano traiga para al menos 2 ciclos
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		if not _supply.has(t):
			_supply[t] = inp.get("amount", 1) * 2

	_recipe = data # marca como cargada

func _pick_best_recipe(recipes: Array) -> Dictionary:
	## Elige la receta con ingredientes disponibles, respetando resource_filter.
	var building = villager.workplace_ref
	if building == null: return {}
	var stored: Dictionary = building.stored

	var filter: Dictionary = building.resource_filter if "resource_filter" in building else {}
	var allowed_recipes: Array = []
	for recipe in recipes:
		var out: Dictionary = recipe.get("output", {})
		if out.is_empty():
			allowed_recipes.append(recipe)
			continue
		var out_key: String = out.keys()[0]
		if not filter.is_empty() and not filter.get(out_key, true):
			continue
		allowed_recipes.append(recipe)

	if allowed_recipes.is_empty():
		allowed_recipes = recipes

	# Prioridad 1: receta con todos los ingredientes en el edificio
	for recipe in allowed_recipes:
		var inp: Dictionary = recipe.get("input", {})
		var has_all: bool = true
		for res in inp:
			if stored.get(res, 0) < inp[res]:
				has_all = false
				break
		if has_all:
			return recipe

	# Prioridad 2: receta con al menos algún ingrediente disponible
	for recipe in allowed_recipes:
		var inp: Dictionary = recipe.get("input", {})
		for res in inp:
			if stored.get(res, 0) > 0:
				return recipe

	return allowed_recipes[0] if not allowed_recipes.is_empty() else {}

func _default_sources_for(res_type: String) -> Array:
	## Fuentes por defecto según tipo de recurso.
	if res_type in ["raw_meat", "smoked_meat", "bread",
					"berries", "apple", "vegetable", "fish",
					"wheat_grain"]:
		return ["granary", "camp"]
	if res_type == "flour":
		return ["granary", "camp", "mill"]
	if res_type == "hide":
		return ["storehouse", "camp", "hunter_hut"]
	return ["storehouse", "camp", "charcoal_kiln"]

func _default_destinations_for(res_type: String) -> Array:
	if res_type in ["raw_meat", "smoked_meat", "bread",
					"berries", "apple", "vegetable", "fish",
					"flour"]:
		return ["granary", "camp"]
	return ["storehouse"]

# ── Helpers: estado del edificio ─────────────────────────────────────────
func _building_has_all_inputs() -> bool:
	if villager.workplace_ref == null: return false
	var s: Dictionary = villager.workplace_ref.stored
	for inp: Dictionary in _inputs:
		if s.get(inp.get("type", ""), 0) < inp.get("amount", 1):
			return false
	return true

## FIX B6: verificar si el edificio no tiene NINGÚN input (para decidir si cambiar receta)
func _building_input_empty() -> bool:
	if villager.workplace_ref == null: return true
	var s: Dictionary = villager.workplace_ref.stored
	for inp: Dictionary in _inputs:
		if s.get(inp.get("type", ""), 0) > 0:
			return false
	return true

func _first_undersupplied_input_idx() -> int:
	## Encuentra el primer input cuyo stored < supply target.
	if villager.workplace_ref == null: return -1
	var s: Dictionary = villager.workplace_ref.stored
	for i in range(_inputs.size()):
		var inp: Dictionary = _inputs[i]
		var t: String = inp.get("type", "")
		var supply_target: int = _supply.get(t, inp.get("amount", 1))
		if s.get(t, 0) < supply_target:
			return i
	return -1

# FIX B7: _output_threshold_reached también cuenta el inventario del aldeano
func _output_threshold_reached() -> bool:
	if villager.workplace_ref == null: return false
	var out_type: String = _output.get("type", "")
	if out_type == "": return false
	var total: int = villager.workplace_ref.stored.get(out_type, 0)
	total += villager.inventory.get(out_type, 0)
	return total >= _deliver_threshold

func _has_any_input_in_inv() -> bool:
	for inp: Dictionary in _inputs:
		if villager.inventory.get(inp.get("type", ""), 0) > 0:
			return true
	return false

func _return_inventory_to_building() -> void:
	## Devuelve cualquier material cargado al edificio antes de interrumpir.
	var building = villager.workplace_ref
	if building == null: return
	var returned: Array = []
	for key in villager.inventory.keys():
		var amount: int = villager.inventory[key]
		if amount > 0:
			building.stored[key] = building.stored.get(key, 0) + amount
			returned.append("%d×%s" % [amount, key])
	if not returned.is_empty():
		villager.inventory.clear()
		# FIX R3: recalcular recursos tras devolver al edificio
		var gm = villager._gm
		if gm: gm.recalc_resources()
		_log("📦 Devolvió al edificio: %s" % ", ".join(returned))

func _reserve_supply(source, res_type: String, amount: int) -> void:
	## Reserva recursos en un edificio fuente para que otros crafters no los persigan.
	_unreserve_supply()
	if source == null or amount <= 0: return
	_reserved_source = source
	_reserved_type = res_type
	_reserved_amount = amount
	source.reserved_supply[res_type] = source.reserved_supply.get(res_type, 0) + amount

func _unreserve_supply() -> void:
	## Libera la reservación de recursos.
	if _reserved_source != null and _reserved_type != "" and _reserved_amount > 0:
		var current: int = _reserved_source.reserved_supply.get(_reserved_type, 0)
		_reserved_source.reserved_supply[_reserved_type] = maxi(current - _reserved_amount, 0)
	_reserved_source = null
	_reserved_type = ""
	_reserved_amount = 0

func _consume_inputs() -> void:
	## Descuenta los inputs del almacén del edificio para un ciclo de craft.
	var building = villager.workplace_ref
	if building == null: return
	var log_parts: Array = []
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var a: int = inp.get("amount", 1)
		building.stored[t] = maxi(building.stored.get(t, 0) - a, 0)
		log_parts.append("%d×%s" % [a, t])
	_log("Consumió: %s" % ", ".join(log_parts))

func _update_supply_status() -> void:
	## Actualizar el supply_status del edificio basado en niveles actuales.
	var building = villager.workplace_ref
	if building == null: return

	var s: Dictionary = building.stored
	var all_full: bool = true
	var any_has: bool = false

	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var supply_target: int = _supply.get(t, inp.get("amount", 1))
		var current: int = s.get(t, 0)
		if current >= supply_target:
			any_has = true
		elif current >= inp.get("amount", 1):
			any_has = true
			all_full = false
		elif current > 0:
			any_has = true
			all_full = false
		else:
			all_full = false

	var status: String = "empty"
	if all_full:
		status = "full"
	elif any_has:
		status = "partial"

	building.data["supply_status"] = status

	# FIX O1: actualizar caché de supply para evitar recálculo en _phase_search
	_cached_supply_ok = all_full
	_supply_cache_frame = Engine.get_physics_frames()

# ── FIX R1: Helper centralizado para acceder al input actual con bounds check ──
func _current_input() -> Dictionary:
	if _current_input_idx < 0 or _current_input_idx >= _inputs.size():
		return {}
	return _inputs[_current_input_idx]

# ── FIX O2: Caché de edificios fuente para evitar iterar placed_buildings cada tick ──
func _rebuild_source_cache() -> void:
	## Pre-filtra los edificios fuente y destino válidos al asignar o cambiar receta.
	_source_cache.clear()
	_dest_cache.clear()
	var bm = get_bm()
	if not bm: return

	# Fuentes por tipo de input
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		if t == "": continue
		_source_cache[t] = []
		var srcs: Array = inp.get("sources", _default_sources_for(t))
		for b in bm.placed_buildings:
			if b.active and b.type in srcs and b != villager.workplace_ref:
				_source_cache[t].append(b)

	# Destinos para el output
	var out_type: String = _output.get("type", "")
	var dests: Array = _output.get("destinations", _default_destinations_for(out_type))
	for b in bm.placed_buildings:
		if b.active and b.type in dests:
			_dest_cache.append(b)

# ── Helpers: buscar edificios ────────────────────────────────────────────
func _find_source_for(inp: Dictionary):
	## Encuentra el edificio más cercano con el recurso de entrada requerido.
	## Usa la caché si está disponible, itera placed_buildings como fallback.
	var inp_type: String = inp.get("type", "")
	var ref_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position

	var candidates: Array
	if _source_cache.has(inp_type):
		candidates = _source_cache[inp_type]
	else:
		# Fallback: iterar todos (FIX O2 no aplicado aún para este tipo)
		var bm = get_bm()
		if not bm: return null
		candidates = []
		var sources: Array = inp.get("sources", _default_sources_for(inp_type))
		for b in bm.placed_buildings:
			if b.active and b.type in sources and b != villager.workplace_ref:
				candidates.append(b)

	var best = null
	var best_dist: float = 999999.0
	for b in candidates:
		if not b.active: continue
		if b.get_available(inp_type) <= 0: continue
		var d: float = ref_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

func _find_destination():
	## Encuentra el edificio más cercano con espacio para el output.
	## Usa la caché si está disponible.
	var out_type: String = _output.get("type", "")
	var ref_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position

	var candidates: Array
	if not _dest_cache.is_empty():
		candidates = _dest_cache
	else:
		var bm = get_bm()
		if not bm: return null
		var dests: Array = _output.get("destinations", _default_destinations_for(out_type))
		candidates = []
		for b in bm.placed_buildings:
			if b.active and b.type in dests:
				candidates.append(b)

	var best = null
	var best_dist: float = 999999.0
	for b in candidates:
		if not b.active: continue
		var cap: int = b.data.get("storage", {}).get(out_type, 9999)
		if b.stored.get(out_type, 0) >= cap: continue
		var d: float = ref_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

# ── Logger ───────────────────────────────────────────────────────────────
# FIX O3: el guard está al inicio para evitar construcción de strings en builds de release
func _log(msg: String) -> void:
	if not OS.is_debug_build(): return
	var building_name: String = ""
	if villager.workplace_ref:
		building_name = villager.workplace_ref.data.get("name", villager.workplace_ref.type)
	print("[⚙️ %s] %s | %s | inv:%s | bld:%s | supply:%s" % [
		building_name,
		villager.villager_name,
		msg,
		_inv_str(),
		_building_stored_str(),
		_supply_str()])

func _inv_str() -> String:
	if villager.inventory.is_empty(): return "vacío"
	var parts: Array = []
	for k in villager.inventory:
		if villager.inventory[k] > 0:
			parts.append("%s:%d" % [k, villager.inventory[k]])
	return "[%s]" % ", ".join(parts)

func _building_stored_str() -> String:
	if villager.workplace_ref == null: return "sin-edificio"
	var relevant: Array = []
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		relevant.append("%s:%d" % [t, villager.workplace_ref.stored.get(t, 0)])
	var out_type: String = _output.get("type", "")
	if out_type != "":
		relevant.append("→%s:%d" % [out_type, villager.workplace_ref.stored.get(out_type, 0)])
	return "[%s]" % ", ".join(relevant)

func _supply_str() -> String:
	if _supply.is_empty(): return "sin-supply"
	var parts: Array = []
	for t in _supply:
		var current: int = villager.workplace_ref.stored.get(t, 0) if villager.workplace_ref else 0
		parts.append("%s:%d/%d" % [t, current, _supply[t]])
	return "[%s]" % ", ".join(parts)