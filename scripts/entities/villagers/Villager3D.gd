class_name Villager3D
extends CharacterBody3D

# ══════════════════════════════════════════════════════════════════════════════
# Villager3D — Cerebro central del aldeano
# REGLA DE ORO: NUNCA dar recursos magicos (agua, comida, materiales).
# Si no hay fuente, el aldeano SUFRE. El jugador debe resolver (pozos, etc).
# ══════════════════════════════════════════════════════════════════════════════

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
	CRAFT_FETCHING, CRAFT_WORKING, CRAFT_DELIVERING,
	HUNTER_SEARCH, HUNTER_WALK, HUNTER_HUNT, HUNTER_RETURN,
	FISHER_SEARCH, FISHER_WALK, FISHER_FISH, FISHER_RETURN,
}

@warning_ignore("unused_signal")
signal before_death(node: CharacterBody3D)

const BASE_SPEED: float = 1.8
const ROAD_SPEED_MULT: float = 1.3
const ROAD_CHECK_DIST: float = 1.2
const ARRIVAL_DIST: float = 0.8
const WANDER_RADIUS: float = 30.0
const CHOP_DURATION: float = 6.0

# ── Umbrales de necesidades unificados (FIX L2) ───────────────────────────
# Usar SIEMPRE estas constantes en todos los states — nunca valores literales
const THIRST_CRITICAL: float = 15.0 # _check_schedule fuerza WaterState
const THIRST_URGENT: float = 20.0 # states internos interrumpen para beber
const HUNGER_CRITICAL: float = 20.0 # _check_schedule fuerza EatingState
const HUNGER_URGENT: float = 25.0 # states internos interrumpen para comer

## Logs de IA de los aldeanos. Apagados por defecto: con OS.is_debug_build() el editor
## imprimía cada decisión de cada aldeano. Se prenden con el ajuste de proyecto
## game/debug/ai_logs = true.
var AI_DEBUG: bool = bool(ProjectSettings.get_setting("game/debug/ai_logs", false))

const WOLF_DETECT_RANGE: float = 4.0
const WOLF_DETECT_INTERVAL: float = 0.5
var wolf_detect_timer: float = 0.0

var _on_road: bool = false
## Multiplicador de velocidad del cuadro (necesidades × camino), ver _run_state.
var _speed_mult: float = 1.0
var _road_waypoints: Array = []
var final_target: Vector3 = Vector3.ZERO
const MIN_ROAD_DIST: float = 5.0

## Arte nuevo (1-dic): el aldeano "de bloques" del estilo de docs/referencias/
## (tools/blender/salmar_personaje_bloques.py), sobre el mismo rig y animaciones.
## El anterior, de malla lisa, era villager_salmar.glb.
const VILLAGER_MODEL_MALE: String = "res://assets/characters/aldeano_bloques.glb"
## Escala del modelo: 0,88 da ~1,68 m (con 0,5 medían 0,95 m, la mitad de una puerta).
## La usan VillagerVisual, VillagerManager3D (vuelta de LOD), VillagerMultiMesh y LordMode.
const MODEL_SCALE: float = 0.88
## Menores de esta edad no trabajan, no acarrean ni van a la milicia.
const ADULT_AGE: float = 14.0

## Tamaño del cuerpo según la edad: un bebé mide un poco más de la mitad que un
## adulto y crece hasta los 14. Antes un recién nacido se veía como un adulto.
static func age_scale(age: float) -> float:
	return lerpf(0.55, 1.0, clampf(age / ADULT_AGE, 0.0, 1.0))

## Escala del modelo con la contextura propia (VillagerOutfit.build_for).
func body_scale_vec() -> Vector3:
	return VillagerOutfit.build_for(villager_name) * body_scale()

func body_scale() -> float:
	return MODEL_SCALE * age_scale(needs.age if needs else 20.0)

## Modelos de bloques por edad (tools/blender/salmar_personaje_bloques.py): el chico
## tiene la cabeza más grande (y age_scale lo achica), el anciano barba larga o chal
## y bastón.
const VILLAGER_MODEL_MALE_CHILD: String = "res://assets/characters/aldeano_nino_bloques.glb"
const VILLAGER_MODEL_FEMALE_CHILD: String = "res://assets/characters/aldeana_nino_bloques.glb"
const VILLAGER_MODEL_MALE_OLD: String = "res://assets/characters/aldeano_anciano_bloques.glb"
const VILLAGER_MODEL_FEMALE_OLD: String = "res://assets/characters/aldeana_anciano_bloques.glb"
const ELDER_AGE: float = 55.0
var _model_path_used: String = ""

## Armaduras de bloques (como en Farthest Frontier): cuero, cota de malla y placas.
const ARMOR_MODEL := {"leather": "cuero", "chainmail": "cota", "plate": "placas"}

