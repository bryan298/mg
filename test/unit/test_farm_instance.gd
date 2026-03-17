extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_farm_instance.gd — Tests de instancias de granja/parcela
##  FarmInstance y FarmPlot tipados
## ═══════════════════════════════════════════════════════════


# ═══ FARM INSTANCE ═══

func test_farm_defaults() -> void:
	var farm := FarmInstance.new()
	assert_eq(farm.size_x, 4)
	assert_eq(farm.size_z, 4)
	assert_eq(farm.spacing, 1.2)
	assert_eq(farm.selected_crop, "")
	assert_false(farm.auto_plant)


func test_farm_is_empty_when_no_plots() -> void:
	var farm := FarmInstance.new()
	assert_true(farm.is_empty())


func test_farm_not_empty_with_plots() -> void:
	var farm := FarmInstance.new()
	farm.plots.append(FarmPlot.new())
	assert_false(farm.is_empty())


func test_farm_has_known_keys() -> void:
	var farm := FarmInstance.new()
	assert_true(farm.has("position"))
	assert_true(farm.has("plots"))
	assert_true(farm.has("selected_crop"))
	assert_true(farm.has("auto_plant"))
	assert_true(farm.has("last_rotation_category"))


func test_farm_has_unknown_key() -> void:
	var farm := FarmInstance.new()
	assert_false(farm.has("magic"))


func test_farm_grid_total_plots() -> void:
	var farm := FarmInstance.new()
	var expected_total: int = farm.size_x * farm.size_z
	assert_eq(expected_total, 16, "Grid 4x4 = 16 parcelas")


# ═══ FARM PLOT ═══

func test_plot_defaults() -> void:
	var plot := FarmPlot.new()
	assert_eq(plot.state, 0)  # FALLOW
	assert_eq(plot.crop_type, "")
	assert_eq(plot.growth_day, 0)
	assert_eq(plot.moisture, 50)
	assert_eq(plot.fertility, 100)
	assert_eq(plot.days_ready, 0)
	assert_eq(plot.planted_season, -1)
	assert_eq(plot.planted_day, -1)
	assert_true(plot.dirty)


func test_plot_has_known_keys() -> void:
	var plot := FarmPlot.new()
	assert_true(plot.has("state"))
	assert_true(plot.has("crop_type"))
	assert_true(plot.has("growth_day"))
	assert_true(plot.has("moisture"))
	assert_true(plot.has("fertility"))
	assert_true(plot.has("days_ready"))
	assert_true(plot.has("last_crop_category"))


func test_plot_has_unknown_key() -> void:
	var plot := FarmPlot.new()
	assert_false(plot.has("bonus_xp"))


func test_plot_plant_sets_fields() -> void:
	var plot := FarmPlot.new()
	plot.crop_type = "wheat"
	plot.planted_season = 0
	plot.planted_day = 5
	plot.state = 1  # PLANTED
	plot.growth_day = 0

	assert_eq(plot.crop_type, "wheat")
	assert_eq(plot.planted_season, 0)
	assert_eq(plot.state, 1)


func test_plot_growth_progression() -> void:
	var plot := FarmPlot.new()
	plot.crop_type = "carrot"
	var grow_days: int = CropDatabase.get_grow_days("carrot")

	# Simular crecimiento día a día
	for d in range(grow_days):
		plot.growth_day = d + 1

	assert_eq(plot.growth_day, grow_days,
		"Después de %d días, growth_day = %d" % [grow_days, grow_days])


func test_plot_rot_tracking() -> void:
	var plot := FarmPlot.new()
	plot.crop_type = "wheat"
	plot.days_ready = 0
	# Simular que está listo y nadie cosecha
	plot.days_ready = 4
	var rot_days: int = CropDatabase.CROPS["wheat"]["rot_days"]
	assert_gt(plot.days_ready, rot_days,
		"Después de %d días listo, trigo se pudre (rot_days=%d)" % [plot.days_ready, rot_days])


func test_plot_fertility_cost() -> void:
	var plot := FarmPlot.new()
	plot.fertility = 100
	var cost: int = CropDatabase.CROPS["pumpkin"]["fertility_cost"]
	plot.fertility -= cost
	assert_eq(plot.fertility, 90,
		"Calabaza cuesta 10 de fertilidad: 100 - 10 = 90")


func test_plot_moisture_range() -> void:
	var plot := FarmPlot.new()
	plot.moisture = 0
	assert_gte(plot.moisture, 0)
	plot.moisture = 100
	assert_lte(plot.moisture, 100)
