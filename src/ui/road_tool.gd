class_name RoadTool
extends CanvasLayer
## Trazar un camino (13a; panel 1 de docs/referencias/fase13/caminos_2_interfaz.jpg), como en Manor
## Lords: con la R (o el botón de la barra) y clics sobre el terreno. Cada clic pone un punto; la
## curva pasa por todos y por el mouse (Roads.curve). El primero y el último se pegan al fin de otro
## camino, al medio de uno (queda un cruce) o a la puerta de una obra, con un aro que brilla. Terminar
## en uno de esos lo traza solo; si no, Enter o doble clic. Clic derecho borra el último punto (sin
## puntos, sale); Esc sale. Con un camino trazado la herramienta sigue prendida para el siguiente.
## La R es de esta herramienta solo cuando no hay otra prendida: con construir o campos, la R sigue
## girando lo que se pone (los `_unhandled_input` van del último nodo al primero, así que esta la
## recibe antes y la deja pasar).
## Los árboles y rocas que pisa no lo impiden: quedan marcados para talar y ese tramo espera.

const ICON := "road_tool"

var roads: Roads = null
var sites: Sites = null
var harvest: Harvest = null
var fields: Fields = null
var terrain: TerrainData = null
var blocked: Array = []            ## lo que no se pisa: el campamento y las ruinas [centro, radio, qué]
var others: Array = []             ## las otras herramientas (se apagan al prender esta)
var rotating: Array = []           ## las que giran con la R (construir y campos): prendida una, la R es de ella
var active := false
var pts: Array = []                ## los puntos marcados
var start := {}                    ## a qué se pegó el primero (Roads.snap)
var _last_snap := {}               ## a qué se pegó el último punto marcado
var aim := Vector3.INF             ## el suelo bajo el mouse (pegado)
var aim_snap := {}                 ## a qué se pegó el mouse
var path := PackedVector3Array()   ## la curva que se ve
var why_not := ""
var valid := false
var _ghost: MeshInstance3D = null
var _pins: MultiMeshInstance3D = null
var _ring: MeshInstance3D = null
var _size: Label3D = null
var _hint: Label = null
var _ok_mat: StandardMaterial3D = null
var _bad_mat: StandardMaterial3D = null
var _key := ""
var _berries: Array = []           ## [[pos, radio]] de las matas de bayas (no se mueven ni se van): una vez
var _berries_done := false
var _next_check := 0               ## ms: la curva se revisa como mucho cada CHECK_MS mientras se mueve el mouse
const CHECK_MS: int = 60

func setup(p_roads: Roads, p_sites: Sites, p_harvest: Harvest, p_fields: Fields, p_terrain: TerrainData, p_blocked: Array, world: Node3D) -> void:
	roads = p_roads
	sites = p_sites
	harvest = p_harvest
	fields = p_fields
	terrain = p_terrain
	blocked = p_blocked
	layer = 41
	_ok_mat = _ghost_mat(Color(0.45, 1.0, 0.45, 0.42))
	_bad_mat = _ghost_mat(Color(1.0, 0.32, 0.25, 0.42))
	_ghost = MeshInstance3D.new()
	_ghost.name = "CaminoFantasma"
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	world.add_child(_ghost)
	var pin := SphereMesh.new()   # los puntos: alfileres de bronce
	pin.radius = 0.32
	pin.height = 0.64
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pin
	mm.instance_count = 64
	mm.visible_instance_count = 0
	_pins = MultiMeshInstance3D.new()
	_pins.name = "CaminoPuntos"
	_pins.multimesh = mm
	_pins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pins.material_override = _glow(Color(0.95, 0.72, 0.36))
	world.add_child(_pins)
	var torus := TorusMesh.new()   # el aro de pegado
	torus.inner_radius = 1.35
	torus.outer_radius = 1.7
	_ring = MeshInstance3D.new()
	_ring.name = "CaminoPegado"
	_ring.mesh = torus
	_ring.material_override = _glow(Color(1.0, 0.88, 0.45))
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	world.add_child(_ring)
	_size = Label3D.new()
	_size.name = "CaminoLargo"
	_size.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_size.font_size = 110
	_size.pixel_size = 0.02
	_size.outline_size = 26
	_size.outline_modulate = Color(0.12, 0.08, 0.04, 0.9)
	_size.no_depth_test = true
	if UIStyle.title_font(): _size.font = UIStyle.title_font()
	_size.visible = false
	world.add_child(_size)
	_build_hint()

