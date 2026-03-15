class_name Villager3D
extends CharacterBody3D
## ═══════════════════════  Villager3D.gd ═══════════════════
##  IA COMPLETA del aldeano — todos los estados del 2D
## ══════════════════════════════════════════════════════════

enum State {
	IDLE, WANDERING, WALKING_HOME, SLEEPING, EATING, DRINKING,
	SOCIALIZING, EXHAUSTED, RESTING_SIT,
	# Recolección del suelo
	GATHERING_WALK, GATHERING_PICKUP, GATHERING_RETURN,
	# Leñador
	LUMBERJACK_SEARCH, LUMBERJACK_WALK, LUMBERJACK_CHOP, LUMBERJACK_RETURN,
	# Agua
	FETCHING_WATER, CARRYING_WATER,
	# Buscar comida
	FETCHING_FOOD,
	# Depositar recursos
	DEPOSITING,
	# Huir de lobos
	FLEEING_WOLF, HIDING,
	# Construcción
	HAULING_TO_SITE, CONSTRUCTING,
	# Abastecimiento de Casa
	FETCHING_HOME,
	# Recolector (Forager)
	FORAGER_SEARCH, FORAGER_WALK, FORAGER_GATHER, FORAGER_RETURN,
	# Granjero (Farmer)
	FARMER_SEARCH, FARMER_WALK, FARMER_WORK, FARMER_RETURN,
	# Minero (Miner)
	MINER_SEARCH, MINER_WALK, MINER_MINE, MINER_RETURN,
	# ═══ MILICIA (Fase 2) ═══
	MILITIA_RALLYING, MILITIA_PATROLLING, MILITIA_ENGAGING,
	MILITIA_FIGHTING, MILITIA_RETREATING,
	# ═══ VIGÍA (Fase 2) ═══
	WATCHMAN_CLIMBING, WATCHMAN_GUARDING,
}

signal before_death(node: CharacterBody3D)

const BASE_SPEED: float = 1.8
const ROAD_SPEED_MULT: float = 1.3   # 30% más rápido en caminos
const ROAD_CHECK_DIST: float = 1.2    # Distancia para considerarse "en camino"
const ARRIVAL_DIST: float = 0.8
const WANDER_RADIUS: float = 30.0
const CHOP_DURATION: float = 6.0

# ── Detección de lobos ───────────────────────────────────
const WOLF_DETECT_RANGE: float = 4.0 # Rango corto: lobo debe estar muy cerca para ser detectado
const WOLF_DETECT_INTERVAL: float = 0.5 # Cada cuánto escanear (performance)
var _wolf_detect_timer: float = 0.0

# ── Bonus de camino + waypoints ────────────────────
var _on_road: bool = false
var _road_waypoints: Array = []  # Waypoints intermedios por camino
var _final_target: Vector3 = Vector3.ZERO  # Destino real (después de waypoints)
const MIN_ROAD_DIST: float = 5.0   # Distancia mínima para considerar usar camino

# Modelos 3D del aldeano medieval
const VILLAGER_MODEL_MALE: String = "res://assets/characters/medieval_villager.glb"
const VILLAGER_MODEL_FEMALE: String = "res://assets/characters/medieval_villager_female.glb"

# ── Identidad ────────────────────────────────────────────
var villager_name: String = ""
var gender: String = "male"
var state: State = State.IDLE
var state_timer: float = 0.0
var _target_pos: Vector3 = Vector3.ZERO
var job: String = "idle"
var workplace_ref: Dictionary = {} # Referencia al edificio de trabajo (ej: choza de leñador)
var skills: Dictionary = {}

# ── Necesidades ──────────────────────────────────────────
var needs = VillagerNeedsCpp.new() # C++ GDExtension (10-30x faster than GDScript)

# ── Inventario (recursos para depositar) ─────────────────
var inventory: Dictionary = {} # {"wood": 3, "stone": 1, ...}
var max_carry: int = 10

# ── Bolsillo (items personales, NUNCA se depositan) ──────
var pocket: Dictionary = {} # {"food": [{"id": "berries", "icon": "🫐", "name": "Bayas"}], ...}
const MAX_POCKET_FOOD: int = 2 # Máximo raciones en bolsillo
var _eat_cooldown: float = 0.0 # Cooldown después de fallar al comer
var is_alive: bool = true

# ── Milicia / Combate (Fase 2) ───────────────────────────
var is_militia: bool = false
var weapon: String = "fists"    # ID del arma equipada (ver CombatData)
var armor: String = "none"     # ID de la armadura (ver CombatData)

# ── Hogar ────────────────────────────────────────────────
var home_pos: Vector3 = Vector3.ZERO
var home_ref: Dictionary = {}

# ── Referencias ──────────────────────────────────────────
var _world: Node3D = null
var _main: Node = null
var _gm: Node = null
var _vm: Node = null
var _fm: Node = null
var _tm: Node = null
var _rm: Node = null
var _bm: Node = null
var _bpm: Node = null
var _camp_pos: Vector3 = Vector3.ZERO
@warning_ignore("unused_private_class_variable")
var _idle_time: float = 0.0

# ── Leñador (accedidos por VillagerWork/LumberjackState) ──
var _target_tree_idx: int = -1
var _chop_timer: float = 0.0
# ── Minero (accedidos por MinerState) ──
var _target_deposit_idx: int = -1
var _mine_timer: float = 0.0
var _last_food_name: String = ""
var _last_food_icon: String = ""
var _last_food_id: String = ""

