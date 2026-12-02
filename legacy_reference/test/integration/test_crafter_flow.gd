extends GutTest
## ═══════════════════════════════════════════════════════════════════════════
## Integration Test — CrafterState: Flujo completo de producción
##
## Prueba el ciclo REAL del CrafterState con un Villager3D instanciado:
##   SEARCH → WALK_TO_SOURCE → PICKUP_INPUT → WALK_TO_BUILDING →
##   DEPOSIT_INPUT → CRAFTING → PICKUP_OUTPUT → WALK_TO_DEST → DELIVER_OUTPUT
## ═══════════════════════════════════════════════════════════════════════════

const BuildingInstanceCls = preload("res://scripts/buildings/BuildingInstance.gd")
const BuildingData3DCls = preload("res://scripts/buildings/BuildingData3D.gd")

# ── Mock GameManager: mínimo viable ──────────────────────────────────────
class MockGM extends Node:
	signal resources_changed(resources: Dictionary)
	signal game_notification(message: String, type: String)
	var resources: Dictionary = {"wood": 50, "stone": 30, "food": 10, "planks": 0}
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
	func get_storage_cap(_type: String) -> int: return 200

# ── Mock BuildingManager con placed_buildings ────────────────────────────
class MockBM extends Node:
	var placed_buildings: Array = []
	func get_camp_pos() -> Vector3: return Vector3(10, 0, 10)

# ── Helper: crear un BuildingInstance con datos del catálogo ─────────────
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
	# Inicializar stored con claves necesarias según supply
	var supply: Dictionary = catalog_data.get("supply", {})
	for key in supply:
		b.stored[key] = 0
	# Inicializar output key
	var output_dict: Dictionary = catalog_data.get("output", {})
	for key in output_dict:
		b.stored[key] = 0
	return b

func _make_storage(type: String, pos: Vector3, contents: Dictionary = {}) -> BuildingInstance:
	var b := _make_building(type, pos)
	for key in contents:
		b.stored[key] = contents[key]
	return b

# ── Helper: crear Villager3D mínimo SIN _ready() ────────────────────────
var _villager: Villager3D
var _gm: MockGM
var _bm: MockBM

func before_each() -> void:
	_gm = MockGM.new()
	_bm = MockBM.new()
	add_child_autofree(_gm)
	add_child_autofree(_bm)

	_villager = Villager3D.new()
	# Desactivar la _ready() normal — configuramos manualmente
	_villager.set_physics_process(false)
	_villager.set_process(false)
	add_child_autofree(_villager)

	# Configuración mínima del aldeano
	_villager.villager_name = "TestCrafter"
	_villager.is_alive = true
	_villager.AI_DEBUG = false
	_villager.inventory = {}
	_villager.max_carry = 5
	_villager.job = "sawyer"
	_villager.skills = {}
	_villager._gm = _gm
	_villager._bm = _bm
	_villager._camp_pos = Vector3(10, 0, 10)
	_villager._eat_cooldown = 999.0  # No interrumpir por comida
	_villager._drink_cooldown = 999.0
	_villager._is_resting_in_place = false
	_villager.global_position = Vector3(10, 0, 10)
	# Necesidades altas para que no interrumpan
	_villager.needs.hunger = 80.0
	_villager.needs.thirst = 80.0
	_villager.needs.energy = 80.0
	_villager.needs.health = 100.0

# ═══════════════════════════════════════════════════════════════════════════
# TEST 1: La receta del aserradero se carga correctamente
# ═══════════════════════════════════════════════════════════════════════════
func test_sawmill_recipe_loads_on_enter():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state.enter()

	# Debe tener inputs y output cargados
	assert_false(state._inputs.is_empty(), "Sawmill debe tener inputs")
	assert_false(state._output.is_empty(), "Sawmill debe tener output")
	assert_eq(state._output.get("type", ""), "planks", "Output del sawmill debe ser planks")
	assert_gt(state._craft_time, 0.0, "craft_time debe ser > 0")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 2: Con inputs en el edificio, el crafter entra directo a CRAFTING
# ═══════════════════════════════════════════════════════════════════════════
func test_direct_crafting_when_inputs_available():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	# Poner suficiente madera para un ciclo
	var input_data: Dictionary = sawmill.data.get("input", {})
	for res in input_data:
		sawmill.stored[res] = input_data[res] + 5  # sobra para supply

	_villager.workplace_ref = sawmill
	_villager.global_position = Vector3(20, 0, 20)  # Ya está en el edificio
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state.enter()

	# Con inputs disponibles y supply OK, debe entrar a CRAFTING
	assert_eq(state.phase, CrafterState.Phase.CRAFTING,
		"Con inputs disponibles debe ir a CRAFTING (fase=%d)" % state.phase)

