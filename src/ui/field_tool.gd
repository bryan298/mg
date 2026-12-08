class_name FieldTool
extends CanvasLayer
## Trazar un campo (la siembra, parte 3: panel 1 de docs/referencias/fase11/siembra_6_interfaz.jpg),
## como en Manor Lords: con cuatro esquinas (docs/SIEMBRA.md, sección 8). Desde el panel de la granja
## o con la tecla C. Los dos primeros clics son el frente (los surcos corren paralelos a él); el
## tercero y el cuarto cierran la figura, que puede ser cualquier cuadrilátero convexo. Con las cuatro
## puestas, cada esquina se arrastra para ajustarla, y Enter o un clic adentro lo traza. Arrastrar de
## entrada traza un rectángulo de esquina a esquina (R lo gira 15°), que también se ajusta.
## Las esquinas se pegan a las de los otros campos y a sus bordes, para que queden juntos sin huecos.
## Cada celda va pintada por su fertilidad (verde buena, amarilla regular, roja pobre), el borde verde
## si se puede y rojo si no (y por qué), y las celdas en el medio. Clic derecho borra la última
## esquina (sin esquinas, sale); Esc sale. Tiene que caer en el área de una granja
## (Sites.BUILDINGS.granja.area): es la que lo trabaja (Fields.next_job).

const MAX_SLOPE: float = 10.0
const TURN: float = PI / 12.0
const GOOD: float = 0.65          ## fertilidad buena desde acá (verde) …
const FAIR: float = 0.4           ## … regular desde acá (amarilla); abajo, pobre (roja)
const DRAG_MIN: float = 1.5       ## un arrastre más corto que esto es un clic: marca una esquina
const SNAP_CORNER: float = 3.0    ## una esquina se pega a la de otro campo desde acá …
const SNAP_EDGE: float = 2.0      ## … y a su borde desde acá
const HANDLE_R: float = 2.0       ## qué tan cerca de una esquina hay que apretar para arrastrarla

var fields: Fields = null
var sites: Sites = null
var harvest: Harvest = null
var roads: Roads = null            ## los caminos (13a): un campo no va encima de uno
var terrain: TerrainData = null
var blocked: Array = []            ## lo que no se pisa: el campamento y la plaza [centro, radio, qué]
var ceiling_of: Callable = Callable()   ## la fertilidad del mapa en una celda (PeopleSim.soil_ceiling)
var others: Array = []             ## las otras herramientas (se apagan al prender esta)
var active := false
var yaw: float = 0.0               ## el giro del rectángulo que se arrastra (R)
var pts: Array = []                ## las esquinas marcadas (0 … 4)
var anchor := Vector3.INF          ## donde se apretó (un arrastre sin esquinas: el rectángulo)
var _dragging := false             ## el botón sigue apretado (lo apretó el mouse, no una sonda)
var _handle := -1                  ## la esquina que se arrastra
var aim := Vector3.INF             ## el suelo bajo el mouse (pegado a los otros campos)
var why_not := ""
var valid := false
var plan: Array = []               ## la figura que se ve ahora (2 a 4 puntos)
var _ghost: MeshInstance3D = null
var _edge: MeshInstance3D = null
var _handles: MultiMeshInstance3D = null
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
	# Las esquinas: estacas que brillan (se arrastran)
	var post := CylinderMesh.new()
	post.top_radius = 0.22
	post.bottom_radius = 0.3
	post.height = 1.4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = post
	mm.instance_count = 4
	mm.visible_instance_count = 0
	_handles = MultiMeshInstance3D.new()
	_handles.name = "CampoEsquinas"
	_handles.multimesh = mm
	_handles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_handles.material_override = _edge_mat(Color(1.0, 0.9, 0.55))
	world.add_child(_handles)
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
	pts.clear()
	anchor = Vector3.INF
	_dragging = false
	_handle = -1
	_key = ""
	_hint.visible = on
	_hide_all()
	if on:
		_hint.text = hint_text(0, 0, "")
		for t in others:
			if t.get("active"): t.set_active(false)

func _hide_all() -> void:
	_ghost.visible = false
	_edge.visible = false
	_size.visible = false
	_handles.multimesh.visible_instance_count = 0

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

