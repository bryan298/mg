extends Node
## Hace girar una pieza de un modelo del kit (las aspas del molino).
## Se cuelga del edificio; corre en _process, así que se detiene con la pausa
## y acelera con la velocidad del juego (delta ya viene escalado).

var target: Node3D
var axis: Vector3 = Vector3.FORWARD   ## eje local de giro (Y de Blender = −Z de Godot)
var speed: float = 0.7                ## rad/s con el viento de base

var _weather: Node = null
var _base_wind: float = 0.12   ## WeatherSystem.WIND_BASE_STRENGTH

func _ready() -> void:
	## Cada molino arranca en otra fase: diez molinos no giran al unísono.
	if target:
		target.rotate_object_local(axis, randf() * TAU)
	var main := get_node_or_null("/root/Main")
	if main:
		_weather = main.get_node_or_null("WeatherSystem")
	if _weather and "WIND_BASE_STRENGTH" in _weather:
		_base_wind = maxf(float(_weather.WIND_BASE_STRENGTH), 0.01)

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	target.rotate_object_local(axis, speed * _wind() * delta)

func _wind() -> float:
	## Con lluvia o tormenta el WeatherSystem sube _wind_strength: las aspas lo siguen.
	if _weather and is_instance_valid(_weather) and "_wind_strength" in _weather:
		return clampf(float(_weather._wind_strength) / _base_wind, 0.4, 2.5)
	return 1.0
