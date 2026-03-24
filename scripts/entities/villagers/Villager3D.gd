class_name Villager3D
extends CharacterBody3D

enum State {
	IDLE, WANDERING, WALKING_HOME, SLEEPING, EATING, DRINKING,
	SOCIALIZING, EXHAUSTED, RESTING_SIT, HOMELESS_RESTING,
	GATHERING_WALK, GATHERING_PICKUP, GATHERING_RETURN,
	LUMBERJACK_SEARCH, LUMBERJACK_WALK, LUMBERJACK_CHOP, LUMBERJACK_RETURN,
	FETCHING_WATER, CARRYING_WATER,
	FETCHING_FOOD,
	DEPOSITING,
	FLEEING_WOLF, HIDING,
	HAULING_TO_SITE, CONSTRUCTING,
	FETCHING_HOME,
	FORAGER_SEARCH, FORAGER_WALK, FORAGER_GATHER, FORAGER_RETURN,
	FARMER_SEARCH, FARMER_WALK, FARMER_WORK, FARMER_RETURN,
	MINER_SEARCH, MINER_WALK, MINER_MINE, MINER_RETURN,
	MILITIA_RALLYING, MILITIA_PATROLLING, MILITIA_ENGAGING,
	MILITIA_FIGHTING, MILITIA_RETREATING,
	WATCHMAN_CLIMBING, WATCHMAN_GUARDING,
	CRAFT_FETCHING, CRAFT_WORKING,
	HUNTER_SEARCH, HUNTER_WALK, HUNTER_HUNT, HUNTER_RETURN,
}

@warning_ignore("unused_signal")
signal before_death(node: CharacterBody3D)

const BASE_SPEED: float = 1.8
const ROAD_SPEED_MULT: float = 1.3
const ROAD_CHECK_DIST: float = 1.2
const ARRIVAL_DIST: float = 0.8
const WANDER_RADIUS: float = 30.0
const CHOP_DURATION: float = 6.0

const AI_DEBUG: bool = true

const WOLF_DETECT_RANGE: float = 4.0
const WOLF_DETECT_INTERVAL: float = 0.5
@warning_ignore("unused_private_class_variable")
var _wolf_detect_timer: float = 0.0

var _on_road: bool = false
var _road_waypoints: Array = []
@warning_ignore("unused_private_class_variable")
var _final_target: Vector3 = Vector3.ZERO
const MIN_ROAD_DIST: float = 5.0

const VILLAGER_MODEL_MALE: String = "res://assets/characters/medieval_villager.glb"
const VILLAGER_MODEL_FEMALE: String = "res://assets/characters/medieval_villager_female.glb"

var villager_name: String = ""
var gender: String = "male"
var state: State = State.IDLE
var state_timer: float = 0.0
var _target_pos: Vector3 = Vector3.ZERO
var job: String = "idle"
var workplace_ref = null
var skills: Dictionary = {}

func gain_skill_xp(skill_name: String, amount: float = 1.0) -> float:
	skills[skill_name] = skills.get(skill_name, 0.0) + amount
	return get_skill_speed_bonus(skill_name)

func get_skill_speed_bonus(skill_name: String) -> float:
	var xp: float = skills.get(skill_name, 0.0)
	return 1.0 + minf(xp / 10.0 * 0.02, 0.20)

func get_skill_level(skill_name: String) -> int:
	return int(skills.get(skill_name, 0.0) / 10.0)

var needs = VillagerNeedsCpp.new()

var inventory: Dictionary = {}
var max_carry: int = 10

var _eat_cooldown: float = 0.0
var _drink_cooldown: float = 0.0
var is_alive: bool = true

var is_militia: bool = false
var weapon: String = "fists"
var armor: String = "none"
var _prev_job: String = ""
var _prev_workplace = null

var home_pos: Vector3 = Vector3.ZERO
var home_ref = null

