class_name VillagerDecision
extends RefCounted

var v: Variant # Referencia a Villager3D
var _bm: Node = null # Cache BuildingManager

func _init(villager) -> void:
	v = villager
	_bm = villager.get_node_or_null("/root/Main/BuildingManager")

func decide_action() -> void:
	# PRIORIDAD 0: NECESIDADES URGENTES (< 30%) — interrumpe TODO
	if v._eat_cooldown <= 0.0:
		if v.needs.hunger < 30.0:
			if v._food.try_reserve_home_ration():
				v._target_pos = v.home_pos
				v._change_state(FetchingFoodState.new(v))
				v.state = v.State.FETCHING_FOOD
				v._idle_time = 0.0
				return
			else:
				var old_state = v.state
				v._try_eat() # Intenta comer del bolsillo o almacén
				if v.state != old_state:
					v._idle_time = 0.0
					return  # Comió exitosamente (cambió de estado)
				# No pudo comer — NO retornar, dejar que caiga a otras prioridades
		if v.needs.thirst < 30.0:
			var target = v._find_water_pos()
			if not v.home_ref.is_empty() and v.home_ref.has("pantry") and v.home_ref["pantry"].get("water", 0) > 0:
				target = v.home_ref.get("position", v.global_position)
			v._target_pos = target
			v._change_state(WaterState.new(v))
			v.state = v.State.FETCHING_WATER
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 0.3: VIGÍA CON GUARDIA NOCTURNA — volver a la torre antes de dormir
	if v.job == "watchman" and not v.workplace_ref.is_empty() and v.workplace_ref.get("active", false):
		if v.workplace_ref.get("night_guard", false) and v.needs.hunger >= 25.0 and v.needs.thirst >= 25.0:
			v._change_state(WatchmanState.new(v))
			v.state = v.State.WATCHMAN_CLIMBING
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 0.5: DORMIR (respetar hora de dormir por trait)
	var gm = v._gm
	if gm:
		var h: float = gm.hour
		var bed_h: float = 20.0
		var wake_h: float = 7.0
		match v.needs.villager_trait:
			VillagerNeeds3D.Trait.EARLY_BIRD: bed_h = 18.0; wake_h = 5.0
			VillagerNeeds3D.Trait.NIGHT_OWL: bed_h = 22.0; wake_h = 9.0
		# Es hora de dormir si: hora >= bed_h O hora < wake_h (madrugada)
		var should_sleep: bool = h >= bed_h or h < wake_h
		# Vigías sin guardia nocturna duermen normalmente
		if should_sleep and (v.needs.energy < 95.0 or v._eat_cooldown > 0.0):
			# Bug #28 fix: caminar a casa primero, no dormir donde esté parado
			v._target_pos = v.home_pos
			v._change_state(WalkingHomeState.new(v))
			v.state = v.State.WALKING_HOME
			return
	
	# PRIORIDAD 1: Recoger pilas del suelo (solo aldeanos idle sin trabajo asignado)
	# Bug #49 fix: los trabajadores deben priorizar su trabajo, no detenerse por pilas
	if v.job == "idle":
		var pile_pos: Vector3 = v._find_nearest_ground_pile()
		if pile_pos != Vector3.ZERO:
			v._target_pos = pile_pos
			v._change_state(GatheringState.new(v))
			v.state = v.State.GATHERING_WALK
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 2: Comer si hambre < 50% (50% probabilidad de decidir comer)
	if v.needs.hunger < 50.0 and v._eat_cooldown <= 0.0:
		if randf() < 0.5: # El aldeano decide si quiere comer
			if v._food.try_reserve_home_ration():
				v._target_pos = v.home_pos
				v._change_state(FetchingFoodState.new(v))
				v.state = v.State.FETCHING_FOOD
				v._idle_time = 0.0
				return
			else:
				var old_state = v.state
				v._try_eat()
				if v.state != old_state:
					v._idle_time = 0.0
					return  # Comió exitosamente
	
	# PRIORIDAD 3: Beber si sed < 40
	if v.needs.thirst < 40.0:
		v._target_pos = v._find_water_pos()
		v._change_state(WaterState.new(v))
		v.state = v.State.FETCHING_WATER
		v._idle_time = 0.0
		return
	
	# PRIORIDAD 4: Abastecer Casa (Manor Lords style) — SOLO casas, NO campamento
	gm = v._gm
	var _home_type: String = v.home_ref.get("type", "")
	if gm and _home_type in ["hut", "house", "stone_house"] and v.home_ref.has("pantry"):
		var pantry: Dictionary = v.home_ref["pantry"]
		var storage_cap: Dictionary = v.home_ref.get("data", {}).get("storage", {})
		
		# Revisar qué falta (en orden de prioridad: agua, comida, leña)
		var FetchHomeScript = load("res://scripts/entities/states/FetchingHomeState.gd")
		if FetchHomeScript:
			# Bug #4 fix: verificar umbral mínimo para evitar loops cuando los recursos están casi 0
			# 1. Agua
			if pantry.get("water", 0) < storage_cap.get("water", 20) * 0.5 and gm.resources.get("water", 0) >= 2:
				v._change_state(FetchHomeScript.new(v, "water", v._find_water_pos()))
				v.state = v.State.FETCHING_HOME
				v._idle_time = 0.0
				return
			
			# 2. Comida
			if pantry.get("food", 0) < storage_cap.get("food", 20) * 0.5 and gm.resources.get("food", 0) >= 2:
				var target_pos = v.global_position # Default
				if _bm:
					var granary = _bm.get_nearest_building(v.global_position, "granary")
					if not granary.is_empty(): target_pos = granary.get("position", target_pos)
				v._change_state(FetchHomeScript.new(v, "food", target_pos))
				v.state = v.State.FETCHING_HOME
				v._idle_time = 0.0
				return
				
			# 3. Leña
			if pantry.get("wood", 0) < storage_cap.get("wood", 10) * 0.5 and gm.resources.get("wood", 0) >= 2:
				var target_pos = v.global_position # Default
				if _bm:
					var store = _bm.get_nearest_building(v.global_position, "storehouse")
					if not store.is_empty(): target_pos = store.get("position", target_pos)
				v._change_state(FetchHomeScript.new(v, "wood", target_pos))
				v.state = v.State.FETCHING_HOME
				v._idle_time = 0.0
				return

	
	# PRIORIDAD 4.5: Trabajo asignado (requiere choza activa)
	# Los trabajadores PRIORIZAN su profesión ANTES que la construcción
	if v.job != "idle" and not v.workplace_ref.is_empty() and v.workplace_ref.get("active", false) and v.needs.energy > 25.0:
		match v.job:
			"lumberjack":
				v._change_state(LumberjackState.new(v))
				v.state = v.State.LUMBERJACK_SEARCH
			"forager":
				v._change_state(ForagerState.new(v))
				v.state = v.State.FORAGER_SEARCH
			"farmer":
				v._change_state(FarmerState.new(v))
				v.state = v.State.FARMER_SEARCH
			"miner":
				v._change_state(MinerState.new(v))
				v.state = v.State.MINER_SEARCH
			"watchman":
				v._change_state(WatchmanState.new(v))
				v.state = v.State.WATCHMAN_CLIMBING
			_:
				pass # Profesión desconocida, caer al siguiente bloque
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
			var site_res: Dictionary = _bm.get_site_needing_resources()
			if not site_res.is_empty():
				var cs := ConstructionState.new(v, site_res)
				v._change_state(cs)
				v.state = v.State.HAULING_TO_SITE
				v._idle_time = 0.0
				return
			
			# Segundo: ¿hay sitios listos para construir?
			var site_build: Dictionary = _bm.get_site_needing_builders()
			if not site_build.is_empty():
				var cs := ConstructionState.new(v, site_build)
				v._change_state(cs)
				v.state = v.State.CONSTRUCTING
				v._idle_time = 0.0
				return
	
	# PRIORIDAD 6: Recolección pasiva (idle mucho tiempo → recolectar recursos del suelo)
	# Bug #3 fix: Solo si el aldeano NO tiene un trabajo asignado
	# Bug #27 fix: NO usar LumberjackState sin workplace — buscar pilas o vagar
	if v._idle_time > 10.0 and v.needs.energy > 30.0 and v.job == "idle":
		v._idle_time = 0.0
		if v.needs.age_category == "adult":
			# Buscar pilas de recursos en el suelo más lejanas
			var nearby_pile: Vector3 = v._find_nearest_ground_pile()
			if nearby_pile != Vector3.ZERO:
				v._target_pos = nearby_pile
				v._change_state(GatheringState.new(v))
				v.state = v.State.GATHERING_WALK
				return
			# Si no hay pilas, vagar cerca del campamento
			var angle_r: float = randf() * TAU
			v._target_pos = v._camp_pos + Vector3(cos(angle_r), 0, sin(angle_r)) * randf_range(5, 15)
			if v._world:
				v._target_pos.y = v._world.get_height(v._target_pos.x, v._target_pos.z)
			v._change_state(WanderingState.new(v))
			v.state = v.State.WANDERING
			v.state_timer = randf_range(4.0, 8.0)
			return
	
	# PRIORIDAD 7: Socializar
	var social_chance: float = 0.05
	if v.needs.villager_trait == VillagerNeeds3D.Trait.SOCIABLE: social_chance = 0.3
	elif v.needs.villager_trait == VillagerNeeds3D.Trait.NORMAL: social_chance = 0.10
	if randf() < social_chance:
		var partner_pos: Vector3 = v._find_idle_villager_pos()
		if partner_pos != Vector3.ZERO:
			v._target_pos = partner_pos
			v.state_timer = randf_range(3.0, 6.0)
			v._change_state(SocializingState.new(v))
			v.state = v.State.SOCIALIZING
			return
	
	# Vagar
	var angle: float = randf() * TAU
	var dist: float = randf_range(3.0, v.WANDER_RADIUS)
	v._target_pos = v._camp_pos + Vector3(cos(angle), 0, sin(angle)) * dist
	if v._world:
		if v._world.has_method("is_water_at") and v._world.is_water_at(v._target_pos.x, v._target_pos.z):
			v._target_pos = v.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		v._target_pos.y = v._world.get_height(v._target_pos.x, v._target_pos.z)
	v._change_state(WanderingState.new(v))
	v.state = v.State.WANDERING
	v.state_timer = randf_range(4.0, 10.0)
