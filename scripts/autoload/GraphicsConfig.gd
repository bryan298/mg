extends Node
## ═══════════════════════════════════════════════════════════
##  GraphicsConfig.gd — Configuración gráfica persistente
##  Autoload que guarda/carga preferencias de gráficos
##  y las aplica al WorldEnvironment en runtime.
## ═══════════════════════════════════════════════════════════

signal graphics_changed

const SAVE_PATH: String = "user://graphics_config.cfg"

# ── Valores por defecto (coinciden con Main.tscn) ──
var ssao_enabled: bool = true
var ssil_enabled: bool = true
var glow_enabled: bool = true
var volumetric_fog_enabled: bool = true
var shadow_quality: int = 2   # 0=Off, 1=Low, 2=High
var adjustment_enabled: bool = true

# ── Presets ──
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

	# SSAO
	env.ssao_enabled = ssao_enabled

	# SSIL
	env.ssil_enabled = ssil_enabled

	# Glow
	env.glow_enabled = glow_enabled

	# Niebla volumétrica
	env.volumetric_fog_enabled = volumetric_fog_enabled

	# Adjustments
	env.adjustment_enabled = adjustment_enabled

	# Sombras (afecta DirectionalLight3D)
	var sun: DirectionalLight3D = _find_sun()
	if sun:
		match shadow_quality:
			0: # Off
				sun.shadow_enabled = false
			1: # Low
				sun.shadow_enabled = true
				sun.shadow_blur = 0.5
				sun.directional_shadow_max_distance = 100.0
			2: # High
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
	return -1 # Personalizado


func save_config() -> void:
	"""Guardar configuración a disco."""
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "ssao", ssao_enabled)
	cfg.set_value("graphics", "ssil", ssil_enabled)
	cfg.set_value("graphics", "glow", glow_enabled)
	cfg.set_value("graphics", "volumetric_fog", volumetric_fog_enabled)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "adjustment", adjustment_enabled)
	cfg.save(SAVE_PATH)


func load_config() -> void:
	"""Cargar configuración desde disco (usa defaults si no existe)."""
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK: return  # Usar defaults
	ssao_enabled = cfg.get_value("graphics", "ssao", true)
	ssil_enabled = cfg.get_value("graphics", "ssil", true)
	glow_enabled = cfg.get_value("graphics", "glow", true)
	volumetric_fog_enabled = cfg.get_value("graphics", "volumetric_fog", true)
	shadow_quality = cfg.get_value("graphics", "shadow_quality", 2)
	adjustment_enabled = cfg.get_value("graphics", "adjustment", true)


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
