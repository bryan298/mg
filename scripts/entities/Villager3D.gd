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
}

const BASE_SPEED: float = 1.2
const ARRIVAL_DIST: float = 1.5
const WANDER_RADIUS: float = 15.0
const CHOP_DURATION: float = 3.0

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
var skills: Dictionary = {}

# ── Necesidades ──────────────────────────────────────────
var needs: VillagerNeeds3D = VillagerNeeds3D.new()

# ── Inventario ───────────────────────────────────────────
var inventory: Dictionary = {}
var max_carry: int = 10
var food_rations: int = 0       # Raciones personales (máx 2)
var _food_ration_type: String = ""  # Tipo de ración guardada
const MAX_RATIONS: int = 2
var is_alive: bool = true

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
var _bm: Node = null
var _bpm: Node = null
var _camp_pos: Vector3 = Vector3.ZERO
var _idle_time: float = 0.0

# ── Leñador ──────────────────────────────────────────────
var _target_tree_idx: int = -1
var _chop_timer: float = 0.0
var _last_food_name: String = ""
var _last_food_icon: String = ""
var _last_food_id: String = ""

# ── Visual ───────────────────────────────────────────────
var _model: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _anim_timer: float = 0.0
var _name_label: Label3D


func _ready() -> void:

	_main = get_node_or_null("/root/Main")
	_gm = get_node_or_null("/root/GameManager3D")
	if _main:
		_vm = _main.get_node_or_null("VillagerManager")
		_fm = _main.get_node_or_null("FoodManager")
		_tm = _main.get_node_or_null("TreeManager")
		_bm = _main.get_node_or_null("BuildingManager")
		_bpm = _main.get_node_or_null("BerryPatchManager")
		if not _world:
			_world = _main.get_node_or_null("WorldGenerator")

	add_to_group("villagers")
	
	# Colisiones: Layer 2 (aldeanos), solo detectar Layer 1 (terreno/mundo)
	# Esto evita que los aldeanos choquen ENTRE SÍ
	collision_layer = 2   # Estoy en capa 2
	collision_mask = 1    # Solo colisiono con capa 1 (terreno)
	
	var traits = VillagerNeeds3D.Trait.values()
	needs.villager_trait = traits[randi() % traits.size()]
	needs.age = randf_range(18.0, 35.0)
	gender = "male" if randf() > 0.5 else "female"
	_build_visual()
	
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
	
	# Campamento como hogar
	var bm = _bm
	if bm and bm.has_method("get_camp_pos"):
		_camp_pos = bm.get_camp_pos()
	home_pos = _camp_pos
	state_timer = randf_range(0.5, 2.0)


func _physics_process(delta: float) -> void:
	if not needs.is_alive:
		if is_alive:
			_die()
		return
	
	# Velocidad del juego — Engine.time_scale escala delta globalmente
	var gm = _gm
	if gm and gm.game_speed <= 0.0: return  # Pausado
	# delta ya viene escalado por Engine.time_scale
	
	state_timer -= delta
	_anim_timer += delta
	
	# Necesidades — contexto completo
	var is_night: bool = gm.is_night() if gm else false
	var season: int = gm.season if gm else 0
	var vm = _vm
	var pop: int = vm.villagers.size() if vm else 5
	
	# Determinar vivienda
	var has_home: bool = not home_ref.is_empty()
	var has_firewood: bool = false
	var hq: int = 0  # 0=sin casa, 1=camp, 2=house, 3=stone_house
	if has_home and home_ref.has("pantry"):
		has_firewood = home_ref["pantry"].get("firewood", 0) > 0
		var btype: String = home_ref.get("type", "camp")
		if btype == "stone_house": hq = 3
		elif btype == "house": hq = 2
		else: hq = 1
	
	needs.tick(state, delta, is_night, season, has_home, job != "idle", has_firewood, hq, pop)
	
	if not needs.is_alive:
		is_alive = false
		return
	
	# Schedule
	_check_schedule()
	
	# Velocidad según needs
	var speed: float = BASE_SPEED * needs.get_speed_multiplier()
	
	# Máquina de estados
	_run_state(delta, speed)
	
	# Terreno
	if _world:
		var ty: float = _world.get_height(global_position.x, global_position.z)
		global_position.y = ty
	
	# Animación
	_update_animation(delta)
	
	# Evitar deslizamiento residual cuando está quieto
	var spd_check: float = Vector2(velocity.x, velocity.z).length()
	if spd_check < 0.05:
		velocity.x = 0
		velocity.z = 0
	
	move_and_slide()


