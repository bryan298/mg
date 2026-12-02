class_name VillagerDecision
extends RefCounted

# ══════════════════════════════════════════════════════════════════════════════
# DECISIONES DE IA — Árbol de prioridades del aldeano
# ══════════════════════════════════════════════════════════════════════════════
#
# DISEÑO: Los aldeanos con job="idle" NO buscan trabajo automáticamente.
# Es RESPONSABILIDAD DEL JUGADOR asignarles un trabajo (leñador, minero,
# granjero, cazador, etc.) construyendo el edificio correspondiente.
#
# Si un aldeano idle no tiene pilas en el suelo ni construcciones pendientes,
# vagará y socializará — esto es INTENCIONAL, no es un bug.
# El jugador debe gestionar su fuerza laboral.
#
# PRIORIDADES (de mayor a menor):
#   0.5 — Sed urgente (<15)
#   0.6 — Hambre urgente (<30)
#   1   — Descansar (energía baja)
#   1.5 — Vigía (volver a torre)
#   2   — Comer si hambre <50
#   3   — Beber si sed <20
#   4   — Trabajo asignado (lumberjack, miner, farmer, hunter, etc.)
#   4.5 — Abastecer casa (agua, comida, leña)
#   5   — Construcción (llevar recursos / construir)
#   5.5 — Recoger pilas del suelo
#   6   — Vagar (si lleva mucho idle)
#   7   — Socializar
#   default — Vagar aleatorio
# ══════════════════════════════════════════════════════════════════════════════

const _FetchHomeScript = preload("res://scripts/entities/villagers/states/FetchingHomeState.gd")

var v: Villager3D
var _bm: Node = null

func _init(villager: Villager3D) -> void:
	v = villager
	var svc = villager.get_node_or_null("/root/Services")
	_bm = svc.building_manager if svc else villager.get_node_or_null("/root/Main/BuildingManager")