static func model_for(gender: String, age: float, armor: String = "none") -> String:
	var f := gender == "female"
	if age < ADULT_AGE: return VILLAGER_MODEL_FEMALE_CHILD if f else VILLAGER_MODEL_MALE_CHILD
	if ARMOR_MODEL.has(armor):
		return "res://assets/characters/%s_%s_bloques.glb" % ["aldeana" if f else "aldeano", ARMOR_MODEL[armor]]
	if age >= ELDER_AGE: return VILLAGER_MODEL_FEMALE_OLD if f else VILLAGER_MODEL_MALE_OLD
	return VILLAGER_MODEL_FEMALE if f else VILLAGER_MODEL_MALE

## La armadura se ve solo mientras sirve en la milicia.
func model_path() -> String:
	return model_for(gender, needs.age if needs else 20.0, armor if is_militia else "none")

## Al crecer: escala nueva y, si cruzó los 14 o los 55, el modelo de su edad.
func apply_body_scale() -> void:
	if _model and _model_path_used != "" and model_path() != _model_path_used:
		_build_visual()
		return
	if _model: _model.scale = body_scale_vec()

## Mira la edad, no age_category: el C++ la recalcula recién al cambiar el día y un
## recién nacido figuraba como "adult" hasta entonces (salía a acarrear piedra).
func is_child() -> bool:
	return needs != null and needs.age < ADULT_AGE
## Aldeana con esqueleto propio (tools/blender/aldeana_esqueleto.py): el rig y las siete
## animaciones del aldeano, con su malla de vestido, delantal y cofia.
const VILLAGER_MODEL_FEMALE: String = "res://assets/characters/aldeana_bloques.glb"   ## arte nuevo (1-dic); antes aldeana_salmar.glb

var villager_name: String = ""
## Nombre de la madre (vacío en los que llegaron con el naufragio). Con esto se arman
## las familias para el duelo y la Crónica (Mourning, Chronicle).
var mother_name: String = ""
var gender: String = "male"
var state: State = State.IDLE
var state_timer: float = 0.0
var _target_pos: Vector3 = Vector3.ZERO
var job: String = "idle":
	set(value):
		if job == value:
			return
		job = value
		if _visual:
			_visual.refresh_outfit()   # el leñador se pone su gorro, el campesino el de paja
var workplace_ref = null
var skills: Dictionary = {}

# ── Wake-up flag (FIX L1) ────────────────────────────────────────────────
var _just_woke_up: bool = false

func gain_skill_xp(skill_name: String, amount: float = 1.0) -> float:
	# FIX R2: no guardar basura si skill_name está vacío
	if skill_name.is_empty():
		if AI_DEBUG:
			_vlog("⚠️ gain_skill_xp llamado con skill_name vacío — ignorando")
		return 1.0
	skills[skill_name] = skills.get(skill_name, 0.0) + amount
	return get_skill_speed_bonus(skill_name)

func get_skill_speed_bonus(skill_name: String) -> float:
	if skill_name.is_empty(): return 1.0
	var xp: float = skills.get(skill_name, 0.0)
	return 1.0 + minf(xp / 10.0 * 0.02, 0.20)

func get_skill_level(skill_name: String) -> int:
	return int(skills.get(skill_name, 0.0) / 10.0)

var needs = VillagerNeedsCpp.new()

var inventory: Dictionary = {}
var max_carry: int = 5

var _eat_cooldown: float = 0.0
var _drink_cooldown: float = 0.0
var is_alive: bool = true

var is_militia: bool = false:
	set(value):
		if is_militia == value:
			return
		is_militia = value
		if _visual:
			_visual.refresh_outfit()   # capacete y túnica de Salmar mientras sirve
var weapon: String = "fists"
var armor: String = "none"
var prev_job: String = ""
var prev_workplace = null

var home_pos: Vector3 = Vector3.ZERO
var home_ref = null

var _world: Node3D = null
var _main: Node = null
var _gm: Node = null
var _vm: Node = null
var fm: Node = null # Público — usado por FarmerState, ForagerState, etc.
var tm: Node = null # Público — usado por LumberjackState
var rm: Node = null # Público — usado por MinerState
var _bm: Node = null
var bpm: Node = null # Público — usado por ForagerState
var road_placer: Node = null # Usado por VillagerMovement — no renombrar
var _camp_pos: Vector3 = Vector3.ZERO
var idle_time: float = 0.0
var _is_resting_in_place: bool = false
var is_elevated: bool = false  ## True cuando el aldeano está elevado (ej: torre vigía). Bloquea TODO terrain-snap.

# Caché de agua cercana (FIX O1)
var _near_water_cache: bool = false
var _near_water_cache_frame: int = -999

var target_tree_idx: int = -1
var chop_timer: float = 0.0
var target_deposit_idx: int = -1
var mine_timer: float = 0.0
var last_food_name: String = ""
var last_food_icon: String = ""
var last_food_id: String = ""

var _model: Node3D = null
var anim_player: AnimationPlayer = null
var current_anim: String = ""
var _anim_timer: float = 0.0
var _state_time: float = 0.0
var name_label: Label3D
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

