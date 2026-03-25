extends GutTest

const SeasonVisualsScript = preload("res://scripts/world/Atmosfera/SeasonVisuals.gd")

func test_season_visuals_script_exists() -> void:
	assert_not_null(SeasonVisualsScript, "SeasonVisuals script debe existir")

func test_season_visuals_can_instantiate() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_not_null(sv, "SeasonVisuals debe poder instanciarse")
	sv.free()

func test_foliage_colors_has_all_seasons() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_true(sv.FOLIAGE_COLORS.has(0), "FOLIAGE_COLORS debe tener Spring (0)")
	assert_true(sv.FOLIAGE_COLORS.has(1), "FOLIAGE_COLORS debe tener Summer (1)")
	assert_true(sv.FOLIAGE_COLORS.has(2), "FOLIAGE_COLORS debe tener Autumn (2)")
	assert_true(sv.FOLIAGE_COLORS.has(3), "FOLIAGE_COLORS debe tener Winter (3)")
	sv.free()

func test_pine_tints_has_all_seasons() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_eq(sv.PINE_TINTS.size(), 4, "PINE_TINTS debe tener 4 estaciones")
	for i in range(4):
		assert_true(sv.PINE_TINTS.has(i), "PINE_TINTS debe tener estación %d" % i)
	sv.free()

func test_grass_tints_has_all_seasons() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_eq(sv.GRASS_TINTS.size(), 4, "GRASS_TINTS debe tener 4 estaciones")
	for i in range(4):
		assert_true(sv.GRASS_TINTS.has(i), "GRASS_TINTS debe tener estación %d" % i)
	sv.free()

func test_season_sun_tint_has_all_seasons() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_eq(sv.SEASON_SUN_TINT.size(), 4)
	sv.free()

func test_season_sun_energy_mult_has_all_seasons() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_eq(sv.SEASON_SUN_ENERGY_MULT.size(), 4)
	for i in range(4):
		assert_gt(sv.SEASON_SUN_ENERGY_MULT[i], 0.0, "Energy mult debe ser > 0")
		assert_lt(sv.SEASON_SUN_ENERGY_MULT[i], 2.0, "Energy mult debe ser < 2")
	sv.free()

func test_season_fog_density_reasonable() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	for i in range(4):
		assert_gt(sv.SEASON_FOG_DENSITY[i], 0.0, "Fog density debe ser > 0")
		assert_lt(sv.SEASON_FOG_DENSITY[i], 0.05, "Fog density debe ser < 0.05")
	sv.free()

func test_foliage_colors_are_valid_color_arrays() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	for season_id in sv.FOLIAGE_COLORS:
		var colors: Array = sv.FOLIAGE_COLORS[season_id]
		assert_eq(colors.size(), 2, "Cada estación debe tener 2 colores de follaje")
		for c in colors:
			assert_true(c is Color, "Cada color debe ser tipo Color")
	sv.free()

func test_serialize_returns_valid_dict() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	var data: Dictionary = sv.serialize()
	assert_true(data.has("current_season"), "Serialización debe incluir current_season")
	assert_true(data.has("visual_mix"), "Serialización debe incluir visual_mix")
	assert_true(data.has("snow_coverage"), "Serialización debe incluir snow_coverage")
	sv.free()

func test_deserialize_restores_state() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	var data: Dictionary = {
		"current_season": 2,
		"visual_mix": 2.5,
		"snow_coverage": 0.3,
	}
	sv.deserialize(data)
	assert_eq(sv._current_season, 2, "Deserialización debe restaurar estación")
	assert_almost_eq(sv._visual_mix, 2.5, 0.01, "Deserialización debe restaurar visual_mix")
	assert_almost_eq(sv._snow_coverage, 0.3, 0.01, "Deserialización debe restaurar snow")
	sv.free()

func test_transition_speed_positive() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_gt(sv.TRANSITION_SPEED, 0.0, "Velocidad de transición debe ser positiva")
	assert_gt(sv.SNOW_TRANSITION_SPEED, 0.0, "Velocidad de nieve debe ser positiva")
	sv.free()

func test_is_foliage_color_detection() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_true(sv._is_foliage_color(Color(0.3, 0.6, 0.2)), "Verde es follaje")
	assert_true(sv._is_foliage_color(Color(0.8, 0.5, 0.2)), "Naranja es follaje")
	assert_false(sv._is_foliage_color(Color(0.98, 0.1, 0.1)), "Rojo puro no es follaje")
	assert_false(sv._is_foliage_color(Color(0.1, 0.1, 0.1)), "Negro no es follaje")
	sv.free()

func test_leaf_particle_constants() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	assert_gt(sv.LEAF_PARTICLE_COUNT, 0, "Debe haber partículas de hojas")
	assert_gt(sv.LEAF_AREA_SIZE, 0.0, "Área de hojas debe ser > 0")
	assert_gt(sv.LEAF_HEIGHT, 0.0, "Altura de hojas debe ser > 0")
	sv.free()

func test_winter_snow_targets() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	sv._on_season_changed(3, 2)
	assert_almost_eq(sv._target_snow, 1.0, 0.01, "Invierno debe tener nieve=1.0")
	assert_eq(sv._current_season, 3, "Estación debe ser invierno")
	sv.free()

func test_spring_clears_snow() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	sv._snow_coverage = 1.0
	sv._on_season_changed(0, 3)
	assert_almost_eq(sv._target_snow, 0.0, 0.01, "Primavera debe quitar nieve")
	sv.free()

func test_summer_no_snow() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	sv._on_season_changed(1, 0)
	assert_almost_eq(sv._target_snow, 0.0, 0.01, "Verano no tiene nieve")
	sv.free()

func test_all_season_transitions() -> void:
	var sv = Node.new()
	sv.set_script(SeasonVisualsScript)
	for from_s in range(4):
		for to_s in range(4):
			sv._on_season_changed(to_s, from_s)
			assert_eq(sv._current_season, to_s, "Transición %d→%d" % [from_s, to_s])
	sv.free()
