class_name WallTool
extends CanvasLayer
## Trazar la empalizada y poner portones (7-dic, pedido del usuario: "que los muros funcionen y se adapten bien como
## quiera el jugador o se unan a otro"; Walls; como el muro de Farthest Frontier y los caminos de acá, RoadTool). Se
## prende desde el menú de construir (BuildTool la llama con "empalizada" o "porton").
##
## Empalizada: cada clic pone una esquina; los tramos son rectos. Las puntas se pegan a la punta de otro tramo o al medio
## de uno (una T), con un aro que brilla; terminar sobre uno de esos, o sobre la primera esquina (cierra el círculo), lo
## traza solo; si no, Enter o doble clic. Clic derecho borra la última esquina (sin esquinas, sale); Esc sale. El trazo
## cruza otro muro sin romperlo (se parte el nuevo en el cruce). Los árboles y las rocas que pisa no lo impiden: quedan
## marcados para talar y ese tramo espera. Un camino tampoco: sin portón, la gente rodea.
## Portón: un clic sobre un tramo de empalizada lo pone ahí (3 m; se corre a la punta si de un lado quedaría un palito).
## Sobre un tramo a medio hacer, lo que le llevaron vuelve a las pilas; sobre uno terminado, el muro queda y el portón
## es la obra nueva.

const ICON := "wall_tool"
const GATE_PICK_M: float = 1.6     ## el portón se pone sobre el tramo de empalizada a menos de esto del mouse

signal refund(back: Dictionary, at: Vector3)   ## lo que le habían llevado a un tramo que cortó un portón (a las pilas)

var sites: Sites = null
var harvest: Harvest = null
var fields: Fields = null
var roads_ref: Roads = null        ## los caminos: solo para avisar que el trazo corta uno
var stocks: Stocks = null          ## las pilas: el muro no pasa por donde se toma de una (la sonda del encierro, 7-dic)
var water: Array = []              ## los lugares donde se saca agua ({uso}): el pozo viejo, las orillas
var terrain: TerrainData = null
var blocked: Array = []            ## lo que no se pisa: el campamento, las ruinas, las vetas [centro, radio, qué]
var others: Array = []             ## las otras herramientas (se apagan al prender esta)
var active := false
var mode := "empalizada"           ## "empalizada" o "porton"
var pts: Array = []                ## las esquinas marcadas
var aim := Vector3.INF             ## el suelo bajo el mouse (pegado)
var aim_snap := {}                 ## a qué se pegó el mouse (Walls.snap)
var why_not := ""
var valid := false
var gate_at := {}                  ## el portón bajo el mouse: {obra, t, pedazos} o {}
var _ghost: MeshInstance3D = null
var _pins: MultiMeshInstance3D = null
var _ring: MeshInstance3D = null
var _size: Label3D = null
var _hint: Label = null
var _ok_mat: StandardMaterial3D = null
var _bad_mat: StandardMaterial3D = null
var _key := ""
var _next_check := 0
const CHECK_MS: int = 60

func setup(p_sites: Sites, p_harvest: Harvest, p_fields: Fields, p_terrain: TerrainData, p_blocked: Array, world: Node3D) -> void:
	sites = p_sites
	harvest = p_harvest
	fields = p_fields
	terrain = p_terrain
	blocked = p_blocked
	layer = 41
	_ok_mat = _mat(Color(0.45, 1.0, 0.45, 0.45), false)
	_bad_mat = _mat(Color(1.0, 0.32, 0.25, 0.45), false)
	_ghost = MeshInstance3D.new()
	_ghost.name = "MuroFantasma"
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	world.add_child(_ghost)
	var pin := SphereMesh.new()
	pin.radius = 0.32
	pin.height = 0.64
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pin
	mm.instance_count = 64
	mm.visible_instance_count = 0
	_pins = MultiMeshInstance3D.new()
	_pins.name = "MuroEsquinas"
	_pins.multimesh = mm
	_pins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pins.material_override = _mat(Color(0.95, 0.72, 0.36), true)
	world.add_child(_pins)
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0
	torus.outer_radius = 1.3
	_ring = MeshInstance3D.new()
	_ring.name = "MuroPegado"
	_ring.mesh = torus
	_ring.material_override = _mat(Color(1.0, 0.88, 0.45), true)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	world.add_child(_ring)
	_size = Label3D.new()
	_size.name = "MuroLargo"
	_size.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_size.font_size = 100
	_size.pixel_size = 0.02
	_size.outline_size = 24
	_size.outline_modulate = Color(0.12, 0.08, 0.04, 0.9)
	_size.no_depth_test = true
	if UIStyle.title_font(): _size.font = UIStyle.title_font()
	_size.visible = false
	world.add_child(_size)
	_build_hint()

