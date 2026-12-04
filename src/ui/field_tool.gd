class_name FieldTool
extends CanvasLayer
## Trazar un campo (la siembra, parte 3: panel 1 de docs/referencias/fase11/siembra_6_interfaz.jpg),
## como en Manor Lords: desde el panel de la granja o con la tecla C. Sin apretar, un campo de
## DEFAULT × DEFAULT celdas sigue al mouse; apretando y arrastrando se lo traza de esquina a esquina,
## de a celdas de 4 m (de FIELD_MIN a FIELD_MAX por lado). Cada celda va pintada por su fertilidad
## (verde buena, amarilla regular, roja pobre), el borde verde si se puede y rojo si no (y por qué), y
## el tamaño en el medio ("7 × 7"). R lo gira 15°; clic derecho o Esc salen. Tiene que caer en el
## área de una granja (Sites.BUILDINGS.granja.area): es la que lo trabaja (Fields.next_job).

const DEFAULT: int = 6
const MAX_SLOPE: float = 10.0
const TURN: float = PI / 12.0
const GOOD: float = 0.65          ## fertilidad buena desde acá (verde) …
const FAIR: float = 0.4           ## … regular desde acá (amarilla); abajo, pobre (roja)
const DRAG_MIN: float = 1.5       ## un arrastre más corto que esto es un clic: pone el de DEFAULT

var fields: Fields = null
var sites: Sites = null
var harvest: Harvest = null
var terrain: TerrainData = null
var blocked: Array = []            ## lo que no se pisa: el campamento y la plaza [centro, radio, qué]
var ceiling_of: Callable = Callable()   ## la fertilidad del mapa en una celda (PeopleSim.soil_ceiling)
var others: Array = []             ## las otras herramientas (se apagan al prender esta)
var active := false
var yaw: float = 0.0
var anchor := Vector3.INF          ## la esquina donde se apretó
var _dragging := false             ## el arrastre empezó con el mouse (no lo pusieron las sondas)
var aim := Vector3.INF             ## el suelo bajo el mouse
var why_not := ""
var valid := false
var plan := {}                     ## el rectángulo que se pondría: {c, w, h}
var _ghost: MeshInstance3D = null
var _edge: MeshInstance3D = null
var _size: Label3D = null
var _hint: Label = null
var _cells_mat: StandardMaterial3D = null
var _ok_edge: StandardMaterial3D = null
var _bad_edge: StandardMaterial3D = null
var _key := ""

func setup(p_fields: Fields, p_sites: Sites, p_harvest: Harvest, p_terrain: TerrainData, p_blocked: Array, p_ceiling: Callable, world: Node3D) -> void:
	fields = p_fields
	sites = p_sites
	harvest = p_harvest
	terrain = p_terrain
	blocked = p_blocked
	ceiling_of = p_ceiling
	layer = 41
	_cells_mat = StandardMaterial3D.new()
	_cells_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cells_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cells_mat.vertex_color_use_as_albedo = true
	_cells_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ok_edge = _edge_mat(Color(0.45, 1.0, 0.45))
	_bad_edge = _edge_mat(Color(1.0, 0.32, 0.25))
	_ghost = MeshInstance3D.new()
	_ghost.name = "CampoFantasma"
	_ghost.material_override = _cells_mat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	world.add_child(_ghost)
	_edge = MeshInstance3D.new()
	_edge.name = "CampoBorde"
	_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_edge.visible = false
	world.add_child(_edge)
	_size = Label3D.new()
	_size.name = "CampoTamano"
	_size.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_size.font_size = 120
	_size.pixel_size = 0.02
	_size.outline_size = 26
	_size.outline_modulate = Color(0.12, 0.08, 0.04, 0.9)
	_size.no_depth_test = true
	if UIStyle.title_font(): _size.font = UIStyle.title_font()
	_size.visible = false
	world.add_child(_size)
	_build_hint()

func _edge_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func set_active(on: bool) -> void:
	active = on
	anchor = Vector3.INF
	_key = ""
	_hint.visible = on
	_ghost.visible = false
	_edge.visible = false
	_size.visible = false
	if on:
		for t in others:
			if t.get("active"): t.set_active(false)

# ── Lo puro ─────────────────────────────────────────────────────────────────

## El rectángulo de un arrastre (puro): de la esquina `a` hacia `b`, girado `yaw`, de a celdas y entre
## FIELD_MIN y FIELD_MAX por lado; la esquina `a` queda donde se apretó. {c (centro), w, h}.
static func rect_from(a: Vector3, b: Vector3, p_yaw: float) -> Dictionary:
	var basis := Basis(Vector3.UP, p_yaw)
	var d := basis.inverse() * (b - a)
	var cm := PeopleBalance.CELL_M
	var w := clampi(int(round(absf(d.x) / cm)), PeopleBalance.FIELD_MIN, PeopleBalance.FIELD_MAX)
	var h := clampi(int(round(absf(d.z) / cm)), PeopleBalance.FIELD_MIN, PeopleBalance.FIELD_MAX)
	var sx := 1.0 if d.x >= 0.0 else -1.0
	var sz := 1.0 if d.z >= 0.0 else -1.0
	return {"c": a + basis * Vector3(sx * w * cm * 0.5, 0.0, sz * h * cm * 0.5), "w": w, "h": h}

