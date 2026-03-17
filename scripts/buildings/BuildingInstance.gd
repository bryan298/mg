class_name BuildingInstance
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  BuildingInstance.gd — Instancia tipada de un edificio
##  Reemplaza Dictionary sin tipo para type safety
## ═══════════════════════════════════════════════════════════

## Tipo del edificio (camp, house, storehouse, etc.)
var type: String = ""
## Posición en el mundo
var position: Vector3 = Vector3.ZERO
## Datos estáticos del tipo (de BuildingData3D)
var data: Dictionary = {}
## Si el edificio está activo
var active: bool = true
## Recursos almacenados {"wood": 0, "stone": 0, ...}
var stored: Dictionary = {}
## Lista de trabajadores asignados
var workers: Array = []
## Lista de ocupantes (habitantes)
var occupants: Array = []
## Inventario local del edificio {"water": 0, "wood": 0, "food": 0, "reserved_food": 0}
var pantry: Dictionary = {}
## Nodo visual en la escena
var node: Node3D = null
## Rotación Y del edificio
var rotation_y: float = 0.0
## HP de muros (empalizadas, -1 = no aplica)
var wall_hp: int = -1
## Override de máximo de trabajadores (-1 = usar default de data)
var max_workers_override: int = -1
## Total de viviendas (incluye bonus de parcela)
var housing_total: int = 0
## Si tiene guardia nocturna (torre vigía)
var night_guard: bool = false
## Centro de trabajo (para edificios con radio de trabajo)
var work_center: Vector3 = Vector3.ZERO
## Datos de la parcela (esquinas de la cerca, etc.) — vacío si no es parcela
var plot_data: Dictionary = {}


## Crear desde un Dictionary legado (para deserialización y migración)
static func from_dict(d: Dictionary) -> BuildingInstance:
	var b := BuildingInstance.new()
	b.type = d.get("type", "")
	b.position = d.get("position", Vector3.ZERO)
	b.data = d.get("data", {})
	b.active = d.get("active", true)
	b.stored = d.get("stored", {})
	b.workers = d.get("workers", [])
	b.occupants = d.get("occupants", [])
	b.pantry = d.get("pantry", {})
	b.node = d.get("node", null)
	b.rotation_y = d.get("rotation_y", 0.0)
	b.wall_hp = d.get("wall_hp", -1)
	b.max_workers_override = d.get("max_workers_override", -1)
	b.housing_total = d.get("housing_total", 0)
	b.night_guard = d.get("night_guard", false)
	b.work_center = d.get("work_center", Vector3.ZERO)
	return b


## Exportar a Dictionary (para serialización)
func to_dict() -> Dictionary:
	return {
		"type": type,
		"position": position,
		"data": data,
		"active": active,
		"stored": stored,
		"workers": workers,
		"occupants": occupants,
		"pantry": pantry,
		"node": node,
		"rotation_y": rotation_y,
		"wall_hp": wall_hp,
		"max_workers_override": max_workers_override,
		"housing_total": housing_total,
		"night_guard": night_guard,
		"work_center": work_center,
	}


## Compatibilidad con código que usa .has("key")
func has(key: String) -> bool:
	match key:
		"type", "position", "data", "active", "stored", "workers", \
		"occupants", "pantry", "node", "rotation_y", "housing_total", \
		"night_guard", "work_center":
			return true
		"wall_hp":
			return wall_hp >= 0
		"max_workers_override":
			return max_workers_override >= 0
		_:
			return false


## Compatibilidad con código que verifica .is_empty()
func is_empty() -> bool:
	return type == ""
