class_name BodiesView
extends Node3D
## Los cuerpos sin enterrar (paso 11.5·4a; panel 4 de docs/referencias/fase11/vida_7_cementerio.jpg):
## donde murió cada uno, envuelto en su mortaja (tools/blender/salmar_mortaja.py), del tamaño de su edad.

const MODEL := "res://assets/props/mortaja.glb"

var deaths: Deaths = null
var terrain: TerrainData = null
var _bodies := {}                 ## muerto → nodo

func setup(p_deaths: Deaths, t: TerrainData) -> void:
	deaths = p_deaths
	terrain = t
	deaths.changed.connect(refresh)
	refresh()

func refresh() -> void:
	var want := {}
	for d in deaths.unburied():
		if not Deaths.carried(d): want[int(d.id)] = d   # al hombro de un peón (11.5·4c): lo dibuja PeopleView
	for id in _bodies.keys():
		if not want.has(id):
			(_bodies[id] as Node).queue_free()
			_bodies.erase(id)
	for id in want:
		var d: Dictionary = want[id]
		var n: Node3D = _bodies.get(id)
		if n == null:
			n = (load(MODEL) as PackedScene).instantiate() if ResourceLoader.exists(MODEL) else Node3D.new()
			add_child(n)
		var p: Vector3 = d.pos   # también al que ya estaba: lo pueden haber dejado en otro lugar (11.5·4c)
		var y: float = terrain.ground_height(p.x, p.z) if terrain else p.y
		var k := Deaths.body_scale(d)
		n.transform = Transform3D(Basis(Vector3.UP, float(d.giro)).scaled(Vector3(k, k, k)), Vector3(p.x, y, p.z))
		n.name = "Cuerpo_%d" % id
		_bodies[id] = n

## El nodo del cuerpo de alguien (para la sonda): null si no hay.
func body_of(id: int) -> Node3D:
	return _bodies.get(id)
