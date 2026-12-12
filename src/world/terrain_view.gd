class_name TerrainView
extends Node3D
## Dibuja la isla de un TerrainData en estilo facetado (referencias de la fase 0): una
## malla de triángulos grandes (FACET m, con los vértices corridos al azar para que no se
## lea la grilla), cada uno con su normal de cara y su color plano (TerrainPalette).
## Va en trozos de CHUNK_FACETS × CHUNK_FACETS para que Godot descarte lo que no está en
## cámara; los trozos del mar hondo no se arman. Las facetas son las de TerrainFacets (la
## misma malla donde se apoya todo), y la colisión se arma con esos mismos triángulos: el
## ratón y las físicas tocan el suelo que se ve.

## La capa visual del suelo: lo que pintan los decals (SitesView: la tierra pisada) y nada más.
const GROUND_LAYER: int = 1 << 9

const FACET: float = TerrainFacets.FACET
const CHUNK_FACETS: int = 20        ## 128 m por trozo
const SHADER := preload("res://src/world/shaders/terrain.gdshader")

var data: TerrainData = null
var material: ShaderMaterial = null
var chunk_count: int = 0
var triangle_count: int = 0
var _patch: FastNoiseLite
var _dry: FastNoiseLite
var _n: int = 0                     ## facetas por lado
var _collision: StaticBody3D = null ## la colisión: los mismos triángulos que se ven

func build(t: TerrainData, seed: int = 0) -> void:
	data = t
	for c in get_children(): c.queue_free()
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("sea_level", t.sea_level)
	var noise := noise_texture(101, false)
	material.set_shader_parameter("noise_tex", noise)
	RenderingServer.global_shader_parameter_set("global_age_noise", noise)   # el mismo ruido para lo construido que envejece (aging.gdshaderinc)
	var nz := TerrainPalette.noises(seed)   # el mismo ruido que el pasto
	_patch = nz[0]
	_dry = nz[1]
	if t.facets == null: t.facets = TerrainFacets.build(t)
	_n = t.facets.n
	_collision = StaticBody3D.new()
	_collision.name = "ColisionTerreno"
	_collision.collision_layer = 1
	var chunks := int(ceil(float(_n) / CHUNK_FACETS))
	for cz in chunks:
		for cx in chunks:
			var mi := _chunk_mesh(t, cx * CHUNK_FACETS, cz * CHUNK_FACETS)
			if mi: add_child(mi)
	add_child(_collision)

## Vértice (i, j) de la malla facetada (TerrainFacets).
func vertex_at(i: int, j: int) -> Vector3:
	return data.facets.vertex(i, j)

static func _hash(i: int, j: int, k: int) -> float:
	return TerrainFacets.hash01(i, j, k)

func _chunk_mesh(t: TerrainData, i0: int, j0: int) -> MeshInstance3D:
	var i1 := mini(i0 + CHUNK_FACETS, _n)
	var j1 := mini(j0 + CHUNK_FACETS, _n)
	# Vértices del trozo (con un anillo de más para leer los vecinos)
	var w := i1 - i0 + 1
	var pts: Array[Vector3] = []
	pts.resize(w * (j1 - j0 + 1))
	var hmax := -INF
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var v := vertex_at(i, j)
			pts[(j - j0) * w + (i - i0)] = v
			hmax = maxf(hmax, v.y)
	if hmax < IslandGenerator.DEEP_FLOOR + 0.5:
		return null   # mar hondo y parejo: el agua lo pinta igual sin fondo (ver water.gdshader)
	# La normal suave de cada vértice (12-dic): la de la pendiente con los vecinos de la malla entera (sin costuras entre
	# trozos). El shader la mezcla con la de cara: cerca de la aldea las facetas se ven suaves
	var soft := {}
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			soft[pts[(j - j0) * w + (i - i0)]] = _soft_normal(i, j)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var cust := PackedByteArray()   # CUSTOM0 (12-dic): rgb el color de la cara sin bosque (sRGB), a 255 si la cara está bajo el agua
	for j in range(j1 - j0):
		for i in range(i1 - i0):
			var a := pts[j * w + i]
			var b := pts[j * w + i + 1]
			var c := pts[(j + 1) * w + i]
			var d := pts[(j + 1) * w + i + 1]
			# Diagonal alternada: el relieve no se ve "peinado" en una dirección
			if (i + i0 + j + j0) % 2 == 0:
				_tri(t, verts, norms, cols, cust, a, b, d, i + i0, j + j0, 0)
				_tri(t, verts, norms, cols, cust, a, d, c, i + i0, j + j0, 1)
			else:
				_tri(t, verts, norms, cols, cust, a, b, c, i + i0, j + j0, 0)
				_tri(t, verts, norms, cols, cust, b, d, c, i + i0, j + j0, 1)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	# El centro de cada cara (en UV2): la nieve se decide por cara, así sus bordes siguen las
	# facetas (una mancha redonda cortaba los triángulos)
	var uv2 := PackedVector2Array()
	uv2.resize(verts.size())
	for k in range(0, verts.size(), 3):
		var c := (verts[k] + verts[k + 1] + verts[k + 2]) / 3.0
		uv2[k] = Vector2(c.x, c.z)
		uv2[k + 1] = uv2[k]
		uv2[k + 2] = uv2[k]
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var uv := PackedVector2Array()   # la normal suave (x, z; la y sale de ahí: siempre mira arriba)
	uv.resize(verts.size())
	for k in verts.size():
		var sn: Vector3 = soft.get(verts[k], Vector3.UP)
		uv[k] = Vector2(sn.x, sn.z)
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cust
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_collision.add_child(cs)
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.name = "Trozo_%d_%d" % [i0 / CHUNK_FACETS, j0 / CHUNK_FACETS]
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.layers = 1 | GROUND_LAYER   # los decals del suelo (la tierra pisada de los edificios) pintan solo esta capa
	chunk_count += 1
	triangle_count += verts.size() / 3
	return mi

