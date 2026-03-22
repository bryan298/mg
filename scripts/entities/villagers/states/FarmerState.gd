class_name FarmerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  FarmerState — Ciclo completo de granjero vinculado a edificio
##  Prioridad: HARVEST > CLEAR > WATER > TILL > PLANT > IDLE
##  Mismo patrón que LumberjackState/ForagerState
## ═══════════════════════════════════════════════════════════

enum Phase {
	SEARCH,             # Buscar tarea
	WALK_TO_PLOT,       # Caminar a la parcela
	TILLING,            # Arar (3s)
	PLANTING,           # Sembrar (2s)
	WALK_TO_WATER,      # Ir a fuente de agua
	WALK_TO_PLOT_WATER, # Volver con agua a la parcela
	WATERING,           # Regar (2s)
	HARVESTING,         # Cosechar (3s)
	CARRY_TO_HUT,       # Llevar cosecha al edificio
	CARRY_TO_GRANARY,   # Llevar al granero
	CLEARING,           # Limpiar parcela podrida (2s)
	IDLE_AT_HUT,        # Sin tareas, esperar
}

var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _action_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false
var _search_fail_count: int = 0 # Contador de reintentos fallidos
var _current_farm_idx: int = -1
var _current_plot_idx: int = -1
var _has_water: bool = false  # ¿Cargando agua?
var _carrying_food_type: String = "vegetable"  # Tipo real de comida que carga
var _farm_mgr: Node = null  # Caché de FarmManager

const WALK_TIMEOUT: float = 35.0
const TILL_DURATION: float = 3.0
const PLANT_DURATION: float = 2.0
const WATER_DURATION: float = 2.0
const HARVEST_DURATION: float = 3.0
const CLEAR_DURATION: float = 2.0
const TRANSPORT_THRESHOLD: int = 10


func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return "FARMER_SEARCH"
		Phase.WALK_TO_PLOT: return "FARMER_WALK"
		Phase.TILLING: return "FARMER_TILL"
		Phase.PLANTING: return "FARMER_PLANT"
		Phase.WALK_TO_WATER: return "FARMER_FETCH_WATER"
		Phase.WALK_TO_PLOT_WATER: return "FARMER_CARRY_WATER"
		Phase.WATERING: return "FARMER_WATER"
		Phase.HARVESTING: return "FARMER_HARVEST"
		Phase.CARRY_TO_HUT: return "FARMER_RETURN"
		Phase.CARRY_TO_GRANARY: return "FARMER_RETURN"
		Phase.CLEARING: return "FARMER_CLEAR"
		Phase.IDLE_AT_HUT: return "FARMER_SEARCH"
	return "FARMER"


func get_state_enum() -> int:
	match phase:
		Phase.SEARCH: return villager.State.FARMER_SEARCH
		Phase.WALK_TO_PLOT: return villager.State.FARMER_WALK
		Phase.TILLING: return villager.State.FARMER_WORK
		Phase.PLANTING: return villager.State.FARMER_WORK
		Phase.WALK_TO_WATER: return villager.State.FARMER_WALK
		Phase.WALK_TO_PLOT_WATER: return villager.State.FARMER_WALK
		Phase.WATERING: return villager.State.FARMER_WORK
		Phase.HARVESTING: return villager.State.FARMER_WORK
		Phase.CARRY_TO_HUT: return villager.State.FARMER_RETURN
		Phase.CARRY_TO_GRANARY: return villager.State.FARMER_RETURN
		Phase.CLEARING: return villager.State.FARMER_WORK
		Phase.IDLE_AT_HUT: return villager.State.FARMER_SEARCH
	return villager.State.FARMER_SEARCH
func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true
func needs_road_routing() -> bool: return phase in [Phase.WALK_TO_PLOT, Phase.WALK_TO_WATER, Phase.WALK_TO_PLOT_WATER, Phase.CARRY_TO_HUT, Phase.CARRY_TO_GRANARY]


