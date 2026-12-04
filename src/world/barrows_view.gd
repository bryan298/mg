class_name BarrowsView
extends Node3D
## Las carretillas estacionadas (paso 10·2; panel 4 de docs/referencias/fase10/logistica_2_carretilla.jpg):
## apoyadas contra la pared del depósito y del granero terminados, las que no están en la mano de
## nadie. La que se empuja la dibuja PeopleView.

var sites: Sites = null
var terrain: TerrainData = null
var _parked := {}        ## obra → [Node3D, …] (una por lugar)
var _dirty := true

func setup(p_sites: Sites, t: TerrainData) -> void:
	sites = p_sites
	terrain = t
	sites.changed.connect(func(_id: int): _dirty = true)
	sites.removed.connect(func(_id: int): _dirty = true)
	sites.barrows.changed.connect(func(_id: int): _dirty = true)

func _process(_delta: float) -> void:
	if _dirty and sites: refresh()

## Una por lugar libre: las primeras `capacidad − en la mano` se ven.
func refresh() -> void:
	_dirty = false
	var alive := {}
	for s in sites.sites:
		var cap := Barrows.capacity_of(s)
		if cap <= 0: continue
		var id := int(s.id)
		alive[id] = true
		if not _parked.has(id):
			var nodes: Array = []
			for i in cap:
				var n := BarrowLook.make(self)
				var slot := Barrows.slot_of(s, i)
				n.transform = BarrowLook.parked(slot, terrain.ground_height(slot.origin.x, slot.origin.z) if terrain else slot.origin.y)
				nodes.append(n)
			_parked[id] = nodes
		var showing := cap - sites.barrows.held(id)
		for i in _parked[id].size(): (_parked[id][i] as Node3D).visible = i < showing
	for id in _parked.keys():
		if not alive.has(id):
			for n in _parked[id]: (n as Node).queue_free()
			_parked.erase(id)

## Cuántas se ven estacionadas en un edificio (para las sondas).
func parked_count(id: int) -> int:
	var n := 0
	for node in _parked.get(id, []):
		if (node as Node3D).visible: n += 1
	return n
