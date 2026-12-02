class_name BuildingInstance
extends RefCounted

var type: String = ""
var position: Vector3 = Vector3.ZERO
var data: Dictionary = {}
var active: bool = true
var stored: Dictionary = {}
var workers: Array = []
var occupants: Array = []
var node: Node3D = null
var rotation_y: float = 0.0
var wall_hp: int = -1
var max_workers_override: int = -1
var housing_total: int = 0
var night_guard: bool = false
## Metros sobre pilotes (FloodDefense): 0 = a ras del suelo.
var stilts: float = 0.0
var work_center: Vector3 = Vector3.ZERO
var plot_data: Dictionary = {}
var resource_filter: Dictionary = {}  # {"stone": true, "iron_ore": false, ...}
var reserved_supply: Dictionary = {}   # Recursos reservados por crafters en camino

## Devuelve la cantidad efectiva disponible (stored - reservado por otros)
func get_available(res_type: String) -> int:
	return maxi(stored.get(res_type, 0) - reserved_supply.get(res_type, 0), 0)

static func from_dict(d: Dictionary) -> BuildingInstance:
	var b := BuildingInstance.new()
	b.type = d.get("type", "")
	b.position = d.get("position", Vector3.ZERO)
	b.data = d.get("data", {})
	b.active = d.get("active", true)
	b.stored = d.get("stored", {})
	b.workers = d.get("workers", [])
	b.occupants = d.get("occupants", [])
	b.node = d.get("node", null)
	b.rotation_y = d.get("rotation_y", 0.0)
	b.wall_hp = d.get("wall_hp", -1)
	b.max_workers_override = d.get("max_workers_override", -1)
	b.housing_total = d.get("housing_total", 0)
	b.night_guard = d.get("night_guard", false)
	b.work_center = d.get("work_center", Vector3.ZERO)
	b.resource_filter = d.get("resource_filter", {})
	return b

func to_dict() -> Dictionary:
	return {
		"type": type,
		"position": position,
		"data": data,
		"active": active,
		"stored": stored,
		"workers": workers,
		"occupants": occupants,
		"node": node,
		"rotation_y": rotation_y,
		"wall_hp": wall_hp,
		"max_workers_override": max_workers_override,
		"housing_total": housing_total,
		"night_guard": night_guard,
		"work_center": work_center,
		"resource_filter": resource_filter,
	}

func has(key: String) -> bool:
	match key:
		"type", "position", "data", "active", "stored", "workers", \
		"occupants", "node", "rotation_y", "housing_total", \
		"night_guard", "work_center", "resource_filter":
			return true
		"wall_hp":
			return wall_hp >= 0
		"max_workers_override":
			return max_workers_override >= 0
		_:
			return false

func is_empty() -> bool:
	return type == ""
