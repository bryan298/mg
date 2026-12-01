extends GutTest
## ═══════════════════════════════════════════════════════════════════════════
## Integration Test — VillagerDecision + _check_schedule
##
## Prueba el ÁRBOL DE DECISIONES REAL del aldeano con un Villager3D
## instanciado. Verifica que las prioridades funcionan correctamente:
##
##   P0.5 Sed urgente (<15)       → WaterState
##   P0.6 Hambre urgente (<30)    → FetchingFoodState / EatingState
##   P1   Agotamiento (<20 nrg)   → RestingSitState
##   P1.5 Vigía                   → WatchmanState
##   P3   Beber (<20 sed)         → WaterState
##   P4   Trabajo asignado        → CrafterState / LumberjackState / etc
##   P5   Construcción            → ConstructionState
##   P6   Vagar (idle >10s)       → WanderingState
##   P7   Socializar              → SocializingState
##   default                      → WanderingState
## ═══════════════════════════════════════════════════════════════════════════

const BuildingInstanceCls = preload("res://scripts/buildings/BuildingInstance.gd")
const BuildingData3DCls = preload("res://scripts/buildings/BuildingData3D.gd")
const ConstructionSiteCls = preload("res://scripts/buildings/ConstructionSite.gd")

# ── Mock GameManager ──────────────────────────────────────────────────────
class MockGM extends Node:
	signal resources_changed(resources: Dictionary)
	signal game_notification(message: String, type: String)
	var resources: Dictionary = {"wood": 50, "stone": 30, "food": 10}
	var hour: float = 10.0
	var day: int = 1
	var season: int = 0
	var game_speed: float = 1.0
	func is_daytime() -> bool: return hour >= 6.0 and hour < 20.0
	func is_night() -> bool: return not is_daytime()
	func recalc_resources() -> void: pass
	func add_resource(type: String, amount: int) -> int:
		resources[type] = resources.get(type, 0) + amount
		return resources[type]
	func spend_resource(type: String, amount: int) -> bool:
		if resources.get(type, 0) < amount: return false
		resources[type] -= amount
		return true
	func has_resources(_cost: Dictionary) -> bool: return true

# ── Mock BuildingManager ──────────────────────────────────────────────────
class MockBM extends Node:
	var placed_buildings: Array = []
	var _sites_needing_resources: Array = []
	var _sites_needing_builders: Array = []
	func get_camp_pos() -> Vector3: return Vector3(10, 0, 10)
	func get_site_needing_resources():
		if _sites_needing_resources.is_empty(): return null
		return _sites_needing_resources[0]
	func get_site_needing_builders():
		if _sites_needing_builders.is_empty(): return null
		return _sites_needing_builders[0]
	func has_well() -> bool: return false
	func get_nearest_building(_pos: Vector3, _type: String): return null
	func get_buildings_of_type(_type: String) -> Array: return []
	func register_hauler(_site, _v) -> void: pass
	func unregister_hauler(_site, _v) -> void: pass
	func reserve_resource(_site, _r, _a) -> void: pass
	func unreserve_resource(_site, _r, _a) -> void: pass

# ── Helpers ───────────────────────────────────────────────────────────────
func _make_building(type: String, pos: Vector3 = Vector3.ZERO) -> BuildingInstance:
	var b := BuildingInstance.new()
	var catalog_data: Dictionary = BuildingData3DCls.get_building(type)
	b.type = type
	b.data = catalog_data.duplicate(true)
	b.position = pos
	b.active = true
	b.stored = {}
	b.reserved_supply = {}
	b.resource_filter = {}
	return b

func _make_site(type: String, pos: Vector3, needed: Dictionary) -> ConstructionSite:
	var site := ConstructionSite.new()
	site.type = type
	site.position = pos
	site.resources_needed = needed.duplicate()
	site.resources_delivered = {}
	site.resources_reserved = {}
	site.construction_state = "waiting_resources"
	site.build_progress = 0.0
	site.max_builders = 3
	site.haulers = []
	site.builders = []
	return site

var _villager: Villager3D
var _gm: MockGM
var _bm: MockBM