# ════════════════════════════════════════════════════════════
#  SCHEDULE — prioridades de supervivencia
# ════════════════════════════════════════════════════════════

func _check_schedule() -> void:
	# No interrumpir recolección ni trabajo activo
	if state in [State.GATHERING_WALK, State.GATHERING_PICKUP, State.GATHERING_RETURN,
		State.LUMBERJACK_WALK, State.LUMBERJACK_CHOP, State.LUMBERJACK_RETURN,
		State.FETCHING_WATER, State.CARRYING_WATER, State.FETCHING_FOOD,
		State.SLEEPING, State.EATING, State.DRINKING, State.DEPOSITING,
		State.RESTING_SIT]:
		return
	
	# Exhausto
	if needs.energy <= 5.0 and state != State.EXHAUSTED:
		_target_pos = _camp_pos
		state = State.EXHAUSTED
		return
	
	# Sed crítica
	if needs.thirst < 25.0 and state != State.FETCHING_WATER:
		_target_pos = _find_water_pos()
		state = State.FETCHING_WATER
		return
	
	# Descanso preventivo (no esperar a exhausto)
	if needs.energy < 25.0 and state != State.RESTING_SIT and state != State.EXHAUSTED:
		velocity = Vector3.ZERO
		state = State.RESTING_SIT
		state_timer = randf_range(8.0, 15.0)
		return
	
	# Ciclo día/noche
	var gm = _gm
	if not gm: return
	var h: float = gm.hour
	var wake: float = 7.0
	var bed: float = 20.0
	if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: wake = 5.0; bed = 18.0
	elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: wake = 9.0; bed = 22.0
	
	if h >= bed or h < wake:
		if state != State.WALKING_HOME and state != State.SLEEPING:
			_target_pos = home_pos
			state = State.WALKING_HOME
	elif state == State.SLEEPING:
		_set_visible(true)  # BUG FIX: asegurar que se vuelva visible
		state = State.IDLE
		state_timer = 1.0


# ════════════════════════════════════════════════════════════
#  MÁQUINA DE ESTADOS
# ════════════════════════════════════════════════════════════

