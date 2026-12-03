class_name Water
extends Node3D
## El mar alrededor de la isla, en estilo facetado (referencias de la fase 0): una malla
## de triángulos con los vértices corridos al azar, de FACET m cerca de la isla y cada vez
## más grandes mar adentro. Cada triángulo trae su color según la profundidad del fondo
## bajo su centro (turquesa en lo bajo, azul profundo lejos). En UV va lo que usa la
## espuma: x = distancia a la costa de cada vértice (en un triángulo se interpola en
## línea recta, así que el borde de la cinta sale en zigzag siguiendo las facetas) e
## y = un número al azar propio del triángulo. Más allá del margen lo tapa la niebla.

const SHADER := preload("res://src/world/shaders/water.gdshader")
const MARGIN: float = 1400.0
const FACET: float = 6.4           ## cerca de la isla, como el terreno
const NEAR_PAD: float = 160.0      ## hasta acá fuera del mundo las facetas son finas
const GROW: float = 1.22           ## después crecen así por fila
const MAX_FACET: float = 90.0
const SHORE_CELL: float = 4.0      ## grilla de la distancia a la costa
const SHORE_FAR: float = 80.0      ## más lejos que esto, da igual
const JITTER: float = 0.3

const SHALLOW := Color(0.42, 0.86, 0.82)
const TEAL := Color(0.20, 0.70, 0.78)
const MID := Color(0.12, 0.50, 0.72)
const DEEP := Color(0.10, 0.34, 0.62)
const ABYSS := Color(0.07, 0.25, 0.52)

var material: ShaderMaterial = null
var triangle_count: int = 0
var _shore: Dictionary = {}

func build(t: TerrainData) -> void:
	for c in get_children(): c.queue_free()
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("foam_noise", _noise_tex(37, 0.03))
	_shore = shore_distance(t, SHORE_CELL)
	var xs := axis(t.world_size())
	var n := xs.size()
	var pts: Array[Vector3] = []
	pts.resize(n * n)
	for j in n:
		for i in n:
			var x := xs[i]
			var z := xs[j]
			if i > 0 and i < n - 1 and j > 0 and j < n - 1:
				var sx := (xs[i + 1] - xs[i - 1]) * 0.5
				var sz := (xs[j + 1] - xs[j - 1]) * 0.5
				x += (_hash(i, j, 1) - 0.5) * 2.0 * JITTER * sx
				z += (_hash(i, j, 2) - 0.5) * 2.0 * JITTER * sz
			pts[j * n + i] = Vector3(x, t.sea_level, z)
	var dist := PackedFloat32Array()
	dist.resize(n * n)
	for k in n * n: dist[k] = sample_shore(_shore, pts[k].x, pts[k].z)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for j in n - 1:
		for i in n - 1:
			var ia := j * n + i
			var ib := ia + 1
			var ic := ia + n
			var id := ic + 1
			if (i + j) % 2 == 0:
				_tri(t, verts, cols, uvs, pts, dist, ia, ib, id, _hash(i, j, 3))
				_tri(t, verts, cols, uvs, pts, dist, ia, id, ic, _hash(i, j, 4))
			else:
				_tri(t, verts, cols, uvs, pts, dist, ia, ib, ic, _hash(i, j, 3))
				_tri(t, verts, cols, uvs, pts, dist, ib, id, ic, _hash(i, j, 4))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Mar"
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, 0)
	add_child(mi)
	triangle_count = verts.size() / 3

## Las coordenadas de las filas (iguales en x y en z): FACET sobre el mundo y un poco
## más, y después cada vez más separadas hasta el margen.
static func axis(world: float) -> PackedFloat32Array:
	var inner := PackedFloat32Array()
	var x := -NEAR_PAD
	while x <= world + NEAR_PAD + 0.01:
		inner.append(x)
		x += FACET
	var out := PackedFloat32Array()
	var step := FACET
	var lo := inner[0]
	var left := PackedFloat32Array()
	while lo > -MARGIN:
		step = minf(step * GROW, MAX_FACET)
		lo -= step
		left.append(maxf(lo, -MARGIN))
	left.reverse()
	out.append_array(left)
	out.append_array(inner)
	step = FACET
	var hi := inner[inner.size() - 1]
	while hi < world + MARGIN:
		step = minf(step * GROW, MAX_FACET)
		hi += step
		out.append(minf(hi, world + MARGIN))
	return out

