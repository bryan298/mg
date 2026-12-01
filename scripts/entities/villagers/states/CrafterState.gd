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

## Tope de producción: con esto en la aldea el taller deja de traer insumos y espera.
## Sin tope, la carbonera convertía hasta 1500 maderas en 500 carbones y el aserradero
## llenaba 800 tablas aunque nadie las usara: la madera se acababa sola. La comida
## (pan, carne ahumada) no tiene tope: siempre sirve.
const STOCK_TARGET: Dictionary = {
	"charcoal": 60, "planks": 80, "salt": 60, "iron_ingot": 40, "gold_ingot": 20,
	"tools": 30, "leather": 30, "flour": 40, "herbs": 30,
}
var _paused_for_stock: bool = false
var _craft_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_timer: float = 0.0
var _target_source = null # Edificio origen del input actual
var _target_dest = null # Edificio destino para el output
var _current_input_idx: int = 0 # Índice del input que está fetcheando
var _alert_sent: bool = false

# ── Event-driven: espera por señal en vez de polling ─────────────────────
# Cuando no hay inputs disponibles, el crafter se suscribe a resources_changed
# y duerme hasta que alguien deposite recursos. CERO CPU desperdiciado.
var _starving_for: String = ""       # recurso que falta ("" = no esperando)
var _signal_connected: bool = false  # evitar doble conexión

# ── Reservación de recursos ──────────────────────────────────────────────
var _reserved_source = null
var _reserved_type: String = ""
var _reserved_amount: int = 0

# ── Caché de fuentes (evita iterar todos los edificios cada tick) ─────────
var _source_cache: Dictionary = {} # inp_type → [building, ...]
var _dest_cache: Array = [] # [building, ...]
var _cache_built: bool = false
var _cache_last_frame: int = -999 # FIX NEW-1: para invalidar caché periódicamente

# ── Caché de supply status ────────────────────────────────────────────────
var _cached_supply_ok: bool = false
var _supply_cache_frame: int = -999

const WALK_TIMEOUT: float = 40.0
const LOG_TAG: String = "[⚙️ Crafter]"
const SUPPLY_CACHE_INTERVAL: int = 30 # frames entre recálculos de supply
const CACHE_REBUILD_INTERVAL: int = 300 # FIX NEW-1: ~5s a 60fps — invalida caché de edificios

# ── Receta cacheada (leída del building data una vez) ────────────────────
var _recipe: Dictionary = {}
var _inputs: Array = []
var _output: Dictionary = {}
var _craft_time: float = 10.0
var _deliver_threshold: int = 4
var _skill: String = ""
var _supply: Dictionary = {}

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

# ════════════════════════════════════════════════════════════════════════════
# ── Ciclo de vida ────────────────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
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
	_log_critical("ENTER — receta cargada | inputs:%s | output:%s | craft_time:%.1fs | threshold:%d | supply:%s" % [
		_inputs_str(), _output.get("type", "ninguno"), _craft_time, _deliver_threshold, str(_supply)])

	# Reanudación inteligente
	if _has_any_input_in_inv():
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
		# FIX AUD-8: solo ir a PICKUP_OUTPUT si hay destino disponible
		elif _output_threshold_reached() and _find_destination() != null:
			phase = Phase.PICKUP_OUTPUT
			if villager.workplace_ref:
				villager._target_pos = villager.workplace_ref.position
			_log("Output acumulado → recogiendo para entregar")
		elif _building_has_all_inputs():
			# FIX AUD-1: usar _enter_crafting() para consumir inputs (antes era gratis)
			_enter_crafting()
		else:
			phase = Phase.SEARCH
			_log("Iniciando: buscando materias primas")

	_log_critical("ENTER → fase inicial: %s" % get_state_name())

## Insumos que se consumieron al empezar el crafteo en curso. Si el artesano es
## interrumpido (sed, hambre, lobo, agenda) se devuelven al edificio en exit():
## antes se perdían y al volver los consumía de nuevo.
var _consumed: Dictionary = {}

func exit() -> void:
	_log_critical("EXIT — fase:%s | inv:%s | bld:%s" % [get_state_name(), _inv_str(), _building_stored_str()])
	if phase == Phase.CRAFTING and not _consumed.is_empty():
		var b = villager.workplace_ref
		if b != null and b.active:
			for t in _consumed:
				b.stored[t] = b.stored.get(t, 0) + int(_consumed[t])
			_log_critical("↩️ crafteo interrumpido — devolvió insumos %s" % str(_consumed))
		_consumed = {}
	_unreserve_supply()
	_disconnect_resource_signal()
	_target_source = null
	_target_dest = null