func _run_state(delta: float, speed: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector3.ZERO
			_idle_time += delta
			if state_timer <= 0.0:
				_decide_action()
		
		State.WANDERING:
			_move_toward_target(delta, speed)
			if _arrived() or state_timer <= 0.0:
				state = State.IDLE
				state_timer = randf_range(2.0, 5.0)
				_idle_time = 0.0
		
		State.WALKING_HOME:
			_move_toward_target(delta, speed)
			if _arrived():
				var gm = _gm
				if gm:
					var h_wh: float = gm.hour
					var wake_h: float = 7.0
					var bed_h: float = 20.0
					if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: wake_h = 5.0; bed_h = 18.0
					elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: wake_h = 9.0; bed_h = 22.0
					var its_night: bool = h_wh >= bed_h or h_wh < wake_h
					
					if its_night:
						state = State.SLEEPING
						state_timer = 8.0
						_set_visible(false)
					elif needs.energy < 30.0:
						state = State.RESTING_SIT
						state_timer = 5.0
					elif needs.hunger < 40.0:
						_try_eat()
					else:
						state = State.IDLE
						state_timer = 2.0
				else:
					state = State.SLEEPING
					state_timer = 8.0
					_set_visible(false)
		
		State.RESTING_SIT:
			# Sentado descansando durante el día
			velocity = Vector3.ZERO
			if state_timer <= 0.0 or needs.energy >= 60.0:
				state = State.IDLE
				state_timer = 1.0
		
		State.SLEEPING:
			velocity = Vector3.ZERO
			# SOLO despertar cuando es hora (respetando traits)
			var gm_sl = _gm
			if gm_sl:
				var h_s: float = gm_sl.hour
				var wake_h: float = 7.0
				var bed_h: float = 20.0
				if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: wake_h = 5.0; bed_h = 18.0
				elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: wake_h = 9.0; bed_h = 22.0
				# Solo despertar si es hora de levantarse Y tiene energía suficiente
				var is_wake_time: bool = h_s >= wake_h and h_s < bed_h
				if is_wake_time and needs.energy >= 50.0:
					state = State.IDLE
					state_timer = 1.0
					_set_visible(true)
		
		State.EATING:
			velocity = Vector3.ZERO
			if state_timer <= 0.0:
				# Solo aplicar _consume_food si NO vino del FoodManager (ya aplicó efectos)
				if _last_food_name == "":
					_consume_food()
				else:
					# Ya comió del FoodManager, solo notificar
					needs.register_meal(_last_food_id)
				# Notificación
				var gm_eat = _gm
				if gm_eat and _last_food_name != "":
					gm_eat.emit_signal("notification",
						"%s %s comió %s" % [_last_food_icon, villager_name, _last_food_name], "info")
				_last_food_name = ""
				_last_food_icon = ""
				_last_food_id = ""
				state = State.IDLE
				state_timer = 1.0
		
		State.DRINKING:
			velocity = Vector3.ZERO
			if state_timer <= 0.0:
				needs.drink(50.0)
				state = State.IDLE
				state_timer = 1.0
		
		State.SOCIALIZING:
			velocity = Vector3.ZERO
			if state_timer <= 0.0:
				needs.happiness = minf(needs.happiness + 8.0, 100.0)
				state = State.IDLE
				state_timer = 1.0
		
		State.EXHAUSTED:
			_move_toward_target(delta, speed * 0.5)
			if _arrived():
				_try_eat()
				var gm_ex = _gm
				var night_ex: bool = false
				if gm_ex:
					var h_ex: float = gm_ex.hour
					var bed_ex: float = 20.0
					var wake_ex: float = 7.0
					if needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: bed_ex = 18.0; wake_ex = 5.0
					elif needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: bed_ex = 22.0; wake_ex = 9.0
					night_ex = h_ex >= bed_ex or h_ex < wake_ex
				if night_ex:
					# Noche: dormir dentro
					state = State.SLEEPING
					state_timer = 8.0
					_set_visible(false)
				else:
					# Día: sentarse a descansar
					state = State.RESTING_SIT
					state_timer = 6.0
		
		# ═══ RECOLECCIÓN DE PILAS DEL SUELO ═══
		State.GATHERING_WALK:
			_move_toward_target(delta, speed)
			if _arrived():
				# Verificar si aún hay recursos al llegar
				if _has_ground_resources_nearby():
					state = State.GATHERING_PICKUP
					state_timer = 1.5
				else:
					# Otro aldeano ya recogió todo — volver a idle
					state = State.IDLE
					state_timer = 0.5
		
		State.GATHERING_PICKUP:
			velocity = Vector3.ZERO
			if state_timer <= 0.0:
				_pickup_ground_resources()
				if _has_inventory():
					_target_pos = _camp_pos
					state = State.GATHERING_RETURN
				else:
					state = State.IDLE
					state_timer = 0.5
		
		State.GATHERING_RETURN:
			_move_toward_target(delta, speed)
			if _arrived():
				# Agacharse para depositar
				state = State.DEPOSITING
				state_timer = 1.6  # Mismo largo que animación Pickup
		
		# ═══ LEÑADOR ═══
		State.LUMBERJACK_SEARCH:
			_find_tree_to_chop()
		
		State.LUMBERJACK_WALK:
			_move_toward_target(delta, speed)
			if _arrived():
				_chop_timer = 0.0
				state = State.LUMBERJACK_CHOP
		
		State.LUMBERJACK_CHOP:
			velocity = Vector3.ZERO
			_chop_timer += delta
			if _chop_timer >= CHOP_DURATION:
				_fell_tree()
		
		State.LUMBERJACK_RETURN:
			_move_toward_target(delta, speed)
			if _arrived():
				# Agacharse para depositar
				state = State.DEPOSITING
				state_timer = 1.6  # Mismo largo que animación Pickup
		
		# ═══ DEPOSITAR RECURSOS (agacharse) ═══
		State.DEPOSITING:
			velocity = Vector3.ZERO
			if state_timer <= 0.0:
				_deposit_inventory()
				if job == "lumberjack":
					state = State.LUMBERJACK_SEARCH
				else:
					state = State.IDLE
					state_timer = randf_range(0.5, 1.5)
		
		# ═══ AGUA ═══
		State.FETCHING_WATER:
			_move_toward_target(delta, speed)
			# Timeout: si no llega en 30s, abortar
			if state_timer <= -30.0:
				state = State.IDLE
				state_timer = 2.0
			elif _arrived():
				needs.drink(50.0)
				if not home_ref.is_empty() and home_ref.has("pantry"):
					home_ref["pantry"]["water"] = 10
				state = State.IDLE
				state_timer = 1.0
		
		State.CARRYING_WATER:
			_move_toward_target(delta, speed)
			if _arrived():
				state = State.IDLE
				state_timer = 1.0
		
		# ═══ BUSCAR COMIDA (camina al camp/casa a buscar en almacén) ═══
		State.FETCHING_FOOD:
			_move_toward_target(delta, speed)
			if state_timer <= -30.0:
				state = State.IDLE
				state_timer = 5.0
			elif _arrived():
				_try_eat()


# ════════════════════════════════════════════════════════════
#  DECISIONES CUANDO ESTÁ IDLE
# ════════════════════════════════════════════════════════════

func _decide_action() -> void:
	# PRIORIDAD 1: Recoger pilas del suelo
	var pile_pos: Vector3 = _find_nearest_ground_pile()
	if pile_pos != Vector3.ZERO:
		_target_pos = pile_pos
		state = State.GATHERING_WALK
		_idle_time = 0.0
		return
	
	# PRIORIDAD 2: Comer si hambre < 60
	if needs.hunger < 60.0:
		_try_eat()
		_idle_time = 0.0
		return
	
	# PRIORIDAD 3: Beber si sed < 40
	if needs.thirst < 40.0:
		_target_pos = _find_water_pos()
		state = State.FETCHING_WATER
		_idle_time = 0.0
		return
	
	# PRIORIDAD 4: Reabastecimiento de leña (otoño/invierno)
	var gm = _gm
	if gm and (gm.season == 2 or gm.season == 3):  # AUTUMN or WINTER
		if not home_ref.is_empty() and home_ref.has("pantry"):
			var fw: int = home_ref["pantry"].get("firewood", 0)
			if fw < 3 and gm.resources.get("wood", 0) > 0:
				if gm.spend_resource("wood", 1):
					home_ref["pantry"]["firewood"] = fw + 1
					gm.emit_signal("notification",
						"🪵 %s preparó leña para su hogar" % villager_name, "info")
	
	# PRIORIDAD 5: Trabajo asignado
	if job == "lumberjack" and needs.energy > 25.0:
		state = State.LUMBERJACK_SEARCH
		_idle_time = 0.0
		return
	
	# PRIORIDAD 6: Recolección pasiva (idle mucho tiempo → talar árbol)
	if _idle_time > 10.0 and needs.energy > 30.0:
		_idle_time = 0.0
		# Solo adultos
		if needs.age_category == "adult":
			var tree_pos: Vector3 = _find_tree_pos()
			if tree_pos != Vector3.ZERO:
				_target_pos = tree_pos
				state = State.LUMBERJACK_WALK
				if gm: gm.emit_signal("notification",
					"🪓 %s fue a recolectar madera (sin trabajo)" % villager_name, "info")
				return
	
	# PRIORIDAD 7: Socializar
	var social_chance: float = 0.05
	if needs.villager_trait == VillagerNeeds3D.Trait.SOCIABLE: social_chance = 0.3
	elif needs.villager_trait == VillagerNeeds3D.Trait.NORMAL: social_chance = 0.10
	if randf() < social_chance:
		var partner_pos: Vector3 = _find_idle_villager_pos()
		if partner_pos != Vector3.ZERO:
			_target_pos = partner_pos
			state = State.SOCIALIZING
			state_timer = randf_range(3.0, 6.0)
			return
	
	# Vagar
	var angle: float = randf() * TAU
	var dist: float = randf_range(3.0, WANDER_RADIUS)
	_target_pos = _camp_pos + Vector3(cos(angle), 0, sin(angle)) * dist
	if _world:
		if _world.has_method("is_water_at") and _world.is_water_at(_target_pos.x, _target_pos.z):
			_target_pos = global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
	state = State.WANDERING
	state_timer = randf_range(4.0, 10.0)


# ════════════════════════════════════════════════════════════
#  COMIDA
# ════════════════════════════════════════════════════════════

func _try_eat() -> void:
	_last_food_name = ""
	_last_food_icon = ""
	_last_food_id = ""
	
	# ── 1. RACIÓN PERSONAL (inventario) ──
	if food_rations > 0:
		food_rations -= 1
		needs.feed(25.0)
		var rtype: String = _food_ration_type if _food_ration_type != "" else "ración"
		_last_food_name = rtype
		_last_food_icon = "🍖"
		_last_food_id = rtype
		needs.register_meal(rtype)
		state = State.EATING
		state_timer = 2.0
		if food_rations <= 0:
			_food_ration_type = ""
		return
	
	# ── 2. PANTRY DEL HOGAR (si tiene casa con comida) ──
	if not home_ref.is_empty() and home_ref.has("pantry"):
		var pantry_food: int = home_ref["pantry"].get("food", 0)
		if pantry_food > 0:
			home_ref["pantry"]["food"] = pantry_food - 1
			needs.feed(25.0)
			_last_food_name = "comida de casa"
			_last_food_icon = "🏠"
			_last_food_id = "home_food"
			needs.register_meal("home_food")
			state = State.EATING
			state_timer = 2.5
			return
	
	# ── 3. ALMACÉN DE LA ALDEA (FoodManager) ──
	var fm = _fm
	if fm and fm.has_method("villager_eat"):
		var result: Dictionary = fm.villager_eat(self)
		if result.get("success", false):
			_last_food_name = result.get("food_name", "comida")
			_last_food_icon = result.get("food_icon", "🍖")
			_last_food_id = result.get("food_name", "generic")
			state = State.EATING
			state_timer = 2.5
			# Probabilidad de reservar ración extra
			_try_reserve_ration(result)
			return
	
	# ── 4. SIN COMIDA — hambruna ──
	var gm_hg = _gm
	if gm_hg and needs.hunger < 30.0:
		gm_hg.emit_signal("notification",
			"⚠️ %s tiene hambre — ¡no hay comida!" % villager_name, "warning")
	needs.add_mood_debuff("hungry", 5.0, 60.0)
	state = State.IDLE
	state_timer = randf_range(20.0, 40.0)  # No reintentar rápido


func _try_reserve_ration(eat_result: Dictionary) -> void:
	"""Después de comer del almacén, chance de guardar una ración extra."""
	if food_rations >= MAX_RATIONS: return
	
	# Probabilidad según trait
	var reserve_chance: float = 0.40  # NORMAL
	match needs.villager_trait:
		VillagerNeeds3D.Trait.GLUTTON: reserve_chance = 0.80
		VillagerNeeds3D.Trait.HARD_WORKER: reserve_chance = 0.30
		VillagerNeeds3D.Trait.SOCIABLE: reserve_chance = 0.20
		VillagerNeeds3D.Trait.EARLY_BIRD: reserve_chance = 0.25
		VillagerNeeds3D.Trait.NIGHT_OWL: reserve_chance = 0.25
	
	if randf() < reserve_chance:
		var fm = _fm
		if fm and fm.has_method("villager_eat"):
			var extra: Dictionary = fm.villager_eat(self)
			if extra.get("success", false):
				food_rations += 1
				_food_ration_type = extra.get("food_name", "ración")


func _consume_food() -> void:
	needs.feed(30.0)
	needs.register_meal("generic")
	_last_food_name = "provisiones"
	_last_food_icon = "🍖"
	_last_food_id = "generic"


# ════════════════════════════════════════════════════════════
#  RECOLECCIÓN
# ════════════════════════════════════════════════════════════

func _die() -> void:
	is_alive = false
	velocity = Vector3.ZERO
	var tween := create_tween()
	# Caerse y hundirse suavemente
	tween.tween_property(self, "rotation:x", -PI/2, 0.4)
	tween.tween_property(self, "position:y", position.y - 0.5, 1.2)
	tween.tween_property(self, "scale", Vector3.ZERO, 0.5)
	# Nota: la eliminación final la hace VillagerManager3D, pero si tarda, esto asegura que ya no se vea

func _pickup_ground_resources() -> void:
	"""Recoger recursos de pilas del suelo usando grupos."""
	if not is_inside_tree(): return
	var piles = get_tree().get_nodes_in_group("resource_piles")
	for child in piles:
		if not is_instance_valid(child): continue
		if global_position.distance_to(child.global_position) > 3.0: continue
		
		var pile_type: String = child.get_meta("resource_type", "wood")
		var pile_amount: int = child.get_meta("resource_amount", 0)
		if pile_amount <= 0: continue
		
		var take: int = mini(pile_amount, max_carry - _get_inventory_total())
		if take <= 0: continue
		
		inventory[pile_type] = inventory.get(pile_type, 0) + take
		var remaining: int = pile_amount - take
		child.set_meta("resource_amount", remaining)
		
		# Actualizar label visual
		var lbl = child.get_node_or_null("Label")
		if lbl and is_instance_valid(lbl):
			var icon: String = child.get_meta("pile_icon", "📦")
			lbl.text = "%s ×%d" % [icon, remaining]
		
		if remaining <= 0:
			child.queue_free()
		return


func _deposit_inventory() -> void:
	"""Depositar inventario: comida al FoodManager, materiales al GameManager."""
	var gm = _gm
	var fm = _fm
	
	# Tipos de comida (van al FoodManager)
	var food_types: Array[String] = ["berries", "apple", "cooked_meat", "vegetable", "bread", "raw_meat", "fish"]
	
	for res in inventory.keys():
		var amount: int = inventory[res]
		if amount <= 0: continue
		
		if res in food_types and fm and fm.has_method("add_food_to_village"):
			fm.add_food_to_village(res, amount)
		elif gm:
			gm.add_resource(res, amount)
	
	if not inventory.is_empty():
		var summary: String = ""
		for res in inventory:
			if inventory[res] > 0:
				summary += " %s×%d" % [res, inventory[res]]
		if summary != "":
			if gm: gm.emit_signal("notification",
				"📦 %s depositó%s" % [villager_name, summary], "success")
	
	inventory.clear()


# ════════════════════════════════════════════════════════════
#  LEÑADOR
# ════════════════════════════════════════════════════════════

func _find_tree_to_chop() -> void:
	var tm = _tm
	if not tm:
		state = State.IDLE
		state_timer = 5.0
		return
	
	var tree_idx: int = tm.get_nearest_tree(global_position, 40.0)
	if tree_idx < 0:
		state = State.IDLE
		state_timer = 5.0
		return
	
	_target_tree_idx = tree_idx
	_target_pos = tm.get_tree_position(tree_idx)
	if _world:
		_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
	state = State.LUMBERJACK_WALK


func _fell_tree() -> void:
	var tree_pos: Vector3 = _target_pos  # Posición del árbol talado
	
	var tm = _tm
	if tm and _target_tree_idx >= 0:
		tm.remove_tree(_target_tree_idx)
	
	var amount: int = randi_range(3, 6)
	_target_tree_idx = -1
	
	# Crear pila de madera en el suelo donde estaba el árbol
	_spawn_wood_pile(tree_pos, amount)
	
	var gm = _gm
	if gm: gm.emit_signal("notification",
		"🪓 %s taló un árbol (+%d 🪵 en el suelo)" % [villager_name, amount], "info")
	
	# Buscar otro árbol si es leñador
	if job == "lumberjack":
		state = State.LUMBERJACK_SEARCH
	else:
		state = State.IDLE
		state_timer = 1.0


func _spawn_wood_pile(pos: Vector3, amount: int) -> void:
	"""Crear una pila de madera en el suelo."""
	var main_node = _main
	if not main_node: return
	
	var pile := Node3D.new()
	pile.name = "Pile_wood_felled"
	pile.position = pos
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", "wood")
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", "🪵")
	
	# Usar modelo GLB si existe
	var model_path: String = "res://assets/resources/wood_pile.glb"
	if ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			model.scale = Vector3.ONE * 1.0  # Más pequeño que las pilas iniciales
			pile.add_child(model)
	else:
		# Fallback
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.3, 0.15, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.075
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.3, 0.15)
		mesh_inst.material_override = mat
		pile.add_child(mesh_inst)
	
	# Etiqueta
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🪵 ×%d" % amount
	lbl.position.y = 0.5
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	main_node.add_child(pile)


