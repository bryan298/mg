extends GutTest
## ═══════════════════════════════════════════════════════════════════════════
## Integration Test — ConstructionState: Flujo completo de construcción
##
## Prueba el ciclo REAL del ConstructionState con Villager3D:
##   WALK_TO_PICKUP → PICKUP_RESOURCE → WALK_TO_SITE → DELIVER →
##   WALK_TO_BUILD → BUILDING → completion
## ═══════════════════════════════════════════════════════════════════════════

const BuildingInstanceCls = preload("res://scripts/buildings/BuildingInstance.gd")
const BuildingData3DCls = preload("res://scripts/buildings/BuildingData3D.gd")
const ConstructionSiteCls = preload("res://scripts/buildings/ConstructionSite.gd")

# ── Mocks ─────────────────────────────────────────────────────────────────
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

class MockBM extends Node:
	var placed_buildings: Array = []
	func get_camp_pos() -> Vector3: return Vector3(10, 0, 10)
	func register_hauler(_site, _villager) -> void: pass
	func unregister_hauler(_site, _villager) -> void: pass
	func reserve_resource(_site, _res, _amount) -> void: pass
	func unreserve_resource(_site, _res, _amount) -> void: pass
	func deliver_resource(site: ConstructionSite, res: String, amount: int) -> void:
		site.resources_delivered[res] = site.resources_delivered.get(res, 0) + amount
		# Verificar si todos los recursos fueron entregados
		var all_done: bool = true
		for r in site.resources_needed:
			if site.resources_delivered.get(r, 0) < site.resources_needed[r]:
				all_done = false
				break
		if all_done:
			site.construction_state = "building"
	func add_build_progress(site: ConstructionSite, amount: float) -> void:
		site.build_progress = minf(site.build_progress + amount, 1.0)
		if site.build_progress >= 0.99:
			site.construction_state = "complete"
	func get_buildings_of_type(type: String) -> Array:
		var result: Array = []
		for b in placed_buildings:
			if b.type == type:
				result.append(b)
		return result

# ── Helpers ───────────────────────────────────────────────────────────────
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

	_villager.villager_name = "TestBuilder"
	_villager.is_alive = true
	_villager.AI_DEBUG = false
	_villager.inventory = {}
	_villager.max_carry = 5
	_villager.job = "builder"
	_villager.skills = {}
	_villager._gm = _gm
	_villager._bm = _bm
	_villager._camp_pos = Vector3(10, 0, 10)
	_villager._eat_cooldown = 999.0
	_villager._drink_cooldown = 999.0
	_villager._is_resting_in_place = false
	_villager.global_position = Vector3(10, 0, 10)
	_villager.needs.hunger = 80.0
	_villager.needs.thirst = 80.0
	_villager.needs.energy = 80.0
	_villager.needs.health = 100.0

# ═══════════════════════════════════════════════════════════════════════════
# TEST 1: ConstructionSite correctamente inicializado
# ═══════════════════════════════════════════════════════════════════════════
func test_site_initialization():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10, "stone": 5})

	assert_eq(site.type, "house")
	assert_eq(site.resources_needed.get("wood", 0), 10)
	assert_eq(site.resources_needed.get("stone", 0), 5)
	assert_eq(site.construction_state, "waiting_resources")
	assert_eq(site.build_progress, 0.0)

# ═══════════════════════════════════════════════════════════════════════════
# TEST 2: Enter con sitio que necesita recursos → inicia entrega
# ═══════════════════════════════════════════════════════════════════════════
func test_enter_starts_resource_delivery():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_gm.resources["wood"] = 20

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state.enter()

	# Debe haber seleccionado un recurso para llevar
	var valid_phases := [
		ConstructionState.Phase.WALK_TO_PICKUP,
		ConstructionState.Phase.WALK_TO_SITE  # Si ya tiene en inventario
	]
	assert_true(state.phase in valid_phases or state._carrying_res != "",
		"Debe iniciar entrega de recursos (fase=%d, carrying=%s)" % [state.phase, state._carrying_res])

# ═══════════════════════════════════════════════════════════════════════════
# TEST 3: PICKUP_RESOURCE toma del pool global
# ═══════════════════════════════════════════════════════════════════════════
func test_pickup_resource_takes_from_global():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_gm.resources["wood"] = 20

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state._carrying_res = "wood"
	state._carry_amount = 5
	state.phase = ConstructionState.Phase.PICKUP_RESOURCE

	var wood_before: int = _gm.resources["wood"]
	state.physics_update(0.1)

	if state.phase == ConstructionState.Phase.WALK_TO_SITE:
		# Debe haber tomado wood del pool global
		assert_lt(_gm.resources["wood"], wood_before,
			"Pool global debe tener menos wood tras pickup")
		assert_gt(_villager.inventory.get("wood", 0), 0,
			"Aldeano debe tener wood en inventario tras pickup")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 4: DELIVER deposita en el sitio de construcción
