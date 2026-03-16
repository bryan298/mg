class_name VillagerDecision
extends RefCounted

# Preload en vez de load() por frame — evita micro-overhead
const _FetchHomeScript = preload("res://scripts/entities/states/FetchingHomeState.gd")

var v: Villager3D # Referencia a Villager3D (tipado para autocompletado)
var _bm: Node = null # Cache BuildingManager

func _init(villager: Villager3D) -> void:
	v = villager
	var svc = villager.get_node_or_null("/root/Services")
	_bm = svc.building_manager if svc else villager.get_node_or_null("/root/Main/BuildingManager")

func decide_action() -> void:
	# M-01: No decidir acciones para aldeanos muertos
	if not v.is_alive: return
	# PRIORIDAD 0: DORMIR — si es hora de dormir, SIEMPRE ir a casa
	# El SleepingState se encarga de comer internamente si tiene hambre
	var gm = v._gm
	if gm:
		var h: float = gm.hour
		var bed_h: float = 20.0
		var wake_h: float = 7.0
		match v.needs.villager_trait:
			VillagerNeeds3D.Trait.EARLY_BIRD: bed_h = 18.0; wake_h = 5.0
			VillagerNeeds3D.Trait.NIGHT_OWL: bed_h = 22.0; wake_h = 9.0
		var should_sleep: bool = h >= bed_h or h < wake_h
		var is_night_guard: bool = v.job == "watchman" and v.workplace_ref != null and v.workplace_ref.night_guard
		if should_sleep and not is_night_guard:
			if (v.home_ref == null):
				# Sin hogar → sentarse junto a la fogata
				v._change_state(HomelessRestingState.new(v))
			else:
				v._target_pos = v.home_pos
				v._change_state(WalkingHomeState.new(v))
			return
	
	# PRIORIDAD 0.5: NECESIDADES URGENTES (< 30%) — solo de día
	# PERO si energía < 5%, NO comer — primero descansar (P1 abajo)
	if v._eat_cooldown <= 0.0 and v.needs.energy >= 5.0:
		# GLUTTON: siente hambre más rápido (umbral 40 vs 30)
		var hunger_threshold: float = 30.0
		if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
			hunger_threshold = 40.0
		if v.needs.hunger < hunger_threshold:
			if v._food.try_reserve_home_ration():
				v._target_pos = v.home_pos
				v._change_state(FetchingFoodState.new(v))
				v._idle_time = 0.0
				return
			else:
				var eat_st = v._try_eat()
				if eat_st != null:
					v._change_state(eat_st)
					v._idle_time = 0.0
					return  # Comió exitosamente
				# No pudo comer — cooldown para no reintentar cada frame
				v._eat_cooldown = 15.0
		if v.needs.thirst < 10.0:
			var target = v._find_water_pos()
			if v.home_ref != null and v.home_ref.pantry.get("water", 0) > 0:
				target = v.home_ref.position
			v._target_pos = target
			v._change_state(WaterState.new(v))
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 1: DESCANSAR POR AGOTAMIENTO — energía muy baja
	# Si energía < 5%, sentarse DONDE ESTÉ (no puede ni caminar)
	if v.needs.energy < 5.0:
		v.velocity = Vector3.ZERO
		v.state_timer = 8.0
		v._change_state(RestingSitState.new(v))
		v._idle_time = 0.0
		return
	# Si energía < 20%, caminar a casa a descansar
	# HARD_WORKER: aguanta hasta 15% (empuja más fuerte)
	var energy_rest_threshold: float = 20.0
	if v.needs.villager_trait == VillagerNeeds3D.Trait.HARD_WORKER:
		energy_rest_threshold = 12.0
	if v.needs.energy < energy_rest_threshold:
		v._target_pos = v.home_pos
		v._change_state(ExhaustedState.new(v))
		v._idle_time = 0.0
		return
	
	# PRIORIDAD 1.5: VIGÍA — volver a la torre solo si necesidades OK
	if v.job == "watchman" and v.workplace_ref != null and v.workplace_ref.active:
		if v.needs.hunger >= 30.0 and v.needs.thirst >= 25.0:
			v._change_state(WatchmanState.new(v))
			v._idle_time = 0.0
			return
	
	
	# (Recoger pilas se hace DESPUÉS de construcción — ver PRIORIDAD 5.5)
	
	# PRIORIDAD 2: Comer si hambre < 50% (50% probabilidad de decidir comer)
	# PERO si no hay comida almacenada y hay pilas en el suelo, ir a recogerlas primero
	if v.needs.hunger < 50.0 and v._eat_cooldown <= 0.0:
		# ¿Hay comida DISPONIBLE para comer? (Usar gm.resources, no FM interno que puede desincronizarse)
		var has_food_stored: bool = false
		var _gm_food = v._gm
		if _gm_food:
			has_food_stored = _gm_food.resources.get("food", 0) > 0
		
		# Si no hay comida almacenada Y hay pilas de comida en el suelo, ir a recogerlas
		# (Cualquier nivel de hambre — la comida en el suelo se pudre si no se recoge)
		if not has_food_stored and v.job == "idle":
			# Buscar solo pilas de COMIDA, no cualquier pila
			if v._work and v._work.has_ground_food_nearby():
				var pile_pos: Vector3 = v._find_nearest_ground_pile()
				if pile_pos != Vector3.ZERO:
					v._target_pos = pile_pos
					v._change_state(GatheringState.new(v))
					v._idle_time = 0.0
					return
		
		if randf() < 0.5 or v.needs.hunger < 25.0: # Urgente si hambre < 25
			if v._food.try_reserve_home_ration():
				v._target_pos = v.home_pos
				v._change_state(FetchingFoodState.new(v))
				v._idle_time = 0.0
				return
			elif has_food_stored:
				# Casa sin comida pero hay en granero/camp → caminar al edificio con comida
				var food_building_pos: Vector3 = _find_building_with_food(v)
				if food_building_pos != Vector3.ZERO:
					v._target_pos = food_building_pos
					v._change_state(FetchingFoodState.new(v))
					v._idle_time = 0.0
					return
			else:
				# No hay comida en ningún edificio — comer lo que pueda (fallback)
				var eat_st = v._try_eat()
				if eat_st != null:
					v._change_state(eat_st)
					v._idle_time = 0.0
					return
	
	# PRIORIDAD 3: Beber si sed < 20 (umbral bajo para no interrumpir trabajo)
	if v.needs.thirst < 20.0:
		v._target_pos = v._find_water_pos()
		v._change_state(WaterState.new(v))
		v._idle_time = 0.0
		return
	
	# PRIORIDAD 4: Abastecer Casa — SOLO si no hay construcción pendiente
	var _has_construction: bool = false
	if _bm:
		for site in _bm.construction_sites:
			if site.construction_state in ["delivering", "building"]:
				_has_construction = true
				break
	var gm_home = v._gm
	var _home_type: String = v.home_ref.type if v.home_ref != null else ""
	if not _has_construction and gm_home and _home_type in ["hut", "house", "stone_house"]:
		var pantry: Dictionary = v.home_ref.pantry
		var storage_cap: Dictionary = v.home_ref.data.get("storage", {})
		
		# Revisar qué falta (en orden de prioridad: agua, comida, leña)
		if _FetchHomeScript:
			# Verificar umbral mínimo para evitar loops cuando los recursos están casi 0
			# 1. Agua
			if pantry.get("water", 0) < storage_cap.get("water", 20) * 0.5 and gm_home.resources.get("water", 0) >= 2:
				v._change_state(_FetchHomeScript.new(v, "water", v._find_water_pos()))
				v._idle_time = 0.0
				return
			
			# 2. Comida — solo si hay SUFICIENTE en almacén (no agotar todo)
			if pantry.get("food", 0) < storage_cap.get("food", 20) * 0.5 and gm_home.resources.get("food", 0) >= 10:
				var target_pos = v.global_position # Default
				if _bm:
					# Buscar granero primero, si no hay usar camp
					var food_bld = _bm.get_nearest_building(v.global_position, "granary")
					if food_bld == null or food_bld.is_empty():
						food_bld = _bm.get_nearest_building(v.global_position, "camp")
					if food_bld != null and not food_bld.is_empty(): target_pos = food_bld.position
				v._change_state(_FetchHomeScript.new(v, "food", target_pos))
				v._idle_time = 0.0
				return
				
			# 3. Leña
			if pantry.get("wood", 0) < storage_cap.get("wood", 10) * 0.5 and gm_home.resources.get("wood", 0) >= 2:
				var target_pos = v.global_position # Default
				if _bm:
					# Buscar almacén primero, si no hay usar camp
					var wood_bld = _bm.get_nearest_building(v.global_position, "storehouse")
					if wood_bld == null or wood_bld.is_empty():
						wood_bld = _bm.get_nearest_building(v.global_position, "camp")
					if wood_bld != null and not wood_bld.is_empty(): target_pos = wood_bld.position
				v._change_state(_FetchHomeScript.new(v, "wood", target_pos))
				v._idle_time = 0.0
				return

	
	# PRIORIDAD 4.5: Trabajo asignado (requiere choza activa)
	# Los trabajadores PRIORIZAN su profesión ANTES que la construcción
	if v.job != "idle" and v.workplace_ref != null and v.workplace_ref.active and v.needs.energy > 25.0:
		# Watchman tiene lógica especial (check de necesidades antes de subir)
		if v.job == "watchman":
			if v.needs.hunger >= 30.0 and v.needs.thirst >= 25.0:
				v._change_state(WatchmanState.new(v))
		else:
			# Usar JobRegistry para crear el estado de trabajo
			var work_state: VillagerState = JobRegistry.create_work_state(v.job, v)
			if work_state:
				v._change_state(work_state)
		if v.state != v.State.IDLE: # Si un match cambió el estado, retornar
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 5: CONSTRUCCIÓN — llevar recursos o construir
	# Solo para aldeanos SIN profesión activa o sin workplace
	# No construir de noche — los aldeanos deben dormir
	var _is_night_now: bool = gm.is_night() if gm else false
	if v.needs.energy > 30.0 and v.needs.age_category == "adult" and not _is_night_now:
		if _bm:
			# Primero: ¿hay sitios que necesiten recursos?
			var site_res = _bm.get_site_needing_resources()
			if site_res != null and not site_res.is_empty():
				var cs := ConstructionState.new(v, site_res)
				v._change_state(cs)
				v._idle_time = 0.0
				return
			
			# Segundo: ¿hay sitios listos para construir?
			var site_build = _bm.get_site_needing_builders()
			if site_build != null and not site_build.is_empty():
				var cs := ConstructionState.new(v, site_build)
				v._change_state(cs)
				v._idle_time = 0.0
				return
	
	# PRIORIDAD 5.5: Recoger pilas del suelo (DESPUÉS de construcción)
	# Cualquier aldeano sin trabajo profesional activo puede recoger pilas
	var _can_gather: bool = v.job == "idle" or (v.workplace_ref == null) or not v.workplace_ref.active
	if _can_gather:
		var pile_pos: Vector3 = v._find_nearest_ground_pile()
		if pile_pos != Vector3.ZERO:
			v._target_pos = pile_pos
			v._change_state(GatheringState.new(v))
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 6: Si lleva mucho idle, vagar cerca del campamento
	if v._idle_time > 10.0 and v.job == "idle":
		v._idle_time = 0.0
		if v.needs.age_category == "adult":
			var angle_r: float = randf() * TAU
			v._target_pos = v._camp_pos + Vector3(cos(angle_r), 0, sin(angle_r)) * randf_range(5, 15)
			if v._world:
				v._target_pos.y = v._world.get_height(v._target_pos.x, v._target_pos.z)
			v._change_state(WanderingState.new(v))
			v.state_timer = randf_range(4.0, 8.0)
			return
	
	# PRIORIDAD 7: Socializar
	var social_chance: float = 0.05
	if v.needs.villager_trait == VillagerNeeds3D.Trait.SOCIABLE: social_chance = 0.3
	elif v.needs.villager_trait == VillagerNeeds3D.Trait.NORMAL: social_chance = 0.10
	elif v.needs.villager_trait == VillagerNeeds3D.Trait.HARD_WORKER: social_chance = 0.02  # Mínimo 2% para no tener felicidad irrecuperable
	if randf() < social_chance:
		var partner_pos: Vector3 = v._find_idle_villager_pos()
		if partner_pos != Vector3.ZERO:
			v._target_pos = partner_pos
			v.state_timer = randf_range(3.0, 6.0)
			v._change_state(SocializingState.new(v))
			return
	
	# Vagar
	var angle: float = randf() * TAU
	var dist: float = randf_range(3.0, v.WANDER_RADIUS)
	v._target_pos = v._camp_pos + Vector3(cos(angle), 0, sin(angle)) * dist
	if v._world:
		# Removido is_water_at redundante (ya cubierto por move_toward_target)
		v._target_pos.y = v._world.get_height(v._target_pos.x, v._target_pos.z)
	v._change_state(WanderingState.new(v))
	v.state_timer = randf_range(4.0, 10.0)