var _world: Node3D = null
var _main: Node = null
var _gm: Node = null
var _vm: Node = null
@warning_ignore("unused_private_class_variable")
var _fm: Node = null
@warning_ignore("unused_private_class_variable")
var _tm: Node = null
@warning_ignore("unused_private_class_variable")
var _rm: Node = null
var _bm: Node = null
@warning_ignore("unused_private_class_variable")
var _bpm: Node = null
@warning_ignore("unused_private_class_variable")
var _road_placer: Node = null
var _camp_pos: Vector3 = Vector3.ZERO
@warning_ignore("unused_private_class_variable")
var _idle_time: float = 0.0
var _is_resting_in_place: bool = false

@warning_ignore("unused_private_class_variable")
var _target_tree_idx: int = -1
@warning_ignore("unused_private_class_variable")
var _chop_timer: float = 0.0
@warning_ignore("unused_private_class_variable")
var _target_deposit_idx: int = -1
@warning_ignore("unused_private_class_variable")
var _mine_timer: float = 0.0
@warning_ignore("unused_private_class_variable")
var _last_food_name: String = ""
@warning_ignore("unused_private_class_variable")
var _last_food_icon: String = ""
@warning_ignore("unused_private_class_variable")
var _last_food_id: String = ""

var _model: Node3D = null
@warning_ignore("unused_private_class_variable")
var _anim_player: AnimationPlayer = null
@warning_ignore("unused_private_class_variable")
var _current_anim: String = ""
var _anim_timer: float = 0.0
var _state_time: float = 0.0
@warning_ignore("unused_private_class_variable")
var _name_label: Label3D
var _nav_agent: NavigationAgent3D = null
var current_state: VillagerState = null
var _food: VillagerFood = null
var _work: VillagerWork = null
var _visual: VillagerVisual = null
var _decision: VillagerDecision = null
var _combat: VillagerCombat = null
var _movement: VillagerMovement = null

var _lod_level: int = 0
var _lod_time_offset: float = 0.0
var _ws: Node = null
var _tracker: Node = null

func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self)
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_tracker = get_node_or_null("/root/EntityTracker")
	_main = get_node_or_null("/root/Main")

	add_to_group("villagers")
	
	collision_layer = 2
	collision_mask = 4
	
	floor_max_angle = deg_to_rad(75.0)
	floor_snap_length = 0.5
	
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name = "NavAgent"
	_nav_agent.path_desired_distance = 1.5
	_nav_agent.target_desired_distance = 1.5
	_nav_agent.avoidance_enabled = false
	_nav_agent.radius = 0.5
	add_child(_nav_agent)
	
	_food = VillagerFood.new(self)
	_work = VillagerWork.new(self)
	_visual = VillagerVisual.new(self)
	_decision = VillagerDecision.new(self)
	_combat = VillagerCombat.new(self)
	_movement = VillagerMovement.new(self)
	
	var traits = VillagerNeeds3D.Trait.values()
	needs.villager_trait = traits[randi() % traits.size()]
	needs.age = randf_range(18.0, 35.0)
	gender = "male" if randf() > 0.5 else "female"
	_build_visual()
	
	await get_tree().process_frame
	await get_tree().physics_frame
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _camp_pos == Vector3.ZERO and _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
	
	var bm = _bm
	if bm and bm.has_method("get_camp_pos"):
		_camp_pos = bm.get_camp_pos()
	if home_pos == Vector3.ZERO:
		home_pos = _camp_pos
	state_timer = randf_range(0.5, 2.0)
	
	_lod_time_offset = fmod(float(get_instance_id()) * 0.618033988, 1.0) * TAU
	
	current_state = IdleState.new(self )
	current_state.enter()

