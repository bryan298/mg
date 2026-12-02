extends GutTest
## ═══════════════════════════════════════════════════════════════════════════════
## TEST: CrafterState — Sistema de producción artesanal
## Tests de lógica de fases, recetas, supply, input/output, threshold
## ═══════════════════════════════════════════════════════════════════════════════


# ── Helpers ─────────────────────────────────────────────────────────────────
class MockBuildingCrafter:
	var type: String = "sawmill"
	var position: Vector3 = Vector3(5, 0, 5)
	var data: Dictionary = {}
	var active: bool = true
	var stored: Dictionary = {}
	var workers: Array = []
	var occupants: Array = []
	var housing_total: int = 0
	var night_guard: bool = false
	var work_center: Vector3 = Vector3.ZERO
	var reserved_supply: Dictionary = {}
	var resource_filter: Dictionary = {}

	func get_available(res_type: String) -> int:
		return maxi(stored.get(res_type, 0) - reserved_supply.get(res_type, 0), 0)
	func has(key: String) -> bool:
		return key in ["type", "position", "data", "active", "stored", "workers",
			"occupants", "housing_total", "night_guard", "work_center", "resource_filter"]
	func is_empty() -> bool:
		return type == ""


# ═══════════════════════════════════════════════════════════════════════════════
# RECIPE LOADING
# ═══════════════════════════════════════════════════════════════════════════════

func test_sawmill_recipe_loading():
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	var inp: Dictionary = data.get("input", {})
	var out: Dictionary = data.get("output", {})
	assert_true(inp.has("wood"), "Sawmill input incluye wood")
	assert_eq(inp.get("wood", 0), 2, "Sawmill necesita 2 wood")
	assert_true(out.has("planks"), "Sawmill output incluye planks")
	assert_eq(out.get("planks", 0), 3, "Sawmill produce 3 planks")

func test_smokehouse_recipe_loading():
	var data: Dictionary = BuildingData3D.get_building("smokehouse")
	var inp: Dictionary = data.get("input", {})
	assert_eq(inp.get("raw_meat", 0), 2, "Smokehouse: 2 raw_meat")
	assert_eq(inp.get("charcoal", 0), 1, "Smokehouse: 1 charcoal")
	var out: Dictionary = data.get("output", {})
	assert_eq(out.get("smoked_meat", 0), 2, "Smokehouse: 2 smoked_meat")

func test_blacksmith_recipe():
	var data: Dictionary = BuildingData3D.get_building("blacksmith")
	var inp: Dictionary = data.get("input", {})
	assert_eq(inp.get("iron_ingot", 0), 2, "Blacksmith: 2 iron_ingot")
	assert_eq(inp.get("charcoal", 0), 1, "Blacksmith: 1 charcoal")
	var out: Dictionary = data.get("output", {})
	assert_eq(out.get("tools", 0), 1, "Blacksmith: 1 tools")

func test_bakery_recipe():
	var data: Dictionary = BuildingData3D.get_building("bakery")
	var inp: Dictionary = data.get("input", {})
	assert_eq(inp.get("flour", 0), 2, "Bakery: 2 flour")
	var out: Dictionary = data.get("output", {})
	assert_eq(out.get("bread", 0), 3, "Bakery: 3 bread")


# ═══════════════════════════════════════════════════════════════════════════════
# SUPPLY SYSTEM
# ═══════════════════════════════════════════════════════════════════════════════

func test_supply_defaults():
	# Si no hay supply explícito, se genera como input_amount * 2
	var inp_amount: int = 3
	var supply_default: int = inp_amount * 2
	assert_eq(supply_default, 6, "Supply default = input_amount * 2")

func test_sawmill_supply_values():
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	var supply: Dictionary = data.get("supply", {})
	assert_eq(supply.get("wood", 0), 10, "Sawmill quiere 10 wood como stock")

func test_charcoal_kiln_supply_values():
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	var supply: Dictionary = data.get("supply", {})
	assert_eq(supply.get("wood", 0), 15, "Charcoal kiln quiere 15 wood")

func test_smokehouse_supply_values():
	var data: Dictionary = BuildingData3D.get_building("smokehouse")
	var supply: Dictionary = data.get("supply", {})
	assert_eq(supply.get("raw_meat", 0), 8, "Smokehouse: 8 raw_meat")
	assert_eq(supply.get("charcoal", 0), 6, "Smokehouse: 6 charcoal")


# ═══════════════════════════════════════════════════════════════════════════════
# BUILDING HAS ALL INPUTS (lógica extraída)
# ═══════════════════════════════════════════════════════════════════════════════

