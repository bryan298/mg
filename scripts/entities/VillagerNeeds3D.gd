class_name VillagerNeeds3D
## ═══════════════════════════════════════════════════════════
##  VillagerNeeds3D.gd — Sistema de necesidades COMPLETO
##  Portado EXACTO del 2D con estados por int
## ═══════════════════════════════════════════════════════════

const MAX_HEALTH: float = 100.0
const MAX_ENERGY: float = 100.0

# ─── Stats base ───────────────────────────────────────────
var health: float = MAX_HEALTH
var energy: float = MAX_ENERGY
var happiness: float = 75.0
var hunger: float = 100.0
var thirst: float = 100.0
var warmth: float = 100.0
var is_alive: bool = true

# ─── Rasgos ───────────────────────────────────────────────
enum Trait { NORMAL, EARLY_BIRD, NIGHT_OWL, GLUTTON, SOCIABLE, HARD_WORKER }
var villager_trait: Trait = Trait.NORMAL

# ─── Envejecimiento ──────────────────────────────────────
var age: float = 20.0
var age_category: String = "adult"
var days_lived: int = 0
var days_without_food: int = 0  # Muerte por inanición a >= 3

# ─── Enfermedades ─────────────────────────────────────────
var is_sick: bool = false
var sickness_timer: float = 0.0
var sickness_type: String = ""
var is_contagious: bool = false

# ─── Variedad de comida ──────────────────────────────────
var recent_meals: Array = []
var food_variety_bonus: float = 0.0

# ─── Mood Buffs temporales ───────────────────────────────
var mood_buffs: Array = []

# ─── Embarazo ────────────────────────────────────────────
var is_pregnant: bool = false
var pregnancy_timer: float = 0.0
var gave_birth: bool = false

# ─── Causa de muerte ─────────────────────────────────────
var cause_of_death: String = ""

# ─── Preferencia de comida por trait ─────────────────────
const FOOD_PREFERENCES: Dictionary = {
	0: "meat",       # NORMAL
	1: "fruit",      # EARLY_BIRD (ligera)
	2: "bread",      # NIGHT_OWL
	3: "meat",       # GLUTTON
	4: "bread",      # SOCIABLE
	5: "vegetable",  # HARD_WORKER (sana)
}

# ─── Estados que cuentan como "trabajo pesado" ───────────
const WORKING_STATES: Array[int] = [Villager3D.State.GATHERING_PICKUP, Villager3D.State.LUMBERJACK_CHOP, Villager3D.State.CONSTRUCTING]

# ─── Estados que cuentan como "corriendo" ────────────────
const RUNNING_STATES: Array[int] = [Villager3D.State.FLEEING_WOLF]

# ─── Estados que cuentan como "carga pesada" ─────────────
const HAULING_STATES: Array[int] = [Villager3D.State.HAULING_TO_SITE]

# ─── Estados que cuentan como "caminando" ────────────────
const WALKING_STATES: Array[int] = [
	Villager3D.State.WANDERING, Villager3D.State.WALKING_HOME, Villager3D.State.GATHERING_WALK, 
	Villager3D.State.GATHERING_RETURN, Villager3D.State.LUMBERJACK_WALK, Villager3D.State.LUMBERJACK_RETURN,
	Villager3D.State.FETCHING_WATER, Villager3D.State.CARRYING_WATER, Villager3D.State.FETCHING_FOOD
]

# ─── Estado de dormir ────────────────────────────────────
const SLEEPING_STATE: int = Villager3D.State.SLEEPING

# ─── Estado de comer ─────────────────────────────────────
const EATING_STATE: int = Villager3D.State.EATING