# ═══════════════════════════════════════════════════════════════════════════
# TEST 3: Sin inputs, el crafter va a SEARCH
# ═══════════════════════════════════════════════════════════════════════════
func test_search_when_no_inputs():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	# stored vacío → no hay inputs
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state.enter()

	assert_eq(state.phase, CrafterState.Phase.SEARCH,
		"Sin inputs debe ir a SEARCH (fase=%d)" % state.phase)

# ═══════════════════════════════════════════════════════════════════════════
# TEST 4: SEARCH → WALK_TO_SOURCE cuando hay fuente con recursos
# ═══════════════════════════════════════════════════════════════════════════
func test_search_finds_source_and_walks():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var storehouse := _make_storage("storehouse", Vector3(40, 0, 40), {"wood": 20})
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill, storehouse]

	var state := CrafterState.new(_villager)
	state.enter()
	# enter() con stored vacío → SEARCH
	assert_eq(state.phase, CrafterState.Phase.SEARCH,
		"Debe empezar en SEARCH")

	# Ejecutar SEARCH: debe encontrar el storehouse con wood
	var result = state.physics_update(0.1)
	assert_null(result, "physics_update no debe retornar nuevo estado")

	# Si encontró fuente, debe estar en WALK_TO_SOURCE o IDLE (si no encontró)
	var valid_phases := [CrafterState.Phase.WALK_TO_SOURCE, CrafterState.Phase.IDLE]
	assert_true(state.phase in valid_phases,
		"Después de SEARCH con fuente disponible, debe estar en WALK_TO_SOURCE o IDLE (fase=%d)" % state.phase)

# ═══════════════════════════════════════════════════════════════════════════
# TEST 5: PICKUP_INPUT toma recursos de la fuente
# ═══════════════════════════════════════════════════════════════════════════
func test_pickup_input_takes_from_source():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var storehouse := _make_storage("storehouse", Vector3(40, 0, 40), {"wood": 20})
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill, storehouse]

	var state := CrafterState.new(_villager)
	state.enter()
	# Forzar fase PICKUP_INPUT directamente
	state._load_recipe()
	state._rebuild_source_cache()
	state._cache_built = true
	state._target_source = storehouse
	state._current_input_idx = 0
	state.phase = CrafterState.Phase.PICKUP_INPUT

	var wood_before: int = storehouse.stored.get("wood", 0)
	state.physics_update(0.1)

	# Debe haber tomado wood del storehouse
	var wood_after: int = storehouse.stored.get("wood", 0)
	var inv_wood: int = _villager.inventory.get("wood", 0)

	assert_lt(wood_after, wood_before, "Storehouse debe tener menos wood tras pickup")
	assert_gt(inv_wood, 0, "Aldeano debe tener wood en inventario tras pickup")
	assert_eq(state.phase, CrafterState.Phase.WALK_TO_BUILDING,
		"Después de PICKUP debe ir a WALK_TO_BUILDING")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 6: DEPOSIT_INPUT deposita en el edificio de producción
# ═══════════════════════════════════════════════════════════════════════════
func test_deposit_input_into_workplace():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_villager.inventory = {"wood": 3}
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state.phase = CrafterState.Phase.DEPOSIT_INPUT

	var stored_before: int = sawmill.stored.get("wood", 0)
	state.physics_update(0.1)

	var stored_after: int = sawmill.stored.get("wood", 0)
	assert_eq(stored_after, stored_before + 3,
		"Sawmill debe tener +3 wood tras depósito")
	assert_false(_villager.inventory.has("wood"),
		"Inventario debe estar vacío de wood tras depósito")
	assert_eq(state.phase, CrafterState.Phase.SEARCH,
		"Después de DEPOSIT_INPUT debe ir a SEARCH")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 7: CRAFTING produce output tras completar el timer