func _find_tree_pos() -> Vector3:
	var tm = _tm
	if not tm: return Vector3.ZERO
	var idx: int = tm.get_nearest_tree(global_position, 30.0)
	if idx < 0: return Vector3.ZERO
	_target_tree_idx = idx
	return tm.get_tree_position(idx)


# ════════════════════════════════════════════════════════════
#  BÚSQUEDA DE RECURSOS
# ════════════════════════════════════════════════════════════

func _has_ground_resources_nearby() -> bool:
	"""Verificar si hay recursos en el suelo cerca usando el grupo."""
	if not is_inside_tree(): return false
	var piles = get_tree().get_nodes_in_group("resource_piles")
	for child in piles:
		if not is_instance_valid(child): continue
		var amount: int = child.get_meta("resource_amount", 0)
		if amount <= 0: continue
		if global_position.distance_to(child.global_position) <= 3.0:
			return true
	return false


func _find_nearest_ground_pile() -> Vector3:
	if not is_inside_tree(): return Vector3.ZERO
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = 30.0
	var piles = get_tree().get_nodes_in_group("resource_piles")
	for child in piles:
		if not is_instance_valid(child): continue
		# BUG FIX: verificar que la pila tenga recursos
		var amount: int = child.get_meta("resource_amount", 0)
		if amount <= 0: continue
		var d: float = global_position.distance_to(child.global_position)
		if d < best_dist:
			best_dist = d
			best_pos = child.global_position
	return best_pos




