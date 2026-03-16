class_name FarmInstance
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  FarmInstance.gd — Instancia de granja tipada
##  Reemplaza Dictionary sin tipo para type safety
## ═══════════════════════════════════════════════════════════

## Referencia al edificio (BuildingInstance o {} vacío)
var building_ref = {}
## Posición del centro del campo
var position: Vector3 = Vector3.ZERO
## Dimensiones del grid
var size_x: int = 4
var size_z: int = 4
## Separación entre parcelas
var spacing: float = 1.2
## Lista de parcelas (FarmPlot[])
var plots: Array = []
## Nodo visual en la escena
var node: Node3D = null
## Cultivo elegido por el jugador
var selected_crop: String = ""
## Si el granjero siembra automáticamente
var auto_plant: bool = false
## Última categoría cosechada (para rotación)
var last_rotation_category: String = ""
## Índice de esta granja en el array global
var farm_idx: int = 0


## Compatibilidad con .has("key")
func has(key: String) -> bool:
	match key:
		"building_ref", "position", "size_x", "size_z", "spacing", "plots", \
		"node", "selected_crop", "auto_plant", "last_rotation_category", "farm_idx":
			return true
		_:
			return false


## Object.get("key") ya funciona nativamente para todas las propiedades


## Compatibilidad con .is_empty()
func is_empty() -> bool:
	return plots.is_empty()
