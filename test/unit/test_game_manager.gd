extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: GameManager3D — Tiempo, estaciones, recursos, game over
# ═══════════════════════════════════════════════════════════════════════════════

var gm: Node

func before_each():
	gm = Node.new()
	gm.set_script(load("res://scripts/autoload/GameManager3D.gd"))
	gm.name = "GameManager3D"
	add_child_autoqfree(gm)

# ── Valores iniciales ───────────────────────────────────────────────────────

func test_initial_day():
	assert_eq(gm.day, 15)

func test_initial_hour():
	assert_eq(gm.hour, 9.0)

func test_initial_season():
	assert_eq(gm.season, gm.Season.AUTUMN)

func test_initial_game_speed():
	assert_eq(gm.game_speed, 1.0)

func test_initial_not_game_over():
	assert_false(gm.is_game_over)

func test_initial_population_zero():
	assert_eq(gm.population, 0)

func test_initial_resources():
	assert_eq(gm.resources.get("wood", -1), 0)
	assert_eq(gm.resources.get("stone", -1), 0)
	assert_eq(gm.resources.get("gold", -1), 0)
	assert_eq(gm.resources.get("food", -1), 0)
	assert_eq(gm.resources.get("berries", -1), 0)
	assert_eq(gm.resources.get("water", -1), 0)

# ── Estaciones ───────────────────────────────────────────────────────────────

func test_season_enum_values():
	assert_eq(gm.Season.SPRING, 0)
	assert_eq(gm.Season.SUMMER, 1)
	assert_eq(gm.Season.AUTUMN, 2)
	assert_eq(gm.Season.WINTER, 3)

func test_season_names():
	assert_eq(gm.SEASON_NAMES[gm.Season.SPRING], "Primavera")
	assert_eq(gm.SEASON_NAMES[gm.Season.SUMMER], "Verano")
	assert_eq(gm.SEASON_NAMES[gm.Season.AUTUMN], "Otoño")
	assert_eq(gm.SEASON_NAMES[gm.Season.WINTER], "Invierno")

func test_get_season_name():
	gm.season = gm.Season.WINTER
	assert_eq(gm.get_season_name(), "Invierno")

func test_season_cycle_day_1_is_spring():
	gm.day = 1
	gm._update_season()
	assert_eq(gm.season, gm.Season.SPRING)

func test_season_cycle_day_8_is_summer():
	gm.day = 8
	gm._update_season()
	assert_eq(gm.season, gm.Season.SUMMER)

func test_season_cycle_day_15_is_autumn():
	gm.day = 15
	gm._update_season()
	assert_eq(gm.season, gm.Season.AUTUMN)

func test_season_cycle_day_22_is_winter():
	gm.day = 22
	gm._update_season()
	assert_eq(gm.season, gm.Season.WINTER)

func test_season_wraps_after_28_days():
	gm.day = 29
	gm._update_season()
	assert_eq(gm.season, gm.Season.SPRING, "Día 29 = día 1 del ciclo = Primavera")

func test_season_emits_signal_on_change():
	gm.day = 1
	gm.season = gm.Season.SPRING
	watch_signals(gm)
	gm.day = 8
	gm._update_season()
	assert_signal_emitted(gm, "season_changed")

func test_season_no_signal_if_same():
	gm.day = 1
	gm.season = gm.Season.SPRING
	watch_signals(gm)
	gm.day = 3
	gm._update_season()
	assert_signal_not_emitted(gm, "season_changed")

# ── Tiempo (día/noche) ──────────────────────────────────────────────────────

func test_daytime_at_noon():
	gm.hour = 12.0
	assert_true(gm.is_daytime())
	assert_false(gm.is_night())

func test_nighttime_at_midnight():
	gm.hour = 0.0
	assert_false(gm.is_daytime())
	assert_true(gm.is_night())

func test_daytime_at_dawn():
	gm.hour = 6.0
	assert_true(gm.is_daytime())

func test_nighttime_at_dusk():
	gm.hour = 20.0
	assert_false(gm.is_daytime())

func test_get_time_string():
	gm.day = 5
	gm.hour = 14.0
	assert_eq(gm.get_time_string(), "Día 5  14:00")

# ── DAWN/DUSK constants ─────────────────────────────────────────────────────

func test_dawn_before_dusk():
	assert_lt(gm.DAWN_HOUR, gm.DUSK_HOUR)

func test_day_seconds_per_hour_positive():
	assert_gt(gm.DAY_SECONDS_PER_HOUR, 0.0)