func _find_building_with_food(villager: CharacterBody3D) -> Vector3:
	"""Buscar el edificio más cercano que tenga comida almacenada (granero > camp)."""
	if not _bm: return Vector3.ZERO
	var gm = villager._gm
	if not gm: return Vector3.ZERO
	
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = INF
	
	# Buscar solo graneros y camps, no ALL buildings
	var food_buildings: Array = []
	if _bm.has_method("get_buildings_of_type"):
		food_buildings.append_array(_bm.get_buildings_of_type("granary"))
		food_buildings.append_array(_bm.get_buildings_of_type("camp"))
	elif "placed_buildings" in _bm:
		for b in _bm.placed_buildings:
			if b.type in ["granary", "camp"]:
				food_buildings.append(b)
	
	for b in food_buildings:
		if not b.active: continue
		
		# Verificar que tiene comida
		var stored: Dictionary = b.stored
		var has_any_food: bool = false
		for res_key in stored:
			if res_key in gm.FOOD_TYPES and stored[res_key] > 0:
				has_any_food = true
				break
		if not has_any_food: continue
		
		var d: float = villager.global_position.distance_to(b.position)
		# Priorizar graneros (reducir distancia efectiva en 50%)
		if b.type == "granary":
			d *= 0.5
		if d < best_dist:
			best_dist = d
			best_pos = b.position
	
	return best_pos