# ── Visual (accedidos por VillagerVisual helper) ────────────
var _model: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _anim_timer: float = 0.0
var _state_time: float = 0.0 # Anti-stuck: tiempo acumulado en estado actual
@warning_ignore("unused_private_class_variable")
var _name_label: Label3D
var _nav_agent: NavigationAgent3D = null
var current_state: VillagerState = null # State Machine
var _food: VillagerFood = null # Helper: comida
var _work: VillagerWork = null # Helper: trabajo/inventario
var _visual: VillagerVisual = null # Helper: visual/animación
var _decision: VillagerDecision = null # Helper: decisiones

# ── LOD (Level of Detail) para escalabilidad 500+ ─────
# 0 = Full: físicas completas + modelo + animaciones
# 1 = Simplified: posición directa, fake sway/walk, sin AnimationPlayer
# 2 = Logic-only: invisible, solo IA cada 8 frames
var _lod_level: int = 0
var _lod_time_offset: float = 0.0 # Offset único para fake animations (anti-sync)
var _ws: Node = null  # WeatherSystem — cacheado
var _tracker: Node = null  # EntityTracker — cacheado


func _ready() -> void:
	# Usar Services autoload si está disponible (centralizado, sin paths hardcodeados)
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_gm = svc.game_manager
		_tracker = svc.entity_tracker
		_vm = svc.villager_manager
		_fm = svc.food_manager
		_tm = svc.tree_manager
		_rm = svc.rock_manager
		_bm = svc.building_manager
		_bpm = svc.berry_patch_manager
		_ws = svc.weather_system
		_world = svc.world_generator
	
	# Fallback: get_node_or_null para nodos no cacheados
	_main = get_node_or_null("/root/Main")
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if not _tracker: _tracker = get_node_or_null("/root/EntityTracker")
	if _main:
		if not _vm: _vm = _main.get_node_or_null("VillagerManager")
		if not _fm: _fm = _main.get_node_or_null("FoodManager")
		if not _tm: _tm = _main.get_node_or_null("TreeManager")
		if not _rm: _rm = _main.get_node_or_null("RockManager")
		if not _bm: _bm = _main.get_node_or_null("BuildingManager")
		if not _bpm: _bpm = _main.get_node_or_null("BerryPatchManager")
		if not _ws: _ws = _main.get_node_or_null("WeatherSystem")
		if not _world: _world = _main.get_node_or_null("WorldGenerator")

	add_to_group("villagers")
	
	# Colisiones: Layer 2 (aldeanos), solo detectar Layer 1 (terreno/mundo)
	collision_layer = 2
	collision_mask = 1
	
	# Configurar CharacterBody3D para terreno irregular
	floor_max_angle = deg_to_rad(75.0) # Permitir pendientes pronunciadas
	floor_snap_length = 0.5 # Mantener pegado al suelo
	
	# NavigationAgent3D para pathfinding
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name = "NavAgent"
	_nav_agent.path_desired_distance = 1.5
	_nav_agent.target_desired_distance = 1.5
	_nav_agent.avoidance_enabled = false
	_nav_agent.radius = 0.5
	add_child(_nav_agent)
	
	# Inicializar helpers (ANTES de _build_visual)
	_food = VillagerFood.new(self )
	_work = VillagerWork.new(self )
	_visual = VillagerVisual.new(self )
	_decision = VillagerDecision.new(self )
	
	var traits = VillagerNeeds3D.Trait.values()
	needs.villager_trait = traits[randi() % traits.size()]
	needs.age = randf_range(18.0, 35.0)
	gender = "male" if randf() > 0.5 else "female"
	_build_visual()
	
	await get_tree().process_frame
	# Esperar a que el NavigationServer sincronice el mapa
	# Esto elimina los errores "invert: Condition det == 0 is true"
	await get_tree().physics_frame
	# Solo buscar _world si no fue inyectado por VillagerManager
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	
	# Solo actualizar _camp_pos si no fue pre-inyectado (sigue en ZERO)
	if _camp_pos == Vector3.ZERO and _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
	
	# Campamento como hogar
	var bm = _bm
	if bm and bm.has_method("get_camp_pos"):
		_camp_pos = bm.get_camp_pos()
	if home_pos == Vector3.ZERO:
		home_pos = _camp_pos
	state_timer = randf_range(0.5, 2.0)
	
	# LOD: offset único con golden ratio → distribución cuasi-perfecta entre NPCs
	_lod_time_offset = fmod(float(get_instance_id()) * 0.618033988, 1.0) * TAU
	
	# Inicializar State Machine
	current_state = IdleState.new(self )
	current_state.enter()


