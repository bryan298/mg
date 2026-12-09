class_name MarketTool
extends CanvasLayer
## Trazar el mercado como en Manor Lords (7-dic, pedido del usuario; Marketplace). Cada clic pone un punto, de la forma
## que se quiera (tres o más: rectangular, triangular, libre). Mientras se mueve el mouse se ve la forma que quedaría:
## los lados puestos, el lado hasta el mouse y, tenue, el que cierra hasta el primer punto; adentro, un puntito blanco
## donde iría cada puesto y cuántos son. Un clic sobre el primer punto (o Enter, o doble clic) lo traza. Clic derecho
## borra el último punto (sin puntos, sale); Esc sale. Los árboles y las rocas de adentro quedan marcados para talar.

signal placed(id: int)

var sites: Sites = null
var harvest: Harvest = null
var fields: Fields = null
var roads: Roads = null
var wildlife: Wildlife = null
var terrain: TerrainData = null
var blocked: Array = []            ## [centro, radio, qué]: el campamento, la plaza, las ruinas
var others: Array = []
var active := false
var pts: Array = []
var aim := Vector3.INF
var why_not := ""
var valid := false
var preview_slots: Array = []      ## los lugares de los puestos de la forma que se ve (para las sondas)
var _lines: MeshInstance3D = null
var _dots: MultiMeshInstance3D = null
var _pins: MultiMeshInstance3D = null
var _label: Label3D = null
var _hint: Label = null
var _tip: Label = null             ## el cartel junto al mouse: los puntos y los puestos (Manor Lords)
var _doors: MultiMeshInstance3D = null
var mouse_at := Vector2(-1, -1)
var _key := ""
const MAX_DOTS: int = 120
const MAX_SLOPE: float = 9.0

func setup(p_sites: Sites, p_harvest: Harvest, p_fields: Fields, p_terrain: TerrainData, p_blocked: Array, world: Node3D) -> void:
	sites = p_sites
	harvest = p_harvest
	fields = p_fields
	terrain = p_terrain
	blocked = p_blocked
	layer = 41
	_lines = MeshInstance3D.new()
	_lines.name = "MercadoLineas"
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(_lines)
	_dots = _multi(world, "MercadoPuestos", _cross(0.55), Color(1, 1, 1))   # una X blanca donde iría cada puesto (Manor Lords)
	_pins = _multi(world, "MercadoPuntos", _disc(0.6), Color(1, 1, 1))     # los puntos puestos: círculos blancos
	_doors = _multi(world, "MercadoEntradas", _ring(0.9), Color(1, 1, 1, 0.85))   # las entradas (en Manor Lords, el acceso al camino)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 96
	_label.pixel_size = 0.02
	_label.outline_size = 24
	_label.outline_modulate = Color(0.12, 0.08, 0.04, 0.9)
	_label.no_depth_test = true
	if UIStyle.title_font(): _label.font = UIStyle.title_font()
	_label.visible = false
	world.add_child(_label)
	_hint = Label.new()
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -380.0
	_hint.offset_right = 380.0
	_hint.offset_top = TopBar.BAR_H + 18.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", VillagerCard.INK)
	var hb := StyleBoxFlat.new()
	hb.bg_color = VillagerCard.PAPER
	hb.border_color = VillagerCard.WOOD
	hb.set_border_width_all(2)
	hb.set_corner_radius_all(4)
	hb.set_content_margin_all(8)
	_hint.add_theme_stylebox_override("normal", hb)
	_hint.visible = false
	add_child(_hint)
	_tip = Label.new()
	_tip.name = "CartelMercado"
	_tip.add_theme_font_size_override("font_size", 16)
	_tip.add_theme_color_override("font_color", Color(1, 1, 1))
	var tb := StyleBoxFlat.new()
	tb.bg_color = Color(0.06, 0.05, 0.04, 0.72)
	tb.set_corner_radius_all(3)
	tb.set_content_margin_all(8)
	_tip.add_theme_stylebox_override("normal", tb)
	_tip.visible = false
	add_child(_tip)

## Una X plana sobre el suelo (dos barras cruzadas).
func _cross(r: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [PI * 0.25, -PI * 0.25]:
		var d := Vector3(cos(a), 0, sin(a)) * r
		var w := Vector3(-sin(a), 0, cos(a)) * 0.09
		var q := [-d - w, d - w, d + w, -d + w]
		for v in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[v])
	return st.commit()

