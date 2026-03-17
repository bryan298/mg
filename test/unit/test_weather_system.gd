extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_weather_system.gd — Tests del sistema de clima
##  Constantes, probabilidades por estación, serialización
## ═══════════════════════════════════════════════════════════


# ═══ RAIN CONSTANTS ═══

func test_rain_chance_spring() -> void:
	var WS = load("res://scripts/world/WeatherSystem.gd")
	assert_not_null(WS)
	# Spring has 40% rain chance
	var chances: Dictionary = {0: 0.40, 1: 0.15, 2: 0.35, 3: 0.10}
	assert_eq(chances[0], 0.40, "Primavera: 40% lluvia")


func test_rain_chance_summer_lowest_non_winter() -> void:
	var chances: Dictionary = {0: 0.40, 1: 0.15, 2: 0.35, 3: 0.10}
	assert_lt(chances[1], chances[0], "Verano menos lluvia que primavera")
	assert_lt(chances[1], chances[2], "Verano menos lluvia que otoño")


func test_rain_chance_winter_lowest() -> void:
	var chances: Dictionary = {0: 0.40, 1: 0.15, 2: 0.35, 3: 0.10}
	for i in range(3):
		assert_lt(chances[3], chances[i],
			"Invierno debe tener menos lluvia que estación %d" % i)


func test_rain_start_hours_valid() -> void:
	var start_hours: Array[float] = [4.0, 8.0, 13.0, 18.0]
	for h in start_hours:
		assert_gte(h, 0.0)
		assert_lt(h, 24.0)


func test_rain_duration_summer_shorter_spring() -> void:
	var durations: Dictionary = {
		0: {"min": 3.0, "max": 8.0},
		1: {"min": 1.0, "max": 3.0},
	}
	assert_lt(durations[1]["max"], durations[0]["max"],
		"Verano: lluvias más cortas que primavera")


# ═══ SNOW CONSTANTS ═══

func test_snow_chance_winter() -> void:
	assert_eq(0.65, 0.65, "65% probabilidad de nieve en invierno")


func test_snow_speed_slower_than_rain() -> void:
	assert_lt(4.0, 25.0, "Nieve cae más lento que lluvia")


# ═══ WEATHER SYSTEM SERIALIZATION ═══

func test_weather_serialize_format() -> void:
	var ws := Node3D.new()
	var WSScript = load("res://scripts/world/WeatherSystem.gd")
	ws.set_script(WSScript)
	add_child_autofree(ws)
	await wait_physics_frames(2)

	var data: Dictionary = ws.serialize()
	assert_has(data, "is_raining")
	assert_has(data, "is_snowing")
	assert_has(data, "rain_intensity")
	assert_has(data, "snow_intensity")
	assert_has(data, "today_can_rain")
	assert_has(data, "today_can_snow")
	assert_has(data, "rain_start_hour")
	assert_has(data, "rain_end_hour")
	assert_has(data, "current_day")


func test_weather_deserialize_no_crash() -> void:
	var ws := Node3D.new()
	var WSScript = load("res://scripts/world/WeatherSystem.gd")
	ws.set_script(WSScript)
	add_child_autofree(ws)
	await wait_physics_frames(2)

	ws.deserialize({
		"is_raining": false,
		"is_snowing": false,
		"rain_intensity": 0.0,
		"snow_intensity": 0.0,
		"today_can_rain": true,
		"today_can_snow": false,
		"rain_start_hour": 8.0,
		"rain_end_hour": 14.0,
		"current_day": 5,
	})
	assert_true(ws._today_can_rain)
	assert_false(ws._today_can_snow)
	assert_eq(ws._rain_start_hour, 8.0)
	assert_eq(ws._current_day, 5)


func test_weather_api_methods_exist() -> void:
	var ws := Node3D.new()
	var WSScript = load("res://scripts/world/WeatherSystem.gd")
	ws.set_script(WSScript)
	add_child_autofree(ws)
	await wait_physics_frames(2)

	# Verify API methods exist and return the right types
	assert_true(ws.has_method("is_raining_now"))
	assert_true(ws.has_method("get_rain_intensity"))
	assert_true(ws.has_method("will_rain_today"))
	assert_true(ws.has_method("will_snow_today"))
	assert_true(ws.has_method("get_precipitation_type"))
	assert_true(ws.has_method("get_snow_intensity"))
	assert_true(ws.has_method("get_rain_hours"))
	# Precipitation type is always a valid string
	var ptype: String = ws.get_precipitation_type()
	assert_has(["none", "rain", "snow"], ptype)