func _physics_process(delta: float) -> void:
	# No procesar hasta que _ready() complete sus awaits e inicialice la state machine
	if not current_state: return
	
	if not needs.is_alive:
		if is_alive:
			_die()
		return
	
	# Velocidad del juego — Engine.time_scale escala delta globalmente
	var gm = _gm
	if gm and gm.game_speed <= 0.0: return # Pausado
	# delta ya viene escalado por Engine.time_scale
	
	state_timer -= delta
	_anim_timer = fmod(_anim_timer + delta, TAU * 100.0) # Wrap para evitar overflow float
	_state_time += delta # Acumulador anti-stuck
	if _eat_cooldown > 0.0: _eat_cooldown -= delta
	
	# ══ STAGGERED AI: operaciones pesadas cada 4 frames ══
	# Cada aldeano tiene un offset diferente para distribuir la carga
	var frame: int = Engine.get_physics_frames()
	var my_offset: int = get_instance_id() % 4
	var is_ai_frame: bool = (frame % 4) == my_offset
	
	# ══ LOD 2: invisible, IA cada 8 frames ══
	if _lod_level == 2:
		if (frame % 8) == (get_instance_id() % 8):
			var ai_delta: float = delta * 8.0
			var is_night: bool = gm.is_night() if gm else false
			var season: int = gm.season if gm else 0
			var vm = _vm
			var pop: int = vm.villagers.size() if vm else 5
			var has_home: bool = not home_ref.is_empty()
			var has_firewood: bool = has_home_wood()
			var hq: int = 0
			if has_home:
				var btype: String = home_ref.get("type", "camp")
				if btype == "stone_house": hq = 3
				elif btype == "house": hq = 2
				else: hq = 1
			var rain: bool = _ws.is_raining if _ws else false
			needs.tick(state, ai_delta, is_night, season, has_home, job != "idle", has_firewood, hq, pop, rain)
			_check_schedule()
			if current_state:
				var result: VillagerState = current_state.physics_update(ai_delta)
				if result:
					_change_state(result)
			var spd: float = Vector2(velocity.x, velocity.z).length()
			if spd > 0.1:
				global_position += Vector3(velocity.x, 0, velocity.z) * ai_delta
				velocity.x = 0
				velocity.z = 0
		return
	
	if is_ai_frame:
		# Necesidades — solo cada 4 frames (multiplicar delta ×4)
		var ai_delta: float = delta * 4.0
		var is_night: bool = gm.is_night() if gm else false
		var season: int = gm.season if gm else 0
		var vm = _vm
		var pop: int = vm.villagers.size() if vm else 5
		
		var has_home: bool = not home_ref.is_empty()
		var has_firewood: bool = has_home_wood()
		var hq: int = 0
		if has_home:
			var btype: String = home_ref.get("type", "camp")
			if btype == "stone_house": hq = 3
			elif btype == "house": hq = 2
			elif btype == "hut": hq = 1
			else: hq = 0 # camp
		
		var rain: bool = _ws.is_raining if _ws else false
		needs.tick(state, ai_delta, is_night, season, has_home, job != "idle", has_firewood, hq, pop, rain)
		
		# Detección de lobos (costoso)
		_detect_wolves(ai_delta)
		
		# Check de camino (para bonus de velocidad)
		_check_road_proximity()
		# Schedule
		_check_schedule()
	
	# Velocidad según needs (barato, cada frame)
	var speed: float = BASE_SPEED * needs.get_speed_multiplier()
	
	# Bonus de velocidad en caminos
	if _on_road:
		speed *= ROAD_SPEED_MULT
	
	# Máquina de estados — movimiento cada frame para fluidez
	_run_state(delta, speed)
	
	# ══ LOD 1: movimiento directo + fake life (sin AnimationPlayer) ══
	if _lod_level == 1:
		var spd_flat: float = Vector2(velocity.x, velocity.z).length()
		if spd_flat > 0.1:
			# Movimiento directo 1:1 (misma velocidad que LOD 0)
			global_position += Vector3(velocity.x, 0, velocity.z) * delta
			# Rotación suave hacia dirección de movimiento
			var dir := Vector3(velocity.x, 0, velocity.z).normalized()
			if dir.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 8.0 * delta)
			# Fake walk bob: bounce vertical que simula Walk animation
			if _model:
				var walk_t: float = _anim_timer * 6.0 + _lod_time_offset
				_model.position.y = abs(sin(walk_t)) * 0.015
				# Sway lateral al caminar
				_model.rotation.z = sin(walk_t * 0.5) * 0.03
		else:
			# Fake idle: breathing + sway (se ve VIVO, no estatua)
			if _model:
				var t: float = _anim_timer + _lod_time_offset
				# Respiración: escala Y sutil (±1.5%)
				_model.scale.y = 0.5 + sin(t * 2.0) * 0.008
				# Sway lateral (±1.5°)
				_model.rotation.z = sin(t * 0.7 + 1.3) * 0.026
				# Micro head bob
				_model.position.y = sin(t * 1.5 + 2.7) * 0.004
		velocity.x = 0
		velocity.z = 0
		# Terreno simplificado: solo cada 4 frames, con lerp suave
		if is_ai_frame and _world and state != State.WATCHMAN_GUARDING:
			var ty: float = _world.get_height_cached(global_position.x, global_position.z)
			if is_finite(ty):
				global_position.y = lerp(global_position.y, ty, 6.0 * delta * 4.0)
			if not global_position.is_finite() or global_position.y < -50.0:
				global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		return
	
	# ══ LOD 0: físicas completas (código original) ══
	# Safety check: resetear si posición es NaN o cayó demasiado
	if not global_position.is_finite() or global_position.y < -50.0:
		global_position = Vector3(_camp_pos.x, 0.0, _camp_pos.z)
		velocity = Vector3.ZERO
	
	# Animación
	_update_animation(delta)
	
	# Safety check final antes del motor físico
	if not velocity.is_finite():
		velocity = Vector3.ZERO
		
	# Evitar deslizamiento residual cuando está quieto
	var spd_check: float = Vector2(velocity.x, velocity.z).length()
	if spd_check < 0.05:
		velocity.x = 0
		velocity.z = 0
	else:
		move_and_slide()


# ════════════════════════════════════════════════════════════
#  SCHEDULE — SOLO interrupciones críticas que no pueden esperar a IDLE
#  ⚠️ NO duplicar lógica de VillagerDecision aquí
#  VillagerDecision es la ÚNICA fuente de decisiones cuando está IDLE
# ════════════════════════════════════════════════════════════