func _physics_process(delta: float) -> void:
	if not current_state: return
	
	if not needs.is_alive:
		if is_alive:
			_die()
		return
	
	var gm = _gm
	if gm and gm.game_speed <= 0.0: return
	
	state_timer -= delta
	_anim_timer = fmod(_anim_timer + delta, TAU * 100.0)
	if not _is_resting_in_place:
		_state_time += delta
	if _eat_cooldown > 0.0: _eat_cooldown -= delta
	if _drink_cooldown > 0.0: _drink_cooldown -= delta
	
	var frame: int = Engine.get_physics_frames()
	var my_offset: int = get_instance_id() % 4
	var is_ai_frame: bool = (frame % 4) == my_offset
	
	if _lod_level == 2:
		if (frame % 8) == (get_instance_id() % 8):
			var ai_delta: float = delta * 8.0
			var is_night: bool = gm.is_night() if gm else false
			var season: int = gm.season if gm else 0
			var vm = _vm
			var pop: int = vm.villagers.size() if vm else 5
			var has_home: bool = home_ref != null
			var has_firewood: bool = has_home_wood()
			var hq: int = 0
			if has_home:
				var btype: String = home_ref.type
				if btype == "stone_house": hq = 3
				elif btype == "house": hq = 2
				elif btype == "hut": hq = 1
				else: hq = 0
			var rain: bool = _ws.is_raining if _ws else false
			var tick_state: int = state
			if _is_resting_in_place or state == State.HOMELESS_RESTING:
				tick_state = State.RESTING_SIT
			needs.tick(tick_state, ai_delta, is_night, season, has_home, job != "idle", has_firewood, hq, pop, rain)
			_check_schedule()
			if current_state:
				var result: VillagerState = current_state.physics_update(ai_delta)
				if result:
					_change_state(result)
			var spd: float = Vector2(velocity.x, velocity.z).length()
			if spd > 0.1:
				global_position += Vector3(velocity.x, 0, velocity.z) * ai_delta
				if _world and _world.has_method("get_height_cached"):
					var ty: float = _world.get_height_cached(global_position.x, global_position.z)
					if is_finite(ty):
						global_position.y = ty
				velocity.x = 0
				velocity.z = 0
			if not global_position.is_finite() or global_position.y < -50.0:
				global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		return
	
	if is_ai_frame:
		var ai_delta: float = delta * 4.0
		var is_night: bool = gm.is_night() if gm else false
		var season: int = gm.season if gm else 0
		var vm = _vm
		var pop: int = vm.villagers.size() if vm else 5
		
		var has_home: bool = home_ref != null
		var has_firewood: bool = has_home_wood()
		var hq: int = 0
		if has_home:
			var btype: String = home_ref.type
			if btype == "stone_house": hq = 3
			elif btype == "house": hq = 2
			elif btype == "hut": hq = 1
			else: hq = 0
		
		var rain: bool = _ws.is_raining if _ws else false
		var tick_state: int = state
		if _is_resting_in_place or state == State.HOMELESS_RESTING:
			tick_state = State.RESTING_SIT
		needs.tick(tick_state, ai_delta, is_night, season, has_home, job != "idle", has_firewood, hq, pop, rain)
		
		_detect_wolves(ai_delta)
		
		_check_road_proximity()
		_check_schedule()
	
	var speed: float = BASE_SPEED * needs.get_speed_multiplier()
	
	if _on_road:
		speed *= ROAD_SPEED_MULT
	
	_run_state(delta, speed)
	
	if _lod_level == 1:
		var spd_flat: float = Vector2(velocity.x, velocity.z).length()
		if spd_flat > 0.1:
			global_position += Vector3(velocity.x, 0, velocity.z) * delta
			var dir := Vector3(velocity.x, 0, velocity.z).normalized()
			if dir.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 8.0 * delta)
			if _model:
				var walk_t: float = _anim_timer * 6.0 + _lod_time_offset
				_model.position.y = abs(sin(walk_t)) * 0.015
				_model.rotation.z = sin(walk_t * 0.5) * 0.03
		else:
			if _model:
				var t: float = _anim_timer + _lod_time_offset
				_model.scale.y = 0.5 + sin(t * 2.0) * 0.008
				_model.rotation.z = sin(t * 0.7 + 1.3) * 0.026
				_model.position.y = sin(t * 1.5 + 2.7) * 0.004
		velocity.x = 0
		velocity.z = 0
		if is_ai_frame and _world and state != State.WATCHMAN_GUARDING:
			var ty: float = _world.get_height_cached(global_position.x, global_position.z)
			if is_finite(ty):
				global_position.y = lerp(global_position.y, ty, 6.0 * delta * 4.0)
			if not global_position.is_finite() or global_position.y < -50.0:
				global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		return
	
	if not global_position.is_finite() or global_position.y < -50.0:
		global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		velocity = Vector3.ZERO
	
	_update_animation(delta)
	
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	
	velocity.y = 0.0
	var spd_check: float = Vector2(velocity.x, velocity.z).length()
	if spd_check < 0.05:
		velocity.x = 0
		velocity.z = 0
	
	if spd_check > 0.05:
		move_and_slide()
	
	if _world and _world.has_method("get_height"):
		var terrain_y: float = _world.get_height(global_position.x, global_position.z)
		if is_finite(terrain_y):
			global_position.y = terrain_y