func enter() -> void:
	_walk_timer = 0.0
	_alert_sent = false
	_has_water = false
	
	# M-07: cachear FarmManager via ServiceLocator centralizado
	var svc = services
	if svc and svc.farm_manager:
		_farm_mgr = svc.farm_manager
	else:
		_farm_mgr = villager.get_node_or_null("/root/Main/FarmManager")
	
	# Determinar farm_idx del workplace
	if _farm_mgr and villager.workplace_ref != null:
		_current_farm_idx = _farm_mgr.get_farm_for_building(villager.workplace_ref)
	
	# Si tiene cosecha de un ciclo interrumpido, llevarla primero
	if villager.inventory.get("food", 0) > 0:
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		if OS.is_debug_build():
			print("[🌾 %s] Enter: tiene cosecha, llevando a granja" % villager.villager_name)
	else:
		phase = Phase.SEARCH
		if OS.is_debug_build():
			print("[🌾 %s] Enter: buscando tarea (workplace=%s farm=%d)" % [
				villager.villager_name,
				"Sí" if villager.workplace_ref != null else "NO",
				_current_farm_idx])


func exit() -> void:
	# Liberar reservas al salir del estado
	if _farm_mgr:
		_farm_mgr.unreserve_all_for_villager(villager)
	# El inventario se PRESERVA — el aldeano conserva los recursos


func _get_hut_pos() -> Vector3:
	if villager.workplace_ref != null:
		return villager.workplace_ref.position
	return villager._camp_pos


func _get_hut_stored_food() -> int:
	if (villager.workplace_ref == null): return 0
	var total: int = 0
	for ft in ResourceManager.FOOD_TYPES:
		total += villager.workplace_ref.stored.get(ft, 0)
	return total

func _get_hut_max_food() -> int:
	if (villager.workplace_ref == null): return 40
	return villager.workplace_ref.data.get("storage", {}).get("food", 40)

func _deposit_food_in_hut(amount: int) -> int:
	"""Deposita comida en el edificio respetando capacidad. Retorna cuánto sobró."""
	if (villager.workplace_ref == null): return amount
	var bm = get_bm()
	if bm:
		return bm.add_stored_resource(villager.workplace_ref, _carrying_food_type, amount)
	return amount

func _should_transport_to_granary() -> bool:
	return _get_hut_stored_food() >= TRANSPORT_THRESHOLD


func physics_update(delta: float) -> VillagerState:
	# Validar workplace
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		if OS.is_debug_build():
			print("[🌾 %s] Granja inválida → Idle" % villager.villager_name)
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)
	
	# Invalidar cache si FarmManager fue destruido
	if _farm_mgr and not is_instance_valid(_farm_mgr):
		_farm_mgr = null
	
	var prev_phase: Phase = phase
	var result: VillagerState = _run_phase(delta)
	
	# Resetear anti-stuck timer cuando cambiamos de fase interna
	if phase != prev_phase:
		villager._state_time = 0.0
	
	return result


func _run_phase(delta: float) -> VillagerState:
	match phase:
		Phase.SEARCH: return _phase_search()
		Phase.WALK_TO_PLOT: return _phase_walk_to_plot(delta)
		Phase.TILLING: return _phase_tilling(delta)
		Phase.PLANTING: return _phase_planting(delta)
		Phase.WALK_TO_WATER: return _phase_walk_to_water(delta)
		Phase.WALK_TO_PLOT_WATER: return _phase_walk_to_plot_water(delta)
		Phase.WATERING: return _phase_watering(delta)
		Phase.HARVESTING: return _phase_harvesting(delta)
		Phase.CARRY_TO_HUT: return _phase_carry_to_hut(delta)
		Phase.CARRY_TO_GRANARY: return _phase_carry_to_granary(delta)
		Phase.CLEARING: return _phase_clearing(delta)
		Phase.IDLE_AT_HUT: return _phase_idle_at_hut(delta)
	
	return null


## ═══════════════════════════════════════════════════════════
##  FASES — Prioridad: harvest > clear > water > till > plant
## ═══════════════════════════════════════════════════════════