# Caché de contexto de necesidades reutilizable (FIX O2)
var _needs_ctx: Dictionary = {
	"is_night": false, "season": 0, "pop": 5,
	"has_home": false, "has_firewood": false,
	"hq": 0, "rain": false
}

# ── Contador de transiciones para detectar bucles (debug) ─────────────────
var _state_change_count: int = 0
var _last_state_log_frame: int = -1

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self )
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

	_food = VillagerFood.new(self )
	_work = VillagerWork.new(self )
	_visual = VillagerVisual.new(self )
	_decision = VillagerDecision.new(self )
	_combat = VillagerCombat.new(self )
	_movement = VillagerMovement.new(self )

	var traits = VillagerNeeds3D.Trait.values()
	needs.villager_trait = traits[randi() % traits.size()]
	needs.age = randf_range(18.0, 35.0)
	gender = str(get_meta("gender_preset")) if has_meta("gender_preset") else ("female" if randf() < 0.5 else "male")
	_build_visual()

	await get_tree().process_frame
	await get_tree().physics_frame

	# FIX R4: guard post-await — el nodo pudo haber sido removido durante el await
	if not is_inside_tree():
		if AI_DEBUG:
			print("[Villager3D] ⚠️ %s removido del árbol durante _ready await — abortando init" % villager_name)
		return

	if not _world:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	if not _world and AI_DEBUG:
		print("[Villager3D] ⚠️ %s no encontró _world — get_height fallará" % villager_name)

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

	# Si deserialize() ya restauró un estado (por ejemplo, durmiendo en su casa) no se
	# pisa: antes volvía a Idle sin exit() y el que dormía quedaba invisible al cargar.
	if current_state == null:
		current_state = IdleState.new(self )
		current_state.enter()

	if AI_DEBUG:
		print("[Villager3D] ✅ %s inicializado | job:%s | pos:(%.0f,%.0f,%.0f) | lod:%d" % [
			villager_name, job,
			global_position.x, global_position.y, global_position.z,
			_lod_level])

# ─────────────────────────────────────────────────────────────────────────────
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

	# ── LOD 2: simulación 8× throttled ──────────────────────────────────────
	if _lod_level == 2:
		if (frame % 8) == (get_instance_id() % 8):
			# FIX B9: clampear ai_delta para evitar spikes de lag
			var ai_delta: float = minf(delta * 8.0, 0.5)
			_build_needs_context_into_cache(gm)
			var tick_state: int = State.RESTING_SIT if (_is_resting_in_place or state == State.HOMELESS_RESTING) else state
			needs.tick(tick_state, ai_delta, _needs_ctx.is_night, _needs_ctx.season,
				_needs_ctx.has_home and not _rests_outdoors(), job != "idle", _needs_ctx.has_firewood,
				_needs_ctx.hq, _needs_ctx.pop, _needs_ctx.rain)
			_check_schedule_lod2()
			# Los lejanos también huyen de los lobos (antes solo LOD 0 y 1 los veían)
			_detect_wolves(ai_delta)
			if current_state:
				var result: VillagerState = current_state.physics_update(ai_delta)
				if result:
					_change_state(result)
			# En LOD2 este bloque corre 1 de cada 8 cuadros: la posición avanza con
			# ai_delta (el mismo tiempo que usan los estados), si no caminaban a 1/8.
			var spd: float = Vector2(velocity.x, velocity.z).length()
			if spd > 0.1:
				global_position += Vector3(velocity.x, 0, velocity.z) * ai_delta
				if not is_elevated and _world and _world.has_method("get_height_cached"):
					var ty: float = _world.get_height_cached(global_position.x, global_position.z)
					if is_finite(ty):
						global_position.y = ty
				velocity.x = 0
				velocity.z = 0
			if not global_position.is_finite() or global_position.y < -50.0:
				if AI_DEBUG:
					_vlog("🚨 Posición inválida en LOD2 — teleportando a camp")
				global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		return

	# ── AI frame (LOD 0 y 1) ────────────────────────────────────────────────
	if is_ai_frame:
		# FIX B9: clampear también en LOD 0/1
		var ai_delta: float = minf(delta * 4.0, 0.3)
		_build_needs_context_into_cache(gm)
		var tick_state: int = State.RESTING_SIT if (_is_resting_in_place or state == State.HOMELESS_RESTING) else state
		needs.tick(tick_state, ai_delta, _needs_ctx.is_night, _needs_ctx.season,
			_needs_ctx.has_home and not _rests_outdoors(), job != "idle", _needs_ctx.has_firewood,
			_needs_ctx.hq, _needs_ctx.pop, _needs_ctx.rain)

		_detect_wolves(ai_delta)
		_check_road_proximity()

		# FIX B2: _check_schedule devuelve un estado en vez de llamar _change_state directamente
		var schedule_state := _check_schedule()
		if schedule_state != null:
			if AI_DEBUG:
				_vlog("📅 Schedule forzó cambio: %s → %s" % [
					current_state.get_state_name() if current_state else "NONE",
					schedule_state.get_state_name()])
			_change_state(schedule_state)
			return # no ejecutar _run_state en el mismo frame

	var speed: float = BASE_SPEED * needs.get_speed_multiplier()
	if _on_road:
		speed *= ROAD_SPEED_MULT

	_run_state(delta, speed)

	# ── LOD 1: movimiento manual sin move_and_slide ──────────────────────────
	if _lod_level == 1:
		_update_animation(delta)
		var spd_flat: float = Vector2(velocity.x, velocity.z).length()
		if spd_flat > 0.1:
			global_position += Vector3(velocity.x, 0, velocity.z) * delta
			var dir := Vector3(velocity.x, 0, velocity.z).normalized()
			if dir.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 8.0 * delta)
		velocity.x = 0
		velocity.z = 0
		if is_ai_frame and _world and not is_elevated:
			var ty: float = _world.get_height_cached(global_position.x, global_position.z)
			if is_finite(ty):
				global_position.y = lerp(global_position.y, ty, 6.0 * delta * 4.0)
			if not global_position.is_finite() or global_position.y < -50.0:
				if AI_DEBUG:
					_vlog("🚨 Posición inválida en LOD1 — teleportando a camp")
				global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		return

	# ── LOD 0: física completa ───────────────────────────────────────────────
	if not global_position.is_finite() or global_position.y < -50.0:
		if AI_DEBUG:
			_vlog("🚨 Posición inválida en LOD0 — teleportando a camp")
		global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		velocity = Vector3.ZERO

	_update_animation(delta)

	if not velocity.is_finite():
		if AI_DEBUG:
			_vlog("⚠️ velocity NaN/Inf detectada — reseteando")
		velocity = Vector3.ZERO

	velocity.y = 0.0
	var spd_check: float = Vector2(velocity.x, velocity.z).length()
	if spd_check < 0.05:
		velocity.x = 0
		velocity.z = 0

	if spd_check > 0.05:
		move_and_slide()

	if _world and _world.has_method("get_height") and not is_elevated:
		var terrain_y: float = _world.get_height(global_position.x, global_position.z)
		if is_finite(terrain_y):
			global_position.y = terrain_y