func _check_schedule() -> void:
	if state in [State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING]:
		if needs.hunger < 25.0 or needs.thirst < 25.0:
			_target_pos = home_pos
			_change_state(WalkingHomeState.new(self))
			return
		if workplace_ref != null and not workplace_ref.is_empty():
			if not workplace_ref.night_guard and is_work_done_time():
				_target_pos = home_pos
				_change_state(WalkingHomeState.new(self))
		return
	
	# El inventario, waypoints, y fase se preservan intactos.
	var coll_threshold: float = 12.0 if needs.villager_trait == VillagerNeeds3D.Trait.HARD_WORKER else 20.0
	if needs.energy <= coll_threshold and state != State.RESTING_SIT and state != State.SLEEPING:
		velocity = Vector3.ZERO
		if not _is_resting_in_place and AI_DEBUG:
			pass # print("[AI] %s: ⏸️ PAUSA por energía (E:%.0f) en %s — inv:%s" % [
				# villager_name, needs.energy,
				# current_state.get_state_name() if current_state else "?",
				# str(inventory) if not inventory.is_empty() else "vacío"])
		_is_resting_in_place = true
		return
	if _is_resting_in_place and needs.energy > coll_threshold + 10.0:
		_is_resting_in_place = false
		if AI_DEBUG:
			pass # print("[AI] %s: ▶️ REANUDA movimiento (E:%.0f) en %s — inv:%s" % [
				# villager_name, needs.energy,
				# current_state.get_state_name() if current_state else "?",
				# str(inventory) if not inventory.is_empty() else "vacío"])
	
	# ── 3. No interrumpir estados protegidos ──
	if state in [State.SLEEPING, State.HOMELESS_RESTING, State.EATING, State.DRINKING,
		State.RESTING_SIT, State.EXHAUSTED, State.FLEEING_WOLF, State.HIDING,
		State.IDLE, State.WALKING_HOME, State.DEPOSITING, State.FETCHING_HOME,
		State.FETCHING_WATER, State.CARRYING_WATER, State.FETCHING_FOOD,
		State.HAULING_TO_SITE, State.CONSTRUCTING,
		State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING,
		State.MILITIA_RALLYING, State.MILITIA_PATROLLING, State.MILITIA_ENGAGING,
		State.MILITIA_FIGHTING, State.MILITIA_RETREATING,
		State.LUMBERJACK_SEARCH, State.LUMBERJACK_WALK, State.LUMBERJACK_CHOP, State.LUMBERJACK_RETURN,
		State.MINER_SEARCH, State.MINER_WALK, State.MINER_MINE, State.MINER_RETURN,
		State.FORAGER_SEARCH, State.FORAGER_WALK, State.FORAGER_GATHER, State.FORAGER_RETURN,
		State.FARMER_WALK, State.FARMER_RETURN,
		State.CRAFT_FETCHING, State.CRAFT_WORKING]:
		return
	
	var is_night_guard: bool = job == "watchman" and workplace_ref != null and workplace_ref.night_guard
	if not is_night_guard:
		if home_ref == null:
			if is_bed_time():
				_change_state(HomelessRestingState.new(self))
		elif is_work_done_time():
			var dist_home = global_position.distance_to(home_pos)
			if is_bed_time() or dist_home > 15.0:
				_target_pos = home_pos
				_change_state(WalkingHomeState.new(self))