func _check_schedule() -> void:
	# ── 1. Vigía: bajar de torre por necesidades urgentes ──
	if state in [State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING]:
		if needs.hunger < 25.0 or needs.thirst < 25.0:
			_target_pos = home_pos
			_change_state(WalkingHomeState.new(self))
			return
		if not workplace_ref.get("night_guard", false) and is_bed_time():
			_target_pos = home_pos
			_change_state(WalkingHomeState.new(self))
		return  # Vigía tiene su propia lógica, no procesar más
	
	# ── 2. Colapso por agotamiento (energy ≤ 5) — no puede ni caminar ──
	if needs.energy <= 5.0 and state != State.RESTING_SIT and state != State.SLEEPING:
		velocity = Vector3.ZERO
		state_timer = randf_range(10.0, 20.0)
		_change_state(RestingSitState.new(self))
		return
	
	# ── 2.5 Hambre/sed CRÍTICA (< 15) — emergencia que interrumpe trabajo ──
	# Sin esto, un leñador puede morir de hambre/sed sin intentar comer/beber
	if needs.hunger < 15.0 and state != State.EATING and state != State.FETCHING_FOOD and _eat_cooldown <= 0.0:
		var eat_st = _try_eat()
		if eat_st != null:
			_change_state(eat_st)
			return
		_eat_cooldown = 20.0  # No reintentar cada frame
		# Si no pudo comer, ir a casa a ver si hay algo
		_target_pos = home_pos
		_change_state(WalkingHomeState.new(self))
		return
	if needs.thirst < 5.0 and state != State.FETCHING_WATER and state != State.DRINKING:
		_target_pos = _find_water_pos()
		_change_state(WaterState.new(self))
		return
	
	# ── 3. No interrumpir estados protegidos ──
	# Estos estados manejan su propia lógica de salida internamente.
	# HAULING/CONSTRUCTING: manejan bed_time interno (dejan terminar entrega)
	# WATCHMAN: maneja bed_time arriba (paso 1)
	if state in [State.SLEEPING, State.EATING, State.DRINKING,
		State.RESTING_SIT, State.EXHAUSTED, State.FLEEING_WOLF, State.HIDING,
		State.IDLE, State.WALKING_HOME, State.DEPOSITING, State.FETCHING_HOME,
		State.FETCHING_WATER, State.CARRYING_WATER, State.FETCHING_FOOD,
		State.HAULING_TO_SITE, State.CONSTRUCTING,
		State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING,
		State.MILITIA_RALLYING, State.MILITIA_PATROLLING, State.MILITIA_ENGAGING,
		State.MILITIA_FIGHTING, State.MILITIA_RETREATING]:
		return
	
	# ── 4. Hora de dormir — interrumpir estados activos (trabajo, vagar, etc.) ──
	if is_bed_time():
		var is_night_guard: bool = job == "watchman" and not workplace_ref.is_empty() and workplace_ref.get("night_guard", false)
		if not is_night_guard:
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


# ════════════════════════════════════════════════════════════
#  MÁQUINA DE ESTADOS (delegada a VillagerState)
# ════════════════════════════════════════════════════════════

func _change_state(new_state: VillagerState) -> void:
	"""Transicionar a un nuevo estado con lifecycle enter/exit.
	Fuente ÚNICA de verdad: sincroniza current_state + enum state."""
	if current_state:
		current_state.exit()
	current_state = new_state
	_state_time = 0.0 # Reset anti-stuck timer
	# Limpiar waypoints de ruta anterior
	_road_waypoints.clear()
	if current_state:
		current_state.enter()
		# BUG-C1 fix: auto-sincronizar el enum state desde el objeto
		state = current_state.get_state_enum() as State
		# Planificar ruta por camino para TODOS los estados de movimiento
		if state in [State.WALKING_HOME, State.FETCHING_FOOD, State.FETCHING_WATER,
			State.HAULING_TO_SITE, State.WANDERING, State.FETCHING_HOME,
			State.FLEEING_WOLF, State.FARMER_WALK, State.MINER_WALK,
			State.LUMBERJACK_WALK, State.FORAGER_WALK, State.GATHERING_WALK,
			State.GATHERING_RETURN, State.LUMBERJACK_RETURN, State.FORAGER_RETURN,
			State.FARMER_RETURN, State.MINER_RETURN]:
			_plan_road_route(_target_pos)

func _run_state(delta: float, _speed: float) -> void:
	if not current_state: return
	# Anti-stuck: si un estado lleva > 120s sin transicionar, forzar Idle
	# EXCEPCIÓN: estados que legítimamente duran mucho (dormir, trabajo, milicia, vigía)
	if _state_time > 120.0 and state not in [State.SLEEPING, State.RESTING_SIT, State.HIDING,
		State.MILITIA_RALLYING, State.MILITIA_PATROLLING, State.MILITIA_ENGAGING,
		State.MILITIA_FIGHTING, State.MILITIA_RETREATING,
		State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING,
		State.EATING, State.WALKING_HOME,
		State.FARMER_SEARCH, State.FARMER_WALK, State.FARMER_WORK, State.FARMER_RETURN,
		State.MINER_SEARCH, State.MINER_WALK, State.MINER_MINE, State.MINER_RETURN]:
		if OS.is_debug_build():
			print("[Stuck] %s atascado en %s por %.0fs, forzando Idle (job=%s workplace=%s pos=%s)" % [
				villager_name, current_state.get_state_name(), _state_time,
				job, "Sí" if not workplace_ref.is_empty() else "NO", global_position])
		state_timer = 1.0
		_set_visible(true) # Asegurar visible al forzar Idle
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


