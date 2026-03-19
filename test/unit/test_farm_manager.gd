extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_farm_manager.gd — Tests REALES del sistema agrícola
##  FarmManager constantes, PlotState enum, FarmInstance,
##  FarmPlot, CropDatabase integration, seed system
## ═══════════════════════════════════════════════════════════

const FMScript = preload("res://scripts/farming/FarmManager.gd")

var _fm: Node


func before_each() -> void:
	_fm = autofree(Node.new())
	_fm.set_script(FMScript)
	add_child(_fm)


# ═══ CONSTANTS — REAL ═══

func test_moisture_decay_per_day() -> void:
	assert_eq(_fm.MOISTURE_DECAY_PER_DAY, 12)

func test_rain_moisture_bonus() -> void:
	assert_eq(_fm.RAIN_MOISTURE_BONUS, 35)

func test_fertility_regen_fallow() -> void:
	assert_eq(_fm.FERTILITY_REGEN_FALLOW, 2)

func test_min_fertility_to_plant() -> void:
	assert_eq(_fm.MIN_FERTILITY_TO_PLANT, 15)

func test_rotten_auto_clear_days() -> void:
	assert_eq(_fm.ROTTEN_AUTO_CLEAR_DAYS, 2)

func test_watering_amount() -> void:
	assert_eq(_fm.WATERING_AMOUNT, 30)

func test_plot_spacing() -> void:
	assert_eq(_fm.PLOT_SPACING, 1.2)


# ═══ SEASON MOISTURE DECAY — REAL ═══

func test_season_moisture_decay_has_4_seasons() -> void:
	assert_eq(_fm.SEASON_MOISTURE_DECAY.size(), 4)

func test_summer_evaporates_most() -> void:
	for season in _fm.SEASON_MOISTURE_DECAY:
		assert_gte(_fm.SEASON_MOISTURE_DECAY[1], _fm.SEASON_MOISTURE_DECAY[season],
			"Verano (1.5x) debe tener >= evaporación que estación %d" % season)

func test_winter_evaporates_least() -> void:
	for season in _fm.SEASON_MOISTURE_DECAY:
		assert_lte(_fm.SEASON_MOISTURE_DECAY[3], _fm.SEASON_MOISTURE_DECAY[season],
			"Invierno (0.6x) debe tener <= evaporación que estación %d" % season)


# ═══ PLOTSTATE ENUM — REAL ═══

func test_plot_state_values() -> void:
	assert_eq(_fm.PlotState.FALLOW, 0)
	assert_eq(_fm.PlotState.TILLED, 1)
	assert_eq(_fm.PlotState.PLANTED, 2)
	assert_eq(_fm.PlotState.GROWING, 3)
	assert_eq(_fm.PlotState.READY, 4)
	assert_eq(_fm.PlotState.ROTTEN, 5)

func test_plot_state_count() -> void:
	assert_eq(_fm.PlotState.size(), 6)


# ═══ SEEDS — REAL ═══

func test_starting_seeds_from_crop_database() -> void:
	assert_gt(CropDatabase.STARTING_SEEDS.size(), 0,
		"Debe haber semillas iniciales")

func test_starting_seeds_have_positive_counts() -> void:
	for crop_type in CropDatabase.STARTING_SEEDS:
		assert_gt(CropDatabase.STARTING_SEEDS[crop_type], 0,
			"'%s' debe tener > 0 semillas iniciales" % crop_type)

func test_all_starting_seeds_are_valid_crops() -> void:
	for crop_type in CropDatabase.STARTING_SEEDS:
		var crop: Dictionary = CropDatabase.get_crop(crop_type)
		assert_gt(crop.size(), 0,
			"Semilla '%s' debe ser un cultivo válido" % crop_type)


# ═══ CROP DATABASE INTEGRATION — REAL ═══

func test_crop_database_has_entries() -> void:
	assert_gt(CropDatabase.CROPS.size(), 0)

func test_all_crops_have_required_fields() -> void:
	var required: Array = ["name", "icon", "grow_days", "yield_min", "yield_max",
		"rot_days", "water_need", "seasons", "seed_cost", "fertility_cost"]
	for crop_id in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_id]
		for field in required:
			assert_has(crop, field,
				"Cultivo '%s' debe tener campo '%s'" % [crop_id, field])

