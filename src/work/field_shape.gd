class_name FieldShape
extends RefCounted
## La forma de un campo de cuatro puntos, como en Manor Lords (puro; docs/SIEMBRA.md, sección 8): el
## jugador marca cuatro esquinas y el campo puede ser cualquier cuadrilátero convexo. Los dos primeros
## puntos son el frente: los surcos corren paralelos a él y el trabajo avanza fila por fila desde ahí.
##
## Adentro sigue la grilla de celdas de 4 m (PeopleBalance.CELL_M), alineada al frente y con origen en
## el primer punto: una celda es del campo si su centro cae adentro (así la cuenta de celdas sigue al
## área). Lo que queda de la figura en celdas que no son del campo (las puntas del borde) se dibuja
## con la celda vecina que sí es ("dueña"): el borde se ve liso, sin escalones, y lo que se trabaja es
## lo que se ve.
##
## Todo en el plano (x, z) del mundo; las coordenadas locales van con la x a lo largo del frente.

const MIN_WIDTH_M: float = 8.0     ## lo más angosto (dos celdas): una tira más fina no se trabaja
const MAX_LEN_M: float = 64.0      ## el lado más largo: más, y no llegan a cosecharlo a tiempo
const MIN_ANGLE_DEG: float = 30.0  ## la esquina más aguda
const EPS: float = 0.0001

## Los cuatro puntos en el orden del campo (puro): el frente es p0 → p1 y el resto queda a su
## izquierda local (+z); si quedó del otro lado, se da vuelta el recorrido (el frente es el mismo).
static func canonical(pts: Array) -> Array:
	if pts.size() != 4: return pts.duplicate()
	var p0: Vector3 = pts[0]
	var p1: Vector3 = pts[1]
	var inv := Basis(Vector3.UP, yaw_of(p0, p1)).inverse()
	var z2 := (inv * (Vector3(pts[2]) - p0)).z
	var z3 := (inv * (Vector3(pts[3]) - p0)).z
	if z2 + z3 >= 0.0: return pts.duplicate()
	return [pts[1], pts[0], pts[3], pts[2]]

## El giro de un frente de `a` a `b` (puro): Basis(Vector3.UP, giro) lleva la x local a lo largo de él.
static func yaw_of(a: Vector3, b: Vector3) -> float:
	var d := b - a
	return atan2(-d.z, d.x)