## El color de la fertilidad de una celda (puro): verde buena, amarilla regular, roja pobre.
static func fertility_color(v: float) -> Color:
	if v >= GOOD: return Color(0.42, 0.85, 0.30)
	if v >= FAIR: return Color(0.95, 0.80, 0.25)
	return Color(0.92, 0.32, 0.22)

## ¿Lo alcanza una granja? (puro) El centro del campo, dentro del área de alguna (puesta o lista).
static func farm_reaches(list: Array, c: Vector3) -> bool:
	for s in list:
		var info: Dictionary = Sites.BUILDINGS.get(String(s.tipo), {})
		if not info.get("granja", false): continue
		if Vector2(s.pos.x - c.x, s.pos.z - c.z).length() <= float(info.get("area", 0.0)): return true
	return false

## Lo que dice la ayuda (puro).
static func hint_text(w: int, h: int, why: String) -> String:
	var size := "%d × %d celdas (%d × %d m)" % [w, h, w * int(PeopleBalance.CELL_M), h * int(PeopleBalance.CELL_M)]
	var how := "arrastrá de esquina a esquina · R gira · clic derecho sale"
	if why != "": return "Campo de %s · NO: %s · %s" % [size, why, how]
	return "Campo de %s · verde: tierra buena, amarilla: regular, roja: pobre · %s" % [size, how]

# ── Con el mundo ────────────────────────────────────────────────────────────

## ¿Se puede trazar ahí? "" si se puede; si no, por qué (el suelo, lo que pisa, la granja).
func check(c: Vector3, w: int, h: int) -> String:
	var ground := func(p: Vector3) -> String:
		if terrain.is_water(p.x, p.z) or terrain.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
		if terrain.slope_deg(p.x, p.z) > MAX_SLOPE: return "mucha pendiente"
		return ""
	var r := Vector2(w, h).length() * PeopleBalance.CELL_M * 0.5
	var blockers: Array = []
	for bk in blocked: blockers.append([bk[0], bk[1], String(bk[2]) if bk.size() > 2 else "el campamento"])   # los del campamento vienen sin nombre
	for s in sites.sites: blockers.append([s.pos, float(Sites.BUILDINGS[s.tipo].radio) + 1.0, "una obra"])
	if harvest:
		for i in harvest.nodes.size():
			if harvest.gone.has(i): continue
			var hp: Vector3 = harvest.nodes[i].pos
			if absf(hp.x - c.x) > r + 3.0 or absf(hp.z - c.z) > r + 3.0: continue
			var what := "árboles o rocas: cosechalos primero"   # las matas de bayas y los lugares de pesca, también (el revisor: quedaban entre los surcos)
			match String(harvest.nodes[i].tipo):
				"bayas": what = "matas de bayas"
				"pesca": what = "un lugar de pesca"
			blockers.append([hp, float(harvest.nodes[i].get("r", 0.5)), what])
	var why := fields.check(c, yaw, w, h, ground, blockers)
	if why != "": return why
	if not farm_reaches(sites.sites, c): return "lejos de una granja: tiene que estar a menos de %d m de una" % int(Sites.BUILDINGS.granja.area)
	return ""

## Traza el campo si se puede (lo usan el mouse y las sondas). Devuelve su id o -1.
func place(c: Vector3, w: int, h: int) -> int:
	why_not = check(c, w, h)
	if why_not != "": return -1
	var id := fields.add(Vector3(c.x, terrain.ground_height(c.x, c.z), c.z), yaw, w, h)
	var f := fields.get_field(id)
	var names: PackedStringArray = []
	for crop in f.plan: names.append(String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop)))
	Events.say("Campo trazado: %d por %d celdas. La rotación (%s) se cambia en su panel." % [w, h, ", ".join(names)], "info")   # la letra de los avisos no tiene el signo de por
	return id