# ─────────────────────────────────────────────────────────────────────────────
# FIX B2: _check_schedule DEVUELVE VillagerState? en vez de llamar _change_state
# Esto evita la doble transición de estado en el mismo frame
# ─────────────────────────────────────────────────────────────────────────────
func _check_schedule() -> VillagerState:
	# ── 1. Vigía: necesidades o fin de turno ──
	if state in [State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING]:
		if needs.hunger < HUNGER_CRITICAL or needs.thirst < THIRST_CRITICAL:
			_target_pos = home_pos
			return WalkingHomeState.new(self )
		if workplace_ref != null and not workplace_ref.is_empty():
			if not workplace_ref.night_guard and is_work_done_time():
				_target_pos = home_pos
				return WalkingHomeState.new(self )
		return null

	# ── 2. SUPERVIVENCIA — sed/hambre crítica ANTES de todo ──
	var _survival_blocked: bool = state in [
		State.SLEEPING,
		State.EATING, State.DRINKING,
		State.FETCHING_WATER, State.CARRYING_WATER, State.FETCHING_FOOD,
		State.FLEEING_WOLF, State.HIDING,
		State.MILITIA_FIGHTING, State.MILITIA_RETREATING]

	if not _survival_blocked:
		if needs.thirst < THIRST_CRITICAL and _drink_cooldown <= 0.0: # FIX L2 + cooldown
			var water_pos: Vector3 = _find_water_pos()
			var has_home_water: bool = home_ref != null and home_ref.stored.get("water", 0) > 0
			if has_home_water:
				water_pos = home_ref.position
			_is_resting_in_place = false
			_target_pos = water_pos
			if AI_DEBUG:
				var dist: float = global_position.distance_to(water_pos)
				var dest: String = "casa" if has_home_water else "busqueda"
				_vlog("🚰 Sed critica (%.1f) → WaterState dest=%s dist=%.0fm" % [needs.thirst, dest, dist])
			return WaterState.new(self )

		if needs.hunger < HUNGER_CRITICAL and _eat_cooldown <= 0.0: # FIX L2
			var eat_st = _try_eat()
			if eat_st != null:
				_is_resting_in_place = false
				if AI_DEBUG:
					_vlog("🍖 Hambre crítica (%.1f) → EatingState" % needs.hunger)
				return eat_st
			_eat_cooldown = 10.0

	# ── 2.5. Frío: en otoño e invierno, el que se queda sin calor vuelve a casa a
	# calentarse (WarmingState). Sin esto, una jornada de invierno al aire libre mataba.
	if not _survival_blocked and not (current_state is WarmingState) \
			and state not in [State.SLEEPING, State.RESTING_SIT, State.EATING, State.WALKING_HOME]:
		var season_now: int = Presagios.cold_season(int(_gm.season)) if _gm else 0
		if WarmingState.should_seek(needs.warmth, season_now, home_ref != null and home_ref.active):
			_is_resting_in_place = false
			return WarmingState.new(self)

	# ── 3. Descanso por agotamiento ──
	var coll_threshold: float = 12.0 if needs.villager_trait == VillagerNeeds3D.Trait.HARD_WORKER else 20.0
	if needs.energy <= coll_threshold and state != State.RESTING_SIT and state != State.SLEEPING:
		velocity = Vector3.ZERO
		_is_resting_in_place = true
		return null
	if _is_resting_in_place and needs.energy > coll_threshold + 10.0:
		_is_resting_in_place = false

	# ── 3.5. Beber de paso — FIX B6: solo si alive, FIX O1: usar caché ──
	if is_alive:
		var _is_static: bool = state in [
			State.SLEEPING, State.RESTING_SIT, State.HOMELESS_RESTING,
			State.EATING, State.DRINKING, State.EXHAUSTED, State.IDLE]
		if needs.thirst < 40.0 and _drink_cooldown <= 0.0 and not _is_static:
			var frame: int = Engine.get_physics_frames()
			# FIX O1: caché de agua — recalcular solo cada ~20 frames por aldeano
			if frame - _near_water_cache_frame > 20:
				_near_water_cache = false
				if _world and _world.has_method("is_freshwater_at"):
					# Reducido de 9 puntos a 2 para ahorrar llamadas
					if _world.is_freshwater_at(global_position.x, global_position.z) or \
					   _world.is_freshwater_at(global_position.x + 2.0, global_position.z):
						_near_water_cache = true
				_near_water_cache_frame = frame
			if _near_water_cache:
				needs.drink(30.0)
				_drink_cooldown = 30.0

	# ── 4. No interrumpir estados protegidos ──
	# FIX M3: añadidos GATHERING_* a la lista de no-interrumpir
	if state in [State.SLEEPING, State.HOMELESS_RESTING, State.EATING, State.DRINKING,
		State.RESTING_SIT, State.EXHAUSTED, State.FLEEING_WOLF, State.HIDING,
		State.IDLE, State.WALKING_HOME, State.DEPOSITING, State.FETCHING_HOME,
		State.FETCHING_WATER, State.CARRYING_WATER, State.FETCHING_FOOD,
		State.HAULING_TO_SITE, State.CONSTRUCTING,
		State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING,
		State.MILITIA_RALLYING, State.MILITIA_PATROLLING, State.MILITIA_ENGAGING,
		State.MILITIA_FIGHTING, State.MILITIA_RETREATING,
		State.GATHERING_WALK, State.GATHERING_PICKUP, State.GATHERING_RETURN]: # FIX M3
		return null

	var is_night_guard: bool = job == "watchman" and workplace_ref != null and workplace_ref.night_guard
	if not is_night_guard:
		if home_ref == null:
			if is_bed_time():
				return HomelessRestingState.new(self )
		elif is_work_done_time():
			var dist_home = global_position.distance_to(home_pos)
			if is_bed_time() or dist_home > 15.0:
				_target_pos = home_pos
				return WalkingHomeState.new(self )

	return null