func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.5
	return m

func set_active(on: bool) -> void:
	active = on
	pts.clear()
	start = {}
	aim = Vector3.INF
	aim_snap = {}
	path = PackedVector3Array()
	_key = ""
	_hint.visible = on
	_hide_all()
	if on:
		_hint.text = hint_text(0, 0.0, "")
		for t in others:
			if t.get("active"): t.set_active(false)

func _hide_all() -> void:
	_ghost.visible = false
	_ring.visible = false
	_size.visible = false
	_pins.multimesh.visible_instance_count = 0

# ── Lo puro ─────────────────────────────────────────────────────────────────

## Lo que dice la ayuda (puro): según cuántos puntos hay, el largo y el porqué si no se puede.
static func hint_text(marked: int, length: float, why: String) -> String:
	var no := "" if why == "" else "NO: %s · " % why
	match marked:
		0: return no + "Clic donde empieza el camino: se pega a otro camino o a un lado de una obra · Esc sale"
		1: return no + "Camino de %d m · clic para seguir · terminalo en otro camino o junto a una obra, o con doble clic · clic derecho borra el punto" % int(round(length))
	return no + "Camino de %d m · clic para seguir · Enter o doble clic lo traza · clic derecho borra el último punto" % int(round(length))

## ¿La R prende esta herramienta? (puro) Solo si no hay otra prendida: con construir o campos, la R
## gira lo que se pone.
static func takes_r(others_active: Array) -> bool:
	return not others_active.any(func(x): return bool(x))

## Los puntos de la curva que se ve (puro): los marcados y el mouse, si no cae sobre el último.
static func preview_points(marked: Array, at: Vector3) -> Array:
	var out := marked.duplicate()
	if at != Vector3.INF and (out.is_empty() or Vector2(at.x - out[-1].x, at.z - out[-1].z).length() >= Roads.MIN_GAP): out.append(at)
	return out

# ── Con el mundo ────────────────────────────────────────────────────────────

## Adónde se pega en las obras: un lado de cada una (Sites.sides_of; antes solo la puerta),
## [[Vector3, id de la obra, lado]]: el más cerca de `near` (Sites.side_near), o los cuatro si no hay
## `near`. Roads.snap se queda con la más cerca del mouse.
func doors(near: Vector3 = Vector3.INF) -> Array:
	var out: Array = []
	if sites:
		for s in sites.sites:
			if Walls.is_wall(String(s.tipo)): continue   # a un muro no se le pega un camino (7-dic)
			var sides := Sites.sides_of(s)
			if near == Vector3.INF:
				for k in sides.size():
					if Sites.side_open(s, k): out.append([sides[k], int(s.id), k])   # sobre una pila o la huerta, no (el revisor del 6-dic)
			else:
				var k := Sites.side_near(s, near)
				out.append([sides[k], int(s.id), k])
	return out

func snap_at(p: Vector3) -> Dictionary:
	return roads.snap(p, doors(p)) if roads else {"tipo": "", "pos": p}

