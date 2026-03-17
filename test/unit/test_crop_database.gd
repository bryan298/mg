extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_crop_database.gd — Tests del catálogo de cultivos
##  Temporadas, rotación, rendimiento, grow_days
## ═══════════════════════════════════════════════════════════


# ═══ CATALOG INTEGRITY ═══

func test_all_crops_have_required_fields() -> void:
	var required: Array = [
		"name", "icon", "rotation_category", "seasons", "grow_days",
		"yield_min", "yield_max", "food_type", "water_need", "rot_days",
		"fertility_cost", "seed_cost", "description",
	]
	for cid in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[cid]
		for field in required:
			assert_has(crop, field, "Cultivo '%s' debe tener '%s'" % [cid, field])


func test_grow_days_are_integers() -> void:
	for cid in CropDatabase.CROPS:
		var gd = CropDatabase.CROPS[cid]["grow_days"]
		assert_true(gd is int, "grow_days de '%s' debe ser int, no float" % cid)


func test_grow_days_positive() -> void:
	for cid in CropDatabase.CROPS:
		assert_gt(CropDatabase.get_grow_days(cid), 0,
			"'%s' debe tener grow_days > 0" % cid)


func test_yield_min_lte_yield_max() -> void:
	for cid in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[cid]
		assert_lte(crop["yield_min"], crop["yield_max"],
			"'%s' yield_min debe ser <= yield_max" % cid)


func test_yield_min_positive() -> void:
	for cid in CropDatabase.CROPS:
		assert_gt(CropDatabase.CROPS[cid]["yield_min"], 0,
			"'%s' yield_min debe ser > 0" % cid)


func test_water_need_in_range() -> void:
	for cid in CropDatabase.CROPS:
		var wn: int = CropDatabase.CROPS[cid]["water_need"]
		assert_gte(wn, 0, "'%s' water_need >= 0" % cid)
		assert_lte(wn, 100, "'%s' water_need <= 100" % cid)


# ═══ SEASONS ═══

func test_wheat_grows_spring_summer() -> void:
	assert_true(CropDatabase.is_valid_season("wheat", 0), "Trigo en primavera")
	assert_true(CropDatabase.is_valid_season("wheat", 1), "Trigo en verano")
	assert_false(CropDatabase.is_valid_season("wheat", 3), "Trigo NO en invierno")


func test_no_crops_in_winter() -> void:
	var winter_crops: Array = CropDatabase.get_plantable_crops(3)
	assert_eq(winter_crops.size(), 0,
		"Ningún cultivo debería ser plantable en invierno")


func test_spring_has_crops() -> void:
	var spring: Array = CropDatabase.get_plantable_crops(0)
	assert_gt(spring.size(), 0, "Primavera debe tener cultivos")


func test_carrot_widest_season_range() -> void:
	# Zanahoria crece en spring, summer, autumn (3 estaciones)
	assert_true(CropDatabase.is_valid_season("carrot", 0))
	assert_true(CropDatabase.is_valid_season("carrot", 1))
	assert_true(CropDatabase.is_valid_season("carrot", 2))


func test_invalid_crop_not_valid_season() -> void:
	assert_false(CropDatabase.is_valid_season("tulipan_magico", 0))


# ═══ ROTATION ═══

func test_rotation_bonus_different_category() -> void:
	var bonus: float = CropDatabase.calculate_rotation_bonus("grain", "root")
	assert_almost_eq(bonus, 1.15, 0.01, "Rotación debe dar +15%")


func test_monoculture_penalty() -> void:
	var penalty: float = CropDatabase.calculate_rotation_bonus("grain", "grain")
	assert_almost_eq(penalty, 0.80, 0.01, "Monocultivo debe dar -20%")


func test_first_planting_no_bonus() -> void:
	var mult: float = CropDatabase.calculate_rotation_bonus("grain", "")
	assert_eq(mult, 1.0, "Primera siembra = sin bonus ni penalización")


func test_all_crops_have_rotation_category() -> void:
	var valid_categories: Array = ["grain", "root", "leafy", "fruit"]
	for cid in CropDatabase.CROPS:
		var cat: String = CropDatabase.get_rotation_category(cid)
		assert_has(valid_categories, cat,
			"'%s' tiene categoría de rotación inválida: '%s'" % [cid, cat])


# ═══ FOOD TYPE MAPPING ═══

func test_crop_food_types_exist_in_food_db() -> void:
	for cid in CropDatabase.CROPS:
		var ft: String = CropDatabase.CROPS[cid]["food_type"]
		var food: Dictionary = FoodDatabase3D.get_food(ft)
		assert_ne(food.size(), 0,
			"Cultivo '%s' produce '%s' que NO existe en FoodDatabase3D" % [cid, ft])


# ═══ STARTING SEEDS ═══

func test_starting_seeds_match_crops() -> void:
	for crop_id in CropDatabase.STARTING_SEEDS:
		assert_has(CropDatabase.CROPS, crop_id,
			"Semilla inicial '%s' no existe en catálogo" % crop_id)


func test_starting_seeds_positive() -> void:
	for crop_id in CropDatabase.STARTING_SEEDS:
		assert_gt(CropDatabase.STARTING_SEEDS[crop_id], 0,
			"Semillas iniciales de '%s' deben ser > 0" % crop_id)


# ═══ API ═══

func test_get_crop_valid() -> void:
	var crop: Dictionary = CropDatabase.get_crop("wheat")
	assert_eq(crop["name"], "Trigo")


func test_get_crop_invalid() -> void:
	var crop: Dictionary = CropDatabase.get_crop("avocado_toast")
	assert_eq(crop.size(), 0)


func test_get_all_crop_ids() -> void:
	var ids: Array = CropDatabase.get_all_crop_ids()
	assert_has(ids, "wheat")
	assert_has(ids, "carrot")
	assert_has(ids, "cabbage")
	assert_has(ids, "pumpkin")


func test_get_crop_name() -> void:
	assert_eq(CropDatabase.get_crop_name("carrot"), "Zanahoria")
	assert_eq(CropDatabase.get_crop_name("xyz"), "xyz")  # Fallback


func test_get_crop_icon() -> void:
	assert_eq(CropDatabase.get_crop_icon("pumpkin"), "🎃")
	assert_eq(CropDatabase.get_crop_icon("xyz"), "🌱")  # Fallback
