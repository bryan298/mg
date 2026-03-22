class_name WalkingHomeState
extends VillagerState

const _FetchHomeScript = preload("res://scripts/entities/villagers/states/FetchingHomeState.gd")

func get_state_name() -> String: return "WALKING_HOME"
func get_state_enum() -> int: return villager.State.WALKING_HOME
func is_long_duration() -> bool: return true
func needs_road_routing() -> bool: return true

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if villager._arrived():
		if villager.home_ref == null or not villager.home_ref.active:
			if villager.AI_DEBUG:
				print("[🏠 %s] Llegó pero sin hogar/destruido → HOMELESS_RESTING" % villager.villager_name)
			villager.state_timer = 8.0
			return HomelessRestingState.new(villager)
		
		# ── 1. Si es hora de dormir → dormir INMEDIATAMENTE ──
		# _try_stock_home() causaba un loop infinito toda la noche:
		# WALKING_HOME → FETCH_WOOD → deposit → IDLE → bed_time → WALKING_HOME → ...
		# El abastecimiento solo debe ocurrir durante la ventana pre-cama
		# (work_done_time pero NO bed_time).
		if villager.is_bed_time():
			if villager.AI_DEBUG:
				var stored = villager.home_ref.stored
				print("[🏠 %s] Llegó a casa → SLEEPING (stored: w:%d f:%d wd:%d)" % [
					villager.villager_name, stored.get("water", 0),
					_count_home_food(), stored.get("wood", 0)])
			villager.state_timer = 8.0
			return SleepingState.new(villager)
		
		# ── 2. Ventana pre-cama: abastecer la casa ──
		# Solo se ejecuta entre work_done_time y bed_time (ej: 18:00-20:00)
		var stocking_state: VillagerState = _try_stock_home()
		if stocking_state != null:
			return stocking_state
		
		# Ventana libre (entre fin de trabajo y hora de dormir)
		# ── FIX: No enviar a RestingSitState (olvida que iba a casa) ──
		# Si está cansado, descansa en casa (SleepingState se encarga de
		# despertarlo cuando tenga energía suficiente). Ya está en casa.
		if villager.needs.energy < 30.0:
			if villager.AI_DEBUG:
				print("[🏠 %s] Llegó a casa cansado (E:%.0f) → duerme temprano" % [
					villager.villager_name, villager.needs.energy])
			villager.state_timer = 5.0
			return SleepingState.new(villager)
		elif villager.needs.hunger < 40.0:
			var eat_st = villager._try_eat()
			if eat_st != null:
				return eat_st
		
		villager.state_timer = 2.0
		return IdleState.new(villager)
	return null


func _try_stock_home() -> VillagerState:
	"""Revisar si el stored de la casa necesita algo y enviar a abastecer.
	Solo 1 aldeano por casa abastece a la vez.
	Retorna el nuevo estado si hay algo que buscar, o null si todo está OK."""
	var home = villager.home_ref
	if home == null or not home.active:
		return null
	
	# Guard: si otro ocupante ya está abasteciendo, NO ir
	for occ in home.occupants:
		if occ == villager: continue
		if is_instance_valid(occ) and occ.is_alive and occ.state == villager.State.FETCHING_HOME:
			return null
	
	var stored: Dictionary = home.stored
	var storage_cap: Dictionary = home.data.get("storage", {})
	var bm = get_bm()
	
	# 1. Agua — pozo es fuente infinita
	var water_cap: int = storage_cap.get("water", 0)
	if water_cap > 0 and stored.get("water", 0) < water_cap * 0.5:
		if bm and bm.has_method("has_well") and bm.has_well():
			if villager.AI_DEBUG:
				print("[🏠 %s] Stock → water (stored:%d/%d)" % [
					villager.villager_name, stored.get("water", 0), water_cap])
			return _FetchHomeScript.new(villager, "water", villager._find_water_pos())
	
	# 2. Comida — sumar TODOS los tipos de comida en la casa
	var food_cap: int = storage_cap.get("food", 0)
	var home_food_total: int = 0
	for ft in ResourceManager.FOOD_TYPES:
		home_food_total += stored.get(ft, 0)
	if food_cap > 0 and home_food_total < food_cap * 0.5:
		# Verificar que haya comida en SOURCE (camp/granero), NO contando la casa propia
		var source_food: int = _count_source_food(bm)
		if source_food >= 3:
			var target_pos: Vector3 = villager.global_position
			if bm:
				var food_bld = bm.get_nearest_building(villager.global_position, "granary")
				if food_bld == null:
					food_bld = bm.get_nearest_building(villager.global_position, "camp")
				if food_bld != null:
					target_pos = food_bld.position
			if villager.AI_DEBUG:
				print("[🏠 %s] Stock → food (home:%d/%d, source:%d)" % [
					villager.villager_name, home_food_total, food_cap, source_food])
			return _FetchHomeScript.new(villager, "food", target_pos)
	
	# 3. Leña
	var gm = villager._gm
	var wood_cap: int = storage_cap.get("wood", 0)
	if wood_cap > 0 and stored.get("wood", 0) < wood_cap * 0.5:
		if gm and gm.resources.get("wood", 0) >= 2:
			var target_pos: Vector3 = villager.global_position
			if bm:
				var wood_bld = bm.get_nearest_building(villager.global_position, "storehouse")
				if wood_bld == null:
					wood_bld = bm.get_nearest_building(villager.global_position, "camp")
				if wood_bld != null:
					target_pos = wood_bld.position
			return _FetchHomeScript.new(villager, "wood", target_pos)
	
	return null  # Todo está OK


func _count_home_food() -> int:
	if villager.home_ref == null: return 0
	var total: int = 0
	for ft in ResourceManager.FOOD_TYPES:
		total += villager.home_ref.stored.get(ft, 0)
	return total


func _count_source_food(bm) -> int:
	"""Contar comida disponible SOLO en buildings fuente (camp/granero), NO en casas."""
	if not bm: return 0
	var total: int = 0
	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type not in ["camp", "granary"]: continue
		for ft in ResourceManager.FOOD_TYPES:
			total += b.stored.get(ft, 0)
	return total
