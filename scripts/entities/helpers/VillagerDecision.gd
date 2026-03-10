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
			else:
				v._try_eat() # Intenta comer del bolsillo o falla
			v._idle_time = 0.0
			return
		if v.needs.thirst < 30.0:
			v._target_pos = v._find_water_pos()
			v._change_state(WaterState.new(v))
			v.state = v.State.FETCHING_WATER
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 0.5: DORMIR (Si es de noche y no hay urgencias por resolver)
	var gm = v._gm
	if gm and gm.is_night():
		# Si la energía no está al máximo o si ya intentó comer y falló (cooldown activo)
		if v.needs.energy < 95.0 or v._eat_cooldown > 0.0:
			v._change_state(SleepingState.new(v))
			v.state = v.State.SLEEPING
			return
	
	# PRIORIDAD 1: Recoger pilas del suelo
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
			else:
				v._try_eat()
			v._idle_time = 0.0
			return
	
	# PRIORIDAD 3: Beber si sed < 40
	if v.needs.thirst < 40.0:
		v._target_pos = v._find_water_pos()
		v._change_state(WaterState.new(v))
		v.state = v.State.FETCHING_WATER
		v._idle_time = 0.0
		return
	
	# PRIORIDAD 4: Reabastecimiento de leña (otoño/invierno)
	gm = v._gm
	if gm and (gm.season == 2 or gm.season == 3): # AUTUMN or WINTER
		if not v.home_ref.is_empty() and v.home_ref.has("pantry"):
			var fw: int = v.home_ref["pantry"].get("firewood", 0)
			if fw < 3 and gm.resources.get("wood", 0) > 0:
				if gm.spend_resource("wood", 1):
					v.home_ref["pantry"]["firewood"] = fw + 1
					gm.emit_signal("notification",
						"🪵 %s preparó leña para su hogar" % v.villager_name, "info")
	
	# PRIORIDAD 4.5: CONSTRUCCIÓN — llevar recursos o construir
	if v.needs.energy > 30.0 and v.needs.age_category == "adult":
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
	
	# PRIORIDAD 5: Trabajo asignado como leñador (requiere choza)
	if v.job == "lumberjack" and not v.workplace_ref.is_empty() and v.needs.energy > 25.0:
		v._change_state(LumberjackState.new(v))
		v.state = v.State.LUMBERJACK_SEARCH
		v._idle_time = 0.0
		return
	
	# PRIORIDAD 6: Recolección pasiva (idle mucho tiempo → talar árbol)
	if v._idle_time > 10.0 and v.needs.energy > 30.0:
		v._idle_time = 0.0
		# Solo adultos
		if v.needs.age_category == "adult":
			var tree_pos: Vector3 = v._find_tree_pos()
			if tree_pos != Vector3.ZERO:
				v._target_pos = tree_pos
				var ls := LumberjackState.new(v)
				ls.phase = LumberjackState.Phase.WALK
				v._change_state(ls)
				v.state = v.State.LUMBERJACK_WALK
				if gm: gm.emit_signal("notification",
					"🪓 %s fue a recolectar madera (sin trabajo)" % v.villager_name, "info")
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
