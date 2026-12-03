class_name TerrainFacets
extends RefCounted
## El suelo como se VE: la malla facetada del estilo de las referencias (triángulos de
## FACET m con los vértices corridos al azar y un relieve fino), armada una vez a partir de las
## alturas de TerrainData (puro, con tests). Es la única verdad sobre dónde está el suelo para
## todo lo que se apoya en él: la gente, los árboles, las rocas, el pasto, los hitos y la
## colisión (`TerrainData.ground_height` / `ground_normal`). TerrainView la dibuja.
##
## Antes cada uno usaba la superficie lisa de la grilla de 2 m (`get_height`) y el suelo
## dibujado era otro: los pies quedaban 15 cm fuera en promedio (un tercio flotando, un tercio
## hundidos) y hasta 5,5 m en los acantilados.
## La superficie lisa sigue sirviendo para lo que CLASIFICA el terreno (agua, playa, pendiente,
## caminable) y para la navegación.

const FACET: float = 6.4            ## lado de la faceta: 160 por lado en un mundo de 1024 m
const JITTER: float = 0.32          ## corrimiento de los vértices, en fracción de FACET
const BUMP: float = 0.35            ## relieve fino (m) en los vértices de tierra: aun en el
                                    ## llano las caras reciben la luz distinto (facetado)

var n: int = 0                      ## facetas por lado
var verts := PackedVector3Array()   ## (n + 1)² vértices, fila por fila

static func build(t: TerrainData) -> TerrainFacets:
	var f := TerrainFacets.new()
	f.n = int(round(t.world_size() / FACET))
	var m := f.n + 1
	f.verts.resize(m * m)
	for j in m:
		for i in m:
			f.verts[j * m + i] = _vertex(t, i, j, f.n)
	return f

## Vértice (i, j): sobre la grilla de FACET con un corrimiento fijo (el mismo para los trozos
## vecinos: sin costuras). El borde del mundo no se corre.
static func _vertex(t: TerrainData, i: int, j: int, cells: int) -> Vector3:
	var x := i * FACET
	var z := j * FACET
	if i > 0 and i < cells and j > 0 and j < cells:
		x += (hash01(i, j, 1) - 0.5) * 2.0 * JITTER * FACET
		z += (hash01(i, j, 2) - 0.5) * 2.0 * JITTER * FACET
	var y := t.get_height(x, z)
	if y > t.sea_level + 0.6:
		y += (hash01(i, j, 5) - 0.5) * 2.0 * BUMP * smoothstep(0.6, 2.0, y - t.sea_level)
	return Vector3(x, y, z)

static func hash01(i: int, j: int, k: int) -> float:
	return fposmod(sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453, 1.0)

func vertex(i: int, j: int) -> Vector3:
	return verts[clampi(j, 0, n) * (n + 1) + clampi(i, 0, n)]

## Los dos triángulos de la celda (i, j), en el orden que Godot toma como cara de frente;
## la diagonal se alterna para que el relieve no se vea "peinado".
func cell_triangles(i: int, j: int) -> Array:
	var a := vertex(i, j)
	var b := vertex(i + 1, j)
	var c := vertex(i, j + 1)
	var d := vertex(i + 1, j + 1)
	if (i + j) % 2 == 0: return [[a, b, d], [a, d, c]]
	return [[a, b, c], [b, d, c]]

## La altura del suelo dibujado en (x, z) empezando por el triángulo `hint` (el de la última
## vez: quien camina casi siempre sigue en la misma cara). Devuelve [altura, triángulo].
func height_hint(x: float, z: float, hint: Array) -> Array:
	var tri := hint if not hint.is_empty() and _inside(hint, x, z) else _find(x, z)
	if tri.is_empty(): return [NAN, []]
	return [_plane_y(tri, x, z), tri]

## La altura del suelo dibujado en (x, z). NAN fuera de la malla.
func height_at(x: float, z: float) -> float:
	var tri := _find(x, z)
	if tri.is_empty(): return NAN
	return _plane_y(tri, x, z)

## La normal de la cara del suelo dibujado en (x, z) (hacia arriba).
func normal_at(x: float, z: float) -> Vector3:
	var tri := _find(x, z)
	if tri.is_empty(): return Vector3.UP
	var a: Vector3 = tri[0]
	var nrm: Vector3 = ((tri[2] as Vector3) - a).cross((tri[1] as Vector3) - a).normalized()
	return -nrm if nrm.y < 0.0 else nrm

## El triángulo que contiene (x, z) mirado desde arriba. Por el corrimiento de los vértices,
## puede ser de una celda vecina: se prueba la propia y después las de alrededor.
func _find(x: float, z: float) -> Array:
	var i0 := clampi(int(floor(x / FACET)), 0, n - 1)
	var j0 := clampi(int(floor(z / FACET)), 0, n - 1)
	for o in _ORDER:
		var i: int = i0 + o[0]
		var j: int = j0 + o[1]
		if i < 0 or j < 0 or i >= n or j >= n: continue
		for tri in cell_triangles(i, j):
			if _inside(tri, x, z): return tri
	return []

const _ORDER := [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]

static func _inside(tri: Array, x: float, z: float) -> bool:
	var a: Vector3 = tri[0]
	var b: Vector3 = tri[1]
	var c: Vector3 = tri[2]
	var d1 := (x - b.x) * (a.z - b.z) - (a.x - b.x) * (z - b.z)
	var d2 := (x - c.x) * (b.z - c.z) - (b.x - c.x) * (z - c.z)
	var d3 := (x - a.x) * (c.z - a.z) - (c.x - a.x) * (z - a.z)
	var neg := d1 < -1e-7 or d2 < -1e-7 or d3 < -1e-7
	var pos := d1 > 1e-7 or d2 > 1e-7 or d3 > 1e-7
	return not (neg and pos)

static func _plane_y(tri: Array, x: float, z: float) -> float:
	var a: Vector3 = tri[0]
	var b: Vector3 = tri[1]
	var c: Vector3 = tri[2]
	var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(den) < 1e-9: return a.y
	var w1 := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / den
	var w2 := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / den
	return w1 * a.y + w2 * b.y + (1.0 - w1 - w2) * c.y