func _find_water_pos() -> Vector3:
	var bm = _bm
	if bm and bm.has_method("has_well") and bm.has_well():
		return bm.get_well_pos()
	# Buscar punto de agua en el mundo
	if _world and _world.has_method("get_nearest_water"):
		return _world.get_nearest_water(global_position)
	return _camp_pos


func _find_idle_villager_pos() -> Vector3:
	var vm = _vm
	if not vm: return Vector3.ZERO
	for v in vm.villagers:
		if v == self: continue
		if not is_instance_valid(v): continue
		if v.state == State.IDLE or v.state == State.WANDERING:
			if global_position.distance_to(v.global_position) < 20.0:
				return v.global_position
	return Vector3.ZERO


func _has_inventory() -> bool:
	for key in inventory:
		if inventory[key] > 0: return true
	return false

func _get_inventory_total() -> int:
	var total: int = 0
	for key in inventory: total += inventory[key]
	return total


# ════════════════════════════════════════════════════════════
#  MOVIMIENTO
# ════════════════════════════════════════════════════════════

func _move_toward_target(delta: float, spd: float) -> void:
	var dir: Vector3 = _target_pos - global_position
	dir.y = 0
	if dir.length() > ARRIVAL_DIST:
		dir = dir.normalized()
		# Correr si salud baja
		var actual_speed: float = spd * (1.8 if needs.health < 30.0 else 1.0)
		velocity.x = dir.x * actual_speed
		velocity.z = dir.z * actual_speed
		# Evitar agua
		if _world:
			var next_x: float = global_position.x + velocity.x * delta * 2.0
			var next_z: float = global_position.z + velocity.z * delta * 2.0
			if _world.has_method("is_water_at") and _world.is_water_at(next_x, next_z):
				velocity.x = -velocity.x * 0.5 + randf_range(-0.5, 0.5)
				velocity.z = -velocity.z * 0.5 + randf_range(-0.5, 0.5)
	else:
		velocity.x = 0
		velocity.z = 0