func _phase_search() -> VillagerState:
	"""Buscar la tarea más prioritaria."""
	var farm_mgr = _farm_mgr
	if not farm_mgr or _current_farm_idx < 0:
		if villager.AI_DEBUG:
			print("[🌾 %s] SEARCH: sin FarmManager o farm_idx=%d → IDLE" % [
				villager.villager_name, _current_farm_idx])
		phase = Phase.IDLE_AT_HUT
		return null
	
	# Primero: ¿hay cosecha que transportar al granero?
	if _should_transport_to_granary():
		if villager.AI_DEBUG:
			print("[🌾 %s] SEARCH: hut lleno (%d) → transporte a granero" % [
				villager.villager_name, _get_hut_stored_food()])
		return _start_granary_transport()
	
	# PRIORIDAD 1: Cosechar
	var harvest_idx: int = farm_mgr.get_plot_needing_harvest(_current_farm_idx)
	if harvest_idx >= 0:
		_current_plot_idx = harvest_idx
		farm_mgr.reserve_plot(_current_farm_idx, harvest_idx, villager)
		villager._target_pos = farm_mgr.get_plot_world_pos(_current_farm_idx, harvest_idx)
		phase = Phase.WALK_TO_PLOT
		_walk_timer = 0.0
		if villager.AI_DEBUG:
			print("[🌾 %s] SEARCH → COSECHAR parcela %d" % [
				villager.villager_name, harvest_idx])
		return null
	
	# PRIORIDAD 2: Limpiar podrido
	var clear_idx: int = farm_mgr.get_plot_needing_clear(_current_farm_idx)
	if clear_idx >= 0:
		_current_plot_idx = clear_idx
		farm_mgr.reserve_plot(_current_farm_idx, clear_idx, villager)
		villager._target_pos = farm_mgr.get_plot_world_pos(_current_farm_idx, clear_idx)
		phase = Phase.WALK_TO_PLOT
		_walk_timer = 0.0
		if villager.AI_DEBUG:
			print("[🌾 %s] SEARCH → LIMPIAR parcela podrida %d" % [
				villager.villager_name, clear_idx])
		return null
	
	# PRIORIDAD 3: Regar
	var water_idx: int = farm_mgr.get_plot_needing_water(_current_farm_idx)
	if water_idx >= 0:
		_current_plot_idx = water_idx
		farm_mgr.reserve_plot(_current_farm_idx, water_idx, villager)
		# Ir a buscar agua primero
		var water_pos: Vector3 = villager._find_water_pos()
		villager._target_pos = water_pos
		phase = Phase.WALK_TO_WATER
		_walk_timer = 0.0
		if villager.AI_DEBUG:
			var plot = farm_mgr._get_plot(_current_farm_idx, water_idx)
			print("[🌾 %s] SEARCH → REGAR parcela %d (humedad:%d, crop:%s)" % [
				villager.villager_name, water_idx,
				plot.moisture if not plot.is_empty() else -1,
				plot.crop_type if not plot.is_empty() else "?"])
		return null
	
	# PRIORIDAD 4: Arar
	var till_idx: int = farm_mgr.get_plot_needing_till(_current_farm_idx)
	if till_idx >= 0:
		_current_plot_idx = till_idx
		farm_mgr.reserve_plot(_current_farm_idx, till_idx, villager)
		villager._target_pos = farm_mgr.get_plot_world_pos(_current_farm_idx, till_idx)
		phase = Phase.WALK_TO_PLOT
		_walk_timer = 0.0
		if villager.AI_DEBUG:
			print("[🌾 %s] SEARCH → ARAR parcela %d" % [
				villager.villager_name, till_idx])
		return null
	
	# PRIORIDAD 5: Sembrar
	var plant_idx: int = farm_mgr.get_plot_needing_plant(_current_farm_idx)
	if plant_idx >= 0:
		_current_plot_idx = plant_idx
		farm_mgr.reserve_plot(_current_farm_idx, plant_idx, villager)
		villager._target_pos = farm_mgr.get_plot_world_pos(_current_farm_idx, plant_idx)
		phase = Phase.WALK_TO_PLOT
		_walk_timer = 0.0
		if villager.AI_DEBUG:
			var selected: String = farm_mgr.farms[_current_farm_idx].selected_crop
			var seed_count: int = farm_mgr.seeds.get(selected, 0)
			print("[🌾 %s] SEARCH → SEMBRAR %s en parcela %d (semillas:%d)" % [
				villager.villager_name, selected, plant_idx, seed_count])
		return null
	
	# Sin tareas → idle
	if not _alert_sent and farm_mgr.farms[_current_farm_idx].selected_crop == "":
		_send_alert("🌾 Selecciona un cultivo para la granja")
		_alert_sent = true
	
	if villager.AI_DEBUG and _search_fail_count == 0:
		var selected: String = farm_mgr.farms[_current_farm_idx].selected_crop
		var seed_count: int = farm_mgr.seeds.get(selected, 0) if selected != "" else 0
		print("[🌾 %s] SEARCH: sin tareas (crop:%s seeds:%d) → esperando" % [
			villager.villager_name,
			selected if selected != "" else "ninguno", seed_count])
	
	phase = Phase.IDLE_AT_HUT
	_idle_timer = 0.0
	villager._target_pos = _get_hut_pos()
	return null


