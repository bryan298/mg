class_name VeinsView
extends Node3D
## Las vetas de hierro a la vista (7-dic; Deposits; referencia docs/referencias/hierro/mina_1.jpg, panel "Iron vein"; el
## modelo, tools/blender/salmar_mina_hierro.py): las rocas con herrumbre donde va la mina. Cuando se agota, la herrumbre
## y las piedras rojizas se esconden y queda la roca gris (panel "Exhausted vein"). Solo se ven: lo que queda es de
## Sites.deposits.

const MODEL := "res://assets/buildings/salmar/veta_hierro.glb"
const RADIUS: float = 1.9        ## lo que ocupa la veta: no se construye ni se camina encima (Main: obstáculos)
const CHECK_EVERY: float = 1.0   ## s: cada cuánto mira si alguna se agotó

var sites: Sites = null
var terrain: TerrainData = null
var _nodes := {}                 ## índice del yacimiento → {node, agotada}
var _t := 0.0

func setup(p_sites: Sites, p_terrain: TerrainData) -> void:
	sites = p_sites
	terrain = p_terrain
	_build()

## Las de hierro, como obstáculos ([pos, radio, nombre], como las ruinas y el campamento).
static func obstacles(deposits: Deposits) -> Array:
	return deposits.list.filter(func(d): return String(d.tipo) == "hierro").map(func(d): return [d.pos, RADIUS, "la veta de hierro"])

func _build() -> void:
	for c in get_children(): c.queue_free()
	_nodes.clear()
	if sites == null or not ResourceLoader.exists(MODEL): return
	var scene := load(MODEL) as PackedScene
	for i in sites.deposits.list.size():
		var d: Dictionary = sites.deposits.list[i]
		if String(d.tipo) != "hierro": continue
		var n: Node3D = scene.instantiate()
		add_child(n)
		var p: Vector3 = d.pos
		if terrain: p.y = terrain.ground_height(p.x, p.z)
		n.global_transform = Transform3D(Basis(Vector3.UP, fposmod(p.x * 0.37 + p.z * 0.61, TAU)), p)   # un giro que sale del lugar: igual en cada carga
		_nodes[i] = {"node": n, "agotada": false}
		_show(i)

func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_EVERY or sites == null: return
	_t = 0.0
	if _nodes.size() != sites.deposits.list.filter(func(d): return String(d.tipo) == "hierro").size():   # se cargó una partida
		_build()
		return
	for i in _nodes: _show(i)

## La herrumbre, solo si a la veta le queda algo.
func _show(i: int) -> void:
	if i >= sites.deposits.list.size(): return
	var empty: bool = int(sites.deposits.list[i].queda) <= 0
	var e: Dictionary = _nodes[i]
	if bool(e.agotada) == empty and e.has("visto"): return
	e["agotada"] = empty
	e["visto"] = true
	for k in ["Herrumbre", "Piedras_herrumbre"]:
		var n: Node3D = (e.node as Node3D).find_child(k, true, false)
		if n: n.visible = not empty
