extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_resource_manager.gd — Tests del sistema de recursos
##  Valida add/spend/has_resources/recalc con edificios mock
## ═══════════════════════════════════════════════════════════

var _gm: Node
var _rm: ResourceManager


# ── Crear un mock de BuildingManager con edificios ficticios ──
# ResourceManager usa _get_bm() que busca /root/Services o /root/Main/BuildingManager
# En tests, inyectamos un mock directamente.

class MockBuildingManager:
	extends Node
	var placed_buildings: Array = []


func _create_building(btype: String, stored: Dictionary = {}) -> BuildingInstance:
	var b := BuildingInstance.new()
	b.type = btype
	b.active = true
	b.data = BuildingData3D.CATALOG.get(btype, {})
	b.stored = stored
	return b


func before_each() -> void:
	# Crear GameManager manual (sin autoload)
	var GMScript = load("res://scripts/autoload/GameManager3D.gd")
	_gm = autofree(Node.new())
	_gm.set_script(GMScript)
	add_child(_gm)
	await wait_physics_frames(1)
	# Acceder al ResourceManager interno
	_rm = _gm._res


# ═══ BUILDING ACCEPTS ═══

func test_camp_accepts_wood() -> void:
	var b := _create_building("camp")
	assert_true(_rm._building_accepts(b, "wood"))


func test_camp_accepts_food_types() -> void:
	var b := _create_building("camp")
	assert_true(_rm._building_accepts(b, "berries"))
	assert_true(_rm._building_accepts(b, "cooked_meat"))
	assert_true(_rm._building_accepts(b, "bread"))


func test_camp_does_not_accept_water() -> void:
	var b := _create_building("camp")
	assert_false(_rm._building_accepts(b, "water"),
		"Camp NO debería aceptar agua (no tiene pozo)")


func test_storehouse_only_accepts_wood_stone() -> void:
	var b := _create_building("storehouse")
	assert_true(_rm._building_accepts(b, "wood"))
	assert_true(_rm._building_accepts(b, "stone"))
	assert_false(_rm._building_accepts(b, "berries"),
		"Storehouse NO debería aceptar comida")
	assert_false(_rm._building_accepts(b, "water"),
		"Storehouse NO debería aceptar agua")


func test_granary_only_accepts_food() -> void:
	var b := _create_building("granary")
	assert_true(_rm._building_accepts(b, "berries"))
	assert_true(_rm._building_accepts(b, "cooked_meat"))
	assert_false(_rm._building_accepts(b, "wood"),
		"Granary NO debería aceptar madera")
	assert_false(_rm._building_accepts(b, "stone"),
		"Granary NO debería aceptar piedra")


func test_inactive_building_rejects_all() -> void:
	var b := _create_building("camp")
	b.active = false
	assert_false(_rm._building_accepts(b, "wood"),
		"Edificio inactivo no debería aceptar nada")


func test_house_rejects_via_global_system() -> void:
	"""Casas NO aceptan via add_resource/spend_resource global.
	Se abastecen SOLO via FetchingHomeState (bm.add_stored_resource directo).
	Esto evita que aldeanos depositen pilas del suelo en las casas."""
	var b := _create_building("house")
	assert_false(_rm._building_accepts(b, "wood"),
		"Casa NO debe aceptar wood via sistema global — solo via FetchingHomeState")
	assert_false(_rm._building_accepts(b, "water"),
		"Casa NO debe aceptar water via sistema global — solo via FetchingHomeState")
	assert_false(_rm._building_accepts(b, "berries"),
		"Casa NO debe aceptar comida via sistema global — solo via FetchingHomeState")
	assert_false(_rm._building_accepts(b, "stone"),
		"Casa NO debe aceptar piedra via sistema global")


func test_all_house_types_reject_global() -> void:
	"""Todas las variantes de casa deben rechazar via sistema global."""
	for house_type in ["hut", "house", "stone_house"]:
		var b := _create_building(house_type)
		for res in ["wood", "stone", "water", "berries", "cooked_meat", "charcoal", "planks"]:
			assert_false(_rm._building_accepts(b, res),
				"'%s' NO debe aceptar '%s' via sistema global" % [house_type, res])


func test_fetching_home_sources_are_safe() -> void:
	"""El fix del bug 'pilas del suelo van a la casa' está en _building_accepts:
	las casas NO aceptan via sistema global, así que spend_resource nunca
	deposita en casas. FetchingHomeState puede usar spend_resource seguro."""
	# Verificar que el fix está en ResourceManager, no en FetchingHomeState
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/autoload/ResourceManager.gd")
	# _building_accepts NO debe tener casas aceptando recursos
	assert_false(script_text.contains('btype in ["hut", "house", "stone_house"]'),
		"ResourceManager._building_accepts NO debe aceptar casas via sistema global")


# ═══ BUILDING CAPS ═══

func test_camp_default_cap() -> void:
	var b := _create_building("camp")
	assert_eq(_rm._get_building_cap(b, "wood"), 40,
		"Camp debería tener cap de 40 para wood")
	assert_eq(_rm._get_building_cap(b, "berries"), 40,
		"Camp debería tener cap de 40 para food types")


func test_storehouse_cap() -> void:
	var b := _create_building("storehouse")
	assert_eq(_rm._get_building_cap(b, "wood"), 1500)
	assert_eq(_rm._get_building_cap(b, "stone"), 1500)


# ═══ BUILDING FOOD TOTAL ═══