## La figura que se ve con `marked` esquinas puestas y el mouse en `at` (puro): con una, el frente
## que se tira; con dos, el paralelogramo hacia el mouse (la cuarta esquina, adivinada); con tres, el
## mouse es la cuarta; con cuatro, las cuatro.
static func preview_of(marked: Array, at: Vector3) -> Array:
	match marked.size():
		0: return []
		1: return [] if at == Vector3.INF else [marked[0], at]
		2: return [] if at == Vector3.INF else [marked[0], marked[1], at, Vector3(marked[0]) + (at - Vector3(marked[1]))]
		3: return [] if at == Vector3.INF else [marked[0], marked[1], marked[2], at]
	return marked.slice(0, 4)

## Dónde cae una esquina (puro): pegada a la esquina de otro campo si está a menos de SNAP_CORNER, si
## no a su borde si está a menos de SNAP_EDGE, si no donde está el mouse. `outlines`: las esquinas de
## cada campo.
static func snap(p: Vector3, outlines: Array) -> Vector3:
	if p == Vector3.INF: return p
	var best := Vector3.INF
	var bd := SNAP_CORNER
	for o in outlines:
		for q in o:
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < bd:
				bd = d
				best = q
	if best != Vector3.INF: return Vector3(best.x, p.y, best.z)
	bd = SNAP_EDGE
	for o in outlines:
		for i in o.size():
			var a: Vector3 = o[i]
			var b: Vector3 = o[(i + 1) % o.size()]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
			var q := Vector2(a.x, a.z) + ab * t
			var d := q.distance_to(Vector2(p.x, p.z))
			if d < bd:
				bd = d
				best = Vector3(q.x, p.y, q.y)
	return best if best != Vector3.INF else p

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

## Lo que dice la ayuda (puro): según cuántas esquinas hay (-1: arrastrando un rectángulo), las celdas
## y el porqué si no se puede.
static func hint_text(marked: int, cells: int, why: String) -> String:
	var no := "" if why == "" else "NO: %s · " % why
	match marked:
		-1: return "Campo de %d celdas (%d m²) · %ssoltá y después ajustá las esquinas" % [cells, int(round(cells * PeopleBalance.CELL_M * PeopleBalance.CELL_M)), no]
		0: return no + "Marcá la primera esquina del frente: los surcos van a lo largo de él · o arrastrá un rectángulo (R gira)"
		1: return no + "Marcá la otra punta del frente · clic derecho borra la esquina"
		2: return no + "Marcá la tercera esquina · clic derecho borra la última"
		3: return no + "Marcá la última esquina · clic derecho borra la última"
	return "Campo de %d celdas (%d m²) · %sarrastrá una esquina para ajustarla · Enter o clic adentro lo traza" % [cells, int(round(cells * PeopleBalance.CELL_M * PeopleBalance.CELL_M)), no]

# ── Con el mundo ────────────────────────────────────────────────────────────

## ¿Se puede trazar esa figura? "" si se puede; si no, por qué (la figura, el suelo, lo que pisa, la granja).
func check_quad(q: Array) -> String:
	var ground := func(p: Vector3) -> String:
		if terrain.is_water(p.x, p.z) or terrain.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
		if terrain.slope_deg(p.x, p.z) > MAX_SLOPE: return "mucha pendiente"
		return ""
	var c := FieldShape.center(q)
	var r := 0.0
	for p in q: r = maxf(r, Vector2(p.x - c.x, p.z - c.z).length())
	var blockers: Array = []
	for bk in blocked: blockers.append([bk[0], bk[1], String(bk[2]) if bk.size() > 2 else "el campamento"])   # los del campamento vienen sin nombre
	for s in sites.sites: blockers.append_array(Sites.blockers_of(s, 1.0, "una obra"))   # un muro, a lo largo (7-dic)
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
	var why := fields.check_quad(q, ground, blockers)
	if why != "": return why
	if roads and roads.touches_quad(q): return "pisa un camino"
	if not farm_reaches(sites.sites, c): return "lejos de una granja: tiene que estar a menos de %d m de una" % int(Sites.BUILDINGS.granja.area)
	return ""

## El rectángulo de `w` × `h` celdas centrado en `c` con el giro de la herramienta (lo usan las sondas).
func check(c: Vector3, w: int, h: int) -> String:
	return check_quad(FieldShape.rect(c, yaw, w, h))

## Traza el campo si se puede (lo usan el mouse y las sondas). Devuelve su id o -1.
func place_quad(q: Array) -> int:
	why_not = check_quad(q)
	if why_not != "": return -1
	var on_ground: Array = q.map(func(p): return Vector3(p.x, terrain.ground_height(p.x, p.z), p.z))
	var id := fields.add_quad(on_ground)
	var f := fields.get_field(id)
	var names: PackedStringArray = []
	for crop in f.plan: names.append(String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop)))
	Events.say("Campo trazado: %d celdas. La rotación (%s) se cambia en su panel." % [Farming.cell_count(f), ", ".join(names)], "info")
	return id

