class_name CradlesView
extends Node3D
## Las cunas (paso 11.5·3; panel 2 de docs/referencias/fase11/vida_6_familias.jpg): en cada casa con un
## bebé, la cuna al costado de la puerta, con él adentro, meciéndose despacio. El bebé no se dibuja
## aparte (está en la cuna: Person.in_cradle). El modelo sale de tools/blender/salmar_cuna.py.

const MODEL := "res://assets/props/cuna.glb"
const SIDE: float = 1.4          ## a cuánto del eje de la puerta, de costado
const OUT: float = 0.2           ## y un poco hacia afuera
const ROCK: float = 0.07         ## cuánto se mece (rad)
const EVERY: float = 0.5         ## cada cuánto se revisa qué casas tienen bebé

var people: People = null
var sites: Sites = null
var terrain: TerrainData = null
var _nodes := {}                 ## casa → la cuna
var _t := 0.0
var _rock_t := 0.0

func setup(p_people: People, p_sites: Sites, t: TerrainData) -> void:
	people = p_people
	sites = p_sites
	terrain = t

func _process(delta: float) -> void:
	_rock_t += delta
	for h in _nodes: (_nodes[h] as Node3D).get_child(0).rotation.x = sin(_rock_t * 1.3 + float(h)) * ROCK
	_t += delta
	if _t < EVERY: return
	_t = 0.0
	refresh()

## Una cuna por casa con un bebé, y una en el campamento por cada bebé cuya familia quedó sin casa (fase 8 de Gemini).
func refresh() -> void:
	if people == null or sites == null: return
	var want := {}
	var homeless_babies := {}
	for p in people.all():
		if not p.in_cradle: continue
		if p.home >= 0 and Sites.is_home(sites.get_site(int(p.home))):
			want[p.home] = true
		else:
			var key := -maxi(int(p.id), 1)
			want[key] = true
			homeless_babies[key] = p
	for h in want:
		if _nodes.has(h):
			if homeless_babies.has(h):
				var bp: Person = homeless_babies[h]
				(_nodes[h] as Node3D).transform = Transform3D(Basis(), Vector3(bp.position.x, terrain.ground_height(bp.position.x, bp.position.z) if terrain else bp.position.y, bp.position.z))
			continue
		var holder := Node3D.new()   # el lugar; la cuna adentro se mece sobre su eje
		add_child(holder)
		if homeless_babies.has(h):
			var bp: Person = homeless_babies[h]
			holder.transform = Transform3D(Basis(), Vector3(bp.position.x, terrain.ground_height(bp.position.x, bp.position.z) if terrain else bp.position.y, bp.position.z))
		else:
			var s := sites.get_site(int(h))
			if not Sites.is_home(s):
				holder.queue_free()
				continue
			holder.transform = place(s)
		var n: Node3D = (load(MODEL) as PackedScene).instantiate() if ResourceLoader.exists(MODEL) else Node3D.new()
		holder.add_child(n)
		_nodes[h] = holder
	for h in _nodes.keys():
		if not want.has(h):
			(_nodes[h] as Node).queue_free()
			_nodes.erase(h)

## Dónde va la cuna de una casa (puro con el terreno): al costado de la puerta, de largo contra la
## pared del frente.
func place(s: Dictionary) -> Transform3D:
	var b := Basis(Vector3.UP, float(s.yaw))
	var door := Sites.door_of(s)
	var p := door + b * Vector3(SIDE, 0.0, -0.5 + OUT)
	return Transform3D(b, Vector3(p.x, terrain.ground_height(p.x, p.z) if terrain else p.y, p.z))

## Cuántas cunas se ven (para las sondas).
func count() -> int:
	return _nodes.size()