# ════════════════════════════════════════════════════════════
#  DECISIONES CUANDO ESTÁ IDLE
# ════════════════════════════════════════════════════════════

func _decide_action() -> void: _decision.decide_action()


# ════════════════════════════════════════════════════════════
#  DETECCIÓN DE CAMINO — bonus de velocidad
# ════════════════════════════════════════════════════════════

func _check_road_proximity() -> void:
	"""Verificar si estamos sobre un camino para aplicar bonus de velocidad — O(1) grid lookup."""
	_on_road = false
	var road_placer = _main.get_node_or_null("RoadPlacement") if _main else null
	if not road_placer: return
	if road_placer.has_method("is_on_road"):
		_on_road = road_placer.is_on_road(global_position.x, global_position.z)


# ════════════════════════════════════════════════════════════
#  DETECCIÓN DE LOBOS — huir al campamento
# ════════════════════════════════════════════════════════════

func _detect_wolves(delta: float) -> void:
	if state in [State.FLEEING_WOLF, State.HIDING,
		State.WATCHMAN_CLIMBING, State.WATCHMAN_GUARDING]:
		return
	# Aldeanos durmiendo DENTRO de casa → seguros (no detectar lobos)
	# Aldeanos durmiendo en camp (al aire libre) → vulnerables
	if state == State.SLEEPING:
		var ht: String = home_ref.get("type", "")
		if ht in ["hut", "house", "stone_house"]:
			return  # Dentro de casa, lobo no puede entrar
	
	_wolf_detect_timer -= delta
	if _wolf_detect_timer > 0.0: return
	_wolf_detect_timer = WOLF_DETECT_INTERVAL
	
	# Usar EntityTracker spatial hash (cacheado)
	var nearest_wolf: Node = null
	var tracker = _tracker
	if tracker:
		var nearby_wolves: Array = tracker.get_nearby(global_position, WOLF_DETECT_RANGE, "wolves")
		var nearest_dist: float = WOLF_DETECT_RANGE
		for wolf in nearby_wolves:
			if not is_instance_valid(wolf) or not wolf.is_alive: continue
			if wolf.state in [wolf.WolfState.STALKING, wolf.WolfState.CIRCLING, wolf.WolfState.CHASING, wolf.WolfState.ATTACKING]:
				var dist: float = global_position.distance_to(wolf.global_position)
				if dist < nearest_dist:
					nearest_wolf = wolf
					nearest_dist = dist
	else:
		# Fallback
		var wolves = get_tree().get_nodes_in_group("wolves")
		var nearest_dist: float = WOLF_DETECT_RANGE
		for wolf in wolves:
			if not is_instance_valid(wolf) or not wolf.is_alive: continue
			if wolf.state in [wolf.WolfState.STALKING, wolf.WolfState.CIRCLING, wolf.WolfState.CHASING, wolf.WolfState.ATTACKING]:
				var dist: float = global_position.distance_to(wolf.global_position)
				if dist < nearest_dist:
					nearest_wolf = wolf
					nearest_dist = dist
	
	if nearest_wolf:
		# ═══ MILICIA: pelear en vez de huir ═══
		if is_militia:
			# Ya está en MilitiaState → no interrumpir
			if state in [State.MILITIA_RALLYING, State.MILITIA_PATROLLING,
				State.MILITIA_ENGAGING, State.MILITIA_FIGHTING, State.MILITIA_RETREATING]:
				return
			# Activar combate de milicia
			var rally: Vector3 = _camp_pos
			_change_state(MilitiaState.new(self, rally, weapon, armor))
		else:
			_target_pos = _camp_pos
			_change_state(FleeingWolfState.new(self, nearest_wolf))

# ════════════════════════════════════════════════════════════
#  MILICIA — Reclutar / Despedir (Fase 2)
# ════════════════════════════════════════════════════════════

func recruit_militia(rally_point: Vector3 = Vector3.ZERO) -> bool:
	"""Reclutar a este aldeano como miliciano. Requiere cuartel con slots."""
	if is_militia: return false
	if not needs.is_alive: return false
	if state == State.SLEEPING: return false
	
	# ── Verificar cuartel ──
	if not _bm: return false
	var barracks: Dictionary = {}
	var total_slots: int = 0
	var current_militia: int = 0
	
	for b in _bm.placed_buildings:
		if b.get("type") == "barracks" and b.get("active", false):
			total_slots += b.get("data", {}).get("provides", {}).get("militia_slots", 6)
			if barracks.is_empty():
				barracks = b  # Usar el primer cuartel como rally point
	
	if barracks.is_empty():
		if _gm:
			_gm.game_notification.emit(
				"🏰 Se necesita un Cuartel para reclutar milicia", "warning")
		return false
	
	# Contar milicianos actuales
	if _vm:
		for v in _vm.villagers:
			if is_instance_valid(v) and v.is_militia:
				current_militia += 1
	
	if current_militia >= total_slots:
		if _gm:
			_gm.game_notification.emit(
				"🏰 Cuartel lleno (%d/%d milicianos)" % [current_militia, total_slots], "warning")
		return false
	
	is_militia = true
	
	# Auto-equipar la mejor arma disponible
	var built: Array[String] = []
	if _bm.has_method("get_built_types"):
		built = _bm.get_built_types()
	weapon = CombatData.get_best_weapon(built)
	armor = CombatData.get_best_armor(built)
	
	# Rally point = posición del cuartel
	var rally: Vector3 = rally_point if rally_point != Vector3.ZERO else barracks["position"]
	_change_state(MilitiaState.new(self, rally, weapon, armor))
	
	return true