# Versión simplificada para LOD 2 (sin road planning, sin animación)
func _check_schedule_lod2() -> void:
	var result := _check_schedule()
	if result != null:
		_change_state(result)

# ─────────────────────────────────────────────────────────────────────────────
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
	## Fin de jornada laboral — 2h antes de dormir para abastecer casa.
	var gm_ref = _gm
	if not gm_ref: return false
	# FIX L1: proteger primer ciclo post-sueño
	if _just_woke_up: return false
	var h: float = gm_ref.hour
	var work_end: float = 18.0
	var wake_h: float = 7.0
	if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD:
		work_end = 16.0; wake_h = 5.0
	elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL:
		work_end = 20.0; wake_h = 9.0
	# Edictos: la jornada larga suma una hora; el toque de queda manda a casa a las 17.
	work_end = EdictSystem.work_end_now(work_end)
	# El día de un funeral presidido se deja el trabajo a las 16.
	work_end = Mourning.work_end_now(work_end)
	return h >= work_end or h < wake_h

## Llamar desde SleepingState.exit() para resetear el flag de recién despertado
func on_wake_up() -> void:
	_just_woke_up = true
	# El flag se apaga tras 1 segundo de juego para dar tiempo al primer ciclo
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(func():
		if is_instance_valid(self):
			_just_woke_up = false
	)