func test_all_crops_have_valid_seasons() -> void:
	for crop_id in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_id]
		var seasons: Array = crop["seasons"]
		assert_gt(seasons.size(), 0,
			"'%s' debe crecer en al menos 1 estación" % crop_id)
		for s in seasons:
			assert_gte(s, 0, "'%s' season >= 0" % crop_id)
			assert_lte(s, 3, "'%s' season <= 3" % crop_id)

func test_yield_min_less_or_equal_max() -> void:
	for crop_id in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_id]
		assert_lte(crop["yield_min"], crop["yield_max"],
			"'%s' yield_min <= yield_max" % crop_id)

func test_rot_days_positive() -> void:
	for crop_id in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_id]
		assert_gt(crop["rot_days"], 0,
			"'%s' rot_days > 0" % crop_id)

func test_grow_days_positive() -> void:
	for crop_id in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_id]
		assert_gt(crop["grow_days"], 0,
			"'%s' grow_days > 0" % crop_id)


# ═══ FARM INSTANCE — REAL ═══

func test_farm_instance_defaults() -> void:
	var farm := FarmInstance.new()
	assert_eq(farm.plots.size(), 0)
	assert_eq(farm.selected_crop, "")
	assert_eq(farm.farm_idx, 0)

func test_farm_plot_defaults() -> void:
	var plot := FarmPlot.new()
	assert_eq(plot.state, _fm.PlotState.FALLOW)
	assert_eq(plot.crop_type, "")
	assert_eq(plot.growth_day, 0)
	assert_eq(plot.days_ready, 0)


# ═══ SERIALIZATION — REAL ═══

func test_serialize_empty() -> void:
	var data: Dictionary = _fm.serialize()
	assert_has(data, "farms")
	assert_has(data, "seeds")
	assert_eq(data["farms"].size(), 0, "Sin granjas iniciales")

func test_serialize_seeds_match_starting() -> void:
	var data: Dictionary = _fm.serialize()
	for crop_type in CropDatabase.STARTING_SEEDS:
		assert_has(data["seeds"], crop_type,
			"Semilla '%s' debe estar serializada" % crop_type)


# ═══ BUILDING DATA CONSISTENCY — REAL ═══

func test_farm_building_exists_in_catalog() -> void:
	assert_has(BuildingData3D.CATALOG, "farm")

func test_farm_has_job_type() -> void:
	var farm: Dictionary = BuildingData3D.CATALOG["farm"]
	assert_eq(farm["job_type"], "farmer")
	assert_true(JobRegistry.is_valid_job("farmer"))

func test_farm_has_farm_size() -> void:
	var farm: Dictionary = BuildingData3D.CATALOG["farm"]
	assert_has(farm, "farm_size_x")
	assert_has(farm, "farm_size_z")
	assert_gt(farm["farm_size_x"], 0)
	assert_gt(farm["farm_size_z"], 0)


# ═══ API METHODS EXIST — REAL ═══

func test_api_methods_exist() -> void:
	assert_true(_fm.has_method("till_plot"))
	assert_true(_fm.has_method("plant_crop"))
	assert_true(_fm.has_method("harvest_plot"))
	assert_true(_fm.has_method("water_plot"))
	assert_true(_fm.has_method("clear_rotten"))
	assert_true(_fm.has_method("set_farm_crop"))
	assert_true(_fm.has_method("get_farm_info"))
	assert_true(_fm.has_method("serialize"))
	assert_true(_fm.has_method("deserialize"))

func test_query_methods_exist() -> void:
	assert_true(_fm.has_method("get_plot_needing_harvest"))
	assert_true(_fm.has_method("get_plot_needing_water"))
	assert_true(_fm.has_method("get_plot_needing_till"))
	assert_true(_fm.has_method("get_plot_needing_plant"))
	assert_true(_fm.has_method("get_plot_needing_clear"))
	assert_true(_fm.has_method("get_plot_world_pos"))

func test_reserve_methods_exist() -> void:
	assert_true(_fm.has_method("reserve_plot"))
	assert_true(_fm.has_method("unreserve_plot"))
	assert_true(_fm.has_method("unreserve_all_for_villager"))