func dismiss_militia() -> void:
	"""Despedir a este aldeano de la milicia. Vuelve a su trabajo."""
	if not is_militia: return
	is_militia = false
	# El MilitiaState detectará is_militia=false y hará exit() automáticamente


func take_damage(amount: float) -> void:
	"""Recibir daño de enemigos. Centraliza lógica de damage."""
	if not is_alive: return
	var armor_def: float = CombatData.ARMORS.get(armor, {}).get("defense", 0)
	var final_dmg: float = maxf(amount - armor_def, 1.0)
	needs.health -= final_dmg
	if needs.health <= 0:
		needs.health = 0
		needs.is_alive = false
		# BUG-N2 fix: llamar _die() directamente en vez de delegar a _physics_process
		# porque set_physics_process(false) en _die() podría evitar que se llame
		_die()


# ════════════════════════════════════════════════════════════
#  DELEGADOS A HELPERS (VillagerFood, VillagerWork)
# ════════════════════════════════════════════════════════════

func _try_eat() -> VillagerState: return _food.try_eat()
func _try_reserve_ration(r: Dictionary) -> void: _food.try_reserve_ration(r)
func _consume_food() -> void: _food.consume_food()

func _die() -> void:
	if not is_alive: return # Bug #92 fix: guard contra doble muerte
	is_alive = false
	needs.is_alive = false # Bug #83 fix: sincronizar con needs para EntityTracker/WolfCombat
	# BUG-C3 fix: detener procesamiento de física INMEDIATAMENTE
	set_physics_process(false)
	# BUG-N3 fix: NO llamar set_process(false) aquí — el Tween de muerte lo necesita
	# Se desactivará process después de la animación de muerte
	before_death.emit(self )
	velocity = Vector3.ZERO
	if current_state:
		current_state.exit()
		current_state = null
	
	# BUG-NEW1 fix: limpiar reservas de comida de la pantry del hogar
	# Si el aldeano muere camino a comer, la reserva nunca se decrementaba
	if _food:
		_food.unreserve_home_ration()
	# BUG-NEW1b fix: liberar pilas de recursos reservadas
	if _work:
		_work.unreserve_pile()
		
	var gm = _gm
	var cod = needs.cause_of_death if needs.cause_of_death else "desconocida"
	var _show_logs: bool = _vm.DEBUG_LOGS if _vm else false
	if _show_logs:
		if OS.is_debug_build():
			print("\n☠️  [Muerte] %s HA FALLECIDO." % villager_name)
		if OS.is_debug_build():
			print("   Motivo crítico: %s" % cod)
		if gm:
			if OS.is_debug_build():
				print("   Día de la muerte: Día %d (%02d:00)" % [gm.day, int(gm.hour)])
		if OS.is_debug_build():
			print("──────────────────────────────────────────────────\n")
	if gm:
		gm.register_death(villager_name)
		gm.game_notification.emit("☠️ %s ha fallecido (%s)." % [villager_name, cod], "danger")
		
	if not home_ref.is_empty() and home_ref.has("occupants"):
		var occ: Array = home_ref["occupants"]
		if self in occ:
			occ.erase(self )
			
	if _bm and "placed_buildings" in _bm:
		for b in _bm.placed_buildings:
			if b.has("workers"):
				var workers: Array = b["workers"]
				if self in workers:
					workers.erase(self )
					# Si el edificio necesita trabajadores, buscar reemplazo
					var b_data: Dictionary = b.get("data", {})
					if b_data.get("job_type", "") != "" and _bm._construction:
						_bm._construction.auto_assign_worker(b)
	
	# Bug #67 fix: limpiar de construction sites (haulers/builders)
	if _bm and "construction_sites" in _bm:
		for site in _bm.construction_sites:
			if site.has("haulers"):
				var haulers: Array = site["haulers"]
				if self in haulers:
					haulers.erase(self)
			if site.has("builders"):
				var builders: Array = site["builders"]
				if self in builders:
					builders.erase(self)
	
	# Bug #97 fix: soltar inventario al suelo al morir (no perder recursos)
	if _work:
		for res_key in inventory:
			var amount: int = inventory.get(res_key, 0)
			if amount > 0:
				_work.spawn_resource_pile(global_position, res_key, amount)
		inventory.clear()

	# Limpiar referencia al workplace
	workplace_ref = {}
	
	# Quitar herramienta visual
	if _visual:
		_visual.detach_axe()
	
	# BUG-A5 fix: limpiar arma de milicia como fallback si exit() no se llamó
	var militia_weapon = get_node_or_null("MilitiaWeapon")
	if militia_weapon:
		militia_weapon.queue_free()
					
	_set_visible(true) # Asegurar visible (puede estar durmiendo/escondido)
	# EDGE-N1 fix: verificar que seguimos en el árbol antes de crear tween
	if is_inside_tree():
		var tween := create_tween()
		tween.tween_property(self, "rotation:x", -PI / 2, 0.4)
		tween.tween_property(self, "position:y", position.y - 0.5, 1.2)
		tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.5)
		# BUG-N3 fix: desactivar process DESPUÉS de la animación de muerte
		tween.finished.connect(func(): set_process(false))
	else:
		set_process(false)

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