# ─────────────────────────────────────────────────────────────────────────────
func _change_state(new_state: VillagerState) -> void:
	## Transicionar a un nuevo estado con lifecycle enter/exit.
	## Fuente ÚNICA de verdad: sincroniza current_state + enum state.
	if new_state == null:
		if AI_DEBUG:
			_vlog("⚠️ _change_state llamado con null — ignorando")
		return

	var old_name: String = current_state.get_state_name() if current_state else "NONE"
	var new_name: String = new_state.get_state_name()

	# Log de depuración de transición
	if AI_DEBUG:
		_state_change_count += 1
		var frame: int = Engine.get_physics_frames()
		# Silenciar transiciones WANDERING/SOCIALIZING (ruido)
		var _quiet_states: Array[String] = ["WANDERING", "SOCIALIZING"]
		if old_name not in _quiet_states and new_name not in _quiet_states:
			_vlog("🔀 [%d] %s → %s (state_time:%.1fs)" % [
				_state_change_count, old_name, new_name, _state_time])
		# Detectar posibles bucles de transición (>10 cambios en 1 segundo)
		if frame - _last_state_log_frame < 60 and _state_change_count % 10 == 0:
			_vlog("🚨 POSIBLE BUCLE DE ESTADOS — %d transiciones recientes" % _state_change_count)
		_last_state_log_frame = frame

	if current_state:
		current_state.exit()

	current_state = new_state
	_state_time = 0.0
	_is_resting_in_place = false
	_road_waypoints.clear()
	final_target = Vector3.ZERO
	_movement._last_planned_target = Vector3.ZERO

	# FIX B5: cancelar el NavigationAgent para evitar movimiento residual al estado anterior
	if _nav_agent:
		_nav_agent.target_position = global_position

	if current_state:
		current_state.enter()
		state = current_state.get_state_enum() as State

		# FIX O3: delegar la decisión de road planning al estado mismo
		if current_state.needs_road_routing():
			_plan_road_route(_target_pos)

# ─────────────────────────────────────────────────────────────────────────────
func _run_state(delta: float, speed: float) -> void:
	if not current_state: return
	# La velocidad calculada (cansancio, vejez, enfermedad por las necesidades del C++,
	# y +30 % sobre un camino) antes se descartaba: todos caminaban a BASE_SPEED y los
	# caminos no servían de nada. Se guarda como multiplicador y la aplica el movimiento.
	_speed_mult = clampf(speed / BASE_SPEED, 0.4, 1.6)

	# FIX B3: resetear _state_time si hay movimiento activo (no está atascado)
	if Vector2(velocity.x, velocity.z).length() > 0.1:
		_state_time = 0.0

	var stuck_threshold: float = current_state.get_stuck_timeout()
	if _state_time > stuck_threshold and not current_state.is_long_duration():
		var gm_ref = _gm
		if AI_DEBUG:
			_vlog("🆘 ATASCADO en '%s' por %.0fs (umbral:%.0fs) — forzando IdleState" % [
				current_state.get_state_name(), _state_time, stuck_threshold])
		if gm_ref and gm_ref.has_signal("game_notification"):
			gm_ref.game_notification.emit(
				"🆘 %s se atascó y necesita ayuda (%s)" % [villager_name, current_state.get_state_name()],
				"warning")
		state_timer = 1.0
		_set_visible(true)
		_change_state(IdleState.new(self ))
		# FIX L3: eliminar _sync_state_enum redundante — _change_state ya sincroniza
		return

	var new_st: VillagerState = current_state.physics_update(delta)
	if new_st:
		_change_state(new_st)

# FIX L3: _sync_state_enum sigue disponible para casos externos pero no se llama tras _change_state
func _sync_state_enum() -> void:
	## Sincronizar el enum State con el estado actual — O(1) via get_state_enum().
	if not current_state: return
	state = current_state.get_state_enum() as State

# ─────────────────────────────────────────────────────────────────────────────
# FIX O2: modifica _needs_ctx en lugar de crear un nuevo Dictionary cada frame
# ─────────────────────────────────────────────────────────────────────────────
func _build_needs_context_into_cache(gm: Node) -> void:
	var vm = _vm
	var has_home: bool = home_ref != null
	var hq: int = 0
	if has_home:
		var btype: String = home_ref.type
		if btype == "stone_house": hq = 3
		elif btype == "house": hq = 2
		elif btype == "hut": hq = 1
	_needs_ctx["is_night"] = gm.is_night() if gm else false
	_needs_ctx["season"] = gm.season if gm else 0
	# FIX B8: verificar que _vm y villagers existen antes de acceder
	_needs_ctx["pop"] = (_vm.villagers.size() if (_vm and _vm.get("villagers") != null) else 10)
	_needs_ctx["has_home"] = has_home
	_needs_ctx["has_firewood"] = has_home_wood()
	_needs_ctx["hq"] = hq
	_needs_ctx["rain"] = _ws.is_raining if _ws else false

# Mantener _build_needs_context como wrapper para compatibilidad con código externo
func _build_needs_context(gm: Node) -> Dictionary:
	_build_needs_context_into_cache(gm)
	return _needs_ctx

# ─────────────────────────────────────────────────────────────────────────────
func _decide_action() -> void: _decision.decide_action()

func _check_road_proximity() -> void: _movement.check_road_proximity()
func _detect_wolves(delta: float) -> void: _combat.detect_wolves(delta)

