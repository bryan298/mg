class_name Weather
extends Node
## El clima de la partida, vivo: avanza el WeatherState con el reloj cada cuadro, lo
## registra en Game.weather, pasa sus avisos a Events (weather_changed, lightning_struck)
## y publica lo que leen los shaders (los uniformes globales: ver docs/ARQUITECTURA.md,
## "Uniformes globales de los shaders"). Corre antes que Atmosphere y los efectos
## (process_priority), así todos dibujan el mismo cuadro.

var state: WeatherState = null

func setup(p_seed: int) -> void:
	process_priority = -10
	state = WeatherState.new(p_seed)
	Game.weather = state
	state.lightning.connect(func(): Events.lightning_struck.emit())
	state.condition_changed.connect(func(kind: String): Events.weather_changed.emit(kind))
	state.step(Clock.day, Clock.hour, 0.0)
	publish()

func _process(delta: float) -> void:
	if state == null: return
	state.step(Clock.day, Clock.hour, delta)
	publish()

## Fuerza un clima y lo pone ya (el panel de pruebas y las sondas). "" vuelve al automático.
func force_now(kind: String) -> void:
	state.force(kind)
	state.day = Clock.day
	state.hour = Clock.hour
	state.settle()
	publish()

## Los uniformes globales de los shaders.
func publish() -> void:
	var s := state
	var rs := RenderingServer
	rs.global_shader_parameter_set("global_rain", s.rain)
	rs.global_shader_parameter_set("global_wetness", s.wetness)
	rs.global_shader_parameter_set("global_snow", s.snow)
	rs.global_shader_parameter_set("global_frost", s.frost)
	rs.global_shader_parameter_set("global_drought", s.drought)
	rs.global_shader_parameter_set("global_wind_strength", s.wind.strength)
	rs.global_shader_parameter_set("global_wind_dir", s.wind.dir)
	var L: Dictionary = s.season_look
	rs.global_shader_parameter_set("global_season", Vector4(L.fresh, L.dry, L.autumn, L.winter))
	rs.global_shader_parameter_set("global_bloom", L.bloom)
