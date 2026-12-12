class_name MarketsView
extends Node3D
## El mercado por área dibujado (7-dic; referencia docs/referencias/mercado/mercado_1.jpg, panel Marketplace; los modelos,
## tools/blender/salmar_mercado.py). El piso de tierra apisonada con la forma que trazó el jugador (triangulada y
## partida en triángulos chicos que siguen el terreno), la cerca baja de troncos con una entrada en cada lado largo y los
## puestos en sus lugares (Marketplace.slots), cada uno de su rubro: verduras, pescado y carne, leña y carbón, paños y
## cuero. En obra, el piso y los puestos que se van levantando de a uno (los demás, su armazón).

const PIECES := "res://assets/buildings/salmar/%s.glb"
const RUBROS := ["puesto_verduras", "puesto_pescado", "puesto_lena", "puesto_panos"]   ## el modelo de cada rubro
const FALLBACK := "puesto"        ## mientras no estén los modelos nuevos
const EARTH := Color(0.55, 0.42, 0.28)

var sites: Sites = null
var terrain: TerrainData = null
var _roots := {}
var _scenes := {}

func setup(p_sites: Sites, t: TerrainData) -> void:
	sites = p_sites
	terrain = t
	sites.changed.connect(refresh)
	sites.removed.connect(func(id: int):
		if _roots.has(id):
			(_roots[id].root as Node).queue_free()
			_roots.erase(id))
	for s in sites.sites: refresh(int(s.id))

## El rubro del puesto `i` (puro; hasta que la lógica los reparta según lo que produce la aldea, se alternan).
static func rubro_of(s: Dictionary, i: int) -> String:
	var r: Array = s.get("rubros", [])
	if i < r.size() and RUBROS.has(String(r[i])): return String(r[i])
	return RUBROS[i % RUBROS.size()]

func refresh(id: int) -> void:
	var s := sites.get_site(id)
	if s.is_empty() or not s.has("puntos"): return
	var done: bool = String(s.estado) == "lista"
	var slots := Sites.market_slots(s)
	var built := slots.size() if done else clampi(int(floor(sites.progress(id) * slots.size())), 0, slots.size())
	var opened := bool(s.get("abierto", false))   # abierto, sus puestos son obras de verdad (SitesView los dibuja)
	var key := "%s|%d|%s|%s" % [str(s.puntos), built, str(done), str(opened)]
	if _roots.has(id) and String(_roots[id].key) == key: return
	if _roots.has(id): (_roots[id].root as Node).queue_free()
	var root := Node3D.new()
	root.name = "Mercado_%d" % id
	add_child(root)
	_roots[id] = {"root": root, "key": key}
	root.add_child(_ground(s.puntos))
	if done:
		for seg in Marketplace.fence(s.puntos): _fence(root, seg[0], seg[1])
	else:
		for q in s.puntos: _piece("empalizada_poste", root, q, 0.0, 1.0, true)   # las estacas de las puntas
	for i in slots.size():
		if opened: break
		var c: Vector3 = slots[i][0]
		var yaw := Marketplace.yaw_of(slots[i][1])
		if i < built: _piece(rubro_of(s, i), root, c, yaw)
		elif sites.progress(id) > 0.0: _piece("armazon_puesto_mercado", root, c, yaw)
	# Terminado, la cerca y los puestos envejecen (12-dic, BuildingAge); el piso es tierra apisonada, no (tiene su material_override)
	if done: BuildingAge.track("mercado_%d" % id, BuildingAge.dress(root), BuildingAge.born_of(s))
	else: BuildingAge.untrack("mercado_%d" % id)

## El piso: la forma triangulada y cada triángulo partido en chicos, a la altura del terreno.
func _ground(poly: Array) -> MeshInstance3D:
	var pts2 := PackedVector2Array()
	for q in poly: pts2.append(Vector2(q.x, q.z))
	var tris := Geometry2D.triangulate_polygon(pts2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(poly))
	for t in range(0, tris.size(), 3):
		var a := pts2[tris[t]]
		var b := pts2[tris[t + 1]]
		var c := pts2[tris[t + 2]]
		var n := maxi(int(ceil(maxf(maxf(a.distance_to(b), b.distance_to(c)), c.distance_to(a)) / 1.5)), 1)
		for i in n:
			for j in n - i:
				_tri(st, rng, _bary(a, b, c, i, j, n), _bary(a, b, c, i + 1, j, n), _bary(a, b, c, i, j + 1, n))
				if j < n - i - 1: _tri(st, rng, _bary(a, b, c, i + 1, j, n), _bary(a, b, c, i + 1, j + 1, n), _bary(a, b, c, i, j + 1, n))
	st.generate_normals()
	var mat := ShaderMaterial.new()   # el color del vértice escrito como se ve (sRGB), mate, y el área de trabajo encima (12-dic, ZoneRing)
	mat.shader = preload("res://src/world/shaders/ground_paint.gdshader")
	mat.set_shader_parameter("roughness", 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "Piso"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _bary(a: Vector2, b: Vector2, c: Vector2, i: int, j: int, n: int) -> Vector2:
	return a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n)

func _tri(st: SurfaceTool, rng: RandomNumberGenerator, p0: Vector2, p1: Vector2, p2: Vector2) -> void:
	var tone := rng.randf_range(-0.04, 0.04)   # la tierra pisada, apenas despareja
	var col := Color(EARTH.r + tone, EARTH.g + tone, EARTH.b + tone * 0.6)
	for p in [p0, p1, p2]:
		st.set_color(col)
		st.add_vertex(Vector3(p.x, terrain.ground_height(p.x, p.y) + 0.06, p.y))

## Un tramo de cerca: módulos de 2 m estirados para cerrar justo, cada uno al suelo que tiene debajo.
func _fence(root: Node3D, a: Vector3, b: Vector3) -> void:
	var l := Walls.length_of(a, b)
	if l < 0.4: return
	var n := maxi(int(round(l / 2.0)), 1)
	var yaw := Walls.yaw_of(a, b)
	for i in n:
		var c := a.lerp(b, (float(i) + 0.5) / n)
		var p := _piece("cerca_mercado", root, c, yaw, l / n / 2.0)
		if p == null: _piece("empalizada_poste", root, c, 0.0, 1.0, false, 0.45)   # sin el modelo de la cerca, un poste bajo

## Una pieza al suelo que tiene debajo, girada `yaw` y estirada `stretch` en su X. null si el modelo no existe.
func _piece(model: String, parent: Node3D, at: Vector3, yaw: float, stretch: float = 1.0, small := false, scale_y := 1.0) -> Node3D:
	var path := PIECES % model
	if not _scenes.has(model): _scenes[model] = load(path) if ResourceLoader.exists(path) else null
	if _scenes[model] == null and RUBROS.has(model): return _piece(FALLBACK, parent, at, yaw, stretch)
	if _scenes[model] == null: return null
	var n: Node3D = (_scenes[model] as PackedScene).instantiate()
	var sc := Vector3(stretch, scale_y, 1.0) * (0.35 if small else 1.0)
	n.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), Vector3(at.x, terrain.ground_height(at.x, at.z), at.z))
	parent.add_child(n)
	return n