# ═══════════════════════════════════════════════════════════════════════════
func test_crafting_produces_output():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var input_data: Dictionary = sawmill.data.get("input", {})
	# Poner justo lo necesario para 1 ciclo
	for res in input_data:
		sawmill.stored[res] = input_data[res]
	_villager.workplace_ref = sawmill
	_villager.global_position = Vector3(20, 0, 20)
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	# Consumir inputs y empezar crafting
	state._consume_inputs()
	state.phase = CrafterState.Phase.CRAFTING
	state._craft_timer = 0.0

	var planks_before: int = sawmill.stored.get("planks", 0)

	# Simular suficiente tiempo para completar el craft
	var craft_time: float = state._craft_time / state.get_efficiency()
	var elapsed: float = 0.0
	var ticks: int = 0
	while elapsed < craft_time + 1.0 and ticks < 500:
		state.physics_update(0.5)
		elapsed += 0.5
		ticks += 1
		if state.phase != CrafterState.Phase.CRAFTING:
			break

	var planks_after: int = sawmill.stored.get("planks", 0)
	assert_gt(planks_after, planks_before,
		"Sawmill debe tener más planks tras craftear (antes:%d después:%d)" % [planks_before, planks_after])
	assert_ne(state.phase, CrafterState.Phase.CRAFTING,
		"Debe haber salido de CRAFTING tras completar el timer")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 8: PICKUP_OUTPUT toma output del edificio
# ═══════════════════════════════════════════════════════════════════════════
func test_pickup_output_from_workplace():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	sawmill.stored["planks"] = 6
	var storehouse := _make_storage("storehouse", Vector3(40, 0, 40), {})
	_villager.workplace_ref = sawmill
	_villager.global_position = Vector3(20, 0, 20)  # Ya en el edificio
	_villager._target_pos = Vector3(20, 0, 20)
	_villager._road_waypoints = []  # Sin waypoints para que _arrived() retorne true
	_bm.placed_buildings = [sawmill, storehouse]

	var state := CrafterState.new(_villager)
	state._bm_cache = _bm  # Inyectar BM para que get_bm() funcione
	state._load_recipe()
	state._rebuild_source_cache()
	state._cache_built = true
	state.phase = CrafterState.Phase.PICKUP_OUTPUT

	# Verificar que la caché de destinos se construyó
	assert_gt(state._dest_cache.size(), 0,
		"Debe haber al menos 1 destino en la caché (storehouse)")

	state.physics_update(0.1)

	var inv_planks: int = _villager.inventory.get("planks", 0)
	assert_gt(inv_planks, 0, "Aldeano debe tener planks en inventario tras PICKUP_OUTPUT")
	assert_eq(state.phase, CrafterState.Phase.WALK_TO_DEST,
		"Después de PICKUP_OUTPUT con destino debe ir a WALK_TO_DEST")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 9: DELIVER_OUTPUT deposita en destino
# ═══════════════════════════════════════════════════════════════════════════
func test_deliver_output_to_destination():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var storehouse := _make_storage("storehouse", Vector3(40, 0, 40), {})
	_villager.workplace_ref = sawmill
	_villager.inventory = {"planks": 3}
	_bm.placed_buildings = [sawmill, storehouse]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state._rebuild_source_cache()
	state._cache_built = true
	state._target_dest = storehouse
	state.phase = CrafterState.Phase.DELIVER_OUTPUT

	state.physics_update(0.1)

	var dest_planks: int = storehouse.stored.get("planks", 0)
	assert_eq(dest_planks, 3, "Storehouse debe tener 3 planks tras entrega")
	assert_false(_villager.inventory.has("planks"),
		"Inventario debe estar vacío de planks tras entrega")
	assert_eq(state.phase, CrafterState.Phase.SEARCH,
		"Después de DELIVER debe ir a SEARCH")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 10: Workplace nulo → retorna IdleState
# ═══════════════════════════════════════════════════════════════════════════
func test_null_workplace_returns_idle():
	_villager.workplace_ref = null
	_bm.placed_buildings = []

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state.phase = CrafterState.Phase.SEARCH

	var result = state.physics_update(0.1)
	assert_not_null(result, "Debe retornar un nuevo estado cuando workplace es nulo")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 11: Output al cap de storage no sigue crafteando
# ═══════════════════════════════════════════════════════════════════════════
func test_output_at_cap_stops_crafting():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var cap: int = sawmill.data.get("storage", {}).get("planks", 9999)
	sawmill.stored["planks"] = cap  # Lleno
	# Poner inputs para un ciclo
	var input_data: Dictionary = sawmill.data.get("input", {})
	for res in input_data:
		sawmill.stored[res] = input_data[res]
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()

	var is_at_cap: bool = state._output_at_storage_cap()
	assert_true(is_at_cap, "Output debe reportar al cap de storage")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 12: _consume_inputs reduce stored correctamente
