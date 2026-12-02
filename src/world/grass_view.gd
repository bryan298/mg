class_name GrassView
extends Node3D
## Matas de pasto: una malla chica (cuatro hojas en cruz, angostas y puntiagudas) en
## MultiMesh por trozo de 64 m, que se ve hasta VIEW_DIST y se desvanece. Las pone
## VegetationPlanner.grass_plan. El shader toma el color del terreno en la raíz.

const SHADER := preload("res://src/world/shaders/grass.gdshader")
const CHUNK: float = 64.0
const VIEW_DIST: float = 80.0

var material: ShaderMaterial = null
var instance_count: int = 0

func build(xfs: Array) -> void:
	for c in get_children(): c.queue_free()
	material = ShaderMaterial.new()
	material.shader = SHADER
	var mesh := tuft_mesh()
	mesh.surface_set_material(0, material)
	var groups := {}
	for xf in xfs:
		var key := Vector2i(int(xf.origin.x / CHUNK), int(xf.origin.z / CHUNK))
		if not groups.has(key): groups[key] = []
		groups[key].append(xf)
	for key in groups:
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = VIEW_DIST
		mmi.visibility_range_end_margin = 15.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		instance_count += list.size()

## Cuatro hojas en cruz; cada una un triángulo con un quiebre (dos segmentos).
static func tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := [[0.0, 0.38, 0.075], [1.25, 0.32, 0.07], [2.5, 0.44, 0.075], [3.75, 0.34, 0.07], [5.0, 0.40, 0.07]]
	for b in blades:
		var ang: float = b[0]
		var h: float = b[1]
		var wdt: float = b[2]
		var side := Vector3(cos(ang), 0.0, sin(ang)) * wdt
		var lean := Vector3(-sin(ang), 0.0, cos(ang)) * 0.06
		var off := Vector3(cos(ang + 1.3), 0.0, sin(ang + 1.3)) * 0.05
		var p0 := off - side
		var p1 := off + side
		var m0 := off - side * 0.6 + Vector3(0, h * 0.55, 0) + lean * 0.4
		var m1 := off + side * 0.6 + Vector3(0, h * 0.55, 0) + lean * 0.4
		var tip := off + Vector3(0, h, 0) + lean
		for tri in [[p0, 0.0, p1, 0.0, m1, 0.55], [p0, 0.0, m1, 0.55, m0, 0.55], [m0, 0.55, m1, 0.55, tip, 1.0]]:
			for k in 3:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0.5, tri[k * 2 + 1]))
				st.add_vertex(tri[k * 2])
	return st.commit()
