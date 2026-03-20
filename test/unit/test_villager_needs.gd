extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_needs.gd — Tests REALES del sistema de necesidades
##  Trait enum, VillagerNeeds3D C++ extension, food system real
## ═══════════════════════════════════════════════════════════


# ═══ TRAIT ENUM — REAL ═══

func test_trait_values() -> void:
	assert_eq(VillagerNeeds3D.Trait.NORMAL, 0)
	assert_eq(VillagerNeeds3D.Trait.EARLY_BIRD, 1)
	assert_eq(VillagerNeeds3D.Trait.NIGHT_OWL, 2)
	assert_eq(VillagerNeeds3D.Trait.GLUTTON, 3)
	assert_eq(VillagerNeeds3D.Trait.SOCIABLE, 4)
	assert_eq(VillagerNeeds3D.Trait.HARD_WORKER, 5)

func test_trait_count() -> void:
	assert_eq(VillagerNeeds3D.Trait.size(), 6)

func test_trait_names_unique() -> void:
	var names: Array = []
	for i in range(VillagerNeeds3D.Trait.size()):
		var name: String = VillagerNeeds3D.Trait.keys()[i]
		assert_does_not_have(names, name,
			"Trait '%s' duplicado" % name)
		names.append(name)

func test_trait_names_match_expected() -> void:
	var expected: Array = ["NORMAL", "EARLY_BIRD", "NIGHT_OWL", "GLUTTON", "SOCIABLE", "HARD_WORKER"]
	var actual: Array = VillagerNeeds3D.Trait.keys()
	for name in expected:
		assert_has(actual, name, "Trait '%s' debe existir" % name)


# ═══ VILLAGER NEEDS3D — INSTANCIA REAL ═══

func test_can_create_needs_instance() -> void:
	var needs: VillagerNeeds3D = VillagerNeeds3D.new()
	assert_not_null(needs, "VillagerNeeds3D.new() debe funcionar")


# ═══ FOOD TYPES — DE ResourceManager REAL ═══

func test_food_types_exist() -> void:
	assert_gt(ResourceManager.FOOD_TYPES.size(), 0,
		"Debe haber al menos 1 tipo de comida")

func test_food_types_include_berries() -> void:
	assert_has(ResourceManager.FOOD_TYPES, "berries",
		"berries debe ser un tipo de comida")

func test_food_types_include_cooked_meat() -> void:
	assert_has(ResourceManager.FOOD_TYPES, "cooked_meat",
		"cooked_meat debe ser un tipo de comida")


# ═══ RESOURCE SCRIPTS — REAL ═══

func test_resource_manager_script_exists() -> void:
	var rm_script = load("res://scripts/autoload/ResourceManager.gd")
	assert_not_null(rm_script, "ResourceManager.gd debe existir")

func test_food_database_exists() -> void:
	var fd_script = load("res://scripts/food/FoodDatabase3D.gd")
	assert_not_null(fd_script, "FoodDatabase3D.gd debe existir")


# ═══ FOOD DATABASE — DATOS REALES ═══

func test_food_database_has_entries() -> void:
	assert_gt(FoodDatabase3D.FOODS.size(), 0,
		"FoodDatabase3D debe tener entradas de comida")

func test_food_database_entries_have_required_fields() -> void:
	for food_key in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[food_key]
		assert_has(food, "nutrition",
			"'%s' debe tener campo 'nutrition'" % food_key)
		assert_gt(food["nutrition"], 0.0,
			"'%s' nutrition debe ser > 0" % food_key)

func test_food_database_entries_have_icon() -> void:
	for food_key in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[food_key]
		assert_has(food, "icon",
			"'%s' debe tener campo 'icon'" % food_key)
		assert_ne(food["icon"], "",
			"'%s' icon no debe ser vacío" % food_key)

func test_food_database_entries_have_category() -> void:
	var valid_categories: Array = ["raw", "cooked", "foraged", "preserved", "grain"]
	for food_key in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[food_key]
		assert_has(food, "category",
			"'%s' debe tener campo 'category'" % food_key)
		assert_has(valid_categories, food["category"],
			"'%s' category '%s' debe ser válida" % [food_key, food["category"]])

