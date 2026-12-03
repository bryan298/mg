class_name LakeView
extends Node3D
## El agua de los lagos (LakePlanner): por lago, una malla facetada de caras de ~3 m (los
## vértices corridos, como el mar) a la altura del agua, un poco más ancha que la orilla
## (el terreno, más alto en la orilla, corta el borde). Cada cara con su color por la
## hondura del fondo: verde agua junto a la orilla, verde oscuro en lo hondo.

const FACET: float = 3.2
const JITTER: float = 0.3
const SHALLOW := Color(0.36, 0.54, 0.44)
const DEEP := Color(0.14, 0.33, 0.33)
const SHADER := preload("res://src/world/shaders/lake.gdshader")

var material: ShaderMaterial = null

func build(t: TerrainData) -> void:
	for c in get_children(): c.queue_free()
	material = ShaderMaterial.new()
	material.shader = SHADER
	for lake in t.lakes:
		var mi := MeshInstance3D.new()
		mi.mesh = lake_mesh(t, lake)
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## La malla de un lago: caras sobre una grilla corrida que cubren el agua y un margen.
static func lake_mesh(t: TerrainData, lake: Dictionary) -> ArrayMesh:
	var nz := LakePlanner._edge_noise(lake)
	var c: Vector2 = lake.center
	var L: float = lake.level
	var reach: float = lake.radius * float(lake.stretch) * (1.6 + absf(lake.bend)) + 4.0
	var n := int(ceil(reach * 2.0 / FACET)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lake.seed) + 5
	var pts: Array = []
	for j in n:
		for i in n:
			var p := c + Vector2(-reach + i * FACET, -reach + j * FACET)
			if i > 0 and j > 0 and i < n - 1 and j < n - 1:
				p += Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER)) * FACET
			pts.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n - 1:
		for i in n - 1:
			var a: Vector2 = pts[j * n + i]
			var b: Vector2 = pts[j * n + i + 1]
			var d: Vector2 = pts[(j + 1) * n + i]
			var e: Vector2 = pts[(j + 1) * n + i + 1]
			# Horario visto desde arriba, como el terreno: Godot toma ese como el frente (al
			# revés el agua quedaba descartada y se veía el fondo del lago, como suelo)
			var tris := [[a, e, d], [a, b, e]] if (i + j) % 2 == 0 else [[a, b, d], [b, e, d]]
			for tri in tris:
				var m: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
				if LakePlanner.u_at(lake, m, nz) < -0.07: continue
				var depth := L - t.get_height(m.x, m.y)
				var rnd := rng.randf()
				var col := SHALLOW.lerp(DEEP, smoothstep(0.2, 2.6, depth))
				var k := 0.94 + rnd * 0.12
				col = Color(col.r * k, col.g * k, col.b * k).srgb_to_linear()
				for v in tri:
					st.set_color(col)
					st.set_uv(Vector2(0.0, rnd))
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(v.x, L, v.y))
	return st.commit()
