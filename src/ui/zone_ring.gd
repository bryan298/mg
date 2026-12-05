class_name ZoneRing
extends MeshInstance3D
## La zona de trabajo de un edificio (paso 9.3), como en la referencia del usuario
## (fase9/puestos_9.3.jpg, panel "Work area"): un disco dorado apenas marcado con el borde claro,
## que sigue el relieve (un aro plano se hundía en las lomas), y medallones chicos sobre lo que
## el oficio va a juntar (una hachita sobre cada árbol, una canasta sobre cada mata). La muestran
## el panel del edificio y el fantasma al ubicarlo.

const SEGMENTS: int = 96
const RINGS: int = 8               ## anillos del disco (para seguir el suelo)
const EDGE: float = 0.3            ## el ancho del borde
const LIFT: float = 0.16           ## sobre el suelo (que no lo tape el pasto bajo)
const MARK_LIFT := {"arbol": 3.6, "bayas": 2.0, "roca": 2.2, "pesca": 1.3, "casa": 5.8, "ciervo": 2.4, "jabali": 1.6}
const MARK_KIND := {"arbol": 0.0, "roca": 1.0, "bayas": 2.0, "pesca": 4.0, "casa": 2.0, "ciervo": 5.0, "jabali": 5.0}   ## 5: la presa del cazador (12b); 4: el pez, sobre el agua (11b); "casa": el canasto del mercader sobre cada casa que abastece el puesto (10·4c)

const DEER_ICON := "res://assets/ui/icons/deposit_deer.png"   ## la presa del cazador (12b)
var _key := ""
var _marks: MultiMeshInstance3D = null

func _init() -> void:
	name = "ZonaDeTrabajo"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 1
	material_override = mat
	_marks = MultiMeshInstance3D.new()
	_marks.name = "LoQueVaAJuntar"
	var quad := QuadMesh.new()   # el medallón chico con la línea de puntos (harvest_mark.gdshader)
	quad.size = Vector2(0.75, 1.8)
	quad.center_offset = Vector3(0.0, -0.52, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://src/ui/harvest_mark.gdshader")
	for e in [["tex_tree", "axe"], ["tex_rock", "stone"], ["tex_berry", "basket"], ["tex_fish", "fish"]]:
		var path := Toolbar.ICONS % e[1]
		if ResourceLoader.exists(path): sm.set_shader_parameter(e[0], load(path))
	if ResourceLoader.exists(DEER_ICON): sm.set_shader_parameter("tex_deer", load(DEER_ICON))
	quad.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	_marks.multimesh = mm
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marks)

## Muestra la zona de `radius` m alrededor de `center` y un medallón sobre cada cosa de `marks`
## ([[posición, tipo]]). Rehace las mallas solo si algo cambió.
func show_at(center: Vector3, radius: float, terrain: TerrainData, ok: bool = true, marks: Array = []) -> void:
	var key := "%.2f|%.2f|%.2f|%s|%d" % [center.x, center.z, radius, ok, marks.size()]
	visible = true
	if key == _key: return
	_key = key
	mesh = build(center, radius, terrain, ok)
	var mm := _marks.multimesh
	mm.instance_count = marks.size()
	for i in marks.size():
		var q: Vector3 = marks[i][0]
		var y: float = (_surface(terrain, q.x, q.z) if terrain else q.y) + float(MARK_LIFT.get(marks[i][1], 2.0))
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(q.x, y, q.z)))
		mm.set_instance_custom_data(i, Color(float(MARK_KIND.get(marks[i][1], 0.0)), 0, 0, 0))
	_marks.custom_aabb = AABB(Vector3(center.x - radius - 2, -60, center.z - radius - 2), Vector3(radius * 2 + 4, 200, radius * 2 + 4))

func hide_ring() -> void:
	visible = false

## La malla (pura con el terreno): un disco apenas dorado en anillos que siguen el suelo, y el
## borde claro. En coordenadas del mundo (el nodo va en el origen).
static func build(center: Vector3, radius: float, terrain: TerrainData, ok: bool = true) -> ArrayMesh:
	var edge := Color(1.0, 0.84, 0.4, 0.9) if ok else Color(0.95, 0.35, 0.3, 0.9)
	var fill := Color(edge.r, edge.g * 0.95, edge.b * 0.8, 0.13)
	var rim := Color(edge.r, edge.g, edge.b, 0.24)   # el disco se aclara un poco hacia el borde
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radii: Array = [radius, radius - EDGE]
	for k in range(1, RINGS + 1): radii.append(maxf((radius - EDGE) * (1.0 - float(k) / RINGS), 0.0))
	for i in SEGMENTS:
		var a0 := TAU * i / SEGMENTS
		var a1 := TAU * (i + 1) / SEGMENTS
		for j in radii.size() - 1:
			var ro: float = radii[j]
			var ri: float = radii[j + 1]
			var co := edge if j == 0 else (rim if j == 1 else fill)
			var ci := edge if j == 0 else fill
			var p := []
			for e in [[a0, ro], [a1, ro], [a1, ri], [a0, ri]]:
				var x: float = center.x + cos(e[0]) * e[1]
				var z: float = center.z + sin(e[0]) * e[1]
				p.append(Vector3(x, (_surface(terrain, x, z) if terrain else center.y) + LIFT, z))
			for v in [[p[0], co], [p[1], co], [p[2], ci], [p[0], co], [p[2], ci], [p[3], ci]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	return st.commit()

## La altura donde se ve la zona: el suelo, o el agua si está encima (la zona del pescador cae
## sobre el agua: siguiendo el fondo quedaba hundida).
static func _surface(terrain: TerrainData, x: float, z: float) -> float:
	return maxf(terrain.ground_height(x, z), terrain.water_level_at(x, z))