## ¿Se puede trazar esta curva? "" si se puede; si no, por qué.
func check(p: PackedVector3Array, ends: Array) -> String:
	var ground := func(q: Vector3) -> String:
		if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
		if terrain.slope_deg(q.x, q.z) > Roads.MAX_SLOPE: return "mucha pendiente"
		return ""
	var blockers: Array = []
	for bk in blocked: blockers.append([bk[0], float(bk[1]), String(bk[2]) if bk.size() > 2 else "el campamento"])
	if sites:
		for s in sites.sites:
			if Walls.is_wall(String(s.tipo)): continue   # la empalizada (7-dic): el camino la cruza; sin portón, la gente rodea
			blockers.append([s.pos, Sites.radius_of(s) + Roads.CLEAR, "una obra"])
	if harvest:
		if not _berries_done:
			_berries_done = true
			for n in harvest.nodes:
				if n.tipo == "bayas": _berries.append([n.pos, float(n.get("r", 0.5)) + 0.2])
		var box := Roads.box_of(p, Roads.HALF + 2.0)
		for b in _berries:
			if box.has_point(Vector2(b[0].x, b[0].z)): blockers.append([b[0], b[1], "matas de bayas"])
	var outlines: Array = fields.fields.map(func(f): return Fields.outline(f)) if fields else []
	return roads.check(p, ground, blockers, outlines, ends)

## Los árboles y rocas en pie cerca de la curva: [[id, pos, radio]] (para Roads.add).
func trees_near(p: PackedVector3Array) -> Array:
	var out: Array = []
	if harvest == null: return out
	var box := Roads.box_of(p, Roads.HALF + 3.0)
	for i in harvest.nodes.size():
		if harvest.gone.has(i): continue
		var n: Dictionary = harvest.nodes[i]
		if not n.tipo in ["arbol", "roca"]: continue
		var at: Vector3 = n.get("c", n.pos)
		if box.has_point(Vector2(at.x, at.z)): out.append([i, at, float(n.get("r", 0.5))])
	return out

## Traza el camino por estos puntos si se puede (lo usan el mouse y las sondas). `ends`: a qué se
## pegaron las puntas (Roads.snap; {} si a nada). Devuelve su id o -1 (y el porqué en `why_not`).
func place(ctrl: Array, ends: Array) -> int:
	var p := Roads.curve(ctrl)
	why_not = check(p, ends)
	if why_not != "": return -1
	var on_ground := PackedVector3Array()
	for q in p: on_ground.append(Vector3(q.x, terrain.ground_height(q.x, q.z), q.z))
	var out := roads.add(on_ground, ends, trees_near(on_ground), harvest.marked if harvest else {})
	var cut: Array = out.talar
	if harvest and not cut.is_empty(): harvest.mark(cut, true)
	var r := roads.get_road(int(out.id))
	var msg := "Camino trazado: %d m. Los peones lo apisonan." % int(round(Roads.length_of(r.puntos)))
	if not cut.is_empty(): msg += " %s en el camino: %s para talar." % ["Un árbol o roca" if cut.size() == 1 else "%d árboles o rocas" % cut.size(), "queda marcado" if cut.size() == 1 else "quedan marcados"]
	Events.say(msg, "info")
	return int(out.id)

## Traza lo marcado (Enter, doble clic, o al terminar en un camino o una puerta). true si se trazó.
func confirm() -> bool:
	var ctrl := preview_points(pts, aim)
	if ctrl.size() < 2: return false
	var end_snap: Dictionary = aim_snap if ctrl.size() > pts.size() else _last_snap
	if place(ctrl, [start, end_snap]) >= 0:
		pts.clear()
		start = {}
		_last_snap = {}
		_key = ""
		return true
	Events.say("Acá no se puede trazar el camino: " + why_not + ".", "warning")
	return false

## Pone un punto (el mouse y las sondas): pegado a lo que haya cerca.
func mark(p: Vector3) -> void:
	if p == Vector3.INF or pts.size() >= 60: return
	var sn := snap_at(p)
	var at: Vector3 = sn.pos
	if not pts.is_empty() and Vector2(at.x - pts[-1].x, at.z - pts[-1].z).length() < Roads.MIN_GAP: return
	pts.append(at)
	if pts.size() == 1: start = sn if String(sn.tipo) != "" else {}
	_last_snap = sn if String(sn.tipo) != "" else {}
	_key = ""