func _ring(r: float) -> Mesh:
	var m := TorusMesh.new()
	m.inner_radius = r * 0.8
	m.outer_radius = r
	m.rings = 24
	m.ring_segments = 4
	return m

func _disc(r: float) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 0.06
	m.radial_segments = 12
	return m

func _multi(world: Node3D, nm: String, mesh: Mesh, c: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_DOTS
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if c.a < 1.0: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	world.add_child(mi)
	return mi

func set_active(on: bool, _what: String = "") -> void:
	active = on
	pts.clear()
	aim = Vector3.INF
	_key = ""
	_hint.visible = on
	_hide()
	if on:
		_hint.text = hint_text(0, 0, 0.0, "")
		for t in others:
			if t.get("active"): t.set_active(false)

func _hide() -> void:
	_lines.visible = false
	_label.visible = false
	_tip.visible = false
	_doors.multimesh.visible_instance_count = 0
	_dots.multimesh.visible_instance_count = 0
	_pins.multimesh.visible_instance_count = 0

## Lo que dice la ayuda (puro).
static func hint_text(marked: int, stalls: int, area: float, why: String) -> String:
	var no := "" if why == "" else "NO: %s · " % why
	if marked == 0: return no + "Clic donde empieza el mercado: cada clic pone un punto, de la forma que quieras · Esc sale"
	if marked < 3: return no + "Mercado de %d m² · %d puestos · clic para el punto siguiente · clic derecho borra el punto" % [int(area), stalls]
	return no + "Mercado de %d m² · %d puestos · clic en el primer punto (o Enter) lo traza · clic derecho borra el último punto" % [int(area), stalls]

## El cartel junto al mouse (puro), como el de Manor Lords: los puntos puestos y los puestos que entran.
static func tip_text(marked: int, stalls: int, why: String) -> String:
	var t := "●  Puntos: %d\nUbicaciones para puestos de mercado: %d" % [marked, stalls]
	if why != "": t += "\nNo se puede: %s" % why
	return t

## La forma que se ve (puro): los puntos y el mouse (si no cae sobre el último ni cierra sobre el primero).
static func preview_shape(marked: Array, at: Vector3) -> Array:
	var out := marked.duplicate()
	if at == Vector3.INF: return out
	if not out.is_empty() and Walls.length_of(out[-1], at) < 0.5: return out
	if out.size() >= 3 and Walls.length_of(out[0], at) < Marketplace.SNAP_CLOSE: return out   # cierra
	out.append(at)
	return out

func _ground_why(q: Vector3) -> String:
	if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
	if terrain.slope_deg(q.x, q.z) > MAX_SLOPE: return "mucha pendiente"
	return ""

## ¿Se puede trazar el mercado con esta forma? "" si se puede.
func check(poly: Array) -> String:
	if sites:
		var locked := sites.build_locked("mercado")
		if locked != "": return locked
	var why := Marketplace.shape_why(poly)
	if why != "": return why
	var c := Marketplace.center(poly)
	if wildlife:
		var cb := wildlife.danger_place(c, BuildTool.DANGER_MARGIN)
		if cb != "": return "es el territorio de los lobos: nadie iría" if cb == "lobo" else "hay un revolcadero de jabalí: nadie iría"
	for i in poly.size():   # el borde, de a metro
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % poly.size()]
		var n := maxi(int(ceil(Walls.length_of(a, b))), 1)
		for k in n:
			var q := a.lerp(b, float(k) / n)
			var g := _ground_why(q)
			if g != "": return g
			if roads and roads.near(q, Roads.CLEAR): return "pisa un camino"
			if wildlife:
				var beast := wildlife.danger_place(q, BuildTool.DANGER_MARGIN)
				if beast != "": return "es el territorio de los lobos: nadie iría" if beast == "lobo" else "hay un revolcadero de jabalí: nadie iría"
	for s in Marketplace.slots(poly):   # y donde van los puestos
		var g := _ground_why(s[0])
		if g != "": return g
		if roads and roads.near(s[0], Roads.CLEAR): return "pisa un camino"
		if wildlife:
			var beast := wildlife.danger_place(s[0], BuildTool.DANGER_MARGIN)
			if beast != "": return "es el territorio de los lobos: nadie iría" if beast == "lobo" else "hay un revolcadero de jabalí: nadie iría"
	if roads:
		for r in roads.roads:
			for pt in r.puntos:
				if Marketplace.inside(poly, pt): return "pisa un camino"
	for bk in blocked:
		if Marketplace.inside(poly, bk[0]) or _dist_edges(poly, bk[0]) < float(bk[1]): return "pisa " + (String(bk[2]) if bk.size() > 2 else "el campamento")
	if sites:
		for s in sites.sites:
			if s.has("puntos"):
				if _polys_overlap(poly, s.puntos): return "pisa otro mercado"
				continue
			if Marketplace.inside(poly, s.pos) or Sites.edge_dist(s, c) < 0.0: return "pisa " + Sites.named(s.tipo)
			for i in poly.size():
				if Sites.edge_dist(s, poly[i]) < 1.0 or Walls.dist_to(poly[i], poly[(i + 1) % poly.size()], s.pos) < Sites.radius_of(s) + 0.5: return "pisa " + Sites.named(s.tipo)
	if fields:
		for f in fields.fields:
			var o: Array = Fields.outline(f)
			if _polys_overlap(poly, o): return "pisa un campo"
	return ""