func recruit_militia(rally_point: Vector3 = Vector3.ZERO) -> bool:
	return _combat.recruit_militia(rally_point)

func dismiss_militia() -> void:
	_combat.dismiss_militia()

func take_damage(amount: float) -> void:
	if AI_DEBUG:
		_vlog("💥 Recibió %.1f de daño | health:%.1f" % [amount, needs.health])
	_combat.take_damage(amount)

func _try_eat() -> VillagerState: return _food.try_eat()

## Descansa donde se desplomó (o sin casa): a la intemperie. El C++ cuenta
## RESTING_SIT con casa como "adentro" (paredes y leña), aunque esté en la nieve; acá
## se le dice que no tiene casa mientras descansa afuera. La energía se recupera igual.
func _rests_outdoors() -> bool:
	if _is_resting_in_place or state == State.HOMELESS_RESTING:
		return home_ref == null or global_position.distance_to(home_ref.position) > 6.0
	return false
func _try_reserve_ration(r: Dictionary) -> void: _food.try_reserve_ration(r)
func _consume_food() -> void: _food.consume_food()

func _try_eat_in_place() -> bool:
	## Emite notificación de hambre crítica. No hace comer al aldeano en el lugar.
	## Renombrado internamente para reflejar su comportamiento real (FIX M2).
	_notify_hunger_if_critical()
	return false

func _notify_hunger_if_critical() -> void:
	if _gm and needs.hunger < 10.0:
		var now: float = _gm.day * 1440.0 + _gm.hour * 60.0
		if not _gm.has_meta("last_food_warn") or now - _gm.get_meta("last_food_warn") > 5.0:
			_gm.set_meta("last_food_warn", now)
			_gm.game_notification.emit(
				"⚠️ %s tiene hambre — ¡no hay comida!" % villager_name, "warning")

func _try_drink_in_place() -> bool:
	## DESHABILITADO — los aldeanos deben ir físicamente a beber.
	return false

func _die() -> void:
	if AI_DEBUG:
		_vlog("💀 MURIENDO | causa:%s | hunger:%.1f | thirst:%.1f | health:%.1f" % [
			needs.cause_of_death, needs.hunger, needs.thirst, needs.health])
	_combat.die()

# ─────────────────────────────────────────────────────────────────────────────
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

func _move_toward_target(delta: float, spd: float) -> void: _movement.move_toward_target(delta, spd * _speed_mult)
func _arrived() -> bool: return _movement.arrived()
func _plan_road_route(dest: Vector3) -> void: _movement.plan_road_route(dest)

func _set_visible(vis: bool) -> void:
	_visual.set_visible(vis)
	# FIX M4: gestionar name_label aquí o moverlo a VillagerVisual
	if name_label:
		name_label.visible = vis

func _build_visual() -> void: _visual.build_visual()
func _update_animation(delta: float) -> void: _visual.update_animation(delta)

# ─────────────────────────────────────────────────────────────────────────────
func _reconnect_workplace() -> void:
	## Reconectar trabajador a su edificio después de cargar partida.
	if job == "idle": return
	if not _bm:
		if AI_DEBUG:
			_vlog("⚠️ _reconnect_workplace: _bm es null — no se puede reconectar")
		return

	# FIX B7: usar null como sentinela en vez de Dictionary vacío
	var best = null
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

	# FIX B7: null check correcto — ya no llama .is_empty() en un Object
	if best != null:
		workplace_ref = best
		if self not in best.workers:
			best.workers.append(self )
		if AI_DEBUG:
			_vlog("🔧 Reconectado a %s (%.0fm)" % [best.data.get("name", best.type), best_dist])
		if _visual:
			match job:
				"lumberjack": _visual.attach_axe()
	else:
		if AI_DEBUG:
			_vlog("⚠️ No se encontró edificio para job:'%s' — forzando idle" % job)
		job = "idle"
		workplace_ref = null

