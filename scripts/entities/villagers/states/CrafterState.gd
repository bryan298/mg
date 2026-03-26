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
	SEARCH,           # Decidir qué buscar
	WALK_TO_SOURCE,   # Ir al origen del input
	PICKUP_INPUT,     # Recoger materia prima
	WALK_TO_BUILDING, # Volver al edificio de producción
	DEPOSIT_INPUT,    # Depositar materia en el edificio
	CRAFTING,         # Timer de crafteo
	PICKUP_OUTPUT,    # Recoger producto terminado del edificio
	WALK_TO_DEST,     # Ir al destino de entrega
	DELIVER_OUTPUT,   # Depositar producto terminado
	IDLE,             # Espera falta de materia prima
}

var phase:           Phase   = Phase.SEARCH
var _craft_timer:    float   = 0.0
var _idle_timer:     float   = 0.0
var _walk_timer:     float   = 0.0
var _target_source           = null   # Edificio origen del input actual
var _target_dest             = null   # Edificio destino para el output
var _current_input_idx: int  = 0      # Índice del input que está fetcheando
var _alert_sent:     bool    = false

const WALK_TIMEOUT:  float = 40.0
const IDLE_TIMEOUT:  float = 15.0
const LOG_TAG:       String = "[⚙️ Crafter]"

# ── Receta cacheada (leída del building data una vez) ────────────────────
var _recipe: Dictionary = {}          # inputs, output, craft_time, etc.
var _inputs: Array = []               # shortcut a _recipe.inputs
var _output: Dictionary = {}          # shortcut a _recipe.output
var _craft_time: float = 10.0
var _deliver_threshold: int = 4
var _skill: String = ""
var _supply: Dictionary = {}          # supply targets per input type

func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true

func get_state_name() -> String:
	match phase:
		Phase.SEARCH:           return "CRAFTER_SEARCH"
		Phase.WALK_TO_SOURCE:   return "CRAFTER_RESUPPLY"
		Phase.PICKUP_INPUT:     return "CRAFTER_PICKUP"
		Phase.WALK_TO_BUILDING: return "CRAFTER_RETURN"
		Phase.DEPOSIT_INPUT:    return "CRAFTER_DEPOSIT"
		Phase.CRAFTING:         return "CRAFTER_WORKING"
		Phase.PICKUP_OUTPUT:    return "CRAFTER_LOAD"
		Phase.WALK_TO_DEST:     return "CRAFTER_DELIVER_WALK"
		Phase.DELIVER_OUTPUT:   return "CRAFTER_DELIVER"
		Phase.IDLE:             return "CRAFTER_IDLE"
	return "CRAFTER"

func get_state_enum() -> int:
	match phase:
		Phase.CRAFTING: return villager.State.CRAFT_WORKING
		Phase.IDLE:     return villager.State.IDLE
		_:              return villager.State.CRAFT_FETCHING

# ── Ciclo de vida ────────────────────────────────────────────────────────
func enter() -> void:
	_craft_timer        = 0.0
	_idle_timer         = 0.0
	_walk_timer         = 0.0
	_target_source      = null
	_target_dest        = null
	_current_input_idx  = 0
	_alert_sent         = false

	_load_recipe()

	# Reanudación inteligente
	var output_type: String = _output.get("type", "")
	if output_type != "" and villager.inventory.get(output_type, 0) > 0:
		_target_dest = _find_destination()
		if _target_dest:
			phase = Phase.WALK_TO_DEST
			villager._target_pos = _target_dest.position
			_log("Reanuda entrega de %s" % output_type)
		else:
			phase = Phase.SEARCH
	elif _has_any_input_in_inv():
		phase = Phase.WALK_TO_BUILDING
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Reanuda con materia prima en inventario")
	elif _output_threshold_reached():
		phase = Phase.PICKUP_OUTPUT
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Output acumulado → recogiendo para entregar")
	elif _building_has_all_inputs():
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Materia prima lista → crafteando")
	else:
		phase = Phase.SEARCH
		_log("Iniciando: buscando materias primas")