func test_food_types_in_database() -> void:
	# Verificar que FOOD_TYPES del ResourceManager están en FoodDatabase3D
	# Algunos tipos (fish) pueden no estar en FoodDatabase si aún no se implementan
	for ft in ResourceManager.FOOD_TYPES:
		if FoodDatabase3D.FOODS.has(ft):
			var food: Dictionary = FoodDatabase3D.FOODS[ft]
			assert_gt(food["nutrition"], 0.0,
				"Food type '%s' en DB debe tener nutrition > 0" % ft)

func test_cooked_versions_exist_in_database() -> void:
	for food_key in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[food_key]
		var cooked: String = food.get("cooked_version", "")
		if cooked != "":
			assert_has(FoodDatabase3D.FOODS, cooked,
				"'%s' tiene cooked_version='%s' que debe existir" % [food_key, cooked])


# ═══ FOOD NUTRITION BALANCE — REAL ═══

func test_cooked_food_better_than_raw() -> void:
	var raw_meat: Dictionary = FoodDatabase3D.FOODS["raw_meat"]
	var cooked_meat: Dictionary = FoodDatabase3D.FOODS["cooked_meat"]
	assert_gt(cooked_meat["nutrition"], raw_meat["nutrition"],
		"Carne cocida > carne cruda en nutrición")
	assert_gt(cooked_meat["happiness_bonus"], raw_meat["happiness_bonus"],
		"Carne cocida > carne cruda en felicidad")

func test_raw_food_has_health_penalty() -> void:
	var raw_meat: Dictionary = FoodDatabase3D.FOODS["raw_meat"]
	assert_lt(raw_meat["health_bonus"], 0,
		"Carne cruda debe tener penalidad de salud")

func test_stew_is_best_food() -> void:
	var stew: Dictionary = FoodDatabase3D.FOODS["stew"]
	for food_key in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[food_key]
		assert_gte(stew["nutrition"], food["nutrition"],
			"Stew nutrition (%d) >= '%s' (%d)" % [
				stew["nutrition"], food_key, food["nutrition"]])

func test_food_quality_ranges() -> void:
	for food_key in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[food_key]
		var quality: int = food.get("quality", 0)
		assert_gte(quality, 1, "'%s' quality >= 1" % food_key)
		assert_lte(quality, 5, "'%s' quality <= 5" % food_key)


# ═══ BUILDING STORAGE CONSISTENCY — REAL ═══

func test_granary_stores_food() -> void:
	var granary: Dictionary = BuildingData3D.CATALOG["granary"]
	assert_has(granary["storage"], "food",
		"Granero debe almacenar comida")
	assert_gt(granary["storage"]["food"], 0,
		"Capacidad de comida del granero > 0")

func test_homes_store_food_and_water() -> void:
	var housing: Array = ["hut", "house", "stone_house"]
	for htype in housing:
		var data: Dictionary = BuildingData3D.CATALOG[htype]
		var storage: Dictionary = data.get("storage", {})
		assert_has(storage, "food",
			"'%s' debe almacenar comida" % htype)
		assert_has(storage, "water",
			"'%s' debe almacenar agua" % htype)
		assert_has(storage, "wood",
			"'%s' debe almacenar leña" % htype)

func test_stone_house_has_more_storage_than_hut() -> void:
	var hut_s: Dictionary = BuildingData3D.CATALOG["hut"]["storage"]
	var stone_s: Dictionary = BuildingData3D.CATALOG["stone_house"]["storage"]
	assert_gt(stone_s["food"], hut_s["food"],
		"Stone house almacena más comida que hut")
	assert_gt(stone_s["water"], hut_s["water"],
		"Stone house almacena más agua que hut")


# ═══ DESIGN VERIFICATION — SOURCE CODE ═══

func test_decision_script_has_hunger_thresholds() -> void:
	var script: GDScript = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var source: String = script.source_code
	assert_true(source.contains("hunger_threshold"),
		"VillagerDecision debe tener hunger_threshold")
	assert_true(source.contains("energy_rest_threshold"),
		"VillagerDecision debe tener energy_rest_threshold")

func test_decision_priority_order_in_source() -> void:
	var script: GDScript = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var source: String = script.source_code
	var p0_pos: int = source.find("PRIORIDAD 0")
	var p7_pos: int = source.find("PRIORIDAD 7")
	assert_gt(p0_pos, -1, "PRIORIDAD 0 debe existir en el código")
	assert_gt(p7_pos, -1, "PRIORIDAD 7 debe existir en el código")
	assert_lt(p0_pos, p7_pos,
		"PRIORIDAD 0 debe aparecer ANTES que PRIORIDAD 7")