func _find_water_pos() -> Vector3:
	var bm = _bm
	if bm and bm.has_method("has_well") and bm.has_well():
		return bm.get_well_pos()
	if _world and _world.has_method("get_nearest_water"):
		var water_pos: Vector3 = _world.get_nearest_water(global_position)
		# Quedarse en la ORILLA, no en el agua — retroceder desde el agua
		var dir: Vector3 = (water_pos - global_position).normalized()
		# Buscar punto seco retrocediendo desde el agua hacia el aldeano
		for step in range(3, 8):  # Probar 3u, 4u, 5u, 6u, 7u de distancia
			var edge_pos: Vector3 = water_pos - dir * float(step)
			if _world.has_method("is_water_at") and _world.is_water_at(edge_pos.x, edge_pos.z):
				continue  # Todavía en agua, retroceder más
			if _world.has_method("get_height"):
				edge_pos.y = _world.get_height(edge_pos.x, edge_pos.z)
			return edge_pos
		# Fallback: si todo está en agua, usar punto medio entre aldeano y agua
		var fallback: Vector3 = global_position.lerp(water_pos, 0.3)
		if _world.has_method("get_height"):
			fallback.y = _world.get_height(fallback.x, fallback.z)
		return fallback
	return _camp_pos

func _find_idle_villager_pos() -> Vector3:
	var vm = _vm
	if not vm: return Vector3.ZERO
	for v in vm.villagers:
		if v == self: continue
		if not is_instance_valid(v): continue
		# BUG-M11 fix: no socializar con aldeanos muertos
		if not v.is_alive: continue
		if v.state == State.IDLE or v.state == State.WANDERING:
			if global_position.distance_to(v.global_position) < 20.0:
				return v.global_position
	return Vector3.ZERO

func has_home_wood() -> bool:
	if home_ref.is_empty(): return false
	if not home_ref.has("pantry"): return false
	var pantry = home_ref["pantry"]
	if typeof(pantry) != TYPE_DICTIONARY: return false
	return pantry.get("wood", 0) > 0


# ════════════════════════════════════════════════════════════
#  MOVIMIENTO
# ════════════════════════════════════════════════════════════

func _move_toward_target(delta: float, spd: float) -> void:
	var actual_speed: float = spd * (0.6 if needs.health < 30.0 else 1.0)
	
	# Si hay waypoints de camino, moverse hacia el waypoint actual
	var current_target: Vector3 = _target_pos
	if not _road_waypoints.is_empty():
		current_target = _road_waypoints[0]
		# Verificar si llegamos al waypoint
		var wp_dist: float = Vector2(global_position.x, global_position.z).distance_to(
			Vector2(current_target.x, current_target.z))
		if wp_dist < ARRIVAL_DIST + 1.0:
			_road_waypoints.remove_at(0)
			if _road_waypoints.is_empty():
				# Waypoints terminados, ahora ir al destino final
				_target_pos = _final_target
				current_target = _final_target
				_final_target = Vector3.ZERO  # Reset para que _arrived() use _target_pos
			else:
				current_target = _road_waypoints[0]
	
	# Movimiento directo hacia el objetivo actual
	var dir: Vector3 = current_target - global_position
	dir.y = 0
	if dir.length() > ARRIVAL_DIST:
		dir = dir.normalized()
		velocity.x = dir.x * actual_speed
		velocity.z = dir.z * actual_speed
		# Evitar agua (cada 10 frames para suavidad)
		if _world and Engine.get_physics_frames() % 10 == 0:
			var next_x: float = global_position.x + dir.x * 3.0
			var next_z: float = global_position.z + dir.z * 3.0
			if _world.has_method("is_water_at") and _world.is_water_at(next_x, next_z):
				var old_vx: float = velocity.x
				velocity.x = velocity.z * 0.8
				velocity.z = -old_vx * 0.8
	else:
		velocity.x = 0
		velocity.z = 0


func _arrived() -> bool:
	# Si estamos siguiendo waypoints de camino, NO hemos llegado al destino final
	# (solo verificar contra el destino REAL, no contra el waypoint intermedio)
	var dest: Vector3 = _target_pos
	if not _road_waypoints.is_empty() or _final_target != Vector3.ZERO:
		if _final_target != Vector3.ZERO:
			dest = _final_target
	var flat := Vector2(global_position.x, global_position.z)
	var flat_t := Vector2(dest.x, dest.z)
	return flat.distance_to(flat_t) < ARRIVAL_DIST


func _plan_road_route(dest: Vector3) -> void:
	"""Planifica waypoints por camino si conviene. Llamar al asignar _target_pos."""
	_road_waypoints.clear()
	_final_target = dest
	
	# Solo planificar para distancias largas
	var direct_dist: float = Vector2(global_position.x, global_position.z).distance_to(
		Vector2(dest.x, dest.z))
	if direct_dist < MIN_ROAD_DIST:
		if OS.is_debug_build() and villager_name == "Nora":
			print("[Road] %s: dist %.1f < MIN_ROAD_DIST %.1f — skip" % [villager_name, direct_dist, MIN_ROAD_DIST])
		return
	
	var road_placer = _main.get_node_or_null("RoadPlacement") if _main else null
	if not road_placer:
		if OS.is_debug_build() and villager_name == "Nora":
			print("[Road] %s: NO road_placer encontrado! _main=%s" % [villager_name, str(_main)])
		return
	if not road_placer.has_method("get_nearest_road_point_to_target"):
		if OS.is_debug_build() and villager_name == "Nora":
			print("[Road] %s: road_placer sin método get_nearest_road_point_to_target" % villager_name)
		return
	
	if OS.is_debug_build() and villager_name == "Nora":
		print("[Road] %s: buscando ruta, placed_roads=%d, dist=%.1f" % [villager_name, road_placer.placed_roads.size(), direct_dist])
	
	var route: Array = road_placer.get_nearest_road_point_to_target(global_position, dest)
	if route.size() >= 2:
		_road_waypoints = route.duplicate()
		# _target_pos apunta al primer waypoint, el destino real se guarda
		_target_pos = route[0]
		if OS.is_debug_build() and villager_name == "Nora":
			print("[Road] %s: ✅ RUTA ENCONTRADA con %d waypoints" % [villager_name, route.size()])
	else:
		if OS.is_debug_build() and villager_name == "Nora":
			print("[Road] %s: ❌ No se encontró ruta viable (route.size=%d)" % [villager_name, route.size()])