func exit() -> void:
	_target_source = null
	_target_dest   = null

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

	# Actualizar supply_status del edificio cada frame
	_update_supply_status()

	match phase:
		Phase.SEARCH:           return _phase_search()
		Phase.WALK_TO_SOURCE:   return _phase_walk_to_source(delta)
		Phase.PICKUP_INPUT:     return _phase_pickup_input()
		Phase.WALK_TO_BUILDING: return _phase_walk_to_building(delta)
		Phase.DEPOSIT_INPUT:    return _phase_deposit_input()
		Phase.CRAFTING:         return _phase_craft(delta)
		Phase.PICKUP_OUTPUT:    return _phase_pickup_output()
		Phase.WALK_TO_DEST:     return _phase_walk_to_dest(delta)
		Phase.DELIVER_OUTPUT:   return _phase_deliver_output()
		Phase.IDLE:             return _phase_idle(delta)
	return null

# ── FASE 1: Decidir qué hacer ───────────────────────────────────────────
func _phase_search() -> VillagerState:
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
			villager._target_pos = _target_source.position
			phase = Phase.WALK_TO_SOURCE
			_walk_timer  = 0.0
			_alert_sent  = false
			_log("Fuente encontrada: %s a %.0fm" % [
				_target_source.type,
				villager.workplace_ref.position.distance_to(_target_source.position)])
		else:
			# Sin fuente disponible — ¿puede craftear con lo que tiene?
			if _building_has_all_inputs():
				_consume_inputs()
				phase = Phase.CRAFTING
				_craft_timer = 0.0
				_log("Sin fuente pero hay inputs suficientes → crafteando")
			else:
				if not _alert_sent:
					notify("⚙️ %s — sin %s disponible" % [villager.villager_name, inp_type], "warning")
					_alert_sent = true
					_log("⚠️ Sin %s en ninguna fuente" % inp_type)
				phase = Phase.IDLE
				_idle_timer = 0.0
				if villager.workplace_ref:
					villager._target_pos = villager.workplace_ref.position
		return null

	# PRIORIDAD 3: craftear si supply está lleno y hay inputs para un ciclo
	if _building_has_all_inputs():
		_consume_inputs()
		phase = Phase.CRAFTING
		_craft_timer = 0.0
		if villager.workplace_ref:
			villager._target_pos = villager.workplace_ref.position
		_log("Supply completo, edificio listo → crafteando")
		return null

	# Sin supply pendiente y sin inputs — esperar
	phase = Phase.IDLE
	_idle_timer = 0.0
	if villager.workplace_ref:
		villager._target_pos = villager.workplace_ref.position
	return null

# ── FASE 2: Caminar a la fuente ──────────────────────────────────────────
func _phase_walk_to_source(delta: float) -> VillagerState:
	if _target_source == null or not _target_source.active:
		phase = Phase.SEARCH
		return null

	_walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
		func():
			phase = Phase.PICKUP_INPUT
			var inp_type: String = _inputs[_current_input_idx].get("type", "?")
			_log("Llegó a %s → recogiendo %s" % [_target_source.type, inp_type]),
		func():
			_log("TIMEOUT hacia fuente → reiniciando")
			phase = Phase.SEARCH)
	return null