func _phase_walk_to_plot(delta: float) -> VillagerState:
	"""Caminar a la parcela."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
		_walk_timer += delta
	
	if _walk_timer > WALK_TIMEOUT:
		if villager.AI_DEBUG:
			print("[🌾 %s] ⏰ TIMEOUT caminando a parcela %d → Idle" % [
				villager.villager_name, _current_plot_idx])
		# liberar reserva de parcela antes de salir
		if _farm_mgr:
			_farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	if villager._arrived():
		# Determinar qué hacer según estado de la parcela
		var farm_mgr = _farm_mgr
		if not farm_mgr: return IdleState.new(villager)
		
		var plot = farm_mgr._get_plot(_current_farm_idx, _current_plot_idx)
		if plot.is_empty():
			if villager.AI_DEBUG:
				print("[🌾 %s] Llegó a parcela %d pero está vacía → SEARCH" % [
					villager.villager_name, _current_plot_idx])
			phase = Phase.SEARCH
			return null
		
		_action_timer = 0.0
		var state_names: Array = ["FALLOW", "TILLED", "PLANTED", "GROWING", "READY", "ROTTEN"]
		var action_name: String = "?"
		match plot.state:
			farm_mgr.PlotState.READY:
				phase = Phase.HARVESTING
				action_name = "COSECHAR"
			farm_mgr.PlotState.ROTTEN:
				phase = Phase.CLEARING
				action_name = "LIMPIAR"
			farm_mgr.PlotState.FALLOW:
				phase = Phase.TILLING
				action_name = "ARAR"
			farm_mgr.PlotState.TILLED:
				phase = Phase.PLANTING
				action_name = "SEMBRAR"
			_:
				phase = Phase.SEARCH
				action_name = "SEARCH(estado:%s)" % state_names[plot.state] if plot.state < state_names.size() else "??"
		if villager.AI_DEBUG:
			print("[🌾 %s] Llegó a parcela %d → %s (crop:%s hum:%d fert:%d)" % [
				villager.villager_name, _current_plot_idx, action_name,
				plot.crop_type if plot.crop_type != "" else "---",
				plot.moisture, plot.fertility])
	
	return null


func _phase_tilling(delta: float) -> VillagerState:
	"""Arar parcela."""
	villager.velocity = Vector3.ZERO
	_action_timer += delta
	
	if _action_timer >= TILL_DURATION:
		var farm_mgr = _farm_mgr
		if farm_mgr:
			var ok: bool = farm_mgr.till_plot(_current_farm_idx, _current_plot_idx)
			farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
			if villager.AI_DEBUG:
				print("[🌾 %s] ✅ Aró parcela %d (ok=%s)" % [
					villager.villager_name, _current_plot_idx, str(ok)])
		phase = Phase.SEARCH
	return null


func _phase_planting(delta: float) -> VillagerState:
	"""Sembrar cultivo."""
	villager.velocity = Vector3.ZERO
	_action_timer += delta
	
	if _action_timer >= PLANT_DURATION:
		var farm_mgr = _farm_mgr
		if farm_mgr:
			var selected: String = farm_mgr.farms[_current_farm_idx].selected_crop
			if selected != "":
				var seeds_before: int = farm_mgr.seeds.get(selected, 0)
				var ok: bool = farm_mgr.plant_crop(_current_farm_idx, _current_plot_idx, selected)
				farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
				if ok:
					var gm = villager._gm
					if gm:
						var crop_name: String = CropDatabase.get_crop_name(selected)
						var crop_icon: String = CropDatabase.get_crop_icon(selected)
						gm.game_notification.emit(
							"%s %s sembró %s" % [crop_icon, villager.villager_name, crop_name], "info")
					if villager.AI_DEBUG:
						print("[🌾 %s] ✅ Sembró %s en parcela %d (semillas:%d→%d)" % [
							villager.villager_name, selected, _current_plot_idx,
							seeds_before, farm_mgr.seeds.get(selected, 0)])
				else:
					if villager.AI_DEBUG:
						print("[🌾 %s] ❌ FALLÓ sembrar %s en parcela %d (semillas:%d)" % [
							villager.villager_name, selected, _current_plot_idx, seeds_before])
			else:
				if villager.AI_DEBUG:
					print("[🌾 %s] ⚠️ Sin cultivo seleccionado para granja %d" % [
						villager.villager_name, _current_farm_idx])
		phase = Phase.SEARCH
	return null


func _phase_walk_to_water(delta: float) -> VillagerState:
	"""Ir a buscar agua."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
		_walk_timer += delta
	
	if _walk_timer > WALK_TIMEOUT:
		if villager.AI_DEBUG:
			print("[🌾 %s] ⏰ TIMEOUT buscando agua para parcela %d" % [
				villager.villager_name, _current_plot_idx])
		# Liberar reserva de parcela antes de salir
		if _farm_mgr:
			_farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
		phase = Phase.SEARCH
		return null
	
	if villager._arrived():
		_has_water = true
		if villager.AI_DEBUG:
			print("[🌾 %s] 💧 Recogió agua → volviendo a parcela %d" % [
				villager.villager_name, _current_plot_idx])
		var farm_mgr = _farm_mgr
		if farm_mgr:
			villager._target_pos = farm_mgr.get_plot_world_pos(_current_farm_idx, _current_plot_idx)
		phase = Phase.WALK_TO_PLOT_WATER
		_walk_timer = 0.0
	return null