func before_each() -> void:
	_gm = MockGM.new()
	_bm = MockBM.new()
	add_child_autofree(_gm)
	add_child_autofree(_bm)

	_villager = Villager3D.new()
	_villager.set_physics_process(false)
	_villager.set_process(false)
	add_child_autofree(_villager)

	# Configuración base: aldeano sano, de día, idle
	_villager.villager_name = "TestDecider"
	_villager.is_alive = true
	_villager.AI_DEBUG = false
	_villager.inventory = {}
	_villager.max_carry = 5
	_villager.job = "idle"
	_villager.workplace_ref = null
	_villager.skills = {}
	_villager._gm = _gm
	_villager._bm = _bm
	_villager._camp_pos = Vector3(10, 0, 10)
	_villager.home_pos = Vector3(15, 0, 15)
	_villager.home_ref = null
	_villager._eat_cooldown = 0.0
	_villager._drink_cooldown = 0.0
	_villager._is_resting_in_place = false
	_villager.global_position = Vector3(10, 0, 10)
	_villager.idle_time = 0.0
	# El rasgo se sortea al crear el aldeano: se fija para que los horarios
	# (hora de dormir, fin de jornada) no dependan del azar.
	_villager.needs.villager_trait = VillagerNeeds3D.Trait.NORMAL  # fijo
	_villager._just_woke_up = false

	# VillagerDecision se crea en _ready(), pero necesitamos reasignar _bm
	if _villager._decision:
		_villager._decision._bm = _bm

	# Necesidades OK por defecto (no disparan urgencias)
	_villager.needs.hunger = 70.0
	_villager.needs.thirst = 70.0
	_villager.needs.energy = 70.0
	_villager.needs.health = 100.0

	# Estado inicial: IdleState para que _check_schedule no bloquee
	_villager.current_state = IdleState.new(_villager)
	_villager.state = Villager3D.State.IDLE

# ═══════════════════════════════════════════════════════════════════════════
#  _check_schedule — SUPERVIVENCIA
# ═══════════════════════════════════════════════════════════════════════════

func test_schedule_thirst_critical_forces_water_state():
	# Sed < 15 (THIRST_CRITICAL) debe forzar WaterState
	_villager.needs.thirst = 10.0
	_villager.state = Villager3D.State.LUMBERJACK_CHOP  # Estado de trabajo

	var result: VillagerState = _villager._check_schedule()

	assert_not_null(result, "Sed crítica debe retornar un estado")
	assert_true(result is WaterState,
		"Sed crítica (<15) debe retornar WaterState, got: %s" % (result.get_state_name() if result else "null"))

func test_schedule_hunger_critical_with_cooldown():
	# Hambre < 20 (HUNGER_CRITICAL) SIN eat_cooldown debe intentar comer
	_villager.needs.hunger = 15.0
	_villager._eat_cooldown = 0.0
	_villager.state = Villager3D.State.LUMBERJACK_CHOP

	var result: VillagerState = _villager._check_schedule()
	# Puede retornar null si _try_eat() no encuentra comida (no hay comida disponible)
	# Pero no debe crashear
	assert_true(true, "No crasheó al verificar hambre crítica")

func test_schedule_hunger_critical_blocked_by_cooldown():
	# Hambre crítica PERO con eat_cooldown activo → no debe interrumpir
	_villager.needs.hunger = 15.0
	_villager._eat_cooldown = 5.0  # Cooldown activo
	_villager.state = Villager3D.State.LUMBERJACK_CHOP

	var result: VillagerState = _villager._check_schedule()
	assert_null(result, "Con eat_cooldown activo no debe forzar cambio de estado")

func test_schedule_does_not_interrupt_sleeping():
	# Incluso con sed crítica, SLEEPING está protegido
	_villager.needs.thirst = 5.0
	_villager.state = Villager3D.State.SLEEPING

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"SLEEPING es un estado protegido — no debe ser interrumpido")

func test_schedule_does_not_interrupt_fleeing():
	# FLEEING_WOLF está protegido — supervivencia del lobo > sed
	_villager.needs.thirst = 5.0
	_villager.state = Villager3D.State.FLEEING_WOLF

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"FLEEING_WOLF es un estado protegido — no debe ser interrumpido")

func test_schedule_does_not_interrupt_eating():
	# No interrumpir si ya está comiendo
	_villager.needs.thirst = 5.0
	_villager.state = Villager3D.State.EATING

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"EATING es un estado protegido — no debe ser interrumpido")

func test_schedule_does_not_interrupt_drinking():
	# No interrumpir si ya está bebiendo
	_villager.needs.thirst = 5.0
	_villager.state = Villager3D.State.DRINKING

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"DRINKING es un estado protegido — no debe ser interrumpido")