# ── FASE 3: Recoger materia prima (hasta completar supply) ──────────────
func _phase_pickup_input() -> VillagerState:
	villager.velocity = Vector3.ZERO
	if _target_source == null or not _target_source.active:
		phase = Phase.SEARCH
		return null

	var inp:      Dictionary = _inputs[_current_input_idx]
	var inp_type: String     = inp.get("type", "")

	# Calcular cuánto necesita para completar el supply
	var supply_target: int = _supply.get(inp_type, inp.get("amount", 1))
	var current_stored: int = villager.workplace_ref.stored.get(inp_type, 0)
	var deficit: int = maxi(supply_target - current_stored, 0)

	# Si ya no hay déficit (otro worker lo cubrió), volver a SEARCH
	if deficit <= 0:
		phase = Phase.SEARCH
		return null

	var available: int = _target_source.stored.get(inp_type, 0)
	var taken:     int = mini(mini(deficit, available), villager.max_carry)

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
	var building = villager.workplace_ref

	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var carried: int = villager.inventory.get(t, 0)
		if carried > 0 and building != null:
			building.stored[t] = building.stored.get(t, 0) + carried
			villager.inventory.erase(t)
			_log("Depositó %d×%s → edificio: %s" % [carried, t, _building_stored_str()])

	# Después de depositar, volver a SEARCH para reevaluar prioridades
	# (puede necesitar más supply trips, o puede empezar a craftear)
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
	var out_type:   String = _output.get("type", "")
	var out_amount: int    = _output.get("amount", 1)
	var building = villager.workplace_ref

	if building and out_type != "":
		building.stored[out_type] = building.stored.get(out_type, 0) + out_amount

	villager.gain_skill_xp(_skill, 1.0)

	var gm = villager._gm
	if gm: gm.recalc_resources()
	notify("⚙️ %s produjo +%d %s" % [villager.villager_name, out_amount, out_type], "success")

	_log("✅ Produjo +%d×%s → edificio tiene %d" % [
		out_amount, out_type,
		building.stored.get(out_type, 0) if building else 0])

	# Después de producir: ¿entregar? ¿seguir crafteando? ¿reabastecer?
	if _output_threshold_reached():
		phase = Phase.PICKUP_OUTPUT
		_log("Threshold alcanzado → recogiendo para entregar")
	elif _building_has_all_inputs():
		# Puede seguir produciendo sin ir al almacén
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
func _phase_pickup_output() -> VillagerState:
	villager.velocity = Vector3.ZERO
	var building = villager.workplace_ref
	var out_type: String = _output.get("type", "")
	if building == null or out_type == "":
		phase = Phase.SEARCH
		return null

	# Asegurar que estamos en el edificio
	if not villager._arrived():
		villager._move_toward_target(0.0, 0.0)
		return null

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
	var carried:  int    = villager.inventory.get(out_type, 0)

	if carried > 0 and _target_dest != null and _target_dest.active:
		# Verificar capacidad del destino
		var cap_key: String = _output.get("cap_key", out_type)
		var cap: int = _target_dest.data.get("storage", {}).get(cap_key, 9999)
		var current: int = _target_dest.stored.get(out_type, 0)
		var space:   int = cap - current
		var amount:  int = mini(carried, space)

		if amount > 0:
			_target_dest.stored[out_type] = current + amount
			villager.inventory[out_type]  = carried - amount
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

	_target_dest = null
	_alert_sent  = false
	phase = Phase.SEARCH
	return null