func _mat(c: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.5
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func set_active(on: bool, what: String = "") -> void:
	if what != "": mode = what
	active = on
	pts.clear()
	aim = Vector3.INF
	aim_snap = {}
	gate_at = {}
	_key = ""
	_hint.visible = on
	_ghost.visible = false
	_ring.visible = false
	_size.visible = false
	_pins.multimesh.visible_instance_count = 0
	if on:
		_hint.text = hint_text(mode, 0, 0.0, 0, "")
		for t in others:
			if t.get("active"): t.set_active(false)

# ── Lo puro ─────────────────────────────────────────────────────────────────

## Lo que dice la ayuda (puro).
static func hint_text(p_mode: String, marked: int, length: float, logs: int, why: String) -> String:
	var no := "" if why == "" else "NO: %s · " % why
	if p_mode == "porton":
		return no + "Clic sobre un tramo de empalizada para poner el portón (3 m, %d troncos): la gente pasa, los animales no · clic derecho o Esc sale" % Walls.GATE_LOGS
	match marked:
		0: return no + "Clic donde empieza la empalizada: se pega a la punta o al medio de otra · Esc sale"
		1: return no + "Empalizada de %d m (%d troncos) · clic para doblar · terminala sobre otro muro o en la primera esquina, o con doble clic · clic derecho borra la esquina" % [int(round(length)), logs]
	return no + "Empalizada de %d m (%d troncos) · clic para doblar · Enter o doble clic la traza · clic derecho borra la última esquina" % [int(round(length)), logs]

## Las esquinas que se ven (puro): las marcadas y el mouse, si no cae sobre la última.
static func preview_points(marked: Array, at: Vector3) -> Array:
	var out := marked.duplicate()
	if at != Vector3.INF and (out.is_empty() or Walls.length_of(out[-1], at) >= Walls.MIN_M * 0.5): out.append(at)
	return out

## Los troncos que pide un trazo (puro): los de cada obra en que se parte.
static func logs_of(pieces: Array) -> int:
	var n := 0
	for p in pieces: n += int(Walls.spec("empalizada", p[0], p[1]).pide.madera)
	return n

# ── Con el mundo ────────────────────────────────────────────────────────────

func walls() -> Array:
	return Sites.wall_list(sites.sites) if sites else []

## A qué se pega `p`: a las puntas y al medio de los muros que hay, y a la primera esquina del trazo en curso.
func snap_at(p: Vector3) -> Dictionary:
	var extra: Array = [pts[0]] if pts.size() >= 3 else []
	return Walls.snap(p, walls(), extra)

func _ground_why(q: Vector3) -> String:
	if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
	if terrain.slope_deg(q.x, q.z) > Walls.MAX_SLOPE: return "mucha pendiente"
	return ""

## Lo que tapa un punto del trazo: el campamento, las ruinas, las vetas, las obras que no son muro, los campos.
func _blocked_why(q: Vector3, r: float) -> String:
	for bk in blocked:
		var c: Vector3 = bk[0]
		if Vector2(c.x - q.x, c.z - q.z).length() < float(bk[1]) + r: return String(bk[2]) if bk.size() > 2 else "el campamento"
	if sites:   # con lugar para la puerta y lo que se usa adelante (la puerta queda a 0,7 m del borde)
		for s in sites.sites:
			if Walls.is_wall(String(s.tipo)): continue
			if Sites.edge_dist(s, q) < r + 1.6: return Sites.named(s.tipo)
	# Donde la gente se para a usar algo: con el muro encima, quedaba parada en la franja del muro y la malla la soltaba
	# del otro lado (la sonda del encierro, 7-dic: el cerco pasó por el lugar del pozo viejo)
	if stocks:   # a una pila se va de a varios, en dos filas al costado (Decider.beside: hasta 1,6 m de lado y 1,1 atrás)
		for pile in stocks.piles:
			if bool(pile.get("cerrada", false)): continue   # pilas de edificios demolidos ya no están en el mundo (fase 7 de Gemini)
			var u: Vector3 = pile.uso
			var c: Vector3 = pile.get("centro", pile.uso)
			if Vector2(u.x - q.x, u.z - q.z).length() < r + 2.6 or Vector2(c.x - q.x, c.z - q.z).length() < r + 1.2: return "una pila"
	for w in water:   # al pozo, en ronda alrededor del brocal (Decider.around), a la distancia del lugar de uso
		var u: Vector3 = w.uso
		var c: Vector3 = w.get("mira", w.uso)
		var ring := Vector2(u.x - c.x, u.z - c.z).length()
		if Vector2(c.x - q.x, c.z - q.z).length() < ring + r + 1.5: return "donde se saca agua"
	if fields and BuildTool.on_field(fields.fields, q, r): return "un campo"
	return ""

## ¿Se puede trazar por estas esquinas? "" si se puede; si no, por qué (con el primer tramo que no). Lo usan el mouse
## y las sondas.
func check(corners: Array) -> String:
	if sites:
		var locked := sites.build_locked("empalizada")
		if locked != "": return locked
	if corners.size() < 2: return "falta la otra punta"
	var ws := walls()
	var done: Array = []   # los tramos del mismo trazo: tampoco va encima de sí mismo
	for i in range(1, corners.size()):
		var why := Walls.check_segment(corners[i - 1], corners[i], ws + done, _ground_why, _blocked_why)
		if why != "": return why
		done.append([-1, corners[i - 1], corners[i], "empalizada"])
	return ""

## Los árboles y las rocas que pisa el tramo [a, b] (para talar): los que caen a menos de medio ancho y un poco.
func trees_on(a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	if harvest == null: return out
	for i in harvest.nodes.size():
		if harvest.gone.has(i): continue
		var n: Dictionary = harvest.nodes[i]
		if not n.tipo in ["arbol", "roca"]: continue
		var c: Vector3 = n.get("c", n.pos)
		if Walls.dist_to(a, b, c) < Walls.THICK * 0.5 + float(n.get("r", 0.5)) + 0.3: out.append(i)
	return out

## Traza la empalizada por estas esquinas (el mouse y las sondas): las obras de cada tramo (partidas en los cruces y de
## a MAX_SITE_M), todas o ninguna. Devuelve sus ids ([] y el porqué en `why_not` si no se puede).
func place(corners: Array) -> Array:
	var on_ground: Array = corners.map(func(q): return Vector3(q.x, terrain.ground_height(q.x, q.z), q.z))
	why_not = check(on_ground)
	if why_not != "": return []
	var pieces := Walls.trace(on_ground, walls())
	if pieces.is_empty():
		why_not = "muy corto"
		return []
	var traza := sites.next_trace()
	var ids: Array = []
	var cut_all := {}
	for p in pieces:
		var id := sites.place_wall("empalizada", p[0], p[1], traza)
		ids.append(id)
		var cut := trees_on(p[0], p[1])
		if not cut.is_empty() and harvest:
			var mine: Array = cut.filter(func(i): return not harvest.marked.has(i))
			harvest.mark(cut, true)
			sites.set_clearing(id, cut, mine)
			for i in cut: cut_all[i] = true
	var l := 0.0
	for p in pieces: l += Walls.length_of(p[0], p[1])
	var msg := "Empalizada trazada: %d m. Los peones le van a llevar %d troncos." % [int(round(l)), logs_of(pieces)]
	if not cut_all.is_empty(): msg += " %s en el medio: %s para talar; ese tramo se levanta cuando esté limpio." % ["Un árbol o roca" if cut_all.size() == 1 else "%d árboles o rocas" % cut_all.size(), "queda marcado" if cut_all.size() == 1 else "quedan marcados"]
	if crosses_road(on_ground): msg += " Corta un camino: sin un portón ahí, la gente va a rodear."
	Events.say(msg, "info")
	return ids

## ¿El trazo corta algún camino? (para avisarlo)
func crosses_road(corners: Array) -> bool:
	if roads_ref == null: return false
	for i in range(1, corners.size()):
		var a: Vector3 = corners[i - 1]
		var b: Vector3 = corners[i]
		var n := maxi(int(ceil(Walls.length_of(a, b))), 1)
		for k in n + 1:
			if roads_ref.near(a.lerp(b, float(k) / n), 0.6): return true
	return false

## El portón bajo `p` (puro con los muros): el tramo de empalizada más cerca a menos de GATE_PICK_M y dónde cae.
## {obra, t, pedazos} o {} (y el porqué en `why_not`).
func gate_spot(p: Vector3) -> Dictionary:
	why_not = ""
	if sites:
		var locked := sites.build_locked("porton")
		if locked != "":
			why_not = locked
			return {}
	var best := {}
	var best_d := GATE_PICK_M
	for w in walls():
		var d := Walls.dist_to(w[1], w[2], p)
		if d >= best_d: continue
		if String(w[3]) == "porton":
			best = {}
			best_d = d
			why_not = "ya hay un portón ahí"
			continue
		if sites and Sites.demolishing(sites.get_site(int(w[0]))):
			best = {}
			best_d = d
			why_not = "esa empalizada se está desarmando"
			continue
		best_d = d
		why_not = ""
		best = {"obra": int(w[0]), "t": Walls.project_t(w[1], w[2], p), "pedazos": Walls.gate_cut(w[1], w[2], Walls.project_t(w[1], w[2], p))}
	if best.is_empty():
		if why_not == "": why_not = "va sobre un tramo de empalizada"
		return {}
	if (best.pedazos as Array).is_empty():
		why_not = "el tramo es muy corto para un portón"
		return {}
	var gp: Array = (best.pedazos as Array).filter(func(c): return String(c[0]) == "porton")[0]
	for w in walls():   # otro muro que llega al medio del portón o lo cruza: no tendría paso (el revisor del 7-dic)
		if int(w[0]) == int(best.obra): continue
		var hit := Walls.cross_t(gp[1], gp[2], w[1], w[2], 0.02) >= 0.0
		for k in 2:
			var e: Vector3 = w[1 + k]
			if Walls.dist_to(gp[1], gp[2], e) < 1.0 and minf(Walls.length_of(e, gp[1]), Walls.length_of(e, gp[2])) > 0.3: hit = true
		if hit:
			why_not = "ahí llega otro muro: el portón no tendría paso"
			return {}
	return best

## Pone el portón en `p` (el mouse y las sondas). Devuelve el id del portón o -1 (y el porqué en `why_not`).
func place_gate(p: Vector3) -> int:
	var g := gate_spot(p)
	if g.is_empty(): return -1
	var was: Dictionary = sites.get_site(int(g.obra))
	var finished := String(was.get("estado", "")) == "lista"
	var unmark: Array = []   # lo que marcó para talar el tramo a medio hacer (el revisor: los pedazos nuevos se levantaban entre los troncos)
	if not finished:
		unmark = sites.release_marks(int(g.obra))
		if roads_ref: unmark = roads_ref.adopt_marks(unmark)
	var out := sites.cut_for_gate(int(g.obra), float(g.t))
	if out.is_empty():
		why_not = "el tramo es muy corto para un portón"
		return -1
	if not finished:   # cada pedazo nuevo vuelve a marcar lo que tapa; lo que ya no tapa ninguno, se desmarca
		var keep := {}
		for id in out.ids:
			var sp: Dictionary = sites.get_site(int(id))
			var cut := trees_on(sp.a, sp.b)
			if cut.is_empty() or harvest == null: continue
			var mine: Array = cut.filter(func(i): return unmark.has(i) or not harvest.marked.has(i))
			harvest.mark(cut, true)
			sites.set_clearing(int(id), cut, mine)
			for i in cut: keep[i] = true
		var drop: Array = unmark.filter(func(i): return not keep.has(i))
		if harvest and not drop.is_empty(): harvest.mark(drop, false)
	if not (out.back as Dictionary).is_empty(): refund.emit(out.back, out.at)
	var gate := -1
	for id in out.ids:
		if String(sites.get_site(int(id)).get("tipo", "")) == "porton": gate = int(id)
	Events.say("Portón puesto%s. Los peones le van a llevar %d troncos." % [" (los troncos del pedazo que ocupa vuelven a la pila)" if finished else " (lo que le habían llevado a ese tramo vuelve a la pila)", Walls.GATE_LOGS], "info")
	return gate

## Traza lo marcado (Enter, doble clic, o al terminar sobre otro muro o en la primera esquina). true si se trazó.
func confirm() -> bool:
	var corners := preview_points(pts, aim)
	if corners.size() < 2: return false
	if not place(corners).is_empty():
		pts.clear()
		_key = ""
		return true
	Events.say("Acá no se puede trazar la empalizada: " + why_not + ".", "warning")
	return false

## Pone una esquina (el mouse y las sondas): pegada a lo que haya cerca.
func mark(p: Vector3, sn: Dictionary = {}) -> void:
	if p == Vector3.INF or pts.size() >= 60: return
	var at: Vector3 = Vector3(sn.pos) if not sn.is_empty() else Vector3(snap_at(p).pos)   # ya pegado (el mouse): no se vuelve a pegar (el revisor: la T saltaba a la punta)
	if not pts.is_empty() and Walls.length_of(pts[-1], at) < Walls.MIN_M * 0.5: return
	pts.append(at)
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
	if g == Vector3.INF:
		aim = Vector3.INF
		aim_snap = {}
		return
	if mode == "porton":
		aim = g
		aim_snap = {}
		return
	aim_snap = snap_at(g)
	aim = Vector3(aim_snap.pos)
	if String(aim_snap.get("tipo", "")) == "": aim_snap = {}

func _unhandled_input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and mode == "empalizada":
			confirm()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			set_active(false)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_aim_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # la rueda sigue siendo de la cámara
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if pts.is_empty() or mode == "porton": set_active(false)
			else: pts.pop_back()
			_key = ""
		else:
			_aim_at(event.position)
			if mode == "porton":
				if aim != Vector3.INF and place_gate(aim) < 0: Events.say("Acá no va un portón: " + why_not + ".", "warning")
			elif event.double_click:
				confirm()
			elif aim != Vector3.INF:
				var closes := not aim_snap.is_empty() and not pts.is_empty()   # sobre otro muro o en la primera esquina: lo traza
				if closes: confirm()
				else: mark(aim, aim_snap)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not active: return
	var key := "%s|%s|%s" % [mode, str(pts.map(func(p): return Vector3(p).snapped(Vector3.ONE * 0.25))), str(aim.snapped(Vector3.ONE * 0.25)) if aim != Vector3.INF else "-"]
	if key == _key or Time.get_ticks_msec() < _next_check: return
	_key = key
	_next_check = Time.get_ticks_msec() + CHECK_MS
	if mode == "porton":
		_preview_gate()
		return
	_draw_pins()
	_ring.visible = not aim_snap.is_empty() and aim != Vector3.INF
	if _ring.visible: _ring.position = Vector3(aim.x, terrain.ground_height(aim.x, aim.z) + 0.25, aim.z)
	var corners := preview_points(pts, aim)
	if corners.size() < 2:
		_ghost.visible = false
		_size.visible = false
		valid = false
		_hint.text = hint_text(mode, pts.size(), 0.0, 0, "")
		return
	var on_ground: Array = corners.map(func(q): return Vector3(q.x, terrain.ground_height(q.x, q.z), q.z))
	why_not = check(on_ground)
	valid = why_not == ""
	var segs: Array = []
	for i in range(1, on_ground.size()): segs.append([on_ground[i - 1], on_ground[i]])
	_draw_ghost(segs)
	var pieces := Walls.trace(on_ground, walls())
	var l := 0.0
	for p in pieces: l += Walls.length_of(p[0], p[1])
	_size.text = "%d m · %d troncos" % [int(round(l)), logs_of(pieces)]
	_size.modulate = Color(0.85, 1.0, 0.8) if valid else Color(1.0, 0.75, 0.7)
	var mid: Vector3 = on_ground[on_ground.size() / 2]
	_size.position = Vector3(mid.x, mid.y + 2.6, mid.z)
	_size.visible = true
	_hint.text = hint_text(mode, maxi(pts.size(), 1), l, logs_of(pieces), why_not)

func _preview_gate() -> void:
	_pins.multimesh.visible_instance_count = 0
	_ring.visible = false
	if aim == Vector3.INF:
		_ghost.visible = false
		_hint.text = hint_text(mode, 0, 0.0, 0, "")
		return
	gate_at = gate_spot(aim)
	valid = not gate_at.is_empty()
	if valid:
		var g: Array = (gate_at.pedazos as Array).filter(func(c): return String(c[0]) == "porton")[0]
		_draw_ghost([[g[1], g[2]]], 2.4)
	else: _ghost.visible = false
	_hint.text = hint_text(mode, 0, 0.0, 0, "" if valid else why_not)

func _draw_pins() -> void:
	var mm := _pins.multimesh
	mm.visible_instance_count = mini(pts.size(), mm.instance_count)
	for i in mm.visible_instance_count:
		var p: Vector3 = pts[i]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, terrain.ground_height(p.x, p.z) + 0.45, p.z)))