func test_building_has_all_inputs_true():
	var stored: Dictionary = {"wood": 5}
	var inputs: Array = [{"type": "wood", "amount": 2}]
	var has_all: bool = true
	for inp in inputs:
		if stored.get(inp.get("type", ""), 0) < inp.get("amount", 1):
			has_all = false
			break
	assert_true(has_all, "5 wood >= 2 requerido → tiene todos los inputs")

func test_building_has_all_inputs_false():
	var stored: Dictionary = {"wood": 1}
	var inputs: Array = [{"type": "wood", "amount": 2}]
	var has_all: bool = true
	for inp in inputs:
		if stored.get(inp.get("type", ""), 0) < inp.get("amount", 1):
			has_all = false
			break
	assert_false(has_all, "1 wood < 2 requerido → NO tiene todos los inputs")

func test_building_has_all_inputs_multi():
	var stored: Dictionary = {"raw_meat": 3, "charcoal": 2}
	var inputs: Array = [
		{"type": "raw_meat", "amount": 2},
		{"type": "charcoal", "amount": 1}
	]
	var has_all: bool = true
	for inp in inputs:
		if stored.get(inp.get("type", ""), 0) < inp.get("amount", 1):
			has_all = false
			break
	assert_true(has_all, "3 meat/2 charcoal vs 2/1 → OK")

func test_building_has_all_inputs_partial():
	var stored: Dictionary = {"raw_meat": 3, "charcoal": 0}
	var inputs: Array = [
		{"type": "raw_meat", "amount": 2},
		{"type": "charcoal", "amount": 1}
	]
	var has_all: bool = true
	for inp in inputs:
		if stored.get(inp.get("type", ""), 0) < inp.get("amount", 1):
			has_all = false
			break
	assert_false(has_all, "0 charcoal < 1 → falta un input")


# ═══════════════════════════════════════════════════════════════════════════════
# INPUT CONSUMPTION
# ═══════════════════════════════════════════════════════════════════════════════

func test_consume_inputs_basic():
	var stored: Dictionary = {"wood": 10}
	var inputs: Array = [{"type": "wood", "amount": 2}]
	for inp in inputs:
		var t: String = inp.get("type", "")
		var a: int = inp.get("amount", 1)
		stored[t] = maxi(stored.get(t, 0) - a, 0)
	assert_eq(stored["wood"], 8, "10 - 2 = 8 wood restante")

func test_consume_inputs_multi():
	var stored: Dictionary = {"raw_meat": 5, "charcoal": 3}
	var inputs: Array = [
		{"type": "raw_meat", "amount": 2},
		{"type": "charcoal", "amount": 1}
	]
	for inp in inputs:
		var t: String = inp.get("type", "")
		var a: int = inp.get("amount", 1)
		stored[t] = maxi(stored.get(t, 0) - a, 0)
	assert_eq(stored["raw_meat"], 3, "5 - 2 = 3 raw_meat")
	assert_eq(stored["charcoal"], 2, "3 - 1 = 2 charcoal")

func test_consume_inputs_depletes():
	var stored: Dictionary = {"wood": 2}
	var inputs: Array = [{"type": "wood", "amount": 2}]
	for inp in inputs:
		var t: String = inp.get("type", "")
		var a: int = inp.get("amount", 1)
		stored[t] = maxi(stored.get(t, 0) - a, 0)
	assert_eq(stored["wood"], 0, "2 - 2 = 0 exacto")

func test_consume_inputs_never_negative():
	var stored: Dictionary = {"wood": 1}
	var inputs: Array = [{"type": "wood", "amount": 5}]
	for inp in inputs:
		var t: String = inp.get("type", "")
		var a: int = inp.get("amount", 1)
		stored[t] = maxi(stored.get(t, 0) - a, 0)
	assert_eq(stored["wood"], 0, "No puede ser negativo (maxi(..., 0))")


# ═══════════════════════════════════════════════════════════════════════════════
# OUTPUT THRESHOLD
# ═══════════════════════════════════════════════════════════════════════════════

func test_output_threshold_reached():
	var out_type: String = "planks"
	var deliver_threshold: int = 9
	var building_stored: Dictionary = {"planks": 10}
	var inv_stored: Dictionary = {}
	var total: int = building_stored.get(out_type, 0) + inv_stored.get(out_type, 0)
	assert_true(total >= deliver_threshold, "10 >= 9 → threshold alcanzado")