# ── FASE 10: Espera ────────────────────────────────────────────────────────
func _phase_idle(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	if villager._arrived():
		villager.velocity = Vector3.ZERO

	_idle_timer += delta
	if _idle_timer > IDLE_TIMEOUT:
		_idle_timer = 0.0
		_alert_sent = false
		phase = Phase.SEARCH
		_log("Fin de espera → buscando de nuevo")
	return null

# ── Helpers: receta ──────────────────────────────────────────────────────
func _load_recipe() -> void:
	"""Lee la receta del BuildingData del edificio asignado."""
	if villager.workplace_ref == null: return
	var data: Dictionary = villager.workplace_ref.data
	if data.is_empty(): return

	# Convertir formato compacto del BuildingData a formato interno
	var inp_dict: Dictionary = data.get("input", {})
	var src_dict: Dictionary = data.get("input_sources", {})   # override opcional
	_inputs = []
	for res_type in inp_dict:
		var sources: Array = src_dict.get(res_type, _default_sources_for(res_type))
		_inputs.append({"type": res_type, "amount": inp_dict[res_type], "sources": sources})

	var out_dict: Dictionary = data.get("output", {})
	if not out_dict.is_empty():
		var out_type: String = out_dict.keys()[0]
		var dest_key: String = "output_destinations"
		_output = {
			"type":         out_type,
			"amount":       out_dict[out_type],
			"destinations": data.get(dest_key, _default_destinations_for(out_type)),
		}

	_craft_time         = float(data.get("craft_time",         10.0))
	_deliver_threshold  = int(data.get("deliver_threshold",    4))
	_skill              = data.get("skill",                    data.get("job_type", "crafter"))

	# Cargar supply targets (nuevo)
	_supply = data.get("supply", {}).duplicate()
	# Si no hay supply definido, usar el amount de la receta como fallback
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		if not _supply.has(t):
			_supply[t] = inp.get("amount", 1)

	_recipe             = data   # marca como cargada

func _default_sources_for(res_type: String) -> Array:
	"""Fuentes por defecto según tipo de recurso — sin metadata extra en BuildingData."""
	if res_type in ["raw_meat", "smoked_meat", "bread",
					"berries", "apple", "vegetable", "fish",
					"wheat_grain"]:
		return ["granary", "camp"]
	if res_type == "flour":
		return ["granary", "camp", "mill"]
	if res_type == "hide":
		return ["storehouse", "camp", "hunter_hut"]
	# Materiales industriales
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

func _first_undersupplied_input_idx() -> int:
	"""Encuentra el primer input cuyo stored < supply target."""
	if villager.workplace_ref == null: return -1
	var s: Dictionary = villager.workplace_ref.stored
	for i in range(_inputs.size()):
		var inp: Dictionary = _inputs[i]
		var t: String = inp.get("type", "")
		var supply_target: int = _supply.get(t, inp.get("amount", 1))
		if s.get(t, 0) < supply_target:
			return i
	return -1  # -1 = todo está al supply level

func _output_threshold_reached() -> bool:
	if villager.workplace_ref == null: return false
	var out_type: String = _output.get("type", "")
	if out_type == "": return false
	return villager.workplace_ref.stored.get(out_type, 0) >= _deliver_threshold

func _has_any_input_in_inv() -> bool:
	for inp: Dictionary in _inputs:
		if villager.inventory.get(inp.get("type", ""), 0) > 0:
			return true
	return false

func _consume_inputs() -> void:
	var building = villager.workplace_ref
	if building == null: return
	var log_parts: Array = []
	for inp: Dictionary in _inputs:
		var t: String = inp.get("type", "")
		var a: int    = inp.get("amount", 1)
		building.stored[t] = maxi(building.stored.get(t, 0) - a, 0)
		log_parts.append("%d×%s" % [a, t])
	_log("Consumió: %s" % ", ".join(log_parts))

func _update_supply_status() -> void:
	"""Actualizar el supply_status del edificio basado en niveles actuales."""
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

# ── Helpers: buscar edificios ────────────────────────────────────────────
func _find_source_for(inp: Dictionary):
	"""Encuentra el edificio más cercano con el recurso de entrada requerido.
	Excluye el propio workplace para evitar loops."""
	var bm = get_bm()
	if not bm: return null

	var ref_pos: Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position
	var inp_type: String = inp.get("type", "")
	var sources:  Array  = inp.get("sources", _default_sources_for(inp_type))

	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b == villager.workplace_ref: continue  # ¡No tomar de uno mismo!
		if b.type not in sources: continue
		if b.stored.get(inp_type, 0) <= 0: continue
		var d: float = ref_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

func _find_destination():
	"""Encuentra el edificio más cercano con espacio para el output."""
	var bm = get_bm()
	if not bm: return null

	var out_type:  String = _output.get("type", "")
	var dests:     Array  = _output.get("destinations", _default_destinations_for(out_type))
	var ref_pos:   Vector3 = villager.workplace_ref.position if villager.workplace_ref else villager.global_position

	var best = null
	var best_dist: float = 999999.0

	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type not in dests: continue
		var cap: int = b.data.get("storage", {}).get(out_type, 9999)
		if b.stored.get(out_type, 0) >= cap: continue
		var d: float = ref_pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

# ── Logger ───────────────────────────────────────────────────────────────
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