func place(c: Vector3, w: int, h: int) -> int:
	return place_quad(FieldShape.rect(c, yaw, w, h))

func _ground_under_mouse(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _outlines() -> Array:
	return fields.fields.map(func(f): return Fields.outline(f)) if fields else []

## La figura de ahora: el rectángulo que se arrastra o las esquinas con el mouse.
func current() -> Array:
	if pts.is_empty() and anchor != Vector3.INF and aim != Vector3.INF and Vector2(aim.x - anchor.x, aim.z - anchor.z).length() >= DRAG_MIN:
		var r := rect_from(anchor, aim, yaw)
		return FieldShape.rect(r.c, yaw, int(r.w), int(r.h))
	return preview_of(pts, aim)

## Pone una esquina (el mouse y las sondas). Con cuatro, queda la figura para ajustar.
func mark(p: Vector3, stick: bool = true) -> void:
	if p == Vector3.INF or pts.size() >= 4: return
	pts.append(snap(p, _outlines()) if stick else p)
	if pts.size() == 4: pts = FieldShape.canonical(pts)
	_key = ""

## Traza la figura marcada (Enter, clic adentro). true si se trazó.
func confirm() -> bool:
	if pts.size() < 4: return false
	if place_quad(pts) >= 0:
		set_active(false)
		return true
	Events.say("Acá no se puede trazar: " + why_not + ".", "warning")
	return false

func _near_corner(p: Vector3) -> int:
	for i in pts.size():
		if Vector2(pts[i].x - p.x, pts[i].z - p.z).length() <= HANDLE_R: return i
	return -1

func _inside(p: Vector3) -> bool:
	if pts.size() < 4: return false
	return FieldShape.distance_to(pts, p) <= 0.0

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
			_key = ""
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
		aim = snap(_ground_under_mouse(event.position), _outlines())
		if _handle >= 0 and aim != Vector3.INF:
			pts[_handle] = aim
			_key = ""
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # la rueda sigue siendo de la cámara (el revisor)
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _handle >= 0:   # arrastrando una esquina: la suelta donde está (el revisor: borrar la que se arrastra rompía)
				_handle = -1
				pts = FieldShape.canonical(pts)
			elif _dragging and pts.is_empty():   # arrastrando el rectángulo: lo cancela, sin cerrar la herramienta
				_dragging = false
				anchor = Vector3.INF
			elif pts.is_empty(): set_active(false)
			else: pts.pop_back()
			_key = ""
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var raw := _ground_under_mouse(event.position)
			aim = snap(raw, _outlines())
			if event.pressed:
				if pts.size() == 4:
					_handle = _near_corner(raw)
					if _handle < 0 and raw != Vector3.INF and _inside(raw): confirm()
				else:
					anchor = aim
					_dragging = true
			else:
				if _handle >= 0:
					_handle = -1
					pts = FieldShape.canonical(pts)
				elif _dragging:
					_dragging = false
					var r := current()
					if pts.is_empty() and r.size() == 4:   # un arrastre: el rectángulo, para ajustar
						pts = FieldShape.canonical(r)
					else:
						mark(aim, false)   # `aim` ya viene pegado: pegarlo otra vez lo corría a otra esquina (el revisor)
					anchor = Vector3.INF
				_key = ""
		get_viewport().set_input_as_handled()

func _has_farm() -> bool:
	for s in sites.sites:
		if Sites.BUILDINGS[s.tipo].get("granja", false): return true
	return false

func _process(_delta: float) -> void:
	if not active: return
	if (_dragging or _handle >= 0) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false   # se soltó encima de un panel (lo tomó la interfaz): el arrastre se corta (el revisor)
		if _handle >= 0: pts = FieldShape.canonical(pts)
		_handle = -1
		anchor = Vector3.INF
	plan = current()
	var key := "%s|%s|%.3f" % [str(plan.map(func(p): return Vector3(p).snapped(Vector3.ONE * 0.25))), str(pts.size()), yaw]
	if key == _key: return
	_key = key
	_draw_handles()
	if plan.size() < 2:
		_ghost.visible = false
		_edge.visible = false
		_size.visible = false
		valid = false
		why_not = ""
		_hint.text = hint_text(pts.size(), 0, "")
		return
	var cells := 0
	if plan.size() == 4:
		why_not = FieldShape.why_bad(plan)
		var shape_ok := why_not == ""
		if shape_ok: why_not = check_quad(plan)
		valid = why_not == ""
		if shape_ok: cells = _draw_cells(plan)   # una figura que no sirve puede ser enorme (el mouse en el horizonte): solo el borde rojo
		else:
			_ghost.visible = false
			_size.visible = false
	else:
		why_not = ""
		valid = true
		_ghost.visible = false
		_size.visible = false
	_draw_edge(plan)
	var stage := -1 if pts.is_empty() and plan.size() == 4 else pts.size()   # sin esquinas y con figura: se arrastra un rectángulo
	_hint.text = hint_text(stage, cells if stage == 4 or stage == -1 else 0, why_not)

func _height(p: Vector3) -> float:
	return terrain.ground_height(p.x, p.z)

func _draw_handles() -> void:
	var mm := _handles.multimesh
	mm.visible_instance_count = pts.size()
	for i in pts.size():
		var p: Vector3 = pts[i]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, _height(p) + 0.7, p.z)))