# ─────────────────────────────────────────────────────────────────────────────
func serialize() -> Dictionary:
	# FIX B10: sincronizar enum antes de serializar
	_sync_state_enum()

	var home_building_idx: int = -1
	if home_ref != null and _bm and "placed_buildings" in _bm:
		for i in range(_bm.placed_buildings.size()):
			if _bm.placed_buildings[i] == home_ref:
				home_building_idx = i
				break

	# FIX R3: acceso seguro a State.keys()
	var state_keys: Array = State.keys()
	var state_name: String = state_keys[state] if state < state_keys.size() else "IDLE"

	return {
		"name": villager_name,
		"gender": gender,
		"mother": mother_name,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"home_pos": {"x": home_pos.x, "y": home_pos.y, "z": home_pos.z},
		"home_building_idx": home_building_idx,
		# La casa se ubica por POSICIÓN al cargar: el índice se corre porque los caminos
		# viven en placed_buildings y el serializador de edificios los descarta.
		"home_building_pos": ({"x": home_ref.position.x, "y": home_ref.position.y, "z": home_ref.position.z} if home_ref != null else {}),
		"job": job,
		"skills": skills.duplicate(),
		"inventory": inventory.duplicate(),
		"state": state_name,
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

# ─────────────────────────────────────────────────────────────────────────────
func deserialize(data: Dictionary) -> void:
	villager_name = data.get("name", "Aldeano")
	gender = data.get("gender", "male")
	mother_name = String(data.get("mother", ""))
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
	apply_body_scale()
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
	var hbp: Dictionary = data.get("home_building_pos", {})
	if not hbp.is_empty() and _bm and "placed_buildings" in _bm:
		var want := Vector3(hbp.get("x", 0.0), hbp.get("y", 0.0), hbp.get("z", 0.0))
		for i in range(_bm.placed_buildings.size()):
			var cand = _bm.placed_buildings[i]
			if cand.type in ["camp", "hut", "house", "stone_house"] and Vector2(cand.position.x, cand.position.z).distance_to(Vector2(want.x, want.z)) < 1.0:
				home_idx = i
				break
	if home_idx >= 0 and _bm and "placed_buildings" in _bm:
		if home_idx < _bm.placed_buildings.size():
			var building = _bm.placed_buildings[home_idx]
			if building.type in ["camp", "hut", "house", "stone_house"]:
				home_ref = building
				# FIX R1: verificar que el building tenga el campo occupants
				if building.get("occupants") != null:
					if self not in building.occupants:
						building.occupants.append(self )
				else:
					if AI_DEBUG:
						_vlog("⚠️ Deserialize: building '%s' no tiene campo occupants" % building.type)
			else:
				if AI_DEBUG:
					_vlog("⚠️ Deserialize: home_building_idx=%d apunta a '%s' (no es vivienda) — ignorando" % [
						home_idx, building.data.get("name", building.type)])
				home_ref = null
		else:
			if AI_DEBUG:
				_vlog("⚠️ Deserialize: home_building_idx=%d fuera de rango (%d edificios)" % [
					home_idx, _bm.placed_buildings.size()])

	# FIX B4: si el aldeano está idle con items en inventario, limpiarlos
	if job == "idle" and not inventory.is_empty():
		if AI_DEBUG:
			_vlog("⚠️ Deserialize: idle con inventario no vacío %s — limpiando" % str(inventory))
		var camp_building = _find_camp_building()
		if camp_building:
			for key in inventory:
				camp_building.stored[key] = camp_building.stored.get(key, 0) + inventory[key]
			if AI_DEBUG:
				_vlog("📦 Inventario idle depositado en camp: %s" % str(inventory))
		inventory.clear()

	if job != "idle":
		_reconnect_workplace()
	else:
		if AI_DEBUG and not inventory.is_empty():
			_vlog("⚠️ Inventario no limpiado tras deserialize idle (camp no encontrado)")

	var saved_state_name: String = data.get("state", "IDLE")
	if AI_DEBUG:
		_vlog("📂 Deserializando | job:%s | state:%s | hunger:%.1f | thirst:%.1f" % [
			job, saved_state_name, needs.hunger, needs.thirst])

	if saved_state_name == "SLEEPING":
		_change_state(SleepingState.new(self ))
	elif saved_state_name == "RESTING_SIT":
		_change_state(RestingSitState.new(self ))
	elif saved_state_name in ["MILITIA_RALLYING", "MILITIA_PATROLLING", "MILITIA_ENGAGING",
			"MILITIA_FIGHTING", "MILITIA_RETREATING"] and is_militia:
		var rally: Vector3 = RallyBanner.rally_point_or(_camp_pos)
		_change_state(MilitiaState.new(self , rally, weapon, armor))
	elif saved_state_name in ["WATCHMAN_CLIMBING", "WATCHMAN_GUARDING"] and job == "watchman":
		if workplace_ref != null and workplace_ref.active:
			_change_state(WatchmanState.new(self ))

	if _visual:
		_build_visual()

# ─────────────────────────────────────────────────────────────────────────────
## Busca el edificio de tipo "camp" más cercano para depositar inventario huérfano
func _find_camp_building():
	if not _bm: return null
	for b in _bm.placed_buildings:
		if b.active and b.type == "camp":
			return b
	return null

# ─────────────────────────────────────────────────────────────────────────────
# Logger interno — imprime solo en debug builds con contexto completo
# ─────────────────────────────────────────────────────────────────────────────
func _vlog(msg: String) -> void:
	if not AI_DEBUG: return
	var state_name: String = current_state.get_state_name() if current_state else "NONE"
	print("[👤 %s] %s | state:%s | hp:%.0f | hun:%.0f | thr:%.0f | en:%.0f | inv:%s" % [
		villager_name, msg, state_name,
		needs.health, needs.hunger, needs.thirst, needs.energy,
		_inv_str()])

func _inv_str() -> String:
	if inventory.is_empty(): return "∅"
	var parts: Array = []
	for k in inventory:
		if inventory[k] > 0:
			parts.append("%s:%d" % [k, inventory[k]])
	return "[%s]" % ", ".join(parts)