## Color del triángulo según la profundidad del fondo bajo su centro (en sRGB, pasado a
## lineal).
static func face_color(depth: float, rnd: float) -> Color:
	var c: Color
	if depth < 1.2: c = SHALLOW
	elif depth < 3.0: c = SHALLOW.lerp(TEAL, smoothstep(1.2, 3.0, depth) * 0.5 + rnd * 0.5)
	elif depth < 7.0: c = TEAL.lerp(MID, smoothstep(3.0, 7.0, depth) * 0.7 + rnd * 0.3)
	elif depth < 15.0: c = MID.lerp(DEEP, smoothstep(7.0, 15.0, depth) * 0.7 + rnd * 0.3)
	else: c = DEEP.lerp(ABYSS, rnd)
	var k := 0.92 + rnd * 0.16   # mosaico: cada triángulo un poco más claro u oscuro
	return Color(c.r * k, c.g * k, c.b * k).srgb_to_linear()

func _tri(t: TerrainData, verts: PackedVector3Array, cols: PackedColorArray, uvs: PackedVector2Array,
		pts: Array[Vector3], dist: PackedFloat32Array, ia: int, ib: int, ic: int, rnd: float) -> void:
	var a := pts[ia]
	var b := pts[ib]
	var c := pts[ic]
	var m := (a + b + c) / 3.0
	# El fondo más alto bajo el triángulo manda (si una punta toca la orilla, es bajo)
	var floor_h := maxf(t.get_height(m.x, m.z), maxf(t.get_height(a.x, a.z), maxf(t.get_height(b.x, b.z), t.get_height(c.x, c.z))))
	var col := face_color(t.sea_level - floor_h, rnd)
	for k in [ia, ib, ic]:
		verts.append(pts[k])
		cols.append(col)
		uvs.append(Vector2(dist[k], rnd))

## Distancia (m) de cada punto del mar a la tierra más cercana, en una grilla de `cell` m
## que cubre el mundo y un poco más (transformada de distancia en dos pasadas: rápida y
## buena aproximación de la euclídea). En tierra vale 0.
static func shore_distance(t: TerrainData, cell: float) -> Dictionary:
	var origin := -NEAR_PAD
	var n := int(ceil((t.world_size() + NEAR_PAD * 2.0) / cell)) + 1
	var d := PackedFloat32Array()
	d.resize(n * n)
	for j in n:
		for i in n:
			d[j * n + i] = 0.0 if t.get_height(origin + i * cell, origin + j * cell) >= t.sea_level else SHORE_FAR
	var c1 := cell
	var c2 := cell * 1.4142
	for j in n:
		for i in n:
			var k := j * n + i
			var v := d[k]
			if i > 0: v = minf(v, d[k - 1] + c1)
			if j > 0:
				v = minf(v, d[k - n] + c1)
				if i > 0: v = minf(v, d[k - n - 1] + c2)
				if i < n - 1: v = minf(v, d[k - n + 1] + c2)
			d[k] = v
	for j in range(n - 1, -1, -1):
		for i in range(n - 1, -1, -1):
			var k := j * n + i
			var v := d[k]
			if i < n - 1: v = minf(v, d[k + 1] + c1)
			if j < n - 1:
				v = minf(v, d[k + n] + c1)
				if i < n - 1: v = minf(v, d[k + n + 1] + c2)
				if i > 0: v = minf(v, d[k + n - 1] + c2)
			d[k] = v
	return {"origin": origin, "cell": cell, "n": n, "d": d}

static func sample_shore(f: Dictionary, x: float, z: float) -> float:
	var cell: float = f["cell"]
	var n: int = f["n"]
	var fx := (x - float(f["origin"])) / cell
	var fz := (z - float(f["origin"])) / cell
	if fx < 0.0 or fz < 0.0 or fx >= n - 1 or fz >= n - 1: return SHORE_FAR
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var d: PackedFloat32Array = f["d"]
	return lerpf(lerpf(d[j * n + i], d[j * n + i + 1], tx), lerpf(d[(j + 1) * n + i], d[(j + 1) * n + i + 1], tx), tz)

static func _hash(i: int, j: int, k: int) -> float:
	return fposmod(sin(i * 91.7 + j * 263.3 + k * 37.9) * 43758.5453, 1.0)

func _noise_tex(s: int, freq: float) -> NoiseTexture2D:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = nz
	tex.generate_mipmaps = true
	return tex