func _set_visible(vis: bool) -> void:
	_visual.set_visible(vis)
	if _name_label:
		_name_label.visible = vis
func _build_visual() -> void: _visual.build_visual()
func _update_animation(delta: float) -> void: _visual.update_animation(delta)

# ═══ Reconexión de workplace (Save/Load) ═══

func _reconnect_workplace() -> void:
	"""Reconectar trabajador a su edificio después de cargar partida."""
	if job == "idle": return
	if not _bm: return
	
	var best: Dictionary = {}
	var best_dist: float = 999.0
	for b in _bm.placed_buildings:
		if not b.get("active", false): continue
		var b_data: Dictionary = b.get("data", {})
		if b_data.get("job_type", "") != job: continue
		var workers: Array = b.get("workers", [])
		# Bug #64 fix: respetar max_workers_override si existe
		var max_workers: int
		if b.has("max_workers_override"):
			max_workers = b["max_workers_override"]
		else:
			max_workers = b_data.get("workers", 1)
		if max_workers <= 0: continue # Edificio pausado
		if workers.size() >= max_workers: continue
		var d: float = global_position.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	
	if not best.is_empty():
		workplace_ref = best
		if self not in best.get("workers", []):
			best["workers"].append(self )
		if _visual:
			match job:
				"lumberjack": _visual.attach_axe()
	else:
		job = "idle"
		workplace_ref = {}


# ═══ Serialización (Save/Load) ═══

func serialize() -> Dictionary:
	# Bug #73 fix: determinar índice del hogar para reconectar
	var home_building_idx: int = -1
	if not home_ref.is_empty() and _bm and "placed_buildings" in _bm:
		for i in range(_bm.placed_buildings.size()):
			if _bm.placed_buildings[i] == home_ref:
				home_building_idx = i
				break
	return {
		"name": villager_name,
		"gender": gender,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"home_pos": {"x": home_pos.x, "y": home_pos.y, "z": home_pos.z},
		"home_building_idx": home_building_idx, # Bug #73
		"job": job,
		"skills": skills.duplicate(),
		"inventory": inventory.duplicate(),
		"pocket": pocket.duplicate(true), # Bug #66 fix: guardar bolsillo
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
		"eat_cooldown": _eat_cooldown, # Bug #72 fix
		# Milicia (Fase 2)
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
	pocket = data.get("pocket", {}) # Bug #66 fix: restaurar bolsillo
	_eat_cooldown = data.get("eat_cooldown", 0.0) # Bug #72 fix
	
	# Posición
	var pos: Dictionary = data.get("position", {})
	global_position = Vector3(pos.get("x", 0), pos.get("y", 0), pos.get("z", 0))
	
	# Needs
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
	
	# Milicia (Fase 2)
	is_militia = data.get("is_militia", false)
	weapon = data.get("weapon", "fists")
	armor = data.get("armor", "none")
	
	# Bug #73 fix: restaurar home_pos
	var hp: Dictionary = data.get("home_pos", {})
	if not hp.is_empty():
		home_pos = Vector3(hp.get("x", _camp_pos.x), hp.get("y", 0), hp.get("z", _camp_pos.z))
	
	# Bug #73 fix: reconectar aldeano a su casa al cargar
	var home_idx: int = data.get("home_building_idx", -1)
	if home_idx >= 0 and _bm and "placed_buildings" in _bm:
		if home_idx < _bm.placed_buildings.size():
			var building: Dictionary = _bm.placed_buildings[home_idx]
			home_ref = building
			if self not in building.get("occupants", []):
				building["occupants"].append(self)
	
	# BUG-C5 fix: reconectar workplace SINCRÓNICAMENTE (sin await)
	# La reconexión ahora es segura porque _bm ya existe al cargar
	if job != "idle":
		_reconnect_workplace()
	
	# BUG-M7 fix: restaurar estado guardado
	var saved_state_name: String = data.get("state", "IDLE")
	# Solo restaurar estados estables (no transitorios)
	# Los estados de trabajo se restauran en _reconnect_workplace
	if saved_state_name == "SLEEPING":
		_change_state(SleepingState.new(self))
	elif saved_state_name == "RESTING_SIT":
		_change_state(RestingSitState.new(self))
	elif saved_state_name in ["MILITIA_RALLYING", "MILITIA_PATROLLING", "MILITIA_ENGAGING",
			"MILITIA_FIGHTING", "MILITIA_RETREATING"] and is_militia:
		var rally: Vector3 = _camp_pos
		_change_state(MilitiaState.new(self, rally, weapon, armor))
	# VIGÍA fix: reconectar al estado WatchmanState si tenía torre asignada
	elif saved_state_name in ["WATCHMAN_CLIMBING", "WATCHMAN_GUARDING"] and job == "watchman":
		if not workplace_ref.is_empty() and workplace_ref.get("active", false):
			_change_state(WatchmanState.new(self))
	# Para estados de trabajo y otros, IdleState (default) re-decide automáticamente
	
	# Bug fix: _ready() randomizó gender y construyó el modelo ANTES de deserialize.
	# Si el género guardado difiere del random, reconstruir el modelo visual.
	if _visual:
		_build_visual()