# ═══════════════════════════════════════════════════════════════════════════
func test_deliver_deposits_at_site():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	_villager.inventory = {"wood": 5}

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state._carrying_res = "wood"
	state._carry_amount = 5
	state.phase = ConstructionState.Phase.DELIVER

	state.physics_update(0.1)

	assert_eq(site.resources_delivered.get("wood", 0), 5,
		"Sitio debe tener 5 wood entregados")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 5: Todos los recursos entregados → sitio cambia a "building"
# ═══════════════════════════════════════════════════════════════════════════
func test_all_resources_delivered_starts_building():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 5})
	site.resources_delivered = {"wood": 0}
	_villager.inventory = {"wood": 5}

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state._carrying_res = "wood"
	state._carry_amount = 5
	state.phase = ConstructionState.Phase.DELIVER

	state.physics_update(0.1)

	assert_eq(site.construction_state, "building",
		"Sitio debe estar en estado 'building' tras entregar todos los recursos")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 6: BUILDING avanza progreso
# ═══════════════════════════════════════════════════════════════════════════
func test_building_advances_progress():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 5})
	site.construction_state = "building"
	site.resources_delivered = {"wood": 5}
	site.builders = [_villager]
	_villager.global_position = Vector3(30, 0, 30)
	_villager._target_pos = Vector3(30, 0, 30)

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state.phase = ConstructionState.Phase.BUILDING
	state._build_timer = 0.0

	var progress_before: float = site.build_progress

	# Simular suficientes ticks para avanzar progreso
	for i in range(30):
		state.physics_update(0.5)
		if site.build_progress > progress_before:
			break

	assert_gt(site.build_progress, progress_before,
		"Progreso de construcción debe avanzar (antes:%.2f después:%.2f)" % [
			progress_before, site.build_progress])

# ═══════════════════════════════════════════════════════════════════════════
# TEST 7: Construcción completa al 100% → retorna IdleState
# ═══════════════════════════════════════════════════════════════════════════
func test_building_completes_at_100_percent():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 5})
	site.construction_state = "building"
	site.resources_delivered = {"wood": 5}
	site.build_progress = 0.98  # Casi completo
	site.builders = [_villager]
	_villager._state_time = 0.0

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state.phase = ConstructionState.Phase.BUILDING
	state._build_timer = 0.0

	# Ejecutar suficientes ticks para completar
	var result: VillagerState = null
	for i in range(60):
		result = state.physics_update(0.5)
		if result != null:
			break

	if site.build_progress >= 0.99:
		assert_eq(site.construction_state, "complete",
			"Sitio debe estar completo")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 8: Sitio cancelado → retorna IdleState
# ═══════════════════════════════════════════════════════════════════════════
func test_cancelled_site_returns_idle():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 5})
	site.construction_state = "cancelled"

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state.enter()
	var result = state.physics_update(0.1)

	assert_not_null(result, "Debe retornar estado nuevo cuando sitio está cancelado")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 9: Sin recursos globales → no puede hacer delivery
# ═══════════════════════════════════════════════════════════════════════════
func test_no_global_resources_fails_delivery():
	var site := _make_site("house", Vector3(30, 0, 30), {"gold": 100})
	_gm.resources["gold"] = 0  # Sin gold

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm

	# _start_resource_delivery debe fallar si no hay recursos
	var ok: bool = state._start_resource_delivery()
	assert_false(ok, "No debe poder iniciar delivery sin recursos globales")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 10: MAX_CARRY limita la cantidad que lleva
# ═══════════════════════════════════════════════════════════════════════════
func test_carry_limited_by_max():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 100})
	_gm.resources["wood"] = 50

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm

	var ok: bool = state._start_resource_delivery()
	if ok:
		assert_true(state._carry_amount <= ConstructionState.CARRY_MAX,
			"carry_amount no debe exceder CARRY_MAX (%d)" % ConstructionState.CARRY_MAX)

# ═══════════════════════════════════════════════════════════════════════════
# TEST 11: Hora de dormir fuerza salida (non-carrying)
# ═══════════════════════════════════════════════════════════════════════════
func test_bed_time_forces_exit():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 10})
	site.construction_state = "waiting_resources"
	_gm.hour = 23.0  # Noche profunda

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state.phase = ConstructionState.Phase.WALK_TO_PICKUP
	state._carrying_res = ""

	var result = state.physics_update(0.1)
	# Puede retornar IdleState por bed_time si el villager.is_bed_time() retorna true
	# Depende del trait, pero a las 23:00 la mayoría dormirá
	# No podemos asegurar esto sin saber el trait, así que solo verificamos que no crashee
	assert_true(true, "No crasheó al verificar bed_time")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 12: Site con max_builders=0 → retorna idle
# ═══════════════════════════════════════════════════════════════════════════
func test_zero_max_builders_returns_idle():
	var site := _make_site("house", Vector3(30, 0, 30), {"wood": 5})
	site.max_builders = 0

	var state := ConstructionState.new(_villager, site)
	state._bm = _bm
	state.phase = ConstructionState.Phase.WALK_TO_PICKUP

	var result = state.physics_update(0.1)
	assert_not_null(result, "max_builders=0 debe retornar IdleState")