static func _polys_overlap(a: Array, b: Array) -> bool:
	for q in b: if Marketplace.inside(a, q): return true
	for q in a: if Marketplace.inside(b, q): return true
	for i in a.size():
		var a0: Vector3 = a[i]
		var a1: Vector3 = a[(i + 1) % a.size()]
		for j in b.size():
			if Walls.cross_t(a0, a1, b[j], b[(j + 1) % b.size()], 0.0) >= 0.0: return true
	return false

static func _dist_edges(poly: Array, p: Vector3) -> float:
	var d := INF
	for i in poly.size(): d = minf(d, Walls.dist_to(poly[i], poly[(i + 1) % poly.size()], p))
	return d

## Traza el mercado con esta forma (el mouse y las sondas). Devuelve su id o -1 (y el porqué en `why_not`).
func place(poly: Array) -> int:
	var on_ground: Array = poly.map(func(q): return Vector3(q.x, terrain.ground_height(q.x, q.z), q.z))
	if Marketplace.signed_area(on_ground) < 0.0: on_ground.reverse()   # siempre en el mismo sentido
	why_not = check(on_ground)
	if why_not != "": return -1
	var id := sites.place_market(on_ground)
	var s := sites.get_site(id)
	var cut: Array = []
	if harvest:
		for i in harvest.nodes.size():
			if harvest.gone.has(i): continue
			var n: Dictionary = harvest.nodes[i]
			if not n.tipo in ["arbol", "roca"]: continue
			var at: Vector3 = n.get("c", n.pos)
			if Marketplace.inside(on_ground, at) or _dist_edges(on_ground, at) < float(n.get("r", 0.5)) + 0.6: cut.append(i)
		if not cut.is_empty():
			var mine: Array = cut.filter(func(i): return not harvest.marked.has(i))
			harvest.mark(cut, true)
			sites.set_clearing(id, cut, mine)
	Events.say("Mercado trazado: %d m², %d puestos. Los peones le van a llevar %d troncos." % [int(Marketplace.area(on_ground)), int(s.get("puestos_n", 0)), int(Sites.pide_of(s).get("madera", 0))], "info")
	placed.emit(id)
	return id

func confirm() -> bool:
	var shape := preview_shape(pts, aim)
	if shape.size() < 3: return false
	if place(shape) >= 0:
		set_active(false)
		return true
	Events.say("Acá no se puede trazar el mercado: " + why_not + ".", "warning")
	return false

func mark(p: Vector3) -> void:
	if p == Vector3.INF or pts.size() >= Marketplace.MAX_POINTS: return
	if not pts.is_empty() and Walls.length_of(pts[-1], p) < Marketplace.MIN_EDGE: return
	pts.append(Vector3(p.x, terrain.ground_height(p.x, p.z), p.z))
	_key = ""

func _ground_under_mouse(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _unhandled_input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]: confirm()
		elif event.keycode == KEY_ESCAPE: set_active(false)
		else: return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		aim = _ground_under_mouse(event.position)
		mouse_at = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if pts.is_empty(): set_active(false)
			else: pts.pop_back()
			_key = ""
		else:
			aim = _ground_under_mouse(event.position)
			if event.double_click: confirm()
			elif aim != Vector3.INF:
				if pts.size() >= 3 and Walls.length_of(pts[0], aim) < Marketplace.SNAP_CLOSE: confirm()   # sobre el primer punto: cierra
				else: mark(aim)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not active: return
	var key := "%s|%s" % [str(pts.size()), str(aim.snapped(Vector3.ONE * 0.25)) if aim != Vector3.INF else "-"]
	if key == _key: return
	_key = key
	refresh_preview()

