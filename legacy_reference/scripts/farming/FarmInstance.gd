class_name FarmInstance
extends RefCounted

var building_ref = {}
var position: Vector3 = Vector3.ZERO
var size_x: int = 4
var size_z: int = 4
var spacing: float = 1.2
var plots: Array = []
var node: Node3D = null
var selected_crop: String = ""
## El cultivo lo eligió el juego (CropDatabase.default_crop), no el jugador: si se
## acaban sus semillas o no es su estación, el granjero pasa a otro.
var crop_auto: bool = false
var auto_plant: bool = false
var last_rotation_category: String = ""
var farm_idx: int = 0

func has(key: String) -> bool:
	match key:
		"building_ref", "position", "size_x", "size_z", "spacing", "plots", \
		"node", "selected_crop", "crop_auto", "auto_plant", "last_rotation_category", "farm_idx":
			return true
		_:
			return false

func is_empty() -> bool:
	return plots.is_empty()
