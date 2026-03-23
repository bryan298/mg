class_name ConstructionSite
extends RefCounted

var type: String = ""
var position: Vector3 = Vector3.ZERO
var data: Dictionary = {}
var construction_state: String = "delivering"
var resources_needed: Dictionary = {}
var resources_delivered: Dictionary = {}
var resources_reserved: Dictionary = {}
var build_progress: float = 0.0
var builders: Array = []
var haulers: Array = []
var max_builders: int = 3
var node: Node3D = null
var rotation_y: float = 0.0
var is_plot: bool = false
var plot_data: Dictionary = {}
var housing_total: int = 0

static func from_dict(d: Dictionary) -> ConstructionSite:
	var s := ConstructionSite.new()
	s.type = d.get("type", "")
	s.position = d.get("position", Vector3.ZERO)
	s.data = d.get("data", {})
	s.construction_state = d.get("construction_state", "delivering")
	s.resources_needed = d.get("resources_needed", {})
	s.resources_delivered = d.get("resources_delivered", {})
	s.resources_reserved = d.get("resources_reserved", {})
	s.build_progress = d.get("build_progress", 0.0)
	s.builders = d.get("builders", [])
	s.haulers = d.get("haulers", [])
	s.max_builders = d.get("max_builders", 3)
	s.node = d.get("node", null)
	s.rotation_y = d.get("rotation_y", 0.0)
	s.is_plot = d.get("is_plot", false)
	s.plot_data = d.get("plot_data", {})
	s.housing_total = d.get("housing_total", 0)
	return s

func to_dict() -> Dictionary:
	return {
		"type": type,
		"position": position,
		"data": data,
		"construction_state": construction_state,
		"resources_needed": resources_needed,
		"resources_delivered": resources_delivered,
		"resources_reserved": resources_reserved,
		"build_progress": build_progress,
		"builders": builders,
		"haulers": haulers,
		"max_builders": max_builders,
		"node": node,
		"rotation_y": rotation_y,
		"is_plot": is_plot,
		"plot_data": plot_data,
		"housing_total": housing_total,
	}

func has(key: String) -> bool:
	match key:
		"type", "position", "data", "construction_state", "resources_needed", \
		"resources_delivered", "resources_reserved", "build_progress", "builders", \
		"haulers", "max_builders", "node", "rotation_y", "is_plot", "plot_data", \
		"housing_total":
			return true
		_:
			return false

func is_empty() -> bool:
	return type == ""