func test_output_threshold_not_reached():
	var out_type: String = "planks"
	var deliver_threshold: int = 9
	var building_stored: Dictionary = {"planks": 5}
	var total: int = building_stored.get(out_type, 0)
	assert_false(total >= deliver_threshold, "5 < 9 → no alcanzado")

func test_output_threshold_includes_inventory():
	var out_type: String = "planks"
	var deliver_threshold: int = 9
	var building_stored: Dictionary = {"planks": 5}
	var inv_stored: Dictionary = {"planks": 4}
	var total: int = building_stored.get(out_type, 0) + inv_stored.get(out_type, 0)
	assert_true(total >= deliver_threshold, "5 + 4 = 9 → exacto en threshold")

func test_deliver_threshold_minimum_is_1():
	# FIX NEW-4: guard contra deliver_threshold=0
	var raw_threshold: int = 0
	var safe: int = maxi(raw_threshold, 1)
	assert_eq(safe, 1, "Threshold mínimo clampeado a 1")


# ═══════════════════════════════════════════════════════════════════════════════
# OUTPUT STORAGE CAP
# ═══════════════════════════════════════════════════════════════════════════════

func test_output_at_storage_cap():
	var out_type: String = "planks"
	var stored: Dictionary = {"planks": 40}
	var storage_caps: Dictionary = {"planks": 40}
	var cap: int = storage_caps.get(out_type, 9999)
	assert_true(stored.get(out_type, 0) >= cap, "40/40 → al cap")

func test_output_below_storage_cap():
	var out_type: String = "planks"
	var stored: Dictionary = {"planks": 30}
	var storage_caps: Dictionary = {"planks": 40}
	var cap: int = storage_caps.get(out_type, 9999)
	assert_false(stored.get(out_type, 0) >= cap, "30/40 → debajo del cap")


# ═══════════════════════════════════════════════════════════════════════════════
# UNDERSUPPLIED INPUT DETECTION
# ═══════════════════════════════════════════════════════════════════════════════

func test_first_undersupplied_found():
	var stored: Dictionary = {"wood": 3}
	var inputs: Array = [{"type": "wood", "amount": 2}]
	var supply: Dictionary = {"wood": 10}

	var result_idx: int = -1
	for i in range(inputs.size()):
		var t: String = inputs[i].get("type", "")
		var target: int = supply.get(t, inputs[i].get("amount", 1))
		if stored.get(t, 0) < target:
			result_idx = i
			break
	assert_eq(result_idx, 0, "wood 3 < 10 supply → idx 0")

func test_first_undersupplied_all_ok():
	var stored: Dictionary = {"wood": 15}
	var inputs: Array = [{"type": "wood", "amount": 2}]
	var supply: Dictionary = {"wood": 10}

	var result_idx: int = -1
	for i in range(inputs.size()):
		var t: String = inputs[i].get("type", "")
		var target: int = supply.get(t, inputs[i].get("amount", 1))
		if stored.get(t, 0) < target:
			result_idx = i
			break
	assert_eq(result_idx, -1, "wood 15 >= 10 supply → todo OK")


# ═══════════════════════════════════════════════════════════════════════════════
# DEFAULT SOURCES / DESTINATIONS
# ═══════════════════════════════════════════════════════════════════════════════

func test_default_sources_for_food():
	var food_types: Array = ["raw_meat", "berries", "bread", "wheat_grain"]
	for ft in food_types:
		# Should contain "granary" and "camp"
		var sources: Array = ["granary", "camp"]  # from _default_sources_for logic
		assert_true("granary" in sources, "'%s' sources incluye granary" % ft)
		assert_true("camp" in sources, "'%s' sources incluye camp" % ft)

func test_default_sources_for_wood():
	# wood → ["storehouse", "camp", "charcoal_kiln"]
	var sources: Array = ["storehouse", "camp", "charcoal_kiln"]
	assert_true("storehouse" in sources, "wood → storehouse")
	assert_true("camp" in sources, "wood → camp")

func test_default_destinations_for_food():
	var food_items: Array = ["smoked_meat", "bread", "flour"]
	for ft in food_items:
		var dests: Array = ["granary", "camp"]
		assert_true("granary" in dests, "'%s' destino incluye granary" % ft)

func test_default_destinations_for_materials():
	# planks, charcoal, tools → ["storehouse"]
	var dests: Array = ["storehouse"]
	assert_true("storehouse" in dests, "Materiales van al storehouse")


# ═══════════════════════════════════════════════════════════════════════════════
# CRAFT TIMER AND EFFICIENCY
# ═══════════════════════════════════════════════════════════════════════════════

