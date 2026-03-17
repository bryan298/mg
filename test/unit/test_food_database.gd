extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_food_database.gd — Tests del catálogo de comidas
##  Nutrición, categorías, spoilage, calidad, cocción
## ═══════════════════════════════════════════════════════════


# ═══ CATALOG INTEGRITY ═══

func test_all_foods_have_required_fields() -> void:
	var required: Array = [
		"name", "icon", "category", "nutrition", "energy_bonus",
		"health_bonus", "happiness_bonus", "spoil_days", "spoil_days_stored",
		"servings", "requires_cooking", "cooked_version", "quality"
	]
	for fid in FoodDatabase3D.FOODS:
		var food: Dictionary = FoodDatabase3D.FOODS[fid]
		for field in required:
			assert_has(food, field, "Comida '%s' debe tener '%s'" % [fid, field])


func test_nutrition_always_positive() -> void:
	for fid in FoodDatabase3D.FOODS:
		var n: int = FoodDatabase3D.FOODS[fid]["nutrition"]
		assert_gt(n, 0, "Comida '%s' debe tener nutrición positiva" % fid)


func test_spoil_days_positive() -> void:
	for fid in FoodDatabase3D.FOODS:
		var sd: int = FoodDatabase3D.FOODS[fid]["spoil_days"]
		assert_gt(sd, 0, "Comida '%s' debe tener spoil_days > 0" % fid)


func test_stored_spoil_longer_than_ground() -> void:
	for fid in FoodDatabase3D.FOODS:
		var ground: int = FoodDatabase3D.FOODS[fid]["spoil_days"]
		var stored: int = FoodDatabase3D.FOODS[fid]["spoil_days_stored"]
		assert_gte(stored, ground,
			"'%s' almacenado debe durar >= que en el suelo" % fid)


# ═══ CATEGORIES ═══

func test_raw_meat_is_raw() -> void:
	assert_true(FoodDatabase3D.is_raw("raw_meat"), "Carne cruda es raw")
	assert_true(FoodDatabase3D.is_raw("raw_wolf_meat"), "Carne de lobo es raw")


func test_cooked_meat_is_cooked() -> void:
	assert_true(FoodDatabase3D.is_cooked("cooked_meat"), "Carne asada es cooked")
	assert_true(FoodDatabase3D.is_cooked("stew"), "Estofado es cooked")
	assert_true(FoodDatabase3D.is_cooked("smoked_meat"), "Carne ahumada es preserved(=cooked)")


func test_berries_not_raw_not_cooked() -> void:
	assert_false(FoodDatabase3D.is_raw("berries"), "Bayas NO son raw")
	assert_false(FoodDatabase3D.is_cooked("berries"), "Bayas NO son cooked (son foraged)")


# ═══ COOKING ═══

func test_raw_meat_requires_cooking() -> void:
	assert_false(FoodDatabase3D.is_edible_raw("raw_meat"),
		"Carne cruda requiere cocción")


func test_cooked_version_of_raw_meat() -> void:
	assert_eq(FoodDatabase3D.get_cooked_version("raw_meat"), "cooked_meat")


func test_wheat_cooks_to_bread() -> void:
	assert_eq(FoodDatabase3D.get_cooked_version("wheat_grain"), "bread",
		"Trigo se cocina a pan")


func test_berries_edible_raw() -> void:
	assert_true(FoodDatabase3D.is_edible_raw("berries"),
		"Bayas se pueden comer sin cocinar")


func test_bread_edible_raw() -> void:
	assert_true(FoodDatabase3D.is_edible_raw("bread"),
		"Pan no requiere cocción")


# ═══ QUALITY ═══

func test_quality_hierarchy() -> void:
	var raw_q: int = FoodDatabase3D.get_quality("raw_meat")
	var cooked_q: int = FoodDatabase3D.get_quality("cooked_meat")
	var stew_q: int = FoodDatabase3D.get_quality("stew")
	assert_gt(cooked_q, raw_q, "Carne asada > cruda en calidad")
	assert_gt(stew_q, cooked_q, "Estofado > carne asada en calidad")


func test_quality_zero_for_unknown() -> void:
	assert_eq(FoodDatabase3D.get_quality("pizza_alien"), 0,
		"Comida inexistente = calidad 0")


# ═══ VARIETY ═══

func test_variety_count() -> void:
	var foods: Array = ["raw_meat", "cooked_meat", "berries"]
	var count: int = FoodDatabase3D.get_variety_count(foods)
	# raw_meat=raw, cooked_meat=cooked, berries=foraged → 3 categorías
	assert_eq(count, 3, "3 comidas de 3 categorías = variedad 3")


func test_variety_same_category() -> void:
	var foods: Array = ["cooked_meat", "stew", "bread"]
	var count: int = FoodDatabase3D.get_variety_count(foods)
	# Todos son category "cooked" → variedad 1
	assert_eq(count, 1, "3 comidas de misma categoría = variedad 1")


# ═══ SEASON SPOIL ═══

func test_summer_spoils_faster() -> void:
	var summer_mult: float = FoodDatabase3D.SEASON_SPOIL_MULT[1]
	assert_gt(summer_mult, 1.0, "Verano debe tener multiplicador > 1 (más rápido)")


func test_winter_spoils_slower() -> void:
	var winter_mult: float = FoodDatabase3D.SEASON_SPOIL_MULT[3]
	assert_lt(winter_mult, 1.0, "Invierno debe tener multiplicador < 1 (más lento)")


# ═══ GET_FOOD ═══

func test_get_food_valid() -> void:
	var food: Dictionary = FoodDatabase3D.get_food("berries")
	assert_eq(food["name"], "Bayas")
	assert_eq(food["icon"], "🫐")


func test_get_food_invalid() -> void:
	var food: Dictionary = FoodDatabase3D.get_food("sushi_premium")
	assert_eq(food.size(), 0, "Comida inexistente = dict vacío")


# ═══ FOOD TYPES SYNC ═══

func test_all_food_types_exist_in_database() -> void:
	# Cada FOOD_TYPE del ResourceManager debe existir en FoodDatabase3D
	for ft in ResourceManager.FOOD_TYPES:
		if ft == "fish": continue  # fish es especial (puede no estar aún)
		var food: Dictionary = FoodDatabase3D.get_food(ft)
		assert_ne(food.size(), 0,
			"FOOD_TYPE '%s' debe existir en FoodDatabase3D" % ft)