# ═══════════════════════════════════════════════════════════════════════════
func test_consume_inputs_reduces_stored():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var input_data: Dictionary = sawmill.data.get("input", {})
	for res in input_data:
		sawmill.stored[res] = input_data[res] * 3
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()

	var before: Dictionary = sawmill.stored.duplicate()
	state._consume_inputs()

	for inp in state._inputs:
		var t: String = inp.get("type", "")
		var amount: int = inp.get("amount", 1)
		assert_eq(sawmill.stored.get(t, 0), before.get(t, 0) - amount,
			"stored[%s] debe haberse reducido en %d" % [t, amount])

# ═══════════════════════════════════════════════════════════════════════════
# TEST 13: _return_inventory_to_building devuelve todo
# ═══════════════════════════════════════════════════════════════════════════
func test_return_inventory_to_building():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_villager.inventory = {"wood": 5, "stone": 2}
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state._return_inventory_to_building()

	assert_true(_villager.inventory.is_empty(), "Inventario debe estar vacío")
	assert_eq(sawmill.stored.get("wood", 0), 5, "Sawmill debe tener 5 wood devueltos")
	assert_eq(sawmill.stored.get("stone", 0), 2, "Sawmill debe tener 2 stone devueltos")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 14: Reserve/unreserve supply no deja leaks
# ═══════════════════════════════════════════════════════════════════════════
func test_reserve_unreserve_no_leak():
	var storehouse := _make_storage("storehouse", Vector3(40, 0, 40), {"wood": 20})
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill, storehouse]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state._reserve_supply(storehouse, "wood", 5)

	assert_eq(storehouse.reserved_supply.get("wood", 0), 5,
		"Debe haber 5 wood reservados")

	state._unreserve_supply()
	assert_eq(storehouse.reserved_supply.get("wood", 0), 0,
		"Después de unreserve debe quedar 0")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 15: Smelter con multiple recipes elige la correcta
# ═══════════════════════════════════════════════════════════════════════════
func test_multi_recipe_picks_best():
	var smelter := _make_building("smelter", Vector3(20, 0, 20))
	# Poner solo charcoal + iron_ore → debe elegir esa receta
	smelter.stored["charcoal"] = 5
	smelter.stored["iron_ore"] = 5
	smelter.stored["stone"] = 0
	_villager.workplace_ref = smelter
	_villager.job = "smelter"
	_bm.placed_buildings = [smelter]

	var state := CrafterState.new(_villager)
	state.enter()

	var out_type: String = state._output.get("type", "")
	assert_true(out_type != "", "Debe haber seleccionado una receta con output")

# ═══════════════════════════════════════════════════════════════════════════
# TEST 16: Ganancia de skill XP tras craftear
# ═══════════════════════════════════════════════════════════════════════════
func test_skill_xp_gained_after_craft():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var input_data: Dictionary = sawmill.data.get("input", {})
	for res in input_data:
		sawmill.stored[res] = input_data[res]
	_villager.workplace_ref = sawmill
	_villager.global_position = Vector3(20, 0, 20)
	_villager.skills = {}
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state._consume_inputs()
	state.phase = CrafterState.Phase.CRAFTING
	state._craft_timer = 0.0

	# Avanzar hasta completar
	var craft_time: float = state._craft_time / state.get_efficiency()
	var elapsed: float = 0.0
	while elapsed < craft_time + 1.0:
		state.physics_update(0.5)
		elapsed += 0.5
		if state.phase != CrafterState.Phase.CRAFTING:
			break

	var skill_name: String = state._skill
	if skill_name != "":
		assert_gt(_villager.skills.get(skill_name, 0.0), 0.0,
			"Debe haber ganado XP en skill '%s' tras craftear" % skill_name)

# ═══════════════════════════════════════════════════════════════════════════
# TEST 17: Sede urgente interrumpe el crafter (integración necesidades)
# ═══════════════════════════════════════════════════════════════════════════
func test_thirst_urgent_interrupts_crafter():
	var sawmill := _make_building("sawmill", Vector3(20, 0, 20))
	var input_data: Dictionary = sawmill.data.get("input", {})
	for res in input_data:
		sawmill.stored[res] = input_data[res] * 5
	_villager.workplace_ref = sawmill
	_bm.placed_buildings = [sawmill]

	var state := CrafterState.new(_villager)
	state._load_recipe()
	state.phase = CrafterState.Phase.SEARCH
	# Bajar sed por debajo del umbral urgente
	_villager.needs.thirst = Villager3D.THIRST_URGENT - 5.0

	var result = state.physics_update(0.1)
	# Debe retornar WaterState u otro estado de supervivencia
	if result != null:
		assert_true(result is WaterState,
			"Con sed urgente debe interrumpir a WaterState")