func _arrived() -> bool:
	var flat := Vector2(global_position.x, global_position.z)
	var flat_t := Vector2(_target_pos.x, _target_pos.z)
	return flat.distance_to(flat_t) < ARRIVAL_DIST


# ════════════════════════════════════════════════════════════
#  VISUAL
# ════════════════════════════════════════════════════════════

func _set_visible(vis: bool) -> void:
	"""Aparecer/desaparecer al aldeano (dormir dentro de edificio)."""
	if _model: _model.visible = vis
	if _name_label: _name_label.visible = vis
	# Desactivar colisión cuando invisible
	var col = get_node_or_null("CollisionShape3D")
	if col: col.disabled = not vis

func _build_visual() -> void:
	var model_path: String = VILLAGER_MODEL_FEMALE if gender == "female" else VILLAGER_MODEL_MALE
	var packed = load(model_path)
	if packed:
		_model = packed.instantiate()
		_model.scale = Vector3.ONE * 0.5
		_model.position.y = 0.0
		add_child(_model)
		# Buscar AnimationPlayer en el modelo importado
		_anim_player = _find_anim_player(_model)
		if _anim_player:
			# Configurar loop solo en Walk e Idle
			var anim_lib: AnimationLibrary = null
			for lib_name in _anim_player.get_animation_library_list():
				anim_lib = _anim_player.get_animation_library(lib_name)
				if anim_lib:
					for anim_name in anim_lib.get_animation_list():
						var anim: Animation = anim_lib.get_animation(anim_name)
						# Walk, Idle, Run y Sit hacen loop
						if anim_name in ["Walk", "Idle", "Run", "Sit"]:
							anim.loop_mode = Animation.LOOP_LINEAR
						else:
							anim.loop_mode = Animation.LOOP_NONE
			print("[Villager] 🎬 AnimationPlayer encontrado, animaciones: ", _anim_player.get_animation_list())
	else:
		# Fallback: cubo simple si no se encuentra el modelo
		push_warning("No se encontró el modelo del aldeano: " + model_path)
		_model = Node3D.new()
		add_child(_model)
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.3, 0.5, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.25
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.28, 0.15)
		mesh_inst.material_override = mat
		_model.add_child(mesh_inst)
	
	_add_label_and_collision()