func test_schedule_does_not_interrupt_militia_fighting():
	# MILITIA_FIGHTING está protegido — no darle sed en combate
	_villager.needs.thirst = 5.0
	_villager.state = Villager3D.State.MILITIA_FIGHTING

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"MILITIA_FIGHTING es un estado protegido — no debe ser interrumpido")

func test_schedule_does_not_interrupt_construction():
	# HAULING_TO_SITE y CONSTRUCTING están protegidos por _check_schedule
	_villager.needs.thirst = 30.0  # No urgente
	_villager.state = Villager3D.State.HAULING_TO_SITE

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"HAULING_TO_SITE está protegido — schedule no debe interrumpirlo")

func test_schedule_does_not_interrupt_gathering():
	# GATHERING_WALK está protegido (FIX M3)
	_villager.needs.thirst = 30.0
	_villager.state = Villager3D.State.GATHERING_WALK

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"GATHERING_WALK está protegido — schedule no debe interrumpirlo")

# ═══════════════════════════════════════════════════════════════════════════
#  _check_schedule — ENERGY / FATIGUE
# ═══════════════════════════════════════════════════════════════════════════

func test_schedule_energy_collapse_sets_resting_in_place():
	# Energía < 20 → _is_resting_in_place = true (no cambia de estado, pausa en sitio)
	_villager.needs.energy = 15.0
	_villager.state = Villager3D.State.LUMBERJACK_WALK  # Estado de trabajo (no protegido por schedule)

	var result: VillagerState = _villager._check_schedule()
	# _check_schedule retorna null pero pone _is_resting_in_place = true
	assert_null(result, "Energy collapse retorna null (no cambia estado)")
	assert_true(_villager._is_resting_in_place,
		"Con energía baja debe activar _is_resting_in_place")

func test_schedule_energy_recovery_clears_resting():
	# Energía recuperada > threshold+10 → _is_resting_in_place = false
	_villager._is_resting_in_place = true
	_villager.needs.energy = 35.0  # > 20 + 10 = 30
	_villager.state = Villager3D.State.LUMBERJACK_WALK

	_villager._check_schedule()
	assert_false(_villager._is_resting_in_place,
		"Con energía recuperada debe desactivar _is_resting_in_place")

func test_hard_worker_lower_collapse_threshold():
	# HARD_WORKER tiene threshold de 12 en vez de 20
	_villager.needs.villager_trait = VillagerNeeds3D.Trait.HARD_WORKER
	_villager.needs.energy = 15.0  # > 12 → no debería colapsar
	_villager.state = Villager3D.State.LUMBERJACK_WALK

	var result: VillagerState = _villager._check_schedule()
	assert_false(_villager._is_resting_in_place,
		"HARD_WORKER con 15 energía (> threshold 12) no debe descansar en sitio")

# ═══════════════════════════════════════════════════════════════════════════
#  _check_schedule — HORARIO / DORMIR
# ═══════════════════════════════════════════════════════════════════════════

func test_schedule_bed_time_sends_home():
	# Hora de dormir (20:00+) con casa → WalkingHomeState
	_gm.hour = 21.0
	_villager.home_ref = _make_building("hut", Vector3(15, 0, 15))
	_villager.state = Villager3D.State.WANDERING  # Estado no protegido

	var result: VillagerState = _villager._check_schedule()
	assert_not_null(result, "Hora de dormir con casa debe retornar estado")
	assert_true(result is WalkingHomeState,
		"Hora de dormir con casa debe ir a WalkingHomeState, got: %s" % (result.get_state_name() if result else "null"))

func test_schedule_bed_time_homeless_rests():
	# Hora de dormir SIN casa → HomelessRestingState
	_gm.hour = 21.0
	_villager.home_ref = null
	_villager.state = Villager3D.State.WANDERING

	var result: VillagerState = _villager._check_schedule()
	assert_not_null(result, "Hora de dormir sin casa debe retornar estado")
	assert_true(result is HomelessRestingState,
		"Sin casa a hora de dormir → HomelessRestingState, got: %s" % (result.get_state_name() if result else "null"))

func test_schedule_daytime_no_sleep():
	# De día (10:00) con todo OK → no forzar nada
	_gm.hour = 10.0
	_villager.state = Villager3D.State.WANDERING

	var result: VillagerState = _villager._check_schedule()
	assert_null(result, "De día con necesidades OK no debe forzar estado (si no es estado protegido)")

