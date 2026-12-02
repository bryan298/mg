extends Node

signal graphics_changed

const SAVE_PATH: String = "user://graphics_config.cfg"

var ssao_enabled: bool = true
var ssil_enabled: bool = true
var glow_enabled: bool = true
var volumetric_fog_enabled: bool = true
var shadow_quality: int = 2
var adjustment_enabled: bool = true

## ── Sonido (se guarda en el mismo archivo, sección [audio]) ──────────────
## Volúmenes lineales 0–1 por bus. Ambiente y Efectos son los buses de SoundScape;
## cada uno tiene su nivel de mezcla (BUS_BASE_DB) y el deslizador lo escala.
const BUS_BASE_DB: Dictionary = {"Master": 0.0, "Ambiente": -4.0, "Efectos": -2.0, "Musica": -5.0}
var volumes: Dictionary = {"Master": 0.8, "Ambiente": 1.0, "Efectos": 1.0, "Musica": 0.8}

enum Preset { LOW, MEDIUM, HIGH, ULTRA }

const PRESET_VALUES: Dictionary = {
	Preset.LOW: {
		"ssao": false, "ssil": false, "glow": false,
		"volumetric_fog": false, "shadows": 1, "adjustment": false
	},
	Preset.MEDIUM: {
		"ssao": true, "ssil": false, "glow": true,
		"volumetric_fog": false, "shadows": 2, "adjustment": true
	},
	Preset.HIGH: {
		"ssao": true, "ssil": true, "glow": true,
		"volumetric_fog": true, "shadows": 2, "adjustment": true
	},
	Preset.ULTRA: {
		"ssao": true, "ssil": true, "glow": true,
		"volumetric_fog": true, "shadows": 2, "adjustment": true
	},
}

const PRESET_NAMES: Array[String] = ["Bajo", "Medio", "Alto", "Ultra"]

func _ready() -> void:
	load_config()
	apply_audio()

func get_volume(bus_name: String) -> float:
	return float(volumes.get(bus_name, 1.0))

## Cambia el volumen de un bus, lo aplica y lo guarda.
func set_volume(bus_name: String, value: float) -> void:
	volumes[bus_name] = clampf(value, 0.0, 1.0)
	apply_audio()
	save_config()

## Crea Ambiente, Efectos y Musica (bajo Master) si no existen y les aplica el volumen.
## Los usan SoundScape en la partida y el fondo del menú principal.
func ensure_audio_buses() -> void:
	for bus_name in ["Ambiente", "Efectos", "Musica"]:
		if AudioServer.get_bus_index(bus_name) >= 0: continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")
	apply_audio()

## SILENCIO TEMPORAL: el usuario pidió quitar el sonido del juego por ahora
## (2026-12-01) y volver a habilitarlo cuando lo diga. Con true el bus Master queda
## muteado; los volúmenes guardados no se tocan. Poner en false para que vuelva.
const MUTE_ALL: bool = true

## Lleva los volúmenes guardados a los buses que existan. SoundScape lo vuelve a
## llamar cuando crea los suyos (al arrancar la partida todavía no están).
func apply_audio() -> void:
	for bus_name in BUS_BASE_DB:
		var i := AudioServer.get_bus_index(bus_name)
		if i < 0: continue
		var v := get_volume(bus_name)
		AudioServer.set_bus_mute(i, v <= 0.001 or (MUTE_ALL and bus_name == "Master"))
		AudioServer.set_bus_volume_db(i, float(BUS_BASE_DB[bus_name]) + linear_to_db(maxf(v, 0.001)))

func apply_preset(preset: int) -> void:
	"""Aplicar un preset de gráficos."""
	if not PRESET_VALUES.has(preset): return
	var vals: Dictionary = PRESET_VALUES[preset]
	ssao_enabled = vals["ssao"]
	ssil_enabled = vals["ssil"]
	glow_enabled = vals["glow"]
	volumetric_fog_enabled = vals["volumetric_fog"]
	shadow_quality = vals["shadows"]
	adjustment_enabled = vals["adjustment"]
	apply_to_environment()
	save_config()

func apply_to_environment() -> void:
	"""Buscar WorldEnvironment y aplicar la configuración actual."""
	var env_node: WorldEnvironment = _find_world_environment()
	if not env_node or not env_node.environment: return
	var env: Environment = env_node.environment

	env.ssao_enabled = ssao_enabled

	env.ssil_enabled = ssil_enabled

	env.glow_enabled = glow_enabled

	env.volumetric_fog_enabled = volumetric_fog_enabled

	env.adjustment_enabled = adjustment_enabled

	var sun: DirectionalLight3D = _find_sun()
	if sun:
		match shadow_quality:
			0:
				sun.shadow_enabled = false
			1:
				sun.shadow_enabled = true
				sun.shadow_blur = 0.5
				sun.directional_shadow_max_distance = 100.0
			2:
				sun.shadow_enabled = true
				sun.shadow_blur = 1.5
				sun.directional_shadow_max_distance = 180.0

	graphics_changed.emit()

func get_current_preset() -> int:
	"""Detectar qué preset coincide con la configuración actual (-1 si personalizado)."""
	for preset_id in PRESET_VALUES:
		var vals: Dictionary = PRESET_VALUES[preset_id]
		if (ssao_enabled == vals["ssao"] and ssil_enabled == vals["ssil"]
			and glow_enabled == vals["glow"] and volumetric_fog_enabled == vals["volumetric_fog"]
			and shadow_quality == vals["shadows"] and adjustment_enabled == vals["adjustment"]):
			return preset_id
	return -1

func save_config() -> void:
	"""Guardar configuración a disco."""
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "ssao", ssao_enabled)
	cfg.set_value("graphics", "ssil", ssil_enabled)
	cfg.set_value("graphics", "glow", glow_enabled)
	cfg.set_value("graphics", "volumetric_fog", volumetric_fog_enabled)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "adjustment", adjustment_enabled)
	for bus_name in volumes:
		cfg.set_value("audio", bus_name, volumes[bus_name])
	cfg.save(SAVE_PATH)

func load_config() -> void:
	"""Cargar configuración desde disco (usa defaults si no existe)."""
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK: return
	ssao_enabled = cfg.get_value("graphics", "ssao", true)
	ssil_enabled = cfg.get_value("graphics", "ssil", true)
	glow_enabled = cfg.get_value("graphics", "glow", true)
	volumetric_fog_enabled = cfg.get_value("graphics", "volumetric_fog", true)
	shadow_quality = cfg.get_value("graphics", "shadow_quality", 2)
	adjustment_enabled = cfg.get_value("graphics", "adjustment", true)
	for bus_name in volumes.keys():
		volumes[bus_name] = clampf(float(cfg.get_value("audio", bus_name, volumes[bus_name])), 0.0, 1.0)

func _find_world_environment() -> WorldEnvironment:
	var main = get_node_or_null("/root/Main")
	if main:
		return main.get_node_or_null("WorldEnvironment")
	return null

func _find_sun() -> DirectionalLight3D:
	var main = get_node_or_null("/root/Main")
	if main:
		return main.get_node_or_null("DirectionalLight3D")
	return null