func _phase_walk_to_plot_water(delta: float) -> VillagerState:
	"""Volver a la parcela con agua."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
		_walk_timer += delta
	
	if _walk_timer > WALK_TIMEOUT:
		# Liberar reserva de parcela antes de salir
		if _farm_mgr:
			_farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
		phase = Phase.SEARCH
		return null
	
	if villager._arrived():
		_action_timer = 0.0
		phase = Phase.WATERING
	return null


func _phase_watering(delta: float) -> VillagerState:
	"""Regar parcela."""
	villager.velocity = Vector3.ZERO
	_action_timer += delta
	
	if _action_timer >= WATER_DURATION:
		var farm_mgr = _farm_mgr
		if farm_mgr:
			if _has_water:
				farm_mgr.water_plot(_current_farm_idx, _current_plot_idx)
				if villager.AI_DEBUG:
					var plot = farm_mgr._get_plot(_current_farm_idx, _current_plot_idx)
					print("[🌾 %s] 💧 Regó parcela %d (humedad→%d)" % [
						villager.villager_name, _current_plot_idx,
						plot.moisture if not plot.is_empty() else -1])
			farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
		_has_water = false
		phase = Phase.SEARCH
	return null


func _phase_harvesting(delta: float) -> VillagerState:
	"""Cosechar parcela."""
	villager.velocity = Vector3.ZERO
	_action_timer += delta
	
	if _action_timer >= HARVEST_DURATION:
		var farm_mgr = _farm_mgr
		if farm_mgr:
			# Verificar espacio ANTES de cosechar (prevenir overflow)
			var gm = villager._gm
			var can_carry: int = villager.max_carry - villager.inventory.get("food", 0)
			if can_carry <= 0:
				if villager.AI_DEBUG:
					print("[🌾 %s] Inventario lleno (food:%d) → depositar primero" % [
						villager.villager_name, villager.inventory.get("food", 0)])
				# Inventario lleno, depositar primero
				villager._target_pos = _get_hut_pos()
				phase = Phase.CARRY_TO_HUT
				return null
			
			var result: Dictionary = farm_mgr.harvest_plot(_current_farm_idx, _current_plot_idx)
			farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
			if not result.is_empty():
				var amount: int = mini(result["amount"], can_carry)
				villager.inventory["food"] = villager.inventory.get("food", 0) + amount
				_carrying_food_type = result.get("food_type", "vegetable")
				
				if gm:
					var bonus_text: String = " (🔄 rotación!)" if result.get("rotation_bonus", false) else ""
					gm.game_notification.emit(
						"%s %s cosechó %s ×%d%s" % [
							result["crop_icon"], villager.villager_name,
							result["crop_name"], amount, bonus_text], "success")
				
				if villager.AI_DEBUG:
					print("[🌾 %s] 🌾 Cosechó %s ×%d de parcela %d (semillas devueltas:%d, inv food:%d)" % [
						villager.villager_name, result.get("crop_name", "?"), amount,
						_current_plot_idx, result.get("seed_return", 0),
						villager.inventory.get("food", 0)])
				
				# Llevar a la granja
				villager._target_pos = _get_hut_pos()
				phase = Phase.CARRY_TO_HUT
				return null
			else:
				if villager.AI_DEBUG:
					print("[🌾 %s] ⚠️ harvest_plot devolvió vacío para parcela %d" % [
						villager.villager_name, _current_plot_idx])
		
		phase = Phase.SEARCH
	return null


func _phase_carry_to_hut(delta: float) -> VillagerState:
	"""Llevar cosecha al edificio de granja."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var food: int = villager.inventory.get("food", 0)
		if food > 0:
			var leftover: int = _deposit_food_in_hut(food)
			var deposited: int = food - leftover
			if villager.AI_DEBUG:
				print("[🌾 %s] 📦 Depositó %d %s en granja (sobrante:%d, hut_food:%d/%d)" % [
					villager.villager_name, deposited, _carrying_food_type,
					leftover, _get_hut_stored_food(), _get_hut_max_food()])
			
			# Si sobró (granja llena), enviar al granero/pool global
			if leftover > 0:
				if villager.AI_DEBUG:
					print("[🌾 %s] 🔄 Overflow: %d %s → granero/pool" % [
						villager.villager_name, leftover, _carrying_food_type])
				var fm = villager._fm
				if fm and fm.has_method("add_food_to_village"):
					fm.add_food_to_village(_carrying_food_type, leftover)
				else:
					var gm = villager._gm
					if gm: gm.add_resource(_carrying_food_type, leftover)
		
		villager.inventory.clear()
		
		# Recalcular totales
		var gm_ref = villager._gm
		if gm_ref:
			gm_ref.recalc_resources()
		
		if _should_transport_to_granary():
			if villager.AI_DEBUG:
				print("[🌾 %s] 🚚 Hut lleno → transporte a granero" % villager.villager_name)
			return _start_granary_transport()
		
		phase = Phase.SEARCH
	return null