## Las celdas de la figura pintadas por su fertilidad, recortadas al borde; devuelve cuántas son del campo.
func _draw_cells(q: Array) -> int:
	var c := FieldShape.canonical(q)
	var poly := FieldShape.local_poly(c)
	var shape := FieldShape.cells_of(poly)
	var origin: Vector3 = c[0]
	var b := Basis(Vector3.UP, FieldShape.yaw_of(c[0], c[1]))
	var cm := PeopleBalance.CELL_M
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := 0.18   # el hueco entre celda y celda: la grilla de la referencia
	for e in shape.draw:
		var cell: Vector2i = e[0]
		var owner: Vector2i = shape.cells[int(e[1])]
		var mid: Vector3 = origin + b * Vector3((owner.x + 0.5) * cm, 0.0, (owner.y + 0.5) * cm)
		var soil_cell := FieldSoil.cell_of(mid)
		var top := float(ceiling_of.call(soil_cell)) if ceiling_of.is_valid() else 1.0
		var col := fertility_color(fields.soil.value(soil_cell, top) if fields else top)
		col.a = 0.42
		var x0 := cell.x * cm
		var z0 := cell.y * cm
		var sq := PackedVector2Array([Vector2(x0 + inset, z0 + inset), Vector2(x0 + cm - inset, z0 + inset), Vector2(x0 + cm - inset, z0 + cm - inset), Vector2(x0 + inset, z0 + cm - inset)])
		var piece := FieldShape.clip(sq, poly)
		for k in range(1, piece.size() - 1):
			for v in [piece[0], piece[k], piece[k + 1]]:
				var wp: Vector3 = origin + b * Vector3(v.x, 0.0, v.y)
				st.set_color(col)
				st.add_vertex(Vector3(wp.x, _height(wp) + 0.14, wp.z))
	_ghost.mesh = st.commit()
	_ghost.visible = true
	var n: int = (shape.cells as Array).size()
	var mid_all := FieldShape.center(c)
	_size.text = "%d celdas" % n
	_size.modulate = Color(0.85, 1.0, 0.8) if valid else Color(1.0, 0.75, 0.7)
	_size.position = Vector3(mid_all.x, _height(mid_all) + 1.2, mid_all.z)
	_size.visible = true
	return n

## El borde: una cinta en el suelo por cada lado, que brilla verde o roja (con dos puntos, el frente).
func _draw_edge(q: Array) -> void:
	var es := SurfaceTool.new()
	es.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := q.size() if q.size() > 2 else 1
	for k in sides:
		var a: Vector3 = q[k]
		var bb: Vector3 = q[(k + 1) % q.size()]
		var n := maxi(1, int(a.distance_to(bb) / 2.0))
		var side := (bb - a).normalized().cross(Vector3.UP) * (0.32 if k == 0 else 0.22)   # el frente, más grueso
		for s in n:
			var p0 := a.lerp(bb, float(s) / n)
			var p1 := a.lerp(bb, float(s + 1) / n)
			var quad := [p0 - side, p1 - side, p1 + side, p0 + side]
			for v in [0, 1, 2, 0, 2, 3]:
				var pp: Vector3 = quad[v]
				es.add_vertex(Vector3(pp.x, _height(pp) + 0.2, pp.z))
	_edge.mesh = es.commit()
	_edge.material_override = _ok_edge if valid else _bad_edge
	_edge.visible = true

func _build_hint() -> void:
	_hint = Label.new()
	_hint.name = "AyudaCampo"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -360.0   # angosta: a 1600 px no se mete debajo de los avisos de la izquierda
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
