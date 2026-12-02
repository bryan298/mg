class_name NavalRoutes
extends RefCounted
## Rutas por agua para los barcos: A* sobre una grilla gruesa del mar y después un
## alisado por línea de vista. Antes los barcos iban en línea recta al destino y
## cruzaban por encima de la tierra.
##
## La grilla se arma una vez con una función is_water(x, z) -> bool (en el juego,
## la altura del terreno bajo el nivel del mar con algo de calado), así que se puede
## probar con un mar de mentira.

var cell: float = 16.0
var size: int = 0                 ## celdas por lado
var _water := PackedByteArray()   ## 1 = navegable
var _is_water: Callable

func build(world_extent: float, is_water: Callable, cell_size: float = 16.0) -> void:
	cell = cell_size
	_is_water = is_water
	size = int(ceil(world_extent / cell))
	_water.resize(size * size)
	for gz in size:
		for gx in size:
			var c := center_of(gx, gz)
			_water[gz * size + gx] = 1 if is_water.call(c.x, c.y) else 0
	_keep_open_sea()

## Solo el mar abierto es navegable: el agua conectada al borde del mapa. Los lagos de
## la isla pueden tener el fondo bajo el nivel del mar; sin esto la "costa más cercana"
## al centro de una isla era un lago tierra adentro y el barco aparecía ahí.
func _keep_open_sea() -> void:
	var seen := PackedByteArray()
	seen.resize(size * size)
	var stack: Array[int] = []
	for i in size:
		for idx in [i, (size - 1) * size + i, i * size, i * size + size - 1]:
			if _water[idx] == 1 and seen[idx] == 0:
				seen[idx] = 1
				stack.append(idx)
	while not stack.is_empty():
		var idx: int = stack.pop_back()
		var x := idx % size
		var z := idx / size
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var nz: int = z + d.y
			if nx < 0 or nz < 0 or nx >= size or nz >= size: continue
			var n := nz * size + nx
			if _water[n] == 1 and seen[n] == 0:
				seen[n] = 1
				stack.append(n)
	for k in _water.size():
		if seen[k] == 0:
			_water[k] = 0

func center_of(gx: int, gz: int) -> Vector2:
	return Vector2((float(gx) + 0.5) * cell, (float(gz) + 0.5) * cell)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(p.x / cell), 0, size - 1), clampi(int(p.z / cell), 0, size - 1))

func is_water_cell(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= size or c.y >= size: return false
	return _water[c.y * size + c.x] == 1

## La celda de agua más cercana (búsqueda en anillos): para un destino en tierra
## (el centro de una isla) el barco va a la costa más próxima.
func nearest_water(c: Vector2i, max_ring: int = 40) -> Vector2i:
	if is_water_cell(c): return c
	for r in range(1, max_ring + 1):
		var best := Vector2i(-1, -1)
		var best_d := 1e9
		for dx in range(-r, r + 1):
			for dz in [-r, r]:
				for cc in [Vector2i(c.x + dx, c.y + dz), Vector2i(c.x + dz, c.y + dx)]:
					if is_water_cell(cc):
						var d := Vector2(cc - c).length_squared()
						if d < best_d:
							best_d = d; best = cc
		if best.x >= 0: return best
	return Vector2i(-1, -1)

## Ruta de from a to (mundo). Devuelve puntos intermedios en el mundo, el último es el
## destino (ajustado al agua). Vacío si no hay ruta.
func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if size == 0: return out
	var a := nearest_water(cell_of(from))
	var b := nearest_water(cell_of(to))
	if a.x < 0 or b.x < 0: return out
	var cells := _astar(a, b)
	if cells.is_empty(): return out
	# Alisado: de cada punto se salta al más lejano que se ve por agua.
	var pts: Array[Vector2] = []
	for c in cells: pts.append(center_of(c.x, c.y))
	var i := 0
	var smooth: Array[Vector2] = [pts[0]]
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not line_of_water(pts[i], pts[j]):
			j -= 1
		smooth.append(pts[j])
		i = j
	for k in range(1, smooth.size()):
		out.append(Vector3(smooth[k].x, 0.0, smooth[k].y))
	if out.is_empty():
		out.append(Vector3(pts[-1].x, 0.0, pts[-1].y))
	return out

func line_of_water(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var steps := int(ceil(d / (cell * 0.35)))
	for s in range(1, steps):
		var p := a.lerp(b, float(s) / float(steps))
		if not is_water_cell(Vector2i(int(p.x / cell), int(p.y / cell))):
			return false
	return true

func _astar(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	if a == b:
		res.append(a); return res
	var open: Array[Vector2i] = [a]
	var g := {a: 0.0}
	var came := {}
	var closed := {}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var guard := 0
	while not open.is_empty() and guard < size * size * 2:
		guard += 1
		# El de menor f (la lista abierta es chica: búsqueda lineal alcanza)
		var bi := 0
		var bf := 1e18
		for k in open.size():
			var c: Vector2i = open[k]
			var f: float = g[c] + Vector2(b - c).length()
			if f < bf:
				bf = f; bi = k
		var cur: Vector2i = open[bi]
		open.remove_at(bi)
		if cur == b:
			var c2 := cur
			res.append(c2)
			while came.has(c2):
				c2 = came[c2]
				res.push_front(c2)
			return res
		closed[cur] = true
		for d in dirs:
			var n: Vector2i = cur + d
			if closed.has(n) or not is_water_cell(n): continue
			# Sin cortar esquinas de tierra en diagonal
			if d.x != 0 and d.y != 0 and (not is_water_cell(Vector2i(cur.x + d.x, cur.y)) or not is_water_cell(Vector2i(cur.x, cur.y + d.y))):
				continue
			var ng: float = g[cur] + (1.4142 if d.x != 0 and d.y != 0 else 1.0)
			if not g.has(n) or ng < g[n]:
				g[n] = ng
				came[n] = cur
				if not open.has(n): open.append(n)
	return res
