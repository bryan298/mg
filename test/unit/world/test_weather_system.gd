extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_weather_system.gd — Tests REALES del sistema de clima
##  Instancia WeatherSystem real, lee constantes, serialización
## ═══════════════════════════════════════════════════════════

var _ws: Node3D


func before_each() -> void:
	var WSScript = load("res://scripts/world/Atmosfera/WeatherSystem.gd")
	_ws = autofree(Node3D.new())
	_ws.set_script(WSScript)
	add_child(_ws)
	await wait_physics_frames(2)


# ═══ RAIN CONSTANTS — REAL ═══

func test_rain_chance_has_4_seasons() -> void:
	assert_eq(_ws.RAIN_CHANCE_PER_SEASON.size(), 4,
		"4 estaciones deben tener probabilidades")

func test_rain_chance_spring_highest() -> void:
	var chances: Dictionary = _ws.RAIN_CHANCE_PER_SEASON
	for season in chances:
		assert_gte(chances[0], chances[season],
			"Primavera debe tener >= chance de lluvia que estación %d" % season)

func test_rain_chance_winter_lowest() -> void:
	var chances: Dictionary = _ws.RAIN_CHANCE_PER_SEASON
	for season in chances:
		assert_lte(chances[3], chances[season],
			"Invierno debe tener <= chance de lluvia que estación %d" % season)

func test_rain_chance_values_between_0_and_1() -> void:
	for season in _ws.RAIN_CHANCE_PER_SEASON:
		var chance: float = _ws.RAIN_CHANCE_PER_SEASON[season]
		assert_gte(chance, 0.0, "Rain chance >= 0")
		assert_lte(chance, 1.0, "Rain chance <= 1")

func test_rain_start_hours_valid() -> void:
	for h in _ws.RAIN_START_HOURS:
		assert_gte(h, 0.0, "Rain start hour >= 0")
		assert_lt(h, 24.0, "Rain start hour < 24")

func test_rain_duration_has_min_max() -> void:
	for season in _ws.RAIN_DURATION_HOURS:
		var dur: Dictionary = _ws.RAIN_DURATION_HOURS[season]
		assert_has(dur, "min", "Estación %d debe tener 'min'" % season)
		assert_has(dur, "max", "Estación %d debe tener 'max'" % season)
		assert_gt(dur["max"], dur["min"],
			"Estación %d: max > min" % season)

func test_rain_duration_summer_shorter_spring() -> void:
	var spring_max: float = _ws.RAIN_DURATION_HOURS[0]["max"]
	var summer_max: float = _ws.RAIN_DURATION_HOURS[1]["max"]
	assert_lt(summer_max, spring_max,
		"Verano: lluvias más cortas que primavera")


# ═══ SNOW CONSTANTS — REAL ═══

func test_snow_chance_winter() -> void:
	assert_eq(_ws.SNOW_CHANCE_WINTER, 0.65,
		"65% probabilidad de nieve en invierno")

func test_snow_speed_slower_than_rain() -> void:
	assert_lt(_ws.SNOW_SPEED, _ws.RAIN_SPEED,
		"Nieve cae más lento (%.1f) que lluvia (%.1f)" % [
			_ws.SNOW_SPEED, _ws.RAIN_SPEED])

func test_snow_particles_less_than_rain() -> void:
	assert_lt(_ws.SNOW_PARTICLE_COUNT, _ws.RAIN_PARTICLE_COUNT,
		"Menos copos de nieve que gotas de lluvia")

func test_snow_fade_slower_than_rain() -> void:
	assert_lt(_ws.SNOW_FADE_SPEED, _ws.RAIN_FADE_SPEED,
		"Nieve fade más lento que lluvia")


# ═══ SERIALIZATION — REAL ═══

func test_serialize_format() -> void:
	var data: Dictionary = _ws.serialize()
	assert_has(data, "is_raining")
	assert_has(data, "is_snowing")
	assert_has(data, "rain_intensity")
	assert_has(data, "snow_intensity")
	assert_has(data, "today_can_rain")
	assert_has(data, "today_can_snow")
	assert_has(data, "rain_start_hour")
	assert_has(data, "rain_end_hour")
	assert_has(data, "current_day")


func test_deserialize_no_crash() -> void:
	_ws.deserialize({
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
	assert_true(_ws._today_can_rain)
	assert_false(_ws._today_can_snow)
	assert_eq(_ws._rain_start_hour, 8.0)
	assert_eq(_ws._current_day, 5)


# ═══ API METHODS — REAL ═══

func test_api_methods_exist() -> void:
	assert_true(_ws.has_method("is_raining_now"))
	assert_true(_ws.has_method("get_rain_intensity"))
	assert_true(_ws.has_method("will_rain_today"))
	assert_true(_ws.has_method("will_snow_today"))
	assert_true(_ws.has_method("get_precipitation_type"))
	assert_true(_ws.has_method("get_snow_intensity"))
	assert_true(_ws.has_method("get_rain_hours"))

func test_precipitation_type_valid() -> void:
	var ptype: String = _ws.get_precipitation_type()
	assert_has(["none", "rain", "snow"], ptype)