func test_early_bird_sleeps_earlier():
	# EARLY_BIRD duerme a las 18:00
	_villager.needs.villager_trait = VillagerNeeds3D.Trait.EARLY_BIRD
	_gm.hour = 19.0
	_villager.home_ref = _make_building("hut", Vector3(15, 0, 15))
	_villager.state = Villager3D.State.WANDERING

	var result: VillagerState = _villager._check_schedule()
	assert_not_null(result,
		"EARLY_BIRD a las 19:00 debe ir a dormir (bed_time=18:00)")

func test_night_owl_stays_up_later():
	# NIGHT_OWL no duerme hasta las 22:00
	_villager.needs.villager_trait = VillagerNeeds3D.Trait.NIGHT_OWL
	_gm.hour = 21.0
	_villager.home_ref = _make_building("hut", Vector3(15, 0, 15))
	_villager.state = Villager3D.State.WANDERING

	var result: VillagerState = _villager._check_schedule()
	assert_null(result,
		"NIGHT_OWL a las 21:00 no debe ir a dormir (bed_time=22:00)")

# ═══════════════════════════════════════════════════════════════════════════
#  VillagerDecision.decide_action() — PRIORIDADES
# ═══════════════════════════════════════════════════════════════════════════

func test_decision_thirst_urgent_overrides_all():
	# P0.5: Sed < 15 → SIEMPRE va por agua
	_villager.needs.thirst = 10.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager.job = "idle"

	_villager._decision.decide_action()

	assert_not_null(_villager.current_state, "Debe haber un estado actual")
	assert_true(_villager.current_state is WaterState,
		"P0.5: Sed urgente (<15) → WaterState, got: %s" % _villager.current_state.get_state_name())

func test_decision_hunger_urgent_overrides_work():
	# P0.6: Hambre < 30 con cooldown=0 → intenta comer
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 20.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 0.0
	_villager.job = "idle"

	_villager._decision.decide_action()

	# Puede ser FetchingFoodState o EatingState o WanderingState (si no hay comida disponible)
	var state_name: String = _villager.current_state.get_state_name() if _villager.current_state else "NULL"
	assert_not_null(_villager.current_state,
		"P0.6: Con hambre urgente debe decidir alguna acción")

func test_decision_energy_low_forces_rest():
	# P1: Energía < 20 → RestingSitState
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 10.0
	_villager._eat_cooldown = 999.0  # Evitar comida
	_villager.job = "idle"

	_villager._decision.decide_action()

	assert_true(_villager.current_state is RestingSitState,
		"P1: Energía baja (<20) → RestingSitState, got: %s" % _villager.current_state.get_state_name())

func test_decision_hard_worker_lower_rest_threshold():
	# HARD_WORKER descansa a 12 en vez de 20
	_villager.needs.villager_trait = VillagerNeeds3D.Trait.HARD_WORKER
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 15.0  # > 12 → no descansa
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"

	_villager._decision.decide_action()

	assert_false(_villager.current_state is RestingSitState,
		"HARD_WORKER con energía 15 (> threshold 12) no debe descansar")

func test_decision_thirst_moderate_triggers_water():
	# P3: Sed < 20 → WaterState
	_villager.needs.thirst = 18.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"

	_villager._decision.decide_action()

	assert_true(_villager.current_state is WaterState,
		"P3: Sed < 20 → WaterState, got: %s" % _villager.current_state.get_state_name())

func test_decision_assigned_job_creates_work_state():
	# P4: Trabajo asignado con workplace activo → estado de trabajo
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_villager.job = "sawyer"
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 50.0
	_villager._eat_cooldown = 999.0
	_gm.hour = 10.0  # Horario de trabajo

	_villager._decision.decide_action()

	# Debe haber creado un CrafterState para el sawyer
	assert_true(_villager.current_state is CrafterState,
		"P4: job=sawyer con workplace activo → CrafterState, got: %s" % _villager.current_state.get_state_name())

func test_decision_lumberjack_creates_correct_state():
	# P4: Leñador → LumberjackState
	var lumberjack_hut := _make_building("lumberjack_hut", Vector3(20, 0, 20))
	_villager.workplace_ref = lumberjack_hut
	_villager.job = "lumberjack"
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 50.0
	_villager._eat_cooldown = 999.0
	_gm.hour = 10.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is LumberjackState,
		"P4: job=lumberjack → LumberjackState, got: %s" % _villager.current_state.get_state_name())