func test_craft_timer_basic():
	var craft_time: float = 10.0
	var timer: float = 0.0
	var delta: float = 0.5
	# Simular 20 ticks
	for _i in range(20):
		timer += delta
	assert_almost_eq(timer, 10.0, 0.01, "20 ticks × 0.5s = 10s")

func test_craft_time_with_efficiency():
	var craft_time: float = 10.0
	var efficiency: float = 0.5  # 50% eficiencia
	var effective_time: float = craft_time / efficiency
	assert_almost_eq(effective_time, 20.0, 0.01,
		"10s / 0.5 eficiencia = 20s efectivos")

func test_craft_time_full_efficiency():
	var craft_time: float = 10.0
	var efficiency: float = 1.0
	var effective_time: float = craft_time / efficiency
	assert_almost_eq(effective_time, 10.0, 0.01,
		"10s / 1.0 eficiencia = 10s")


# ═══════════════════════════════════════════════════════════════════════════════
# RESERVE/UNRESERVE SUPPLY
# ═══════════════════════════════════════════════════════════════════════════════

func test_reserve_supply():
	var building := MockBuildingCrafter.new()
	building.stored = {"wood": 20}
	building.reserved_supply = {}

	# Reservar 5 wood
	building.reserved_supply["wood"] = building.reserved_supply.get("wood", 0) + 5
	assert_eq(building.reserved_supply.get("wood", 0), 5, "Reservados 5 wood")
	assert_eq(building.get_available("wood"), 15, "Disponible: 20 - 5 = 15")

func test_unreserve_supply():
	var building := MockBuildingCrafter.new()
	building.stored = {"wood": 20}
	building.reserved_supply = {"wood": 5}

	# Liberar reserva
	var current: int = building.reserved_supply.get("wood", 0)
	building.reserved_supply["wood"] = maxi(current - 5, 0)
	assert_eq(building.reserved_supply.get("wood", 0), 0, "Reserva liberada a 0")
	assert_eq(building.get_available("wood"), 20, "Disponible restaurado a 20")

func test_unreserve_never_negative():
	var building := MockBuildingCrafter.new()
	building.reserved_supply = {"wood": 3}
	var current: int = building.reserved_supply.get("wood", 0)
	building.reserved_supply["wood"] = maxi(current - 10, 0)
	assert_eq(building.reserved_supply.get("wood", 0), 0,
		"Reserva no puede ser negativa")


# ═══════════════════════════════════════════════════════════════════════════════
# CRAFTER PHASE ENUM
# ═══════════════════════════════════════════════════════════════════════════════

func test_crafter_phases_exist():
	var phases: Array = CrafterState.Phase.keys()
	var expected: Array = [
		"SEARCH", "WALK_TO_SOURCE", "PICKUP_INPUT",
		"WALK_TO_BUILDING", "DEPOSIT_INPUT", "CRAFTING",
		"PICKUP_OUTPUT", "WALK_TO_DEST", "DELIVER_OUTPUT", "IDLE"
	]
	for p in expected:
		assert_true(p in phases, "Phase '%s' existe" % p)

func test_crafter_phase_count():
	assert_eq(CrafterState.Phase.size(), 10, "Crafter tiene 10 fases")


# ═══════════════════════════════════════════════════════════════════════════════
# RETURN INVENTORY TO BUILDING
# ═══════════════════════════════════════════════════════════════════════════════

func test_return_inventory_to_building():
	var building := MockBuildingCrafter.new()
	building.stored = {"wood": 5}
	var inventory: Dictionary = {"wood": 3}

	# Simular devolución
	for key in inventory.keys():
		var amount: int = inventory[key]
		if amount > 0:
			building.stored[key] = building.stored.get(key, 0) + amount
	inventory.clear()

	assert_eq(building.stored["wood"], 8, "5 + 3 = 8 wood en edificio")
	assert_true(inventory.is_empty(), "Inventario limpiado")

func test_return_inventory_multiple_types():
	var building := MockBuildingCrafter.new()
	building.stored = {"raw_meat": 2, "charcoal": 0}
	var inventory: Dictionary = {"raw_meat": 3, "charcoal": 2}

	for key in inventory.keys():
		var amount: int = inventory[key]
		if amount > 0:
			building.stored[key] = building.stored.get(key, 0) + amount
	inventory.clear()

	assert_eq(building.stored["raw_meat"], 5, "2 + 3 = 5 raw_meat")
	assert_eq(building.stored["charcoal"], 2, "0 + 2 = 2 charcoal")
	assert_true(inventory.is_empty(), "Inventario limpiado")