func tick(state: int, delta: float, is_night: bool, season: int = 0,
		  has_home: bool = false, has_job: bool = false,
		  home_has_firewood: bool = false, home_quality: int = 0,
		  population: int = 3) -> void:
	if not is_alive: return

	# ── Curva de envejecimiento (1.0 = normal, sube hasta 1.3 a los 65 años) ──
	var age_multiplier: float = 1.0 + clampf(inverse_lerp(45.0, 65.0, age), 0.0, 1.0) * 0.3

	# ════ ENERGÍA ═════════════════════════════════════════
	if state in WORKING_STATES:
		# Trabajo pesado: talar, construir
		var decay = 1.0
		if villager_trait == Trait.HARD_WORKER: decay *= 0.75
		decay *= age_multiplier
		energy = maxf(energy - delta * decay, 0.0)
	elif state in RUNNING_STATES:
		# Correr: cansa mucho más que caminar
		var run_cost = 1.5
		run_cost *= age_multiplier
		energy = maxf(energy - delta * run_cost, 0.0)
	elif state in HAULING_STATES:
		# Llevar materiales: más pesado que caminar normal
		var haul_cost = 0.8
		haul_cost *= age_multiplier
		energy = maxf(energy - delta * haul_cost, 0.0)
	elif state in WALKING_STATES:
		# Caminar normal
		var walk_cost = 0.5
		walk_cost *= age_multiplier
		energy = maxf(energy - delta * walk_cost, 0.0)
	elif state == SLEEPING_STATE:
		# Dormir: regenerar energía
		var regen = 8.0
		if is_sick: regen *= 1.5
		if not has_home:
			regen *= 0.4  # Duerme en el piso
		elif home_quality <= 1:
			regen *= 0.7  # Camp = descanso mediocre
		elif home_quality >= 3:
			regen *= 1.2  # Casa de piedra = descanso premium
		if hunger < 30.0: regen *= 0.7
		if warmth < 40.0: regen *= 0.8
		energy = minf(energy + delta * regen, MAX_ENERGY)
	elif state == 8:  # RESTING_SIT — descanso diurno (~1min real 0→100)
		energy = minf(energy + delta * 5.0, MAX_ENERGY)
	elif state == EATING_STATE:
		# Comer: regenera algo de energía
		energy = minf(energy + delta * 3.0, MAX_ENERGY)
	else:
		# IDLE, SOCIALIZING, EXHAUSTED, DRINKING, etc.
		# No recupera energía — solo descansando o durmiendo
		pass

	# ════ HAMBRE ══════════════════════════════════════════
	# Idle: 0.13/s → 100→0 en ~13min real = ~1.6 días game
	# Otros estados mantienen tasas absolutas (no escalan con idle)
	var h_decay = 0.13  # IDLE — presión real de supervivencia
	if state in WORKING_STATES: h_decay = 0.18       # Talar/recoger = mucha hambre
	elif state in WALKING_STATES or state == 7: h_decay = 0.12  # Caminar/exhausto
	elif state == SLEEPING_STATE: h_decay = 0.03      # Dormir = gasta poco hambre
	if villager_trait == Trait.GLUTTON: h_decay *= 1.3
	if is_sick: h_decay *= 1.2
	if season == 3: h_decay *= 1.15  # Invierno
	hunger = maxf(hunger - delta * h_decay, 0.0)

	# ════ SED ═════════════════════════════════════════════
	# 0.18/s → threshold 40 en ~5.5min real = ~16h game
	var t_decay = 0.18
	if state == SLEEPING_STATE: t_decay *= 0.2   # Algo de sed durmiendo
	if villager_trait == Trait.GLUTTON: t_decay *= 1.3
	if is_sick and sickness_type == "food_poisoning": t_decay *= 1.5
	thirst = maxf(thirst - delta * t_decay, 0.0)

	# ════ CALOR / WARMTH ═════════════════════════════════
	if season == 3:  # WINTER
		if state == SLEEPING_STATE and home_has_firewood:
			warmth = minf(warmth + delta * 3.0, 100.0)
		elif state == SLEEPING_STATE and not home_has_firewood:
			warmth = maxf(warmth - delta * 1.5, 0.0)
		elif is_night:
			warmth = maxf(warmth - delta * 2.0, 0.0)
		else:
			warmth = maxf(warmth - delta * 0.8, 0.0)
	else:
		var warmth_regen = 2.0
		if season == 2: warmth_regen = 1.0  # Otoño
		if state == SLEEPING_STATE and home_quality >= 3: warmth_regen += 1.0
		warmth = minf(warmth + delta * warmth_regen, 100.0)

	# ════ MOOD BUFFS DECAY ════════════════════════════════
	for i in range(mood_buffs.size() - 1, -1, -1):
		mood_buffs[i]["timer"] -= delta
		if mood_buffs[i]["timer"] <= 0.0:
			mood_buffs.remove_at(i)

	# ════ ENFERMEDAD ═════════════════════════════════════
	if is_sick:
		sickness_timer -= delta / 20.0
		if sickness_timer <= 0.0:
			is_sick = false
			sickness_type = ""
	
	# ════ INANICIÓN — salud baja si hambre = 0 ═══════════
	if hunger <= 0.0:
		# Hambre = 0: 1.5 días de gracia (1.5 * 480s = 720s real) -> 100 HP / 720s = 0.14/s
		health = maxf(health - delta * 0.14, 0.0)
		if health <= 0.0:
			is_alive = false
			cause_of_death = "inanición"
	
	# ════ DESHIDRATACIÓN — salud baja si sed = 0 ═══════════
	if thirst <= 0.0:
		# Sed = 0: 2 días de gracia (2 * 480s = 960s real) -> 100 HP / 960s = 0.10/s
		health = maxf(health - delta * 0.10, 0.0)
		if health <= 0.0:
			is_alive = false
			cause_of_death = "deshidratación"

	# ════ FELICIDAD (MULTIMODAL) ═════════════════════════
	# Base: 55 — los aldeanos son relativamente felices por naturaleza
	var target = 55.0

	# ── Hambre ──
	if hunger > 70.0: target += 5.0
	elif hunger > 40.0: target += 2.0
	elif hunger <= 0.0: target -= 30.0   # Muriéndose de hambre
	elif hunger < 20.0: target -= 20.0   # Hambre severa
	elif hunger < 40.0: target -= 8.0
	
	# ── Días sin comida (hambruna) ──
	if days_without_food >= 1: target -= 15.0 * days_without_food

	# ── Sed ──
	if thirst > 70.0: target += 5.0
	elif thirst > 40.0: target += 2.0
	elif thirst <= 0.0: target -= 30.0   # Muriéndose de sed
	elif thirst < 20.0: target -= 20.0   # Sed severa
	elif thirst < 40.0: target -= 8.0

	# ── Variedad de comida ──
	target += food_variety_bonus

	# ── Vivienda ──
	if has_home:
		if home_quality >= 3: target += 10.0
		elif home_quality >= 2: target += 7.0
		else: target += 3.0
	else:
		target -= 3.0  # Sin casa: leve penalización (vivir al aire libre no es tan malo)

	# ── Trabajo ──
	if has_job: target += 3.0
	# Sin trabajo no penaliza (son campesinos libres)

	# ── Calor ──
	if warmth > 60.0: target += 3.0
	elif warmth < 30.0: target -= 10.0

	# ── Salud / Enfermedad ──
	if is_sick: target -= 10.0
	if age > 60.0: target -= 3.0
	if energy < 20.0: target -= 3.0

	# ── Población (comunidad) ──
	if population <= 1: target -= 5.0
	elif population <= 3: target -= 2.0
	elif population >= 9: target += 5.0
	elif population >= 6: target += 3.0

	# ── Buffs temporales ──
	for buff in mood_buffs:
		target += buff["amount"]

	if is_pregnant: target += 5.0

	# ── Clima bonito (no invierno, de día) ──
	if season != 3 and not is_night: target += 2.0  # Día soleado

	# ── Descansó recientemente ──
	if energy > 80.0: target += 3.0

	target = clampf(target, 0.0, 100.0)
	# Transición lenta: 0.3/s → tarda ~60s en ir de 75→55
	happiness = move_toward(happiness, target, delta * 0.3)

	# ════ SALUD ═══════════════════════════════════════════
	var health_delta: float = 0.0

	# Nota: el daño directo por inanición/deshidratación ya se aplica arriba (líneas 186-199)
	# Aquí solo aplicamos penalización por warmth y enfermedad
	#if hunger <= 0.0: health_delta -= 2.0  # REMOVIDO — ya se aplica arriba
	#if thirst <= 0.0: health_delta -= 2.0  # REMOVIDO — ya se aplica arriba

	if warmth <= 0.0: health_delta -= 1.5
	elif warmth < 20.0: health_delta -= 0.5

	if is_sick:
		if sickness_type == "plague": health_delta -= 1.0
		elif sickness_type == "cold": health_delta -= 0.3
		elif sickness_type == "food_poisoning": health_delta -= 0.5

	if health_delta >= 0.0 and hunger > 50.0 and thirst > 50.0 and warmth > 40.0 and not is_sick:
		health_delta = 0.2

	health = clampf(health + health_delta * delta, 0.0, MAX_HEALTH)

	if health <= 0.0:
		is_alive = false
		if hunger <= 0.0: cause_of_death = "hambre"
		elif thirst <= 0.0: cause_of_death = "sed"
		elif warmth <= 0.0: cause_of_death = "hipotermia"
		elif is_sick: cause_of_death = sickness_type
		else: cause_of_death = "desconocida"