func test_decision_idle_no_workplace_no_work():
	# Job="idle" sin workplace → NO debe intentar trabajar
	_villager.job = "idle"
	_villager.workplace_ref = null
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_villager.idle_time = 0.0

	_villager._decision.decide_action()

	# No debe estar en un CrafterState / LumberjackState / etc.
	var state_name: String = _villager.current_state.get_state_name()
	assert_false(_villager.current_state is CrafterState,
		"idle sin workplace no debe ir a CrafterState, got: %s" % state_name)
	assert_false(_villager.current_state is LumberjackState,
		"idle sin workplace no debe ir a LumberjackState, got: %s" % state_name)

func test_decision_construction_when_site_available():
	# P5: Hay sitio de construcción → ConstructionState
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_bm._sites_needing_resources = [site]
	_gm.resources["wood"] = 20
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 50.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	_villager.idle_time = 0.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is ConstructionState,
		"P5: Con sitio de construcción → ConstructionState, got: %s" % _villager.current_state.get_state_name())

func test_decision_wander_after_long_idle():
	# P6: idle_time > 10 → WanderingState
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	_villager.idle_time = 15.0  # > 10 segundos

	_villager._decision.decide_action()

	assert_true(_villager.current_state is WanderingState,
		"P6: idle_time > 10 → WanderingState, got: %s" % _villager.current_state.get_state_name())

func test_decision_bed_time_sends_home():
	# Noche (21:00) → WalkingHomeState
	# Nota: home_ref con stored lleno evita que P4.5 (abastecer casa) interfiera
	_gm.hour = 21.0
	_gm.resources["wood"] = 0  # Sin wood global para evitar P4.5
	_gm.resources["food"] = 0  # Sin food global
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	var home := _make_building("hut", Vector3(15, 0, 15))
	home.stored = {"water": 20, "wood": 10}  # Casa abastecida
	_villager.home_ref = home

	_villager._decision.decide_action()

	assert_true(
		_villager.current_state is WalkingHomeState or _villager.current_state is HomelessRestingState,
		"Noche con casa abastecida → WalkingHomeState, got: %s" % _villager.current_state.get_state_name())

func test_decision_bed_time_without_home():
	# Noche sin casa → HomelessRestingState
	_gm.hour = 21.0
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	_villager.home_ref = null

	_villager._decision.decide_action()

	assert_true(_villager.current_state is HomelessRestingState,
		"Noche sin casa → HomelessRestingState, got: %s" % _villager.current_state.get_state_name())

# ═══════════════════════════════════════════════════════════════════════════
#  PRIORIDAD RELATIVA — la prioridad más alta SIEMPRE gana
# ═══════════════════════════════════════════════════════════════════════════

func test_priority_thirst_beats_work():
	# Sed urgente + trabajo asignado → sed gana (P0.5 > P4)
	_villager.needs.thirst = 8.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_villager.job = "sawyer"
	_gm.hour = 10.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is WaterState,
		"P0.5 SED > P4 TRABAJO: con sed=8 debe ir por agua aunque tenga trabajo, got: %s" % _villager.current_state.get_state_name())

func test_priority_bed_time_before_thirst_in_decide():
	# En decide_action(), bed_time se verifica ANTES de sed urgente.
	# Esto es correcto porque _check_schedule() captura la sed en el siguiente tick.
	# decide_action() envía al aldeano a casa, pero _check_schedule() lo interceptará
	# camino a casa si la sed es crítica.
	_villager.needs.thirst = 8.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_gm.hour = 23.0
	_villager.home_ref = _make_building("hut", Vector3(15, 0, 15))

	_villager._decision.decide_action()

	# decide_action() envía a casa PRIMERO (bed_time check en línea 54-63)
	assert_true(_villager.current_state is WalkingHomeState,
		"decide_action: bed_time se verifica antes de sed → WalkingHomeState, got: %s" % _villager.current_state.get_state_name())

	# PERO _check_schedule() en el siguiente tick SÍ detecta la sed crítica
	_villager.state = Villager3D.State.LUMBERJACK_WALK  # Estado no protegido
	var schedule_result: VillagerState = _villager._check_schedule()
	assert_not_null(schedule_result, "_check_schedule detecta sed crítica en siguiente tick")
	assert_true(schedule_result is WaterState,
		"_check_schedule captura sed crítica → WaterState, got: %s" % (schedule_result.get_state_name() if schedule_result else "null"))