func is_bed_time() -> bool:
	var gm_ref = _gm
	if not gm_ref: return false
	var h: float = gm_ref.hour
	var bed_h: float = 20.0
	var wake_h: float = 7.0
	if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD:
		bed_h = 18.0; wake_h = 5.0
	elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL:
		bed_h = 22.0; wake_h = 9.0
	return h >= bed_h or h < wake_h

func is_work_done_time() -> bool:
	"""Fin de jornada laboral — 2h antes de dormir para abastecer casa."""
	var gm_ref = _gm
	if not gm_ref: return false
	var h: float = gm_ref.hour
	var work_end: float = 18.0
	var wake_h: float = 7.0
	if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD:
		work_end = 16.0; wake_h = 5.0
	elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL:
		work_end = 20.0; wake_h = 9.0
	return h >= work_end or h < wake_h

func _change_state(new_state: VillagerState) -> void:
	"""Transicionar a un nuevo estado con lifecycle enter/exit.
	Fuente ÚNICA de verdad: sincroniza current_state + enum state."""
	var old_name: String = current_state.get_state_name() if current_state else "NONE"
	if current_state:
		current_state.exit()
	current_state = new_state
	_state_time = 0.0
	_is_resting_in_place = false
	if AI_DEBUG:
		var new_name: String = new_state.get_state_name() if new_state else "NONE"
		var inv_str: String = str(inventory) if not inventory.is_empty() else ""
		pass # print("[AI] %s: %s → %s  E:%.0f H:%.0f T:%.0f %s" % [
			# villager_name, old_name, new_name,
			# needs.energy, needs.hunger, needs.thirst, inv_str])
	_road_waypoints.clear()
	_final_target = Vector3.ZERO
	_movement._last_planned_target = Vector3.ZERO
	if current_state:
		current_state.enter()
		state = current_state.get_state_enum() as State
		if state in [State.WALKING_HOME, State.FETCHING_FOOD, State.FETCHING_WATER,
			State.HAULING_TO_SITE, State.WANDERING, State.FETCHING_HOME,
			State.FLEEING_WOLF, State.FARMER_WALK, State.MINER_WALK,
			State.LUMBERJACK_WALK, State.FORAGER_WALK, State.GATHERING_WALK,
			State.GATHERING_RETURN, State.LUMBERJACK_RETURN, State.FORAGER_RETURN,
			State.FARMER_RETURN, State.MINER_RETURN]:
			_plan_road_route(_target_pos)

func _run_state(delta: float, _speed: float) -> void:
	if not current_state: return
	var stuck_threshold: float = 240.0
	if _state_time > stuck_threshold and not current_state.is_long_duration():
		if OS.is_debug_build():
			pass # print("[Stuck] %s atascado en %s por %.0fs, forzando Idle (job=%s workplace=%s pos=%s)" % [
				# villager_name, current_state.get_state_name(), _state_time,
				# job, "Sí" if workplace_ref != null else "NO", global_position])
		var gm_ref = _gm
		if gm_ref and gm_ref.has_signal("game_notification"):
			gm_ref.game_notification.emit(
				"🆘 %s se atascó y necesita ayuda (%s)" % [villager_name, current_state.get_state_name()],
				"warning")
		state_timer = 1.0
		_set_visible(true)
		_change_state(IdleState.new(self ))
		_sync_state_enum()
		return
	var new_st: VillagerState = current_state.physics_update(delta)
	if new_st:
		_change_state(new_st)
		_sync_state_enum()

func _sync_state_enum() -> void:
	"""Sincronizar el enum State con el estado actual — O(1) via get_state_enum()."""
	if not current_state: return
	state = current_state.get_state_enum() as State

func _decide_action() -> void: _decision.decide_action()

func _check_road_proximity() -> void: _movement.check_road_proximity()
func _detect_wolves(delta: float) -> void: _combat.detect_wolves(delta)

func recruit_militia(rally_point: Vector3 = Vector3.ZERO) -> bool:
	return _combat.recruit_militia(rally_point)

func dismiss_militia() -> void:
	_combat.dismiss_militia()