func _ground_under_mouse(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

## El rectángulo de ahora: arrastrando, de la esquina al mouse; si no, el de DEFAULT centrado.
func current() -> Dictionary:
	if aim == Vector3.INF: return {}
	if anchor != Vector3.INF and Vector2(aim.x - anchor.x, aim.z - anchor.z).length() >= DRAG_MIN:
		return rect_from(anchor, aim, yaw)
	return {"c": aim, "w": DEFAULT, "h": DEFAULT}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_C:
			if not active and not _has_farm():
				Events.say("Primero una granja: los campos los trabaja la granja más cerca.", "warning")
			else:
				set_active(not active)
			get_viewport().set_input_as_handled()
		elif active and event.keycode == KEY_R:
			yaw = fposmod(yaw + TURN, TAU)
			get_viewport().set_input_as_handled()
		elif active and event.keycode == KEY_ESCAPE:
			set_active(false)
			get_viewport().set_input_as_handled()
		return
	if not active: return
	if event is InputEventMouseMotion:
		aim = _ground_under_mouse(event.position)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # la rueda sigue siendo de la cámara (el revisor)
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			set_active(false)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			aim = _ground_under_mouse(event.position)
			if event.pressed:
				anchor = aim
				_dragging = true
			else:
				var r := current()
				anchor = Vector3.INF
				_dragging = false
				if not r.is_empty():
					if place(r.c, int(r.w), int(r.h)) >= 0: set_active(false)
					else: Events.say("Acá no se puede trazar: " + why_not + ".", "warning")
		get_viewport().set_input_as_handled()

func _has_farm() -> bool:
	for s in sites.sites:
		if Sites.BUILDINGS[s.tipo].get("granja", false): return true
	return false

func _process(_delta: float) -> void:
	if not active: return
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false   # se soltó encima de un panel (lo tomó la interfaz): el arrastre se corta (el revisor)
		anchor = Vector3.INF
	plan = current()
	if plan.is_empty():
		_ghost.visible = false
		_edge.visible = false
		_size.visible = false
		return
	var c: Vector3 = plan.c
	var key := "%s|%d|%d|%.3f" % [str(c.snapped(Vector3.ONE * 0.25)), int(plan.w), int(plan.h), yaw]
	if key == _key: return
	_key = key
	why_not = check(c, int(plan.w), int(plan.h))
	valid = why_not == ""
	_draw(c, int(plan.w), int(plan.h))
	_hint.text = hint_text(int(plan.w), int(plan.h), why_not)

func _height(p: Vector3) -> float:
	return terrain.ground_height(p.x, p.z)

## La grilla pintada por la fertilidad, el borde y el tamaño.
func _draw(c: Vector3, w: int, h: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var cm := PeopleBalance.CELL_M
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := 0.18   # el hueco entre celda y celda: la grilla de la referencia
	for i in w:
		for j in h:
			var x0 := (i - w * 0.5) * cm
			var z0 := (j - h * 0.5) * cm
			var mid: Vector3 = c + b * Vector3(x0 + cm * 0.5, 0.0, z0 + cm * 0.5)
			var cell := FieldSoil.cell_of(mid)
			var top := float(ceiling_of.call(cell)) if ceiling_of.is_valid() else 1.0
			var v := fields.soil.value(cell, top) if fields else top
			var col := fertility_color(v)
			col.a = 0.42
			var pts: Array = []
			for k in [Vector2(inset, inset), Vector2(cm - inset, inset), Vector2(cm - inset, cm - inset), Vector2(inset, cm - inset)]:
				var wp: Vector3 = c + b * Vector3(x0 + k.x, 0.0, z0 + k.y)
				pts.append(Vector3(wp.x, _height(wp) + 0.14, wp.z))
			for n in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.add_vertex(pts[n])
	_ghost.mesh = st.commit()
	_ghost.visible = true
	# El borde: una cinta en el suelo alrededor, que brilla verde o roja
	var es := SurfaceTool.new()
	es.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cs := Fields.corners(c, yaw, w, h)
	for k in 4:
		var a: Vector3 = cs[k]
		var bb: Vector3 = cs[(k + 1) % 4]
		var n := maxi(1, int(a.distance_to(bb) / 2.0))
		var side := (bb - a).normalized().cross(Vector3.UP) * 0.22
		for s in n:
			var p0 := a.lerp(bb, float(s) / n)
			var p1 := a.lerp(bb, float(s + 1) / n)
			var q := [p0 - side, p1 - side, p1 + side, p0 + side]
			for v in [0, 1, 2, 0, 2, 3]:
				var pp: Vector3 = q[v]
				es.add_vertex(Vector3(pp.x, _height(pp) + 0.2, pp.z))
	_edge.mesh = es.commit()
	_edge.material_override = _ok_edge if valid else _bad_edge
	_edge.visible = true
	_size.text = "%d × %d" % [w, h]
	_size.modulate = Color(0.85, 1.0, 0.8) if valid else Color(1.0, 0.75, 0.7)
	_size.position = Vector3(c.x, _height(c) + 1.2, c.z)
	_size.visible = true

func _build_hint() -> void:
	_hint = Label.new()
	_hint.name = "AyudaCampo"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -420.0
	_hint.offset_right = 420.0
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