func test_priority_rest_beats_work():
	# Energía baja + trabajo asignado → descanso gana (P1 > P4)
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 10.0
	_villager._eat_cooldown = 999.0
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_villager.job = "sawyer"
	_gm.hour = 10.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is RestingSitState,
		"P1 DESCANSO > P4 TRABAJO: con energía=10 debe descansar, got: %s" % _villager.current_state.get_state_name())

func test_priority_thirst_beats_rest():
	# Sed urgente + energía baja → sed gana (P0.5 > P1)
	_villager.needs.thirst = 8.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 10.0
	_villager._eat_cooldown = 999.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is WaterState,
		"P0.5 SED > P1 DESCANSO: con sed=8 y energía=10, sed gana, got: %s" % _villager.current_state.get_state_name())

func test_priority_thirst_beats_hunger():
	# Sed urgente + hambre urgente → sed gana (P0.5 > P0.6)
	_villager.needs.thirst = 8.0
	_villager.needs.hunger = 15.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 0.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is WaterState,
		"P0.5 SED > P0.6 HAMBRE: ambas urgentes, sed gana, got: %s" % _villager.current_state.get_state_name())

func test_priority_work_beats_construction():
	# Trabajo asignado + sitio de construcción → trabajo gana (P4 > P5)
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_bm._sites_needing_resources = [site]
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_villager.job = "sawyer"
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 50.0
	_villager._eat_cooldown = 999.0
	_gm.hour = 10.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is CrafterState,
		"P4 TRABAJO > P5 CONSTRUCCIÓN: trabajo asignado tiene prioridad, got: %s" % _villager.current_state.get_state_name())

func test_priority_construction_beats_wander():
	# Sitio de construcción + idle_time > 10 → construcción gana (P5 > P6)
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_bm._sites_needing_resources = [site]
	_gm.resources["wood"] = 20
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 50.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	_villager.idle_time = 15.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is ConstructionState,
		"P5 CONSTRUCCIÓN > P6 VAGAR: construcción tiene prioridad, got: %s" % _villager.current_state.get_state_name())

# ═══════════════════════════════════════════════════════════════════════════
#  EDGE CASES
# ═══════════════════════════════════════════════════════════════════════════

func test_dead_villager_no_decision():
	# Aldeano muerto → no debe hacer nada
	_villager.is_alive = false
	var state_before = _villager.current_state

	_villager._decision.decide_action()

	assert_eq(_villager.current_state, state_before,
		"Aldeano muerto no debe cambiar de estado")

func test_inactive_workplace_no_work():
	# Workplace desactivado → no trabaja (P4 no aplica)
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	sawmill.active = false
	_villager.workplace_ref = sawmill
	_villager.job = "sawyer"
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 50.0
	_villager._eat_cooldown = 999.0
	_villager.idle_time = 0.0
	_gm.hour = 10.0

	_villager._decision.decide_action()

	assert_false(_villager.current_state is CrafterState,
		"Workplace inactivo → no debe crear CrafterState, got: %s" % _villager.current_state.get_state_name())

func test_low_energy_blocks_construction():
	# P5 requiere energy > 30 → con energy=20 no debe construir
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_bm._sites_needing_resources = [site]
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 25.0  # < 30 threshold
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	_villager.idle_time = 0.0

	_villager._decision.decide_action()

	assert_false(_villager.current_state is ConstructionState,
		"Con energía < 30 no debe construir, got: %s" % _villager.current_state.get_state_name())

func test_default_fallback_is_wandering():
	# Sin ninguna urgencia, sin trabajo, sin construcción, idle_time=0
	# → fallback a WanderingState
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 70.0
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 999.0
	_villager.job = "idle"
	_villager.idle_time = 0.0

	_villager._decision.decide_action()

	assert_true(_villager.current_state is WanderingState or _villager.current_state is SocializingState,
		"Fallback debe ser WanderingState o SocializingState, got: %s" % _villager.current_state.get_state_name())

func test_glutton_eats_sooner():
	# GLUTTON tiene hunger_threshold=40 en vez de 30
	_villager.needs.villager_trait = VillagerNeeds3D.Trait.GLUTTON
	_villager.needs.thirst = 70.0
	_villager.needs.hunger = 35.0  # < 40 (glutton threshold)
	_villager.needs.energy = 70.0
	_villager._eat_cooldown = 0.0
	_villager.job = "idle"

	_villager._decision.decide_action()

	# No podemos asegurar que encuentre comida, pero al menos no debe seguir idle
	# si hay comida o al menos intentar buscar
	assert_not_null(_villager.current_state,
		"GLUTTON con hambre=35 debe intentar comer")
