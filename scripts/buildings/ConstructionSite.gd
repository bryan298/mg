class_name ConstructionSite
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  ConstructionSite.gd — Sitio de construcción tipado
##  Reemplaza Dictionary sin tipo para type safety
##  Compatible con acceso obj["key"] (GDScript Object._get)
## ═══════════════════════════════════════════════════════════

## Tipo del edificio en construcción
var type: String = ""
## Posición en el mundo
var position: Vector3 = Vector3.ZERO
## Datos estáticos del tipo (de BuildingData3D)
var data: Dictionary = {}
## Estado actual: "delivering" o "building"
var construction_state: String = "delivering"
## Recursos necesarios {"wood": 10, "stone": 5, ...}
var resources_needed: Dictionary = {}
## Recursos entregados {"wood": 3, "stone": 0, ...}
var resources_delivered: Dictionary = {}
## Recursos reservados (en camino) {"wood": 1, "stone": 0, ...}
var resources_reserved: Dictionary = {}
## Progreso de construcción 0.0 - 1.0
var build_progress: float = 0.0
## Lista de constructores asignados
var builders: Array = []
## Lista de transportistas asignados
var haulers: Array = []
## Máximo de constructores simultáneos
var max_builders: int = 3
## Nodo visual en la escena
var node: Node3D = null
## Rotación Y del edificio
var rotation_y: float = 0.0
## Si es parcela de casa (plot system)
var is_plot: bool = false
## Datos de la parcela (cercas, etc.)
var plot_data: Dictionary = {}
## Total de viviendas (con bonus de parcela)
var housing_total: int = 0


## Crear desde un Dictionary legado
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


## Exportar a Dictionary (para serialización)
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


## Compatibilidad con .has("key")
func has(key: String) -> bool:
	match key:
		"type", "position", "data", "construction_state", "resources_needed", \
		"resources_delivered", "resources_reserved", "build_progress", "builders", \
		"haulers", "max_builders", "node", "rotation_y", "is_plot", "plot_data", \
		"housing_total":
			return true
		_:
			return false


## Object.get("key") ya funciona nativamente para todas las propiedades


## Compatibilidad con .is_empty()
func is_empty() -> bool:
	return type == ""
