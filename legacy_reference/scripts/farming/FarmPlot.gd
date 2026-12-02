class_name FarmPlot
extends RefCounted

var grid_x: int = 0
var grid_z: int = 0
var world_pos: Vector3 = Vector3.ZERO
var local_pos: Vector3 = Vector3.ZERO
var state: int = 0
var crop_type: String = ""
var growth_day: int = 0
var moisture: int = 50
var fertility: int = 100
var days_ready: int = 0
var planted_season: int = -1
var planted_day: int = -1
var last_watered_day: int = -1
var last_crop_category: String = ""
var monoculture_count: int = 0
var drought_days: int = 0
var dirty: bool = true

func has(key: String) -> bool:
	match key:
		"grid_x", "grid_z", "world_pos", "local_pos", "state", "crop_type", \
		"growth_day", "moisture", "fertility", "days_ready", "planted_season", \
		"planted_day", "last_watered_day", "last_crop_category", "monoculture_count", \
		"drought_days", "dirty":
			return true
		_:
			return false

func is_empty() -> bool:
	return false