func take_damage(amount: float) -> void:
	_combat.take_damage(amount)

func _try_eat() -> VillagerState: return _food.try_eat()
func _try_reserve_ration(r: Dictionary) -> void: _food.try_reserve_ration(r)
func _consume_food() -> void: _food.consume_food()

func _try_eat_in_place() -> bool:
	"""DESHABILITADO — los aldeanos deben ir físicamente a comer."""
	if _gm and needs.hunger < 10.0:
		var now: float = _gm.day * 1440.0 + _gm.hour * 60.0
		if not _gm.has_meta("last_food_warn") or now - _gm.get_meta("last_food_warn") > 5.0:
			_gm.set_meta("last_food_warn", now)
			_gm.game_notification.emit(
				"⚠️ %s tiene hambre — ¡no hay comida!" % villager_name, "warning")
	return false

func _try_drink_in_place() -> bool:
	"""DESHABILITADO — los aldeanos deben ir físicamente a beber."""
	return false

func _die() -> void: _combat.die()

func _find_tree_to_chop() -> void: _work.find_tree_to_chop()
func _fell_tree() -> void: _work.fell_tree()
func _spawn_wood_pile(pos: Vector3, amount: int) -> void: _work.spawn_resource_pile(pos, "wood", amount)
func _find_tree_pos() -> Vector3: return _work.find_tree_pos()
func _pickup_ground_resources() -> void: _work.pickup_ground_resources()
func _deposit_inventory() -> void: _work.deposit_inventory()
func _has_ground_resources_nearby() -> bool: return _work.has_ground_resources_nearby()
func _find_nearest_ground_pile() -> Vector3: return _work.find_nearest_ground_pile()
func _has_inventory() -> bool: return _work.has_inventory()
func _get_inventory_total() -> int: return _work.get_inventory_total()

func _find_water_pos() -> Vector3: return _movement.find_water_pos()
func _find_idle_villager_pos() -> Vector3: return _movement.find_idle_villager_pos()

func has_home_wood() -> bool:
	if home_ref == null: return false
	var stored = home_ref.stored
	if typeof(stored) != TYPE_DICTIONARY: return false
	return stored.get("wood", 0) > 0

func _move_toward_target(delta: float, spd: float) -> void: _movement.move_toward_target(delta, spd)
func _arrived() -> bool: return _movement.arrived()
func _plan_road_route(dest: Vector3) -> void: _movement.plan_road_route(dest)

func _set_visible(vis: bool) -> void:
	_visual.set_visible(vis)
	if _name_label:
		_name_label.visible = vis
func _build_visual() -> void: _visual.build_visual()
func _update_animation(delta: float) -> void: _visual.update_animation(delta)

func _reconnect_workplace() -> void:
	"""Reconectar trabajador a su edificio después de cargar partida."""
	if job == "idle": return
	if not _bm: return
	
	var best = {}
	var best_dist: float = 999.0
	for b in _bm.placed_buildings:
		if not b.active: continue
		var b_data: Dictionary = b.data
		if b_data.get("job_type", "") != job: continue
		var workers: Array = b.workers
		var max_workers: int
		if b.has("max_workers_override"):
			max_workers = b["max_workers_override"]
		else:
			max_workers = b_data.workers
		if max_workers <= 0: continue
		if workers.size() >= max_workers: continue
		var d: float = global_position.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	
	if not best.is_empty():
		workplace_ref = best
		if self not in best.workers:
			best["workers"].append(self )
		if _visual:
			match job:
				"lumberjack": _visual.attach_axe()
	else:
		job = "idle"
		workplace_ref = null