# ─── Alimentación ─────────────────────────────────────────
func feed(amount: float) -> void:
	hunger = minf(hunger + amount, 100.0)

func drink(amount: float) -> void:
	thirst = minf(thirst + amount, 100.0)

func register_meal(food_type: String) -> void:
	recent_meals.append(food_type)
	if recent_meals.size() > 6:
		recent_meals.pop_front()
	_recalculate_variety()
	var preferred: String = FOOD_PREFERENCES.get(villager_trait, "meat")
	if food_type == preferred:
		add_mood_buff("favorite_food", 8.0, 60.0)
	if food_variety_bonus >= 10.0:
		add_mood_buff("good_variety", 5.0, 40.0)

func _recalculate_variety() -> void:
	var unique: Dictionary = {}
	for m in recent_meals:
		unique[m] = true
	food_variety_bonus = maxf(0.0, (unique.size() - 1) * 5.0)


# ─── Mood Buffs ───────────────────────────────────────
func add_mood_buff(buff_name: String, amount: float, duration: float) -> void:
	for buff in mood_buffs:
		if buff["name"] == buff_name:
			buff["timer"] = duration
			return
	mood_buffs.append({"name": buff_name, "amount": amount, "timer": duration})

func add_mood_debuff(buff_name: String, amount: float, duration: float) -> void:
	add_mood_buff(buff_name, -amount, duration)