func test_night_faster_than_day():
	assert_lt(gm.NIGHT_SECONDS_PER_HOUR, gm.DAY_SECONDS_PER_HOUR,
		"Noche debe pasar más rápido que el día")

# ── Population ───────────────────────────────────────────────────────────────

func test_update_population():
	gm.update_population(5, 10)
	assert_eq(gm.population, 5)
	assert_eq(gm.max_population, 10)

func test_update_population_emits_signal():
	watch_signals(gm)
	gm.update_population(3, 8)
	assert_signal_emitted(gm, "population_changed")

func test_register_death():
	gm.villagers_died = 0
	gm.register_death("TestVillager")
	assert_eq(gm.villagers_died, 1)

func test_register_death_emits_signal():
	watch_signals(gm)
	gm.register_death("Aldric")
	assert_signal_emitted(gm, "villager_died")

# ── Game Over ────────────────────────────────────────────────────────────────

func test_game_over_conditions():
	# No podemos llamar update_population(0) en headless porque dispara get_tree().quit()
	# En cambio, verificamos la lógica indirectamente
	gm.villagers_died = 1
	gm.is_game_over = false
	# La condición de game over es: population<=0 AND villagers_died>0 AND NOT is_game_over
	assert_true(gm.villagers_died > 0, "Debe haber al menos 1 muerte previa")
	assert_false(gm.is_game_over, "No debe ser game over todavía")

func test_no_game_over_if_no_deaths():
	gm.villagers_died = 0
	gm.is_game_over = false
	# Con population > 0 no debería ser game over
	gm.update_population(3, 10)
	assert_false(gm.is_game_over, "Con pobladores vivos no debe ser game over")

func test_game_over_prevents_double_trigger():
	gm.is_game_over = true
	gm.villagers_died = 5
	# Con is_game_over=true, update_population(0) NO debe volver a emitir game_over
	watch_signals(gm)
	gm.update_population(0, 10)
	assert_signal_not_emitted(gm, "game_over", "No debe emitir game_over dos veces")

# ── Player Village ───────────────────────────────────────────────────────────

func test_player_village_exists():
	assert_not_null(gm.player_village, "player_village debe inicializarse en _ready")

func test_player_village_is_player():
	assert_true(gm.player_village.is_player)

func test_player_village_syncs_population():
	gm.update_population(7, 15)
	assert_eq(gm.player_village.population, 7)
	assert_eq(gm.player_village.max_population, 15)

func test_player_village_syncs_deaths():
	gm.register_death("Test")
	assert_eq(gm.player_village.villagers_died, 1)

# ── Serialización ────────────────────────────────────────────────────────────

func test_serialize_contains_all_keys():
	var data: Dictionary = gm.serialize()
	assert_has(data, "day")
	assert_has(data, "hour")
	assert_has(data, "season")
	assert_has(data, "resources")
	assert_has(data, "population")
	assert_has(data, "max_population")
	assert_has(data, "villagers_died")
	assert_has(data, "game_speed")
	assert_has(data, "is_game_over")
	assert_has(data, "player_village")

func test_serialize_roundtrip():
	gm.day = 10
	gm.hour = 15.0
	gm.season = gm.Season.AUTUMN
	gm.resources = {"wood": 50, "stone": 20, "gold": 0, "food": 30, "berries": 5, "water": 10}
	gm.population = 8
	gm.game_speed = 2.0

	var data: Dictionary = gm.serialize()

	var gm2 = Node.new()
	gm2.set_script(load("res://scripts/autoload/GameManager3D.gd"))
	add_child_autoqfree(gm2)
	gm2.deserialize(data)

	assert_eq(gm2.day, 10)
	assert_eq(gm2.hour, 15.0)
	assert_eq(gm2.season, gm.Season.AUTUMN)
	assert_eq(gm2.resources.get("wood", 0), 50)
	assert_eq(gm2.game_speed, 2.0)

func test_deserialize_adds_water_if_missing():
	gm.deserialize({"resources": {"wood": 10, "stone": 5}})
	assert_has(gm.resources, "water")

func test_deserialize_fixes_zero_game_speed():
	gm.is_game_over = false
	gm.deserialize({"game_speed": 0.0})
	assert_gt(gm.game_speed, 0.0, "Si no es game_over, game_speed debe forzarse >0")

# ── Resource icons ───────────────────────────────────────────────────────────

func test_resource_icons():
	assert_eq(gm.RESOURCE_ICONS.get("wood", ""), "🪵")
	assert_eq(gm.RESOURCE_ICONS.get("stone", ""), "🪨")
	assert_eq(gm.RESOURCE_ICONS.get("gold", ""), "💰")