## Los puntos en el plano local del campo (puro): origen en p0, x a lo largo del frente.
static func local_poly(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.size() < 2: return out
	var inv := Basis(Vector3.UP, yaw_of(pts[0], pts[1])).inverse()
	for p in pts:
		var l := inv * (Vector3(p) - Vector3(pts[0]))
		out.append(Vector2(l.x, l.z))
	return out

## El área con signo (puro): positiva si el recorrido gira como el del campo.
static func signed_area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5

static func area(poly: PackedVector2Array) -> float:
	return absf(signed_area(poly))

## ¿Está `p` adentro de un polígono convexo? (puro; el borde cuenta)
static func contains(poly: PackedVector2Array, p: Vector2) -> bool:
	if poly.size() < 3: return false
	var s := signf(signed_area(poly))
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		if (b - a).cross(p - a) * s < -EPS: return false
	return true

## Lo que queda de `subject` adentro de `clip` (puro; Sutherland–Hodgman, `clip` convexo).
static func clip(subject: PackedVector2Array, clip_poly: PackedVector2Array) -> PackedVector2Array:
	var out := subject
	var s := signf(signed_area(clip_poly))
	if s == 0.0: return PackedVector2Array()
	for i in clip_poly.size():
		if out.is_empty(): break
		var a: Vector2 = clip_poly[i]
		var b: Vector2 = clip_poly[(i + 1) % clip_poly.size()]
		var inp := out
		out = PackedVector2Array()
		for k in inp.size():
			var cur: Vector2 = inp[k]
			var prev: Vector2 = inp[(k + inp.size() - 1) % inp.size()]
			var cur_in := (b - a).cross(cur - a) * s >= -EPS
			var prev_in := (b - a).cross(prev - a) * s >= -EPS
			if cur_in:
				if not prev_in: out.append(_cut(prev, cur, a, b))
				out.append(cur)
			elif prev_in:
				out.append(_cut(prev, cur, a, b))
	return out

static func _cut(p: Vector2, q: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var d := q - p
	var e := b - a
	var den := d.cross(e)
	if absf(den) < 1e-9: return q
	var t := (a - p).cross(e) / den
	return p + d * t

## ¿Por qué no sirve esa figura? (puro) "" si sirve. Lo que no depende del lugar: que los lados no se
## crucen, que no tenga una esquina hacia adentro, ni una muy aguda, ni que sea muy angosta o muy larga.
static func why_bad(pts: Array) -> String:
	if pts.size() != 4: return "faltan esquinas"
	var poly := local_poly(pts)
	for i in 4:
		if (poly[(i + 1) % 4] - poly[i]).length() < MIN_WIDTH_M * 0.5: return "dos esquinas muy juntas"
	if _crosses(poly): return "los lados se cruzan"
	var s := signf(signed_area(poly))
	for i in 4:   # primero la que va hacia adentro (es lo que el jugador tiene que corregir)
		if (poly[i] - poly[(i + 3) % 4]).cross(poly[(i + 1) % 4] - poly[i]) * s <= 0.0: return "una esquina queda hacia adentro"
	for i in 4:
		var ang := rad_to_deg((poly[(i + 3) % 4] - poly[i]).angle_to(poly[(i + 1) % 4] - poly[i]))
		if absf(ang) < MIN_ANGLE_DEG: return "una esquina muy aguda"
	for i in 4:
		if (poly[(i + 1) % 4] - poly[i]).length() > MAX_LEN_M: return "un lado muy largo: no llegarían a cosecharlo a tiempo"
	if min_width(poly) < MIN_WIDTH_M: return "muy angosto: por lo menos %d m de ancho" % int(MIN_WIDTH_M)
	return ""

## ¿Se puede cargar esa figura? (puro) Más suelto que why_bad: cuatro puntos, sin lados que se crucen,
## convexa y con área. Un campo guardado justo en un tope (8 m, 30°, 64 m) no se pierde al cargar
## por el redondeo, ni si algún día se endurece un tope (el revisor).
static func loadable(pts: Array) -> bool:
	if pts.size() != 4: return false
	for p in pts:
		if not (p is Vector3) or not Vector3(p).is_finite(): return false
	var poly := local_poly(pts)
	if area(poly) < 1.0 or _crosses(poly): return false
	var s := signf(signed_area(poly))
	for i in 4:
		if (poly[i] - poly[(i + 3) % 4]).cross(poly[(i + 1) % 4] - poly[i]) * s <= 0.0: return false
	return true

static func _crosses(poly: PackedVector2Array) -> bool:
	return _segments_cross(poly[0], poly[1], poly[2], poly[3]) or _segments_cross(poly[1], poly[2], poly[3], poly[0])

static func _segments_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var d1 := (b - a).cross(c - a)
	var d2 := (b - a).cross(d - a)
	var d3 := (d - c).cross(a - c)
	var d4 := (d - c).cross(b - c)
	return d1 * d2 < 0.0 and d3 * d4 < 0.0

## El ancho de una figura convexa (puro): lo más angosto entre dos rectas paralelas que la encierran.
static func min_width(poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var e: Vector2 = (poly[(i + 1) % poly.size()] - a).normalized()
		var far := 0.0
		for q in poly: far = maxf(far, absf(e.cross(q - a)))
		best = minf(best, far)
	return best

## Las celdas de la figura (puro), con su grilla alineada al frente y origen en p0:
## - "cells": las del campo (su centro adentro), en el orden del trabajo: fila por fila desde el
##   frente (j), y en cada fila a lo largo de él (i);
## - "draw": [celda, dueña] de cada celda que toca la figura: la dueña es la posición en "cells" de
##   la celda que la dibuja (ella misma, o la vecina del campo más cerca para las puntas del borde);
## - "box": Rect2i de las celdas que toca (para la grilla de alturas);
## - "partial": celda → lo que queda de ella adentro, solo las que el borde corta (las demás, enteras);
## - "owner": celda → su dueña (lo mismo que "draw", para buscar rápido).
static func cells_of(poly: PackedVector2Array) -> Dictionary:
	var cm := PeopleBalance.CELL_M
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var i0 := int(floor(lo.x / cm + EPS))
	var j0 := int(floor(lo.y / cm + EPS))
	var i1 := int(ceil(hi.x / cm - EPS)) - 1
	var j1 := int(ceil(hi.y / cm - EPS)) - 1
	var cells: Array = []
	var index := {}
	var touched: Array = []
	var partial := {}
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var cell := Vector2i(i, j)
			var piece := clip(cell_poly(cell), poly)
			var a := area(piece) if piece.size() >= 3 else 0.0
			if a < 1e-4: continue
			touched.append(cell)
			if a < cm * cm - 0.001: partial[cell] = piece
			if contains(poly, Vector2((i + 0.5) * cm, (j + 0.5) * cm)):
				index[cell] = cells.size()
				cells.append(cell)
	var draw: Array = []
	for cell in touched:
		if index.has(cell):
			draw.append([cell, int(index[cell])])
			continue
		var owner := -1
		var best := INF
		for r in [1, 2, 3]:   # la vecina del campo más cerca (primero las de al lado, después más lejos)
			for dj in range(-r, r + 1):
				for di in range(-r, r + 1):
					var n := Vector2i(cell.x + di, cell.y + dj)
					if not index.has(n): continue
					var d := Vector2(di, dj).length()
					if d < best:
						best = d
						owner = int(index[n])
			if owner >= 0: break
		if owner >= 0: draw.append([cell, owner])
	var owner_of := {}
	for e in draw: owner_of[e[0]] = e[1]
	return {"cells": cells, "draw": draw, "box": Rect2i(i0, j0, i1 - i0 + 1, j1 - j0 + 1), "partial": partial, "owner": owner_of}

## El cuadrado de una celda en el plano local (puro).
static func cell_poly(cell: Vector2i) -> PackedVector2Array:
	var cm := PeopleBalance.CELL_M
	var x0 := cell.x * cm
	var z0 := cell.y * cm
	return PackedVector2Array([Vector2(x0, z0), Vector2(x0 + cm, z0), Vector2(x0 + cm, z0 + cm), Vector2(x0, z0 + cm)])

## ¿Se pisan dos figuras convexas? (puro; ejes separadores en el plano del mundo)
static func overlap(a: Array, b: Array) -> bool:
	for poly in [a, b]:
		for i in poly.size():
			var p0: Vector3 = poly[i]
			var p1: Vector3 = poly[(i + 1) % poly.size()]
			var n := Vector2(-(p1.z - p0.z), p1.x - p0.x)
			var amin := INF
			var amax := -INF
			for q in a:
				var d := n.dot(Vector2(q.x, q.z))
				amin = minf(amin, d)
				amax = maxf(amax, d)
			var bmin := INF
			var bmax := -INF
			for q in b:
				var d := n.dot(Vector2(q.x, q.z))
				bmin = minf(bmin, d)
				bmax = maxf(bmax, d)
			if amax <= bmin + 0.05 or bmax <= amin + 0.05: return false   # pegados borde con borde no se pisan
	return true

## La distancia de `p` a la figura en el plano del mundo (puro): 0 si está adentro.
static func distance_to(pts: Array, p: Vector3) -> float:
	var poly := PackedVector2Array()
	for q in pts: poly.append(Vector2(q.x, q.z))
	var pp := Vector2(p.x, p.z)
	if contains(poly, pp): return 0.0
	var best := INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var t := clampf((pp - a).dot(b - a) / maxf((b - a).length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, pp.distance_to(a + (b - a) * t))
	return best

## Las cuatro esquinas de un rectángulo de `w` × `h` celdas centrado en `c` y girado `yaw`, en el orden
## del campo (el frente atrás, de izquierda a derecha): lo que eran los campos antes de los cuatro
## puntos (las partidas viejas y el arrastre de esquina a esquina).
static func rect(c: Vector3, yaw: float, w: int, h: int) -> Array:
	var b := Basis(Vector3.UP, yaw)
	var hx := w * PeopleBalance.CELL_M * 0.5
	var hz := h * PeopleBalance.CELL_M * 0.5
	return [c + b * Vector3(-hx, 0, -hz), c + b * Vector3(hx, 0, -hz), c + b * Vector3(hx, 0, hz), c + b * Vector3(-hx, 0, hz)]

## El centro de la figura (puro: el promedio de las esquinas basta para dónde poner un cartel o medir
## distancias).
static func center(pts: Array) -> Vector3:
	var c := Vector3.ZERO
	for p in pts: c += Vector3(p)
	return c / maxf(float(pts.size()), 1.0)