func _phase_carry_to_granary(delta: float) -> VillagerState:
	"""Transportar comida al granero."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var food: int = villager.inventory.get("food", 0)
		if food > 0:
			# Verificar capacidad del granero
			var fm = villager._fm
			var deposited: int = 0
			if fm and fm.has_method("add_food_to_village"):
				deposited = fm.add_food_to_village(_carrying_food_type, food)
			else:
				var gm = villager._gm
				if gm: gm.add_resource(_carrying_food_type, food)
				deposited = food
			
			# Si sobró comida (granero lleno), devolver a la granja
			var overflow: int = food - deposited
			if overflow > 0:
				if villager.AI_DEBUG:
					print("[🌾 %s] ⚠️ Granero sin espacio: overflow %d → devolver a granja" % [
						villager.villager_name, overflow])
				var left_over: int = _deposit_food_in_hut(overflow)
				# Si la granja también está llena, devolver al pool
				if left_over > 0:
					var fm2 = villager._fm
					if fm2 and fm2.has_method("add_food_to_village"):
						fm2.add_food_to_village(_carrying_food_type, left_over)
			
			var gm_n = villager._gm
			if gm_n and deposited > 0:
				gm_n.game_notification.emit(
					"📦 %s depositó 🌾×%d en el granero" % [villager.villager_name, deposited], "success")
			
			if villager.AI_DEBUG:
				print("[🌾 %s] 🏛️ Depositó %d×%s en granero (overflow:%d)" % [
					villager.villager_name, deposited, _carrying_food_type, overflow])
		
		villager.inventory.clear()
		phase = Phase.SEARCH
	return null


func _phase_clearing(delta: float) -> VillagerState:
	"""Limpiar parcela podrida."""
	villager.velocity = Vector3.ZERO
	_action_timer += delta
	
	if _action_timer >= CLEAR_DURATION:
		var farm_mgr = _farm_mgr
		if farm_mgr:
			farm_mgr.clear_rotten(_current_farm_idx, _current_plot_idx)
			farm_mgr.unreserve_plot(_current_farm_idx, _current_plot_idx)
			if villager.AI_DEBUG:
				print("[🌾 %s] 🧹 Limpió parcela podrida %d → FALLOW" % [
					villager.villager_name, _current_plot_idx])
		phase = Phase.SEARCH
	return null


func _phase_idle_at_hut(delta: float) -> VillagerState:
	"""Esperar sin tareas."""
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	villager.velocity = Vector3.ZERO if villager._arrived() else villager.velocity
	
	_idle_timer += delta
	if _idle_timer > 10.0:
		_idle_timer = 0.0
		_alert_sent = false
		villager._state_time = 0.0
		_search_fail_count += 1
		# Después de 1 reintento (~10s), abandonar granja para hacer otras cosas
		if _search_fail_count >= 1:
			if villager.AI_DEBUG:
				print("[🌾 %s] ⏳ Sin tareas → IDLE 30s (comer/beber/etc)" % [
					villager.villager_name])
			# Cooldown largo para que haga otras cosas (comer, beber, pasear)
			villager.state_timer = 30.0
			return IdleState.new(villager)
		if villager.AI_DEBUG:
			print("[🌾 %s] ⏳ Reintento %d/1 buscando tarea..." % [
				villager.villager_name, _search_fail_count])
		phase = Phase.SEARCH
	return null


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _start_granary_transport() -> VillagerState:
	var bm = get_bm()
	if not bm:
		phase = Phase.IDLE_AT_HUT
		return null
	
	var granary = bm.get_nearest_building(_get_hut_pos(), "granary")
	if granary == null or (granary is Dictionary and granary.is_empty()):
		if not _alert_sent:
			_send_alert("⚠️ Construye un Granero para guardar la cosecha")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		_idle_timer = 0.0
		return null
	
	var hut_food: int = _get_hut_stored_food()
	var take: int = mini(hut_food, villager.max_carry)
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
	var stored: Dictionary = villager.workplace_ref.stored
	# Tomar comida del tipo que se estaba cargando
	var remaining_take: int = take
	for ft in ResourceManager.FOOD_TYPES:
		if remaining_take <= 0: break
		var avail: int = stored.get(ft, 0)
		if avail <= 0: continue
		var grab: int = mini(avail, remaining_take)
		stored[ft] = avail - grab
		remaining_take -= grab
		if _carrying_food_type == "vegetable":
			_carrying_food_type = ft  # Usar el primer tipo real
	
	villager.inventory["food"] = take - remaining_take
	villager._target_pos = granary["position"]
	phase = Phase.CARRY_TO_GRANARY
	_alert_sent = false
	return null


func _send_alert(msg: String) -> void:
	var gm = villager._gm
	if gm:
		gm.game_notification.emit( msg, "warning")