## La normal suave del vértice (i, j): la de la pendiente con sus cuatro vecinos de la malla (la misma en los dos trozos
## que lo comparten).
func _soft_normal(i: int, j: int) -> Vector3:
	var nn := data.facets.n
	var l := vertex_at(maxi(i - 1, 0), j)
	var r := vertex_at(mini(i + 1, nn), j)
	var u := vertex_at(i, maxi(j - 1, 0))
	var d := vertex_at(i, mini(j + 1, nn))
	var nrm := (d - u).cross(r - l).normalized()
	if nrm.y < 0.0: nrm = -nrm
	return nrm

## Un triángulo con su normal de cara y su color plano. El orden de los vértices es el
## que Godot toma como cara de frente (horario visto desde arriba).
func _tri(t: TerrainData, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, cust: PackedByteArray,
		a: Vector3, b: Vector3, c: Vector3, i: int, j: int, k: int) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.y < 0.0: n = -n
	var m := (a + b + c) / 3.0
	var slope := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var lake := t.layer_at("lake", m.x, m.z)
	var forest := t.layer_at("forest", m.x, m.z)
	var cliff := t.layer_at("cliff", m.x, m.z)
	var patch := _patch.get_noise_2d(m.x, m.z)
	var dry := _dry.get_noise_2d(m.x, m.z)
	var rnd := _hash(i, j, 3 + k)
	var lake_depth := t.water_level_at(m.x, m.z) - m.y if lake > 0.0 else -99.0
	var gw := t.layer_at("groundwater", m.x, m.z)
	var col := TerrainPalette.face_color(m.y - t.sea_level, slope, forest, cliff, VegetationPlanner.BEACH_H, patch, dry, rnd, lake, lake_depth, gw)
	# La misma cara sin el bosque (el pasto que vuelve donde se taló, 12-dic) y si está bajo el agua (ahí no se pinta el área
	# de trabajo: se veía doble, en el fondo y en el agua)
	var open := TerrainPalette.face_color(m.y - t.sea_level, slope, 0.0, cliff, VegetationPlanner.BEACH_H, patch, dry, rnd, lake, lake_depth, gw) if forest > 0.35 else col
	var under := m.y < t.sea_level - 0.05 or (lake > 0.05 and lake_depth > 0.05)
	var c8 := PackedByteArray([int(clampf(open.r, 0.0, 1.0) * 255.0), int(clampf(open.g, 0.0, 1.0) * 255.0), int(clampf(open.b, 0.0, 1.0) * 255.0), 255 if under else 0])
	var lin := col.srgb_to_linear()
	# En el alfa, cuánto es bosque (el shader lo usa para la hojarasca del otoño: por el color
	# solo, las caras oscuras de pasto en sombra salían naranjas)
	lin.a = smoothstep(0.35, 0.75, t.layer_at("forest", m.x, m.z))
	for v in [a, b, c]:
		verts.append(v)
		norms.append(n)
		cols.append(lin)
		cust.append_array(c8)

static func _noise(s: int, freq: float) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = 3
	return nz

## Textura de ruido sin costuras (fbm de 5 octavas) para el shader; con `normal`, como
## mapa de normales para el relieve fino.
static func noise_texture(s: int, normal: bool) -> NoiseTexture2D:
	var nzl := FastNoiseLite.new()
	nzl.seed = s
	nzl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nzl.frequency = 0.004 if not normal else 0.02
	nzl.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 1024
	tex.height = 1024
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = nzl
	if normal:
		tex.as_normal_map = true
		tex.bump_strength = 4.0
	return tex