func _ground_under_mouse(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _aim_at(screen: Vector2) -> void:
	var g := _ground_under_mouse(screen)
	aim_snap = snap_at(g) if g != Vector3.INF else {}
	aim = Vector3(aim_snap.pos) if not aim_snap.is_empty() else Vector3.INF
	if String(aim_snap.get("tipo", "")) == "": aim_snap = {}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			if active:
				set_active(false)
				get_viewport().set_input_as_handled()
			elif takes_r(rotating.map(func(t): return t.get("active"))):
				set_active(true)
				get_viewport().set_input_as_handled()
		elif active and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			confirm()
			get_viewport().set_input_as_handled()
		elif active and event.keycode == KEY_ESCAPE:
			set_active(false)
			get_viewport().set_input_as_handled()
		return
	if not active: return
	if event is InputEventMouseMotion:
		_aim_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # la rueda sigue siendo de la cámara
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if pts.is_empty(): set_active(false)
			else:
				pts.pop_back()
				if pts.is_empty(): start = {}
				_last_snap = {}
			_key = ""
		else:
			_aim_at(event.position)
			if event.double_click:
				confirm()
			elif aim != Vector3.INF:
				var ends_on_something := not aim_snap.is_empty() and not pts.is_empty()
				if ends_on_something:   # terminó en un camino o en una puerta: lo traza
					confirm()
				else:
					mark(aim)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not active: return
	var ctrl := preview_points(pts, aim)
	var key := "%s|%s" % [str(ctrl.map(func(p): return Vector3(p).snapped(Vector3.ONE * 0.25))), str(aim_snap.get("tipo", ""))]
	if key == _key or Time.get_ticks_msec() < _next_check: return
	_key = key
	_next_check = Time.get_ticks_msec() + CHECK_MS
	_draw_pins()
	_draw_ring()
	path = Roads.curve(ctrl)
	if path.size() < 2:
		_ghost.visible = false
		_size.visible = false
		valid = false
		why_not = ""
		_hint.text = hint_text(pts.size(), 0.0, "")
		return
	var end_snap: Dictionary = aim_snap if ctrl.size() > pts.size() else _last_snap
	why_not = check(path, [start, end_snap])
	valid = why_not == ""
	_draw_ghost(path)
	var l := Roads.length_of(path)
	_size.text = "%d m" % int(round(l))
	_size.modulate = Color(0.85, 1.0, 0.8) if valid else Color(1.0, 0.75, 0.7)
	var mid := path[path.size() / 2]
	_size.position = Vector3(mid.x, terrain.ground_height(mid.x, mid.z) + 1.6, mid.z)
	_size.visible = true
	_hint.text = hint_text(maxi(pts.size(), 1), l, why_not)

func _draw_pins() -> void:
	var mm := _pins.multimesh
	mm.visible_instance_count = mini(pts.size(), mm.instance_count)
	for i in mm.visible_instance_count:
		var p: Vector3 = pts[i]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, terrain.ground_height(p.x, p.z) + 0.45, p.z)))

func _draw_ring() -> void:
	_ring.visible = not aim_snap.is_empty() and aim != Vector3.INF
	if _ring.visible: _ring.position = Vector3(aim.x, terrain.ground_height(aim.x, aim.z) + 0.25, aim.z)

## El fantasma: la cinta del ancho del camino sobre el terreno, verde si se puede, roja si no.
func _draw_ghost(p: PackedVector3Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, p.size()):
		var a := p[i - 1]
		var b := p[i]
		var sa := Roads.side_at(p, i - 1) * Roads.HALF
		var sb := Roads.side_at(p, i) * Roads.HALF
		var quad := [a - sa, b - sb, b + sb, a + sa]
		for v in [0, 1, 2, 0, 2, 3]:
			var q: Vector3 = quad[v]
			st.add_vertex(Vector3(q.x, terrain.ground_height(q.x, q.z) + 0.22, q.z))
	_ghost.mesh = st.commit()
	_ghost.material_override = _ok_mat if valid else _bad_mat
	_ghost.visible = true

func _build_hint() -> void:
	_hint = Label.new()
	_hint.name = "AyudaCamino"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -360.0
	_hint.offset_right = 360.0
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