func physics_update(delta: float) -> VillagerState:
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		_log_critical("⛔ Workplace nulo o inactivo → IdleState")
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)

	if _recipe.is_empty():
		_load_recipe()
		if _recipe.is_empty():
			_log_critical("⛔ Sin receta en BuildingData — abortando → IdleState")
			villager.job = "idle"
			return IdleState.new(villager)

	# FIX NEW-1: Invalidar caché de edificios periódicamente
	var cur_frame: int = Engine.get_physics_frames()
	if not _cache_built or (cur_frame - _cache_last_frame) >= CACHE_REBUILD_INTERVAL:
		_rebuild_source_cache()
		_cache_built = true
		_cache_last_frame = cur_frame
		if phase != Phase.IDLE:
			_log("🔄 Caché de fuentes/destinos reconstruida (frame %d)" % cur_frame)

	# ── Supervivencia urgente ──────────────────────────────────────────────
	if phase != Phase.CRAFTING:
		if villager.needs.thirst < Villager3D.THIRST_URGENT:
			_return_inventory_to_building()
			var water_pos: Vector3 = villager._find_water_pos()
			if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
				water_pos = villager.home_ref.position
			villager._target_pos = water_pos
			_log_critical("🚰 SED URGENTE (%.0f) → interrumpiendo → WaterState" % villager.needs.thirst)
			return WaterState.new(villager)
		if villager.needs.hunger < Villager3D.HUNGER_CRITICAL and villager._eat_cooldown <= 0.0:
			var eat_st = villager._try_eat()
			if eat_st != null:
				_return_inventory_to_building()
				_log_critical("🍖 HAMBRE URGENTE (%.0f) → interrumpiendo → EatState" % villager.needs.hunger)
				return eat_st

	# Actualizar supply_status del edificio (throttled)
	if cur_frame % SUPPLY_CACHE_INTERVAL == 0:
		_update_supply_status()

	match phase:
		Phase.SEARCH: return _phase_search()
		Phase.WALK_TO_SOURCE: return _phase_walk_to_source(delta)
		Phase.PICKUP_INPUT: return _phase_pickup_input()
		Phase.WALK_TO_BUILDING: return _phase_walk_to_building(delta)
		Phase.DEPOSIT_INPUT: return _phase_deposit_input()
		Phase.CRAFTING: return _phase_craft(delta)
		Phase.PICKUP_OUTPUT: return _phase_pickup_output(delta)
		Phase.WALK_TO_DEST: return _phase_walk_to_dest(delta)
		Phase.DELIVER_OUTPUT: return _phase_deliver_output()
		Phase.IDLE: return _phase_idle(delta)
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 1: Decidir qué hacer ────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_search() -> VillagerState:
	# Atender necesidades antes de ir a buscar materias primas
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

	# Re-evaluar receta si tiene multi-receta y no hay trabajo en curso
	var data: Dictionary = villager.workplace_ref.data if villager.workplace_ref else {}
	if data.has("recipes") and not _has_any_input_in_inv() and _building_input_empty():
		var old_out: String = _output.get("type", "")
		_load_recipe()
		_rebuild_source_cache()
		_cache_last_frame = Engine.get_physics_frames()
		var new_out: String = _output.get("type", "")
		if old_out != new_out:
			_log_critical("🔀 RECETA CAMBIADA: %s → %s" % [old_out, new_out])

	# ── PRIORIDAD 1: entregar output acumulado ────────────────────────────
	# FIX AUD-8: verificar destino antes de comprometerse a PICKUP_OUTPUT
	if _output_threshold_reached():
		if _find_destination() != null:
			_log_critical("📦 PRIORIDAD 1 — output threshold (%d≥%d) + destino → PICKUP_OUTPUT" % [
				_total_output_count(), _deliver_threshold])
			phase = Phase.PICKUP_OUTPUT
			if villager.workplace_ref:
				villager._target_pos = villager.workplace_ref.position
			return null
		else:
			_log_critical("📦 PRIORIDAD 1 — threshold alcanzado (%d≥%d) pero SIN destino → continúa" % [
				_total_output_count(), _deliver_threshold])

	# ── Tope: si la aldea ya tiene de sobra, no traer más insumos ──────────
	if _village_has_enough():
		if not _paused_for_stock:
			_log_critical("⏸ Hay de sobra de %s (%d ≥ %d) → en pausa" % [
				_output.get("type", ""), _village_stock(), STOCK_TARGET.get(_output.get("type", ""), 0)])
		_paused_for_stock = true
		if villager.workplace_ref:
			villager.workplace_ref.data["supply_status"] = "paused"
			villager._target_pos = villager.workplace_ref.position
		phase = Phase.IDLE
		return null
	_paused_for_stock = false

	# ── PRIORIDAD 2: reabastecer si stored < supply ───────────────────────
	var supply_idx: int = _first_undersupplied_input_idx()
	if supply_idx >= 0:
		_current_input_idx = supply_idx
		var inp: Dictionary = _inputs[supply_idx]
		var inp_type: String = inp.get("type", "")
		var supply_target: int = _supply.get(inp_type, inp.get("amount", 1))
		var current: int = villager.workplace_ref.stored.get(inp_type, 0)
		var deficit: int = supply_target - current

		_log_critical("🔍 PRIORIDAD 2 — supply bajo: %s tiene %d/%d (déficit:%d)" % [
			inp_type, current, supply_target, deficit])

		_target_source = _find_source_for(inp)
		if _target_source != null:
			var available_now: int = _target_source.get_available(inp_type)
			var to_reserve: int = mini(deficit, mini(available_now, villager.max_carry))
			if to_reserve <= 0:
				_log_critical("⚠️ Fuente encontrada (%s) pero get_available=%d → descartando" % [
					_target_source.type, available_now])
				_target_source = null
			else:
				_reserve_supply(_target_source, inp_type, to_reserve)
				villager._target_pos = _target_source.position
				phase = Phase.WALK_TO_SOURCE
				_walk_timer = 0.0
				_alert_sent = false
				_log_critical("✅ WALK_TO_SOURCE — fuente:%s dist:%.0fm reservó:%d×%s" % [
					_target_source.type,
					villager.workplace_ref.position.distance_to(_target_source.position),
					to_reserve, inp_type])
				return null

		# Sin fuente válida — ¿podemos craftear igual?
		# FIX NEW-2: unificado en un solo punto de decisión para evitar doble _consume_inputs
		if _building_has_all_inputs():
			_log_critical("⚙️ Sin fuente para %s pero edificio tiene inputs suficientes → CRAFTING" % inp_type)
			_enter_crafting()
		else:
			if not _alert_sent:
				notify("⚙️ %s — sin %s disponible" % [villager.villager_name, inp_type], "warning")
				_alert_sent = true
			_log_critical("💤 Sin %s en ninguna fuente → IDLE (esperando signal)" % inp_type)
			_return_inventory_to_building()
			_enter_idle_waiting(inp_type)
		return null

	# ── PRIORIDAD 3: craftear si supply OK y hay inputs para un ciclo ─────
	if _building_has_all_inputs():
		_log_critical("⚙️ PRIORIDAD 3 — supply completo, edificio listo → CRAFTING")
		_enter_crafting()
		return null

	# Sin supply pendiente y sin inputs
	var missing: String = _inputs[0].get("type", "?") if not _inputs.is_empty() else "?"
	_log_critical("💤 Sin inputs ni supply pendiente → IDLE (esperando signal)")
	_return_inventory_to_building()
	_enter_idle_waiting(missing)
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 2: Caminar a la fuente ──────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_walk_to_source(delta: float) -> VillagerState:
	if _target_source == null or not _target_source.active:
		_log_critical("⚠️ WALK_TO_SOURCE — fuente inválida/inactiva → SEARCH")
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	var inp_type: String = _current_input().get("type", "")
	# FIX AUD-7: usar stored en vez de get_available — nuestra propia reserva hacía
	# que get_available retorne 0, causando spin loop (SEARCH → reserve → walk → abort → repeat)
	if inp_type != "" and _target_source.stored.get(inp_type, 0) <= 0:
		_log_critical("⚠️ WALK_TO_SOURCE — fuente %s se quedó sin %s mid-camino → SEARCH" % [
			_target_source.type, inp_type])
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func():
			var itype: String = _current_input().get("type", "?")
			_log_critical("🏠 Llegó a fuente %s → PICKUP_INPUT (%s)" % [_target_source.type, itype])
			phase = Phase.PICKUP_INPUT,
		func():
			_log_critical("⏰ TIMEOUT caminando a fuente → SEARCH")
			_unreserve_supply()
			phase = Phase.SEARCH)
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 3: Recoger materia prima ───────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_pickup_input() -> VillagerState:
	villager.velocity = Vector3.ZERO

	if _target_source == null or not _target_source.active:
		_log_critical("⚠️ PICKUP_INPUT — fuente nula/inactiva → SEARCH")
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	if _current_input_idx >= _inputs.size():
		_log_critical("⚠️ PICKUP_INPUT — idx %d fuera de rango (%d inputs) → SEARCH" % [
			_current_input_idx, _inputs.size()])
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	var inp: Dictionary = _current_input()
	var inp_type: String = inp.get("type", "")
	if inp_type == "":
		_log_critical("⚠️ PICKUP_INPUT — tipo de input vacío → SEARCH")
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	var supply_target: int = _supply.get(inp_type, inp.get("amount", 1))
	var current_stored: int = villager.workplace_ref.stored.get(inp_type, 0)
	var deficit: int = maxi(supply_target - current_stored, 0)

	if deficit <= 0:
		_log_critical("ℹ️ PICKUP_INPUT — déficit de %s ya cubierto por otro worker → SEARCH" % inp_type)
		_unreserve_supply()
		phase = Phase.SEARCH
		return null

	# FIX AUD-2: liberar reserva ANTES, luego usar get_available para respetar reservas ajenas
	_unreserve_supply()
	var available: int = _target_source.get_available(inp_type)
	var taken: int = mini(mini(deficit, available), villager.max_carry)

	if taken > 0:
		_target_source.stored[inp_type] = maxi(_target_source.stored.get(inp_type, 0) - taken, 0)
		villager.inventory[inp_type] = villager.inventory.get(inp_type, 0) + taken
		var gm = villager._gm
		if gm: gm.recalc_resources()
		_log_critical("✔ PICKUP — tomó %d×%s de %s (disponible era:%d déficit:%d) inv:%s" % [
			taken, inp_type, _target_source.type, available, deficit, _inv_str()])
	else:
		_log_critical("✘ PICKUP — sin %s disponible en %s (available=%d)" % [
			inp_type, _target_source.type, available])

	if villager.inventory.get(inp_type, 0) > 0:
		phase = Phase.WALK_TO_BUILDING
		_walk_timer = 0.0
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("→ WALK_TO_BUILDING con %s" % _inv_str())
	else:
		_log_critical("⚠️ PICKUP — inventario vacío tras pickup → SEARCH")
		phase = Phase.SEARCH
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 4: Volver al edificio ──────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_walk_to_building(delta: float) -> VillagerState:
	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func():
			_log_critical("🏭 Llegó al edificio → DEPOSIT_INPUT | lleva: %s" % _inv_str())
			phase = Phase.DEPOSIT_INPUT,
		func():
			_log_critical("⏰ TIMEOUT volviendo al edificio → DEPOSIT_INPUT igual")
			phase = Phase.DEPOSIT_INPUT)
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 5: Depositar en el edificio ────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_deposit_input() -> VillagerState:
	villager.velocity = Vector3.ZERO

	var building = villager.workplace_ref
	if building == null:
		_log_critical("⚠️ DEPOSIT_INPUT — workplace nulo → SEARCH")
		phase = Phase.SEARCH
		return null

	var deposited_parts: Array = []
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var carried: int = villager.inventory.get(t, 0)
		if carried > 0:
			building.stored[t] = building.stored.get(t, 0) + carried
			villager.inventory.erase(t)
			deposited_parts.append("%d×%s" % [carried, t])

	var gm = villager._gm
	if gm: gm.recalc_resources()

	if deposited_parts.is_empty():
		_log_critical("ℹ️ DEPOSIT_INPUT — nada que depositar (inventario ya vacío)")
	else:
		_log_critical("✅ DEPOSIT_INPUT — depositó: %s | edificio ahora: %s" % [
			", ".join(deposited_parts), _building_stored_str()])

	phase = Phase.SEARCH
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 6: Craftear ────────────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_craft(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_craft_timer += delta

	var effective_time: float = _craft_time / get_efficiency()

	# Log de progreso cada 5 segundos
	if OS.is_debug_build() and int(_craft_timer) % 5 == 0 and fmod(_craft_timer, 1.0) < delta + 0.01:
		_log("⏱ Crafteando... %.0f/%.0fs (eficiencia:%.2f)" % [_craft_timer, effective_time, get_efficiency()])

	if _craft_timer < effective_time:
		return null

	# ── Producción ──────────────────────────────────────────────────────
	_consumed = {}
	var out_type: String = _output.get("type", "")
	var out_amount: int = _output.get("amount", 1)
	var building = villager.workplace_ref

	if building and out_type != "":
		var storage_cap: int = building.data.get("storage", {}).get(out_type, 9999)
		var before: int = building.stored.get(out_type, 0)
		var new_total: int = mini(before + out_amount, storage_cap)
		building.stored[out_type] = new_total

		var actually_produced: int = new_total - before
		var bonus: Dictionary = building.data.get("bonus_output", {})
		for extra in bonus:
			if randf() < float(bonus[extra]):
				var cap_extra: int = building.data.get("storage", {}).get(extra, 9999)
				var had: int = building.stored.get(extra, 0)
				if had < cap_extra:
					building.stored[extra] = had + 1
					notify("✨ %s encontró un cristal de %s en %s" % [villager.villager_name, extra.replace("_", " "), building.data.get("name", building.type)], "success")
		if actually_produced > 0:
			villager.gain_skill_xp(_skill, 1.0)
			var gm = villager._gm
			if gm: gm.recalc_resources()
			notify("⚙️ %s produjo +%d %s" % [villager.villager_name, actually_produced, out_type], "success")
			_log_critical("✅ CRAFT COMPLETADO — produjo +%d×%s | edificio tiene %d | tiempo:%.1fs" % [
				actually_produced, out_type, building.stored.get(out_type, 0), _craft_timer])
		else:
			notify("⚙️ %s: almacén de %s lleno" % [villager.villager_name, out_type], "warning")
			_log_critical("⚠️ CRAFT COMPLETADO pero almacén LLENO de %s (cap:%d)" % [out_type, storage_cap])
	else:
		_log_critical("⚠️ CRAFT COMPLETADO — building nulo o sin out_type definido")

	# Decidir siguiente fase
	# FIX AUD-8: solo ir a PICKUP_OUTPUT si hay destino
	if _output_threshold_reached() and _find_destination() != null:
		_log_critical("📦 Threshold alcanzado (%d≥%d) + destino → PICKUP_OUTPUT" % [
			_total_output_count(), _deliver_threshold])
		phase = Phase.PICKUP_OUTPUT
	elif _output_at_storage_cap():
		# FIX BUG-E: no seguir crafteando si el output ya está al cap
		_log_critical("🚧 Output al cap de storage — IDLE hasta que haya destino")
		phase = Phase.IDLE
		_idle_timer = 0.0
	elif _building_has_all_inputs():
		# FIX NEW-2: consumir solo aquí para el siguiente ciclo
		_log_critical("🔄 Stock local suficiente → otro ciclo de CRAFTING")
		_consume_inputs()
		_craft_timer = 0.0
	else:
		_log_critical("🔍 Stock local insuficiente tras craft → SEARCH (supply o resupply)")
		_alert_sent = false
		phase = Phase.SEARCH
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 7: Recoger output del edificio ────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_pickup_output(delta: float) -> VillagerState:
	var building = villager.workplace_ref
	var out_type: String = _output.get("type", "")
	if building == null or out_type == "":
		_log_critical("⚠️ PICKUP_OUTPUT — building nulo o sin out_type → SEARCH")
		phase = Phase.SEARCH
		return null

	if not villager._arrived():
		villager._target_pos = building.position
		villager._move_toward_target(delta, villager.BASE_SPEED)
		return null
	villager.velocity = Vector3.ZERO

	var available: int = building.stored.get(out_type, 0)
	if available > 0:
		var to_take: int = mini(available, villager.max_carry)
		building.stored[out_type] = available - to_take
		villager.inventory[out_type] = villager.inventory.get(out_type, 0) + to_take
		_log_critical("📦 PICKUP_OUTPUT — tomó %d×%s del edificio (disponible era:%d)" % [
			to_take, out_type, available])
	else:
		_log_critical("⚠️ PICKUP_OUTPUT — edificio sin %s disponible (available=0)" % out_type)

	_target_dest = _find_destination()
	if _target_dest:
		villager._target_pos = _target_dest.position
		phase = Phase.WALK_TO_DEST
		_walk_timer = 0.0
		_log_critical("🚶 WALK_TO_DEST → %s en (%.0f,%.0f,%.0f)" % [
			_target_dest.type,
			_target_dest.position.x, _target_dest.position.y, _target_dest.position.z])
	else:
		# Sin destino: devolver al edificio y esperar
		var returned: int = villager.inventory.get(out_type, 0)
		if returned > 0:
			building.stored[out_type] = building.stored.get(out_type, 0) + returned
			villager.inventory.erase(out_type)
		_log_critical("⚠️ PICKUP_OUTPUT — sin destino para %s → devuelto (%d) → IDLE" % [
			out_type, returned])
		villager._target_pos = building.position
		phase = Phase.IDLE
		_idle_timer = 0.0
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 8: Caminar al destino ──────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _phase_walk_to_dest(delta: float) -> VillagerState:
	if _target_dest == null or not _target_dest.active:
		_log_critical("⚠️ WALK_TO_DEST — destino inválido/inactivo, buscando alternativa")
		_target_dest = _find_destination()
		if _target_dest == null:
			_log_critical("⚠️ WALK_TO_DEST — sin alternativa → SEARCH")
			phase = Phase.SEARCH
			return null
		_log_critical("🔄 WALK_TO_DEST — nuevo destino: %s" % _target_dest.type)
		villager._target_pos = _target_dest.position

	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func():
			_log_critical("🏠 Llegó a destino %s → DELIVER_OUTPUT | lleva:%s" % [
				_target_dest.type, _inv_str()])
			phase = Phase.DELIVER_OUTPUT,
		func():
			_log_critical("⏰ TIMEOUT caminando a destino → DELIVER_OUTPUT igual")
			phase = Phase.DELIVER_OUTPUT)
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 9: Depositar output ─────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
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
			_log_critical("🏆 DELIVER — entregó %d×%s en %s (total destino:%d cap:%d)" % [
				amount, out_type, _target_dest.type,
				_target_dest.stored.get(out_type, 0), cap])
		else:
			_log_critical("⚠️ DELIVER — %s LLENO para %s (cap:%d current:%d) → no depositó" % [
				_target_dest.type, out_type, cap, current])
	elif carried > 0:
		# Destino inválido — devolver al edificio
		var building = villager.workplace_ref
		if building:
			building.stored[out_type] = building.stored.get(out_type, 0) + carried
			villager.inventory.erase(out_type)
		_log_critical("⚠️ DELIVER — destino inválido, devolvió %d×%s al edificio" % [carried, out_type])

	# FIX B8: si sobran items, buscar otro destino
	var remaining: int = villager.inventory.get(out_type, 0)
	if remaining > 0:
		_target_dest = _find_destination()
		if _target_dest != null:
			villager._target_pos = _target_dest.position
			phase = Phase.WALK_TO_DEST
			_walk_timer = 0.0
			_log_critical("📦 DELIVER — quedan %d×%s → WALK_TO_DEST a %s" % [
				remaining, out_type, _target_dest.type])
			return null
		else:
			var building = villager.workplace_ref
			if building:
				building.stored[out_type] = building.stored.get(out_type, 0) + remaining
				villager.inventory.erase(out_type)
				var gm = villager._gm
				if gm: gm.recalc_resources()
			_log_critical("⚠️ DELIVER — sin más destinos para %d×%s → devuelto al edificio" % [
				remaining, out_type])

	_target_dest = null
	_alert_sent = false
	_log_critical("✅ DELIVER completo → SEARCH")
	phase = Phase.SEARCH
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── FASE 10: Espera event-driven ────────────────────────────────────────
# El crafter está suscrito a resources_changed. No hace polling.
# Solo revisa cuando: (a) la señal lo despierta, o (b) cada 2s como safety net.
# ════════════════════════════════════════════════════════════════════════════
func _phase_idle(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	if villager._arrived():
		villager.velocity = Vector3.ZERO

	# Chequeo throttled cada ~2s (safety net, no polling agresivo)
	if Engine.get_physics_frames() % 120 != 0:
		return null

	# ¿Apareció destino para output acumulado?
	var out_type: String = _output.get("type", "")
	if out_type != "" and villager.workplace_ref != null:
		var out_in_building: int = villager.workplace_ref.stored.get(out_type, 0)
		if out_in_building > 0:
			var dest = _find_destination()
			if dest != null:
				_log_critical("💡 IDLE → apareció destino para %s → PICKUP_OUTPUT" % out_type)
				_disconnect_resource_signal()
				phase = Phase.PICKUP_OUTPUT
				villager._target_pos = villager.workplace_ref.position
				return null

		# En pausa por tope: cuando la aldea gasta y baja del tope, vuelve a trabajar
		if _paused_for_stock:
			if not _village_has_enough():
				_paused_for_stock = false
				_disconnect_resource_signal()
				phase = Phase.SEARCH
			return null

		# Si hay inputs y output no al cap, craftear
		if _building_has_all_inputs() and not _output_at_storage_cap():
			_log_critical("💡 IDLE → hay inputs disponibles → CRAFTING")
			_disconnect_resource_signal()
			_enter_crafting()
			return null

	# ¿Apareció el recurso que faltaba? (despertado por señal)
	if _starving_for != "":
		var source = _find_source_for_type(_starving_for)
		if source != null:
			_log_critical("💡 IDLE → %s disponible en %s → SEARCH" % [_starving_for, source.type])
			_starving_for = ""
			_alert_sent = false
			_disconnect_resource_signal()
			phase = Phase.SEARCH
			return null

	return null

# ════════════════════════════════════════════════════════════════════════════
# ── Helper: entrar a CRAFTING de forma centralizada ─────────────────────
# FIX NEW-2: punto único de entrada a CRAFTING para evitar doble _consume_inputs
# ════════════════════════════════════════════════════════════════════════════
func _enter_crafting() -> void:
	_consume_inputs()
	phase = Phase.CRAFTING
	_craft_timer = 0.0
	if villager.workplace_ref:
		villager._target_pos = villager.workplace_ref.position
	_log_critical("⚙️ → CRAFTING iniciado | consumió inputs | edificio: %s" % _building_stored_str())

# ════════════════════════════════════════════════════════════════════════════
# ── Helper: entrar en IDLE esperando recurso (event-driven) ─────────────
# ════════════════════════════════════════════════════════════════════════════
func _enter_idle_waiting(missing_resource: String) -> void:
	_starving_for = missing_resource
	phase = Phase.IDLE
	_idle_timer = 0.0
	# Posicionar cerca del edificio
	if villager.workplace_ref:
		var angle: float = randf() * TAU
		var wander_pos: Vector3 = villager.workplace_ref.position + \
			Vector3(cos(angle), 0, sin(angle)) * randf_range(3, 8)
		if villager._world:
			wander_pos.y = villager._world.get_height(wander_pos.x, wander_pos.z)
		villager._target_pos = wander_pos
	# Suscribirse a la señal de recursos
	_connect_resource_signal()

func _connect_resource_signal() -> void:
	if _signal_connected: return
	var gm = villager._gm
	if gm and gm.has_signal("resources_changed"):
		if not gm.resources_changed.is_connected(_on_resources_changed):
			gm.resources_changed.connect(_on_resources_changed)
			_signal_connected = true
			_log("📡 Suscrito a resources_changed (esperando %s)" % _starving_for)

func _disconnect_resource_signal() -> void:
	if not _signal_connected: return
	var gm = villager._gm
	if gm and gm.has_signal("resources_changed"):
		if gm.resources_changed.is_connected(_on_resources_changed):
			gm.resources_changed.disconnect(_on_resources_changed)
	_signal_connected = false
	_starving_for = ""

func _on_resources_changed(_resources: Dictionary) -> void:
	# La señal disparó — no hacemos nada aquí.
	# _phase_idle() revisará en su próximo tick (~2s) si el recurso apareció.
	# Esto evita problemas de reentrada con señales.
	pass

# Helper auxiliar: buscar fuente por tipo string (sin necesitar el dict de input)
func _find_source_for_type(res_type: String) -> Variant:
	for inp: Dictionary in _inputs:
		if inp.get("type", "") == res_type:
			return _find_source_for(inp)
	return null

# ════════════════════════════════════════════════════════════════════════════
# ── Helpers: receta ─────────────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _load_recipe() -> void:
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
			_output = {
				"type": out_type,
				"amount": out_amount,
				"destinations": data.get("output_destinations", _default_destinations_for(out_type)),
			}
		else:
			_output = {}

	_craft_time = active_craft_time
	# FIX NEW-4: guard contra deliver_threshold = 0
	_deliver_threshold = maxi(int(data.get("deliver_threshold", 4)), 1)
	_skill = data.get("skill", data.get("job_type", "crafter"))

	_supply = data.get("supply", {}).duplicate()
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		if not _supply.has(t):
			_supply[t] = inp.get("amount", 1) * 2

	_recipe = data

func _pick_best_recipe(recipes: Array) -> Dictionary:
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
	if res_type == "fish":
		return ["granary", "camp", "fisher_hut"]
	if res_type in ["raw_meat", "smoked_meat", "bread", "stew",
					"berries", "apple", "vegetable", "fish", "wheat_grain"]:
		return ["granary", "camp"]
	if res_type == "flour":
		return ["granary", "camp", "mill"]
	if res_type == "hide":
		return ["storehouse", "camp", "hunter_hut"]
	return ["storehouse", "camp", "charcoal_kiln"]

func _default_destinations_for(res_type: String) -> Array:
	if res_type in ["raw_meat", "smoked_meat", "bread", "stew",
					"berries", "apple", "vegetable", "fish", "flour"]:
		return ["granary", "camp"]
	return ["storehouse"]

# ════════════════════════════════════════════════════════════════════════════
# ── Helpers: estado del edificio ────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _building_has_all_inputs() -> bool:
	if villager.workplace_ref == null: return false
	var s: Dictionary = villager.workplace_ref.stored
	for inp: Dictionary in _inputs:
		if s.get(inp.get("type", ""), 0) < inp.get("amount", 1):
			return false
	return true

func _building_input_empty() -> bool:
	if villager.workplace_ref == null: return true
	var s: Dictionary = villager.workplace_ref.stored
	for inp: Dictionary in _inputs:
		if s.get(inp.get("type", ""), 0) > 0:
			return false
	return true

func _first_undersupplied_input_idx() -> int:
	if villager.workplace_ref == null: return -1
	var s: Dictionary = villager.workplace_ref.stored
	for i in range(_inputs.size()):
		var inp: Dictionary = _inputs[i]
		var t: String = inp.get("type", "")
		var supply_target: int = _supply.get(t, inp.get("amount", 1))
		if s.get(t, 0) < supply_target:
			return i
	return -1

# FIX NEW-4: helper para contar output total (edificio + inventario)
func _total_output_count() -> int:
	if villager.workplace_ref == null: return 0
	var out_type: String = _output.get("type", "")
	if out_type == "": return 0
	return villager.workplace_ref.stored.get(out_type, 0) + villager.inventory.get(out_type, 0)

func _output_threshold_reached() -> bool:
	# FIX NEW-4: guard contra deliver_threshold = 0 o tipo vacío
	var out_type: String = _output.get("type", "")
	if out_type == "" or _deliver_threshold <= 0: return false
	return _total_output_count() >= _deliver_threshold

func _village_stock() -> int:
	var gm = villager._gm
	if gm == null or not "resources" in gm: return 0
	return int(gm.resources.get(_output.get("type", ""), 0))

func _village_has_enough() -> bool:
	var target: int = int(STOCK_TARGET.get(_output.get("type", ""), -1))
	if target < 0: return false
	return _village_stock() >= target

func _output_at_storage_cap() -> bool:
	## FIX BUG-E: verifica si el almacén de output está lleno
	if villager.workplace_ref == null: return false
	var out_type: String = _output.get("type", "")
	if out_type == "": return false
	var cap: int = villager.workplace_ref.data.get("storage", {}).get(out_type, 9999)
	return villager.workplace_ref.stored.get(out_type, 0) >= cap

func _has_any_input_in_inv() -> bool:
	for inp: Dictionary in _inputs:
		if villager.inventory.get(inp.get("type", ""), 0) > 0:
			return true
	return false

func _return_inventory_to_building() -> void:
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
		var gm = villager._gm
		if gm: gm.recalc_resources()
		_log_critical("📦 _return_inventory_to_building — devolvió: %s" % ", ".join(returned))

func _reserve_supply(source, res_type: String, amount: int) -> void:
	_unreserve_supply()
	if source == null or amount <= 0: return
	_reserved_source = source
	_reserved_type = res_type
	_reserved_amount = amount
	source.reserved_supply[res_type] = source.reserved_supply.get(res_type, 0) + amount
	_log("🔒 Reservó %d×%s en %s" % [amount, res_type, source.type])

func _unreserve_supply() -> void:
	if _reserved_source != null and _reserved_type != "" and _reserved_amount > 0:
		# FIX AUD-6: solo modificar reserved_supply si el edificio sigue activo
		if _reserved_source.active:
			var current: int = _reserved_source.reserved_supply.get(_reserved_type, 0)
			_reserved_source.reserved_supply[_reserved_type] = maxi(current - _reserved_amount, 0)
			_log("🔓 Liberó reserva %d×%s en %s" % [_reserved_amount, _reserved_type, _reserved_source.type])
	_reserved_source = null
	_reserved_type = ""
	_reserved_amount = 0

func _consume_inputs() -> void:
	var building = villager.workplace_ref
	if building == null: return
	_consumed = {}
	var log_parts: Array = []
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var a: int = inp.get("amount", 1)
		var before: int = building.stored.get(t, 0)
		building.stored[t] = maxi(before - a, 0)
		_consumed[t] = _consumed.get(t, 0) + (before - building.stored[t])
		log_parts.append("%d×%s (era:%d)" % [a, t, before])
	_log_critical("🔥 _consume_inputs — consumió: %s" % ", ".join(log_parts))

func _update_supply_status() -> void:
	var building = villager.workplace_ref
	if building == null: return
	if _paused_for_stock:
		building.data["supply_status"] = "paused"
		return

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
	_cached_supply_ok = all_full
	_supply_cache_frame = Engine.get_physics_frames()

# ── Bounds check centralizado ─────────────────────────────────────────────
func _current_input() -> Dictionary:
	if _current_input_idx < 0 or _current_input_idx >= _inputs.size():
		return {}
	return _inputs[_current_input_idx]

# ════════════════════════════════════════════════════════════════════════════
# ── FIX NEW-1: Caché de edificios — reconstruir periódicamente ──────────
# ════════════════════════════════════════════════════════════════════════════
func _rebuild_source_cache() -> void:
	_source_cache.clear()
	_dest_cache.clear()
	var bm = get_bm()
	if not bm: return

	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		if t == "": continue
		_source_cache[t] = []
		var srcs: Array = inp.get("sources", _default_sources_for(t))
		for b in bm.placed_buildings:
			if b.active and b.type in srcs and b != villager.workplace_ref:
				_source_cache[t].append(b)

	var out_type: String = _output.get("type", "")
	var dests: Array = _output.get("destinations", _default_destinations_for(out_type))
	for b in bm.placed_buildings:
		if b.active and b.type in dests:
			_dest_cache.append(b)

	_log("🗺️ _rebuild_source_cache — fuentes:%s | destinos:%d" % [
		str(_source_cache.keys()), _dest_cache.size()])

# ════════════════════════════════════════════════════════════════════════════
# ── Helpers: buscar edificios ────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════
func _find_source_for(inp: Dictionary):
	var inp_type: String = inp.get("type", "")
	var ref_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position

	var candidates: Array
	if _source_cache.has(inp_type):
		candidates = _source_cache[inp_type]
	else:
		var bm = get_bm()
		if not bm: return null
		candidates = []
		var sources: Array = inp.get("sources", _default_sources_for(inp_type))
		for b in bm.placed_buildings:
			if b.active and b.type in sources and b != villager.workplace_ref:
				candidates.append(b)

	var best = null
	var best_dist: float = 999999.0
	var skipped: int = 0
	for b in candidates:
		if not b.active: continue
		if b.get_available(inp_type) <= 0:
			skipped += 1
			continue
		var d: float = ref_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d

	if best == null:
		# Solo loguear en SEARCH (primera detección), no en IDLE (safety-net repetitivo)
		if phase != Phase.IDLE:
			_log("🔍 _find_source_for(%s) — sin fuente (candidatos:%d saltados:%d)" % [
				inp_type, candidates.size(), skipped])
	return best

func _find_destination():
	var out_type: String = _output.get("type", "")
	var ref_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position

	var candidates: Array
	# FIX AUD-3: usar _cache_built en vez de is_empty() (caché vacía ≠ no construida)
	if _cache_built:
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
	var full_count: int = 0
	for b in candidates:
		if not b.active: continue
		var cap: int = b.data.get("storage", {}).get(out_type, 9999)
		if b.stored.get(out_type, 0) >= cap:
			full_count += 1
			continue
		var d: float = ref_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d

	if best == null:
		_log_critical("🔍 _find_destination(%s) — sin destino (candidatos:%d llenos:%d)" % [
			out_type, candidates.size(), full_count])
	return best

# ════════════════════════════════════════════════════════════════════════════
# ── Logger ──────────────────────────────────────────────────────────────
# ════════════════════════════════════════════════════════════════════════════

## Log normal — SILENCIADO para testing (descomentar return para reactivar)
func _log(_msg: String) -> void:
	return  # TESTING: silenciado — solo _log_critical activo
	#if not OS.is_debug_build(): return
	#var building_name: String = ""
	#if villager.workplace_ref:
	#	building_name = villager.workplace_ref.data.get("name", villager.workplace_ref.type)
	#print("[⚙️ %s] %s | %s | inv:%s | bld:%s | supply:%s" % [
	#	building_name,
	#	villager.villager_name,
	#	_msg,
	#	_inv_str(),
	#	_building_stored_str(),
	#	_supply_str()])

## Log crítico — eventos de transición de fase, errores, producciones, timeouts.
## Siempre muestra fase actual para facilitar seguimiento en pruebas.
func _log_critical(msg: String) -> void:
	if not OS.is_debug_build(): return
	var building_name: String = ""
	if villager.workplace_ref:
		building_name = villager.workplace_ref.data.get("name", villager.workplace_ref.type)
	print("[⚙️🔴 %s] [%s] %s | %s | inv:%s | bld:%s | supply:%s" % [
		building_name,
		get_state_name(),
		villager.villager_name,
		msg,
		_inv_str(),
		_building_stored_str(),
		_supply_str()])

# ── String helpers ────────────────────────────────────────────────────────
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

func _inputs_str() -> String:
	if _inputs.is_empty(): return "ninguno"
	var parts: Array = []
	for inp in _inputs:
		parts.append("%s×%d" % [inp.get("type", "?"), inp.get("amount", 0)])
	return ", ".join(parts)