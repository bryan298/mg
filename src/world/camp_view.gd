class_name CampView
extends Node3D
## Dibuja el campamento del arranque (CampPlanner): las carpas, el pozo viejo y las pilas de
## lo que se salvó del naufragio (tools/blender/salmar_campamento.py). Las pilas se achican a
## medida que se comen (Stocks.changed) y desaparecen vacías, como en Manor Lords. No decide
## nada: lee el plano y las raciones.

const MODELS := "res://assets/buildings/salmar/%s.glb"
const MIN_HEIGHT: float = 0.35     ## casi vacía, la pila queda a este alto

var stocks: Stocks = null
var _piles: Array = []             ## pila → {node, xf}

func build(camp: Dictionary, p_stocks: Stocks) -> void:
	for c in get_children(): c.queue_free()
	_piles.clear()
	for i in camp.carpas.size():
		_place("carpa", "Carpa_%d" % i, camp.carpas[i].xf)
	if not camp.pozo.is_empty(): _place("pozo", "PozoViejo", camp.pozo.xf)
	for i in camp.pilas.size():
		var pl: Dictionary = camp.pilas[i]
		_piles.append({"node": _place("pila_" + String(pl.tipo), "Pila_" + String(pl.tipo), pl.xf), "xf": pl.xf})
	stocks = p_stocks
	if stocks:
		stocks.changed.connect(_refresh)
		for i in _piles.size(): _refresh(i)

## Cuánto se ve de una pila (puro): el alto según lo que queda; vacía, nada.
static func pile_scale(n: int, full: int) -> float:
	if n <= 0 or full <= 0: return 0.0
	return lerpf(MIN_HEIGHT, 1.0, clampf(float(n) / float(full), 0.0, 1.0))

func _refresh(i: int) -> void:
	if i < 0 or i >= _piles.size() or stocks == null or i >= stocks.piles.size(): return
	var node: Node3D = _piles[i].node
	if node == null: return
	var s := pile_scale(int(stocks.piles[i].n), int(stocks.piles[i].lleno))
	node.visible = s > 0.0
	var xf: Transform3D = _piles[i].xf
	node.transform = Transform3D(xf.basis * Basis.from_scale(Vector3(lerpf(0.85, 1.0, s), maxf(s, 0.01), lerpf(0.85, 1.0, s))), xf.origin)

## Dibuja una pila que se agregó después (la de un depósito terminado).
func add_pile(i: int, kind: String, xf: Transform3D) -> void:
	while _piles.size() < i: _piles.append({"node": null, "xf": Transform3D()})
	_piles.append({"node": _place("pila_" + kind, "Pila_%s_%d" % [kind, i], xf), "xf": xf})
	_refresh(i)

func _place(model: String, node_name: String, xf: Transform3D) -> Node3D:
	var path := MODELS % model
	if not ResourceLoader.exists(path):
		push_warning("Campamento: falta el modelo %s" % path)
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.name = node_name
	n.transform = xf
	add_child(n)
	return n