## El fantasma: una pared baja del ancho del muro por cada tramo, verde si se puede, roja si no.
func _draw_ghost(segs: Array, h: float = 1.6) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		var side := Vector3(-along.z, 0.0, along.x) * Walls.THICK * 0.3
		var n := maxi(int(ceil(Walls.length_of(a, b))), 1)
		for k in n:   # de a metro, al suelo
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var y0 := terrain.ground_height(p0.x, p0.z) + 0.05
			var y1 := terrain.ground_height(p1.x, p1.z) + 0.05
			for sd in [side, -side]:   # las dos caras
				var q := [Vector3(p0.x + sd.x, y0, p0.z + sd.z), Vector3(p1.x + sd.x, y1, p1.z + sd.z), Vector3(p1.x + sd.x, y1 + h, p1.z + sd.z), Vector3(p0.x + sd.x, y0 + h, p0.z + sd.z)]
				for v in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[v])
			var top := [Vector3(p0.x + side.x, y0 + h, p0.z + side.z), Vector3(p1.x + side.x, y1 + h, p1.z + side.z), Vector3(p1.x - side.x, y1 + h, p1.z - side.z), Vector3(p0.x - side.x, y0 + h, p0.z - side.z)]
			for v in [0, 1, 2, 0, 2, 3]: st.add_vertex(top[v])
	_ghost.mesh = st.commit()
	_ghost.material_override = _ok_mat if valid else _bad_mat
	_ghost.visible = true

func _build_hint() -> void:
	_hint = Label.new()
	_hint.name = "AyudaMuro"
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