func test_food_total_sums_all_types() -> void:
	var b := _create_building("camp", {
		"berries": 10,
		"cooked_meat": 5,
		"bread": 3,
	})
	var total: int = _rm._get_building_food_total(b)
	assert_eq(total, 18, "Total comida: 10 + 5 + 3 = 18")


func test_legacy_food_key_migrated() -> void:
	var b := _create_building("camp", {
		"food": 20,  # Legacy key que ya no debería existir
		"berries": 5,
	})
	var total: int = _rm._get_building_food_total(b)
	assert_eq(total, 25, "Legacy food(20) + berries(5) = 25")
	# Verificar que se migró a raw_meat
	assert_eq(b.stored.get("raw_meat", 0), 20,
		"Legacy food debería migrarse a raw_meat")
	assert_false(b.stored.has("food"),
		"Key 'food' debería eliminarse después de migración")


# ═══ ADD RESOURCE (con mock BuildingManager) ═══

func test_add_resource_deposits_in_building() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 0})
	bm.placed_buildings = [camp]

	# Inyectar mock
	_rm._bm_cached = bm

	var remaining: int = _rm.add_resource("wood", 30)
	assert_eq(remaining, 0, "Todo debería caber en el camp")
	assert_eq(camp.stored["wood"], 30, "Camp debería tener 30 wood")


func test_add_resource_respects_cap() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 35})
	bm.placed_buildings = [camp]
	_rm._bm_cached = bm

	# Camp cap = 40, ya tiene 35, solo caben 5 más
	var remaining: int = _rm.add_resource("wood", 20)
	assert_eq(remaining, 15, "15 no deberían caber (cap=40, tenía 35)")
	assert_eq(camp.stored["wood"], 40, "Camp debería estar lleno a 40")


func test_add_resource_overflows_to_second_building() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 38})
	var storehouse := _create_building("storehouse", {"wood": 0})
	bm.placed_buildings = [camp, storehouse]
	_rm._bm_cached = bm

	var remaining: int = _rm.add_resource("wood", 10)
	assert_eq(remaining, 0, "Todo debería caber entre camp y storehouse")
	assert_eq(camp.stored["wood"], 40, "Camp lleno a 40")
	assert_eq(storehouse.stored["wood"], 8, "Storehouse recibe overflow: 8")


func test_add_resource_no_building_manager() -> void:
	_rm._bm_cached = null
	var remaining: int = _rm.add_resource("wood", 50)
	assert_eq(remaining, 50, "Sin BuildingManager, nada se deposita")


# ═══ SPEND RESOURCE ═══

func test_spend_resource_success() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 30})
	bm.placed_buildings = [camp]
	_rm._bm_cached = bm

	var result: bool = _rm.spend_resource("wood", 20)
	assert_true(result, "Debería poder gastar 20 de 30")
	assert_eq(camp.stored["wood"], 10, "Debería quedar 10")


func test_spend_resource_insufficient() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 10})
	bm.placed_buildings = [camp]
	_rm._bm_cached = bm

	var result: bool = _rm.spend_resource("wood", 20)
	assert_false(result, "No debería poder gastar 20 si solo hay 10")
	assert_eq(camp.stored["wood"], 10, "Recursos no deben cambiar si no alcanza")


func test_spend_across_buildings() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 10})
	var storehouse := _create_building("storehouse", {"wood": 20})
	bm.placed_buildings = [camp, storehouse]
	_rm._bm_cached = bm

	var result: bool = _rm.spend_resource("wood", 25)
	assert_true(result, "Debería poder gastar 25 (10 + 20 = 30 disponible)")
	# Camp se vacía primero, luego storehouse
	assert_eq(camp.stored["wood"], 0, "Camp debería vaciarse primero")
	assert_eq(storehouse.stored["wood"], 5, "Storehouse debería tener 5 restantes")


# ═══ HAS RESOURCES ═══

func test_has_resources_true() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 50, "stone": 30})
	bm.placed_buildings = [camp]
	_rm._bm_cached = bm

	assert_true(_rm.has_resources({"wood": 30, "stone": 20}),
		"Debería tener suficiente")


func test_has_resources_false() -> void:
	var bm := MockBuildingManager.new()
	var camp := _create_building("camp", {"wood": 10, "stone": 5})
	bm.placed_buildings = [camp]
	_rm._bm_cached = bm

	assert_false(_rm.has_resources({"wood": 30}),
		"No debería tener suficiente madera")


func test_has_resources_empty_cost() -> void:
	var bm := MockBuildingManager.new()
	bm.placed_buildings = []
	_rm._bm_cached = bm

	assert_true(_rm.has_resources({}),
		"Costo vacío siempre debería retornar true")


# ═══ FOOD TYPES ═══

func test_food_types_includes_common_foods() -> void:
	assert_has(ResourceManager.FOOD_TYPES, "berries")
	assert_has(ResourceManager.FOOD_TYPES, "cooked_meat")
	assert_has(ResourceManager.FOOD_TYPES, "bread")
	assert_has(ResourceManager.FOOD_TYPES, "apple")
	assert_has(ResourceManager.FOOD_TYPES, "raw_meat")
	assert_has(ResourceManager.FOOD_TYPES, "vegetable")


func test_wood_is_not_food() -> void:
	assert_does_not_have(ResourceManager.FOOD_TYPES, "wood",
		"Wood no debería ser food type")
	assert_does_not_have(ResourceManager.FOOD_TYPES, "stone",
		"Stone no debería ser food type")