func decide_action() -> void:
	if not v.is_alive: return
	var _tag: String = "[🧠 %s]" % v.villager_name
	if v.AI_DEBUG:     # con OS.is_debug_build() imprimía cada decisión de cada aldeano en el editor
		print("%s decide_action() job=%s sed=%.0f hambre=%.0f energia=%.0f state=%s" % [
			_tag, v.job, v.needs.thirst, v.needs.hunger, v.needs.energy,
			v.current_state.get_state_name() if v.current_state else "NULL"])
	var gm = v._gm
	if gm:
		var is_night_guard: bool = v.job == "watchman" and v.workplace_ref != null and v.workplace_ref.night_guard
		if not is_night_guard:
			if v.home_ref == null:
				if v.is_bed_time():
					if OS.is_debug_build(): print("%s → DORMIR (sin casa, hora de dormir)" % _tag)
					v._change_state(HomelessRestingState.new(v))
					return
			else:
				if v.is_bed_time():
					if OS.is_debug_build(): print("%s → CASA (hora de dormir)" % _tag)
					v._target_pos = v.home_pos
					v._change_state(WalkingHomeState.new(v))
					return
	
	# PRIORIDAD 0.5: SED URGENTE — SIEMPRE se verifica (independiente de eat_cooldown)
	if v.needs.thirst < 15.0:
		var target = v._find_water_pos()
		if v.home_ref != null and v.home_ref.stored.get("water", 0) > 0:
			target = v.home_ref.position
		if OS.is_debug_build(): print("%s → AGUA URGENTE (sed=%.0f)" % [_tag, v.needs.thirst])
		v._target_pos = target
		v._change_state(WaterState.new(v))
		v.idle_time = 0.0
		return
	
	# PRIORIDAD 0.6: HAMBRE URGENTE (< 30%) — con cooldown
	if v._eat_cooldown <= 0.0 and v.needs.energy >= 5.0:
		var hunger_threshold: float = 30.0
		if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
			hunger_threshold = 40.0
		if v.needs.hunger < hunger_threshold:
			if v._food.try_reserve_home_ration():
				v._target_pos = v.home_pos
				v._change_state(FetchingFoodState.new(v))
				v.idle_time = 0.0
				return
			else:
				var eat_st = v._try_eat()
				if eat_st != null:
					v._change_state(eat_st)
					v.idle_time = 0.0
					return
				v._eat_cooldown = 5.0  # Corto — reintentar pronto si no hay comida
	
	# PRIORIDAD 1: DESCANSAR POR AGOTAMIENTO — energía muy baja
	# El inventario se PRESERVA al descansar (exit() ya no lo borra)
	var energy_rest_threshold: float = 20.0
	if v.needs.villager_trait == VillagerNeeds3D.Trait.HARD_WORKER:
		energy_rest_threshold = 12.0
	if v.needs.energy < energy_rest_threshold:
		if OS.is_debug_build(): print("%s → DESCANSAR (energía=%.0f < %.0f)" % [_tag, v.needs.energy, energy_rest_threshold])
		v.velocity = Vector3.ZERO
		v._change_state(RestingSitState.new(v))
		v.idle_time = 0.0
		return
	
	# PRIORIDAD 1.5: VIGÍA — volver a la torre solo si necesidades OK
	# Si necesidades bajas, caer a prioridades inferiores para atenderlas.
	if v.job == "watchman" and v.workplace_ref != null and v.workplace_ref.active:
		var _night_guard: bool = v.workplace_ref.night_guard if "night_guard" in v.workplace_ref else false
		var _off_duty: bool = (not _night_guard) and v.has_method("is_work_done_time") and v.is_work_done_time()
		
		if not _off_duty:
			if v.needs.hunger >= 30.0 and v.needs.thirst >= 20.0 and v.needs.energy >= 20.0:
				v._change_state(WatchmanState.new(v))
				v.idle_time = 0.0
				return
		# Vigía con necesidades bajas o off-duty — dejar caer a prioridades inferiores
		# para que pueda beber, comer, o descansar
	
	# El inventario se PRESERVA siempre — los estados manejan re-entrada con inventario
	
	# (Recoger pilas se hace DESPUÉS de construcción — ver PRIORIDAD 5.5)
	
	# PRIORIDAD 2: Comer si hambre < 50% (50% probabilidad de decidir comer)
	if v.needs.hunger < 50.0 and v._eat_cooldown <= 0.0:
		var has_food_stored: bool = false
		var _gm_food = v._gm
		if _gm_food:
			has_food_stored = _gm_food.resources.get("food", 0) > 0
		
		if not has_food_stored and v.job == "idle":
			if v._work and v._work.has_ground_food_nearby():
				var pile_pos: Vector3 = v._find_nearest_ground_pile()
				if pile_pos != Vector3.ZERO:
					v._target_pos = pile_pos
					v._change_state(GatheringState.new(v))
					v.idle_time = 0.0
					return
		
		if randf() < 0.5 or v.needs.hunger < 40.0:
			if v._food.try_reserve_home_ration():
				v._target_pos = v.home_pos
				v._change_state(FetchingFoodState.new(v))
				v.idle_time = 0.0
				return
			elif has_food_stored:
				var food_building_pos: Vector3 = _find_building_with_food(v)
				if food_building_pos != Vector3.ZERO:
					v._target_pos = food_building_pos
					v._change_state(FetchingFoodState.new(v))
					v.idle_time = 0.0
					return
			else:
				var eat_st = v._try_eat()
				if eat_st != null:
					v._change_state(eat_st)
					v.idle_time = 0.0
					return
	
	# PRIORIDAD 3: Beber si sed < 20 (umbral bajo para no interrumpir trabajo)
	if v.needs.thirst < 20.0:
		var target = v._find_water_pos()
		var _source_name: String = "río/pozo"
		if v.home_ref != null and v.home_ref.stored.get("water", 0) > 0:
			target = v.home_ref.position
			_source_name = "casa(water:%d)" % v.home_ref.stored.get("water", 0)
		v._target_pos = target
		v._change_state(WaterState.new(v))
		v.idle_time = 0.0
		return
	
	# PRIORIDAD 4: Trabajo asignado (requiere choza activa)
	if v.job != "idle" and v.workplace_ref != null and v.workplace_ref.active and v.needs.energy > 25.0:
		var _night_guard: bool = v.workplace_ref.night_guard if "night_guard" in v.workplace_ref else false
		var _off_duty: bool = (not _night_guard) and v.has_method("is_work_done_time") and v.is_work_done_time()
		
		if v.job == "watchman":
			if not _off_duty and v.needs.hunger >= 30.0 and v.needs.thirst >= 20.0:
				if OS.is_debug_build(): print("%s → VIGÍA" % _tag)
				v._change_state(WatchmanState.new(v))
				v.idle_time = 0.0
				return
		elif not _off_duty:
			var work_state: VillagerState = JobRegistry.create_work_state(v.job, v)
			if work_state:
				if OS.is_debug_build(): print("%s → TRABAJO (%s) off_duty=%s" % [_tag, v.job, _off_duty])
				v._change_state(work_state)
				v.idle_time = 0.0
				return
			else:
				if OS.is_debug_build(): print("%s ⚠️ JobRegistry no creó estado para job=%s" % [_tag, v.job])
		else:
			if OS.is_debug_build(): print("%s ⏸️ OFF-DUTY (job=%s, hora=%s)" % [_tag, v.job, str(v._gm.hour) if v._gm else "?"])
	
	# PRIORIDAD 4.5: Abastecer Casa
	var gm_home = v._gm
	var _home_type: String = v.home_ref.type if v.home_ref != null else ""
	if v.job == "watchman": pass
	elif gm_home and _home_type in ["hut", "house", "stone_house"] and not v.is_child():
		var someone_stocking: bool = false
		for occ in v.home_ref.occupants:
			if occ == v: continue
			if is_instance_valid(occ) and occ.is_alive and occ.state == v.State.FETCHING_HOME:
				someone_stocking = true
				break
		if not someone_stocking:
			var stored: Dictionary = v.home_ref.stored
			var storage_cap: Dictionary = v.home_ref.data.get("storage", {})
			
			if _FetchHomeScript:
				var water_cap: int = storage_cap.get("water", 20)
				if stored.get("water", 0) < water_cap * 0.5:
					var has_well: bool = _bm.has_well() if _bm and _bm.has_method("has_well") else false
					if has_well:
						v._change_state(_FetchHomeScript.new(v, "water", v._find_water_pos()))
						v.idle_time = 0.0
						return
				
				var home_food_total: int = 0
				for ft in ResourceManager.FOOD_TYPES:
					home_food_total += stored.get(ft, 0)
				if home_food_total < storage_cap.get("food", 20) * 0.5:
					var source_food: int = _count_source_food()
					if source_food >= 5:
						var target_pos = v.global_position
						if _bm:
							var food_bld = _bm.get_nearest_building(v.global_position, "granary")
							if food_bld == null:
								food_bld = _bm.get_nearest_building(v.global_position, "camp")
							if food_bld != null: target_pos = food_bld.position
						v._change_state(_FetchHomeScript.new(v, "food", target_pos))
						v.idle_time = 0.0
						return
					
				# 3. Leña
				if stored.get("wood", 0) < storage_cap.get("wood", 10) * 0.5 and gm_home.resources.get("wood", 0) >= 2:
					var target_pos = v.global_position
					if _bm:
						var wood_bld = _bm.get_nearest_building(v.global_position, "storehouse")
						if wood_bld == null:
							wood_bld = _bm.get_nearest_building(v.global_position, "camp")
						if wood_bld != null: target_pos = wood_bld.position
					v._change_state(_FetchHomeScript.new(v, "wood", target_pos))
					v.idle_time = 0.0
					return
	
	# PRIORIDAD 5: CONSTRUCCIÓN — primero levantar lo que ya tiene los materiales, después
	# acarrear. Al revés (como era), la obra del faro del día 1 (120 de piedra) se llevaba
	# a todos los desocupados acarreando y una choza con todo entregado esperó 10 días
	# a que alguien la armara (partida emulada del 2-dic).
	if v.needs.energy > 30.0 and v.needs.age_category == "adult" and not v.is_child() and not v.is_bed_time():
		if _bm:
			var site_build = _bm.get_site_needing_builders()
			if site_build != null and not site_build.is_empty():
				var cs := ConstructionState.new(v, site_build)
				v._change_state(cs)
				v.idle_time = 0.0
				return
			
			var site_res = _bm.get_site_needing_resources()
			if site_res != null and not site_res.is_empty():
				var cs := ConstructionState.new(v, site_res)
				v._change_state(cs)
				v.idle_time = 0.0
				return
	
	# PRIORIDAD 5.5: Recoger pilas del suelo (DESPUÉS de construcción)
	var _can_gather: bool = (v.job == "idle" or (v.workplace_ref == null) or not v.workplace_ref.active) and not v.is_child()
	if _can_gather:
		var pile_pos: Vector3 = v._find_nearest_ground_pile()
		if pile_pos != Vector3.ZERO:
			v._target_pos = pile_pos
			v._change_state(GatheringState.new(v))
			v.idle_time = 0.0
			return
	
	# PRIORIDAD 6: Si lleva mucho idle, vagar cerca del campamento
	if v.idle_time > 10.0 and v.job == "idle":
		v.idle_time = 0.0
		if v.needs.age_category == "adult":
			var angle_r: float = randf() * TAU
			v._target_pos = v._camp_pos + Vector3(cos(angle_r), 0, sin(angle_r)) * randf_range(5, 15)
			if v._world:
				v._target_pos.y = v._world.get_height(v._target_pos.x, v._target_pos.z)
			v._change_state(WanderingState.new(v))
			v.state_timer = randf_range(4.0, 8.0)
			return
	
	# PRIORIDAD 7: Socializar (NO si hambre crítica)
	if v.needs.hunger >= 15.0:
		var social_chance: float = 0.05
		if v.needs.villager_trait == VillagerNeeds3D.Trait.SOCIABLE: social_chance = 0.3
		elif v.needs.villager_trait == VillagerNeeds3D.Trait.NORMAL: social_chance = 0.10
		elif v.needs.villager_trait == VillagerNeeds3D.Trait.HARD_WORKER: social_chance = 0.02
		if randf() < social_chance:
			var partner_pos: Vector3 = v._find_idle_villager_pos()
			if partner_pos != Vector3.ZERO:
				v._target_pos = partner_pos
				v.state_timer = randf_range(3.0, 6.0)
				v._change_state(SocializingState.new(v))
				return
	
	var angle: float = randf() * TAU
	var dist: float = randf_range(3.0, v.WANDER_RADIUS)
	v._target_pos = v._camp_pos + Vector3(cos(angle), 0, sin(angle)) * dist
	if v._world:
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
		
		var stored: Dictionary = b.stored
		var has_any_food: bool = false
		for res_key in stored:
			if res_key in ResourceManager.FOOD_TYPES and stored[res_key] > 0:
				has_any_food = true
				break
		if not has_any_food: continue
		
		var d: float = villager.global_position.distance_to(b.position)
		if b.type == "granary":
			d *= 0.5
		if d < best_dist:
			best_dist = d
			best_pos = b.position
	
	return best_pos

func _count_source_food() -> int:
	"""Contar comida solo en buildings fuente (camp/granero), NO en casas."""
	if not _bm: return 0
	var total: int = 0
	for b in _bm.placed_buildings:
		if not b.active: continue
		if b.type not in ["camp", "granary"]: continue
		for ft in ResourceManager.FOOD_TYPES:
			total += b.stored.get(ft, 0)
	return total