func _find_anim_player(node: Node) -> AnimationPlayer:
	"""Buscar AnimationPlayer recursivamente en el modelo."""
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found: AnimationPlayer = _find_anim_player(child)
		if found: return found
	return null


func _play_animation(anim_name: String) -> void:
	"""Reproducir animación si existe y no es la actual."""
	if not _anim_player: return
	if _current_anim == anim_name: return
	if _anim_player.has_animation(anim_name):
		_anim_player.play(anim_name)
		_current_anim = anim_name


func _add_label_and_collision() -> void:
	_name_label = Label3D.new()
	_name_label.text = villager_name
	_name_label.position.y = 1.0
	_name_label.font_size = 28
	_name_label.pixel_size = 0.004
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = true
	_name_label.modulate = Color(1, 1, 1, 0.85)
	add_child(_name_label)
	
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.2
	shape.height = 0.6
	col.shape = shape
	col.position.y = 0.3
	add_child(col)


func _update_animation(delta: float) -> void:
	if not _model: return
	var spd: float = Vector2(velocity.x, velocity.z).length()
	
	# Rotar hacia dirección de movimiento
	if spd > 0.1:
		var dir: Vector3 = velocity.normalized()
		if dir.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 6.0)
	
	match state:
		State.SLEEPING:
			# Invisible cuando duerme dentro — no importa la animación
			_model.rotation.z = 0
			_model.position.y = 0.0
			_play_animation("Idle")
		State.RESTING_SIT:
			_model.rotation.z = 0
			_model.position.y = 0.0
			_play_animation("Sit")
		State.EATING, State.DRINKING:
			_model.rotation.z = 0
			_model.position.y = 0.0
			_play_animation("Idle")
		State.GATHERING_PICKUP, State.DEPOSITING:
			_model.rotation.z = 0
			_model.position.y = 0.0
			_play_animation("Pickup")
		State.LUMBERJACK_CHOP:
			_model.rotation.z = 0
			_model.position.y = 0.0
			_play_animation("Chop")
		_:
			_model.rotation.z = 0
			_model.position.y = 0.0
			if spd > 0.1:
				# Correr si salud baja (<30%) y moviéndose
				if needs.health < 30.0:
					_play_animation("Run")
				else:
					_play_animation("Walk")
			else:
				_play_animation("Idle")
	
	# Inventario label
	if _name_label:
		if _has_inventory():
			var items: String = ""
			for res in inventory:
				if inventory[res] > 0:
					var icons: Dictionary = {"wood": "🪵", "stone": "🪨", "berries": "🫐", "food": "🍖"}
					items += "%s%d " % [icons.get(res, "📦"), inventory[res]]
			_name_label.text = "%s\n%s" % [villager_name, items]
		else:
			_name_label.text = villager_name