# ─── Envejecimiento ──────────────────────────────────────
func age_one_day() -> String:
	days_lived += 1
	age += 1.0 / 30.0
	
	# Inanición: si hambre < 10 todo el día
	if hunger < 10.0:
		days_without_food += 1
		if OS.is_debug_build():
			print("[⚠️ HAMBRE] Días sin comer: %d/3 (hunger=%.0f)" % [days_without_food, hunger])
		if days_without_food >= 3:
			is_alive = false
			cause_of_death = "inanición"
			if OS.is_debug_build():
				print("[💀] ¡Muerte por inanición!")
			return "inanición"
	else:
		days_without_food = 0

	if age < 14.0: age_category = "child"
	elif age < 55.0: age_category = "adult"
	else: age_category = "elder"

	advance_pregnancy()

	if age > 65.0:
		var death_chance: float = (age - 65.0) * 0.003
		if randf() < death_chance:
			is_alive = false
			cause_of_death = "vejez"
			return "vejez"

	if not is_sick:
		var sick_chance: float = 0.002
		if age > 55.0: sick_chance += 0.003
		if hunger < 30.0: sick_chance += 0.005
		if warmth < 30.0: sick_chance += 0.008
		if randf() < sick_chance:
			_get_sick()
			return sickness_type

	return ""

func advance_pregnancy() -> void:
	if not is_pregnant: return
	pregnancy_timer -= 1.0
	if pregnancy_timer <= 0.0:
		is_pregnant = false
		gave_birth = true


func _get_sick() -> void:
	is_sick = true
	if warmth < 30.0:
		sickness_type = "cold"
		sickness_timer = randf_range(2.0, 4.0)
		is_contagious = true
	elif hunger < 20.0:
		sickness_type = "food_poisoning"
		sickness_timer = randf_range(1.0, 2.0)
		is_contagious = false
	else:
		sickness_type = "cold"
		sickness_timer = randf_range(2.0, 5.0)
		is_contagious = true

func try_contagion(global_pos: Vector3, tracker: Node) -> void:
	if not is_sick or not is_contagious: return
	
	# Usar O(1) tracker para buscar víctimas cercanas (radio 5.0)
	if tracker:
		var nearby: Array = tracker.get_nearby(global_pos, 5.0, "villagers")
		for v in nearby:
			if not is_instance_valid(v): continue
			if v.needs.is_sick or v.needs.age < 5.0: continue
			
			var chance: float = 0.05
			if v.needs.age > 55.0: chance += 0.05
			if v.needs.hunger < 40.0: chance += 0.03
			
			if randf() < chance:
				v.needs.sickness_type = "cold"
				v.needs.sickness_timer = randf_range(2.0, 4.0)
				v.needs.is_sick = true
				v.needs.is_contagious = true
				# Contagiar a uno solo por tick (para no esparcir demasiado rápido)
				break


# ─── Embarazo ───────────────────────────────────────
func try_pregnancy() -> bool:
	if is_pregnant or age < 16.0 or age > 45.0: return false
	if age_category != "adult": return false
	if health < 50.0 or hunger < 40.0: return false
	if happiness < 40.0: return false
	var chance: float = 0.008
	if happiness > 70.0: chance *= 1.5
	if randf() < chance:
		is_pregnant = true
		pregnancy_timer = 30.0
		return true
	return false


# ─── Velocidad ────────────────────────────────────────────
func get_speed_multiplier() -> float:
	var m = 1.0
	if energy < 15.0: m *= 0.6
	if health < 30.0: m *= 0.7
	if is_sick: m *= 0.75
	if warmth < 20.0: m *= 0.7
	
	# Curva de vida: Penalización gradual en adultos mayores (de 45 a 65)
	# Pierde hasta 20% de velocidad linealmente a los 65
	var age_penalty: float = clampf(inverse_lerp(45.0, 65.0, age), 0.0, 1.0) * 0.2
	m *= (1.0 - age_penalty)
	
	if age < 14.0: m *= 0.8
	return m