## La vista previa: los lados, el que cierra (tenue), los puntitos de los puestos y la cuenta. Las sondas la llaman.
func refresh_preview() -> void:
	var shape := preview_shape(pts, aim)
	_draw_pins()
	if shape.size() < 2:
		_hide()
		_hint.text = hint_text(pts.size(), 0, 0.0, "")
		return
	var closed := shape.size() >= 3
	why_not = check(shape) if closed else ""
	valid = closed and why_not == ""
	preview_slots = Marketplace.slots(shape) if closed and Marketplace.shape_why(shape) == "" else []
	_draw_lines(shape)
	var mm := _dots.multimesh
	mm.visible_instance_count = mini(preview_slots.size(), MAX_DOTS)
	for i in mm.visible_instance_count:
		var q: Vector3 = preview_slots[i][0]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(q.x, terrain.ground_height(q.x, q.z) + 0.25, q.z)))
	var area := Marketplace.area(shape) if closed else 0.0
	_label.visible = false
	var doors: Array = []   # las entradas de la cerca: el medio de cada lado de más de 7 m
	if closed:
		for i in shape.size():
			var a: Vector3 = shape[i]
			var b: Vector3 = shape[(i + 1) % shape.size()]
			if Walls.length_of(a, b) > 7.0: doors.append(a.lerp(b, 0.5))
	_doors.multimesh.visible_instance_count = mini(doors.size(), MAX_DOTS)
	for i in _doors.multimesh.visible_instance_count:
		var q: Vector3 = doors[i]
		_doors.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(q.x, terrain.ground_height(q.x, q.z) + 0.3, q.z)))
	_tip.text = tip_text(pts.size(), preview_slots.size(), why_not)
	var at := mouse_at
	if at.x < 0.0 and aim != Vector3.INF and get_viewport().get_camera_3d(): at = get_viewport().get_camera_3d().unproject_position(aim)   # las sondas: donde estaría el mouse
	_tip.position = at + Vector2(22, 8)
	_tip.visible = aim != Vector3.INF
	_hint.text = hint_text(pts.size(), preview_slots.size(), area, why_not)

func _draw_pins() -> void:
	var mm := _pins.multimesh
	mm.visible_instance_count = mini(pts.size(), MAX_DOTS)
	for i in mm.visible_instance_count:
		var p: Vector3 = pts[i]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, terrain.ground_height(p.x, p.z) + 0.3, p.z)))

## Los lados como cintas sobre el terreno: los puestos, firmes; el que cierra hasta el primer punto, tenue.
func _draw_lines(shape: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ok := Color(1, 1, 1, 0.95) if valid or shape.size() < 3 else Color(1.0, 0.45, 0.35, 0.95)
	var faint := Color(ok.r, ok.g, ok.b, 0.55)
	var n := shape.size()
	var with_mouse := n > pts.size()   # la forma lleva el mouse como último punto
	for i in n:
		if i == n - 1 and n < 3: break
		var a: Vector3 = shape[i]
		var b: Vector3 = shape[(i + 1) % n]
		var col := faint if with_mouse and i >= n - 2 else ok   # los dos lados que tocan el mouse: lo que quedaría, tenue
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := Vector3(-dir.z, 0, dir.x) * 0.14
		var l := Walls.length_of(a, b)
		var k := maxi(int(floor(l / 1.5)), 1)   # punteada: 0,9 m de raya y 0,6 de hueco
		for j in k:
			var p0 := a.lerp(b, float(j) / k)
			var p1 := a.lerp(b, (float(j) + 0.6) / k)
			var y0 := terrain.ground_height(p0.x, p0.z) + 0.2
			var y1 := terrain.ground_height(p1.x, p1.z) + 0.2
			var q := [Vector3(p0.x - side.x, y0, p0.z - side.z), Vector3(p1.x - side.x, y1, p1.z - side.z), Vector3(p1.x + side.x, y1, p1.z + side.z), Vector3(p0.x + side.x, y0, p0.z + side.z)]
			for v in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.add_vertex(q[v])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	_lines.mesh = st.commit()
	_lines.material_override = mat
	_lines.visible = true
