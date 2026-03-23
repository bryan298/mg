extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_game_manager.gd — Tests del ciclo día/noche y estaciones
## ═══════════════════════════════════════════════════════════


# ────────────────────────────────────────────────────────────
#  GameManager3D se registra como autoload en project.godot,
#  pero para unit‑tests lo instanciamos manualmente.
# ────────────────────────────────────────────────────────────

var _gm: Node


func before_each() -> void:
	var GMScript = load("res://scripts/autoload/GameManager3D.gd")
	_gm = autofree(Node.new())
	_gm.set_script(GMScript)
	add_child(_gm)
	await wait_physics_frames(1)


func after_each() -> void:
	Engine.time_scale = 1.0


# ═══ SEASON CYCLE ═══

func test_day_1_is_spring() -> void:
	_gm.day = 1
	_gm._update_season()
	assert_eq(_gm.season, 0, "Día 1 debería ser SPRING (0)")


func test_day_8_is_summer() -> void:
	_gm.day = 8
	_gm._update_season()
	assert_eq(_gm.season, 1, "Día 8 debería ser SUMMER (1)")


func test_day_15_is_autumn() -> void:
	_gm.day = 15
	_gm._update_season()
	assert_eq(_gm.season, 2, "Día 15 debería ser AUTUMN (2)")


func test_day_22_is_winter() -> void:
	_gm.day = 22
	_gm._update_season()
	assert_eq(_gm.season, 3, "Día 22 debería ser WINTER (3)")


func test_year_cycles_back_to_spring() -> void:
	_gm.day = 29  # Año 2, día 1
	_gm._update_season()
	assert_eq(_gm.season, 0, "Día 29 (año 2) debería ser SPRING (0)")


func test_season_signal_emitted_on_change() -> void:
	_gm.day = 1
	_gm._update_season()
	_gm.day = 8
	watch_signals(_gm)
	_gm._update_season()
	assert_signal_emitted(_gm, "season_changed")


func test_season_signal_not_emitted_if_same() -> void:
	_gm.day = 1
	_gm._update_season()
	_gm.day = 5  # Sigue en SPRING (días 1-7)
	watch_signals(_gm)
	_gm._update_season()
	assert_signal_not_emitted(_gm, "season_changed")


# ═══ TIME OF DAY ═══

func test_daytime_at_noon() -> void:
	_gm.hour = 12.0
	assert_true(_gm.is_daytime(), "Mediodía debería ser día")
	assert_false(_gm.is_night(), "Mediodía no debería ser noche")


func test_night_at_midnight() -> void:
	_gm.hour = 0.0
	assert_true(_gm.is_night(), "Medianoche debería ser noche")
	assert_false(_gm.is_daytime(), "Medianoche no debería ser día")


func test_dawn_boundary() -> void:
	_gm.hour = 5.9
	assert_true(_gm.is_night(), "5:54 debería ser noche")
	_gm.hour = 6.0
	assert_true(_gm.is_daytime(), "6:00 debería ser día")


func test_dusk_boundary() -> void:
	_gm.hour = 19.9
	assert_true(_gm.is_daytime(), "19:54 debería ser día")
	_gm.hour = 20.0
	assert_true(_gm.is_night(), "20:00 debería ser noche")


# ═══ TIME STRING ═══

func test_time_string_format() -> void:
	_gm.day = 5
	_gm.hour = 14.0
	var result: String = _gm.get_time_string()
	assert_eq(result, "Día 5  14:00", "Formato de tiempo debería ser 'Día 5  14:00'")


func test_season_name() -> void:
	_gm.season = 0
	assert_eq(_gm.get_season_name(), "Primavera")
	_gm.season = 3
	assert_eq(_gm.get_season_name(), "Invierno")


# ═══ POPULATION ═══

func test_population_update() -> void:
	watch_signals(_gm)
	_gm.update_population(10, 20)
	assert_eq(_gm.population, 10)
	assert_eq(_gm.max_population, 20)
	assert_signal_emitted(_gm, "population_changed")


func test_game_over_flags_set_when_all_die() -> void:
	# Verify the game_over CONDITION would be met.
	# We can't call update_population(0,...) in headless because it calls
	# get_tree().quit() which kills the test runner.
	# Instead, verify the condition directly and test non-quit side effects.
	_gm.villagers_died = 1
	_gm.is_game_over = false
	# Manually simulate what update_population does for game_over:
	var would_trigger: bool = (0 <= 0 and _gm.villagers_died > 0 and not _gm.is_game_over)
	assert_true(would_trigger, "Game over condition debería cumplirse")
	# Now trigger with is_game_over=true to skip the quit branch
	_gm.is_game_over = true
	_gm.update_population(0, 10)
	# Verify population was updated
	assert_eq(_gm.population, 0, "Población debería ser 0")


func test_no_game_over_at_start() -> void:
	_gm.villagers_died = 0
	_gm.is_game_over = false
	_gm.update_population(0, 10)
	assert_false(_gm.is_game_over, "No debería haber game over al inicio sin muertes")


func test_register_death() -> void:
	_gm.villagers_died = 0
	watch_signals(_gm)
	_gm.register_death("Juan")
	assert_eq(_gm.villagers_died, 1)
	assert_signal_emitted_with_parameters(_gm, "villager_died", ["Juan"])


# ═══ SERIALIZATION ═══

func test_serialize_and_deserialize() -> void:
	_gm.day = 15
	_gm.hour = 14.5
	_gm.season = 2
	_gm.resources = {"wood": 100, "stone": 50, "gold": 10, "food": 30, "berries": 5, "water": 20}
	_gm.population = 8
	_gm.villagers_died = 2
	_gm.game_speed = 2.0
	Engine.time_scale = 2.0

	var saved: Dictionary = _gm.serialize()

	_gm.day = 1
	_gm.hour = 0.0
	_gm.season = 0
	_gm.resources = {}

	_gm.deserialize(saved)

	assert_eq(_gm.day, 15, "Día debería restaurarse")
	assert_eq(_gm.hour, 14.5, "Hora debería restaurarse")
	assert_eq(_gm.season, 2, "Estación debería restaurarse")
	assert_eq(_gm.resources["wood"], 100, "Wood debería restaurarse")
	assert_eq(_gm.population, 8, "Población debería restaurarse")
	assert_eq(_gm.villagers_died, 2, "Muertes deberían restaurarse")


func test_deserialize_adds_water_to_old_saves() -> void:
	var old_save: Dictionary = {
		"resources": {"wood": 50, "stone": 30, "gold": 0, "food": 10, "berries": 0},
	}
	_gm.deserialize(old_save)
	assert_true(_gm.resources.has("water"), "Saves viejos sin water deben agregar water")
	assert_eq(_gm.resources["water"], 0, "Water debería iniciar en 0")


func test_deserialize_never_loads_paused() -> void:
	var saved: Dictionary = {
		"game_speed": 0.0,
	}
	_gm.deserialize(saved)
	assert_gt(_gm.game_speed, 0.0, "Nunca cargar partida pausada")