func serialize() -> Dictionary:
	var home_building_idx: int = -1
	if home_ref != null and _bm and "placed_buildings" in _bm:
		for i in range(_bm.placed_buildings.size()):
			if _bm.placed_buildings[i] == home_ref:
				home_building_idx = i
				break
	return {
		"name": villager_name,
		"gender": gender,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"home_pos": {"x": home_pos.x, "y": home_pos.y, "z": home_pos.z},
		"home_building_idx": home_building_idx,
		"job": job,
		"skills": skills.duplicate(),
		"inventory": inventory.duplicate(),
		"state": State.keys()[state],
		"needs": {
			"hunger": needs.hunger,
			"thirst": needs.thirst,
			"energy": needs.energy,
			"health": needs.health,
			"happiness": needs.happiness,
			"warmth": needs.warmth,
			"age": needs.age,
			"is_alive": needs.is_alive,
			"is_sick": needs.is_sick,
			"sickness_type": needs.sickness_type,
			"sickness_timer": needs.sickness_timer,
			"villager_trait": needs.villager_trait,
			"cause_of_death": needs.cause_of_death,
			"days_without_food": needs.days_without_food,
			"food_variety_bonus": needs.food_variety_bonus if "food_variety_bonus" in needs else 0.0,
		},
		"eat_cooldown": _eat_cooldown,
		"is_militia": is_militia,
		"weapon": weapon,
		"armor": armor,
	}

func deserialize(data: Dictionary) -> void:
	villager_name = data.get("name", "Aldeano")
	gender = data.get("gender", "male")
	job = data.get("job", "idle")
	skills = data.get("skills", {})
	inventory = data.get("inventory", {})
	_eat_cooldown = data.get("eat_cooldown", 0.0)
	
	var pos: Dictionary = data.get("position", {})
	global_position = Vector3(pos.get("x", 0), pos.get("y", 0), pos.get("z", 0))
	
	var n: Dictionary = data.get("needs", {})
	needs.hunger = n.get("hunger", 80.0)
	needs.thirst = n.get("thirst", 80.0)
	needs.energy = n.get("energy", 80.0)
	needs.health = n.get("health", 100.0)
	needs.happiness = n.get("happiness", 70.0)
	needs.warmth = n.get("warmth", 80.0)
	needs.age = n.get("age", 20.0)
	needs.is_alive = n.get("is_alive", true)
	needs.is_sick = n.get("is_sick", false)
	needs.sickness_type = n.get("sickness_type", "")
	needs.sickness_timer = n.get("sickness_timer", 0.0)
	needs.villager_trait = n.get("villager_trait", 0)
	needs.cause_of_death = n.get("cause_of_death", "")
	needs.days_without_food = n.get("days_without_food", 0)
	if "food_variety_bonus" in needs:
		needs.food_variety_bonus = n.get("food_variety_bonus", 0.0)
	
	is_alive = needs.is_alive
	
	is_militia = data.get("is_militia", false)
	weapon = data.get("weapon", "fists")
	armor = data.get("armor", "none")
	
	var hp: Dictionary = data.get("home_pos", {})
	if not hp.is_empty():
		home_pos = Vector3(hp.get("x", _camp_pos.x), hp.get("y", 0), hp.get("z", _camp_pos.z))
	
	var home_idx: int = data.get("home_building_idx", -1)
	if home_idx >= 0 and _bm and "placed_buildings" in _bm:
		if home_idx < _bm.placed_buildings.size():
			var building = _bm.placed_buildings[home_idx]
			home_ref = building
			if self not in building.occupants:
				building.occupants.append(self)
	
	if job != "idle":
		_reconnect_workplace()
	
	var saved_state_name: String = data.get("state", "IDLE")
	if saved_state_name == "SLEEPING":
		_change_state(SleepingState.new(self))
	elif saved_state_name == "RESTING_SIT":
		_change_state(RestingSitState.new(self))
	elif saved_state_name in ["MILITIA_RALLYING", "MILITIA_PATROLLING", "MILITIA_ENGAGING",
			"MILITIA_FIGHTING", "MILITIA_RETREATING"] and is_militia:
		var rally: Vector3 = _camp_pos
		_change_state(MilitiaState.new(self, rally, weapon, armor))
	elif saved_state_name in ["WATCHMAN_CLIMBING", "WATCHMAN_GUARDING"] and job == "watchman":
		if workplace_ref != null and workplace_ref.active:
			_change_state(WatchmanState.new(self))
	
	if _visual:
		_build_visual()
