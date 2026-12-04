class_name BuildTool
extends CanvasLayer
## Construir (paso 9.2 de docs/ALDEANOS.md), como poner una obra en Farthest Frontier o Manor
## Lords: el botón o la tecla B prende la herramienta; un fantasma del edificio sigue al mouse,
## verde donde se puede y rojo donde no (pendiente, agua, árboles o rocas encima, el
## campamento u otra obra); R lo gira; clic izquierdo pone la obra; clic derecho o Esc salen.
## Los peones le llevan el material y la levantan solos (Decider "acarrear" y "construir").

## Lo que se puede poner, con su botón y su tecla: el depósito (el Stockyard de Farthest Frontier)
## y la choza (la primera casa).
const OPTIONS := [["deposito", "Depósito (B)", KEY_B], ["choza", "Choza (V)", KEY_V],
	["lenador", "Cabaña del leñador (L)", KEY_L], ["recolectora", "Choza de la recolectora (G)", KEY_G],
	["lenera", "Leñera (F)", KEY_F], ["pescador", "Choza del pescador (K)", KEY_K], ["salina", "Salina (N)", KEY_N],
	["pozo", "Pozo (Z)", KEY_Z], ["granero", "Granero (O)", KEY_O], ["saladero", "Saladero (U)", KEY_U],   # 11e   # 10c: el barrio lejos se abastece cerca
	["granja", "Granja (J)", KEY_J]]   # la siembra
const MAX_SLOPE: float = 10.0
const GAP_SITES: float = 2.0       ## entre obras, además de los radios

var sites: Sites = null
var harvest: Harvest = null
var terrain: TerrainData = null
var blocked: Array = []            ## [centro, radio, (qué es)] que no se pueden pisar: el campamento y la plaza
var active := false
var yaw: float = 0.0
var valid := false
var ghost_pos := Vector3.INF
var why_not := ""
var tipo := "deposito"
var _buttons := {}
var _ghosts := {}
var _soil_before := -1              ## la capa del suelo que se veía antes de poner un pozo (10c; -1: no la cambiamos)
var _hint: Label = null
var _ghost: Node3D = null
var _ok_mat: StandardMaterial3D = null
var _bad_mat: StandardMaterial3D = null
var others: Array = []             ## las otras herramientas (se apagan al prender esta)
var fields: Fields = null          ## los campos (la siembra): una obra no va encima de uno (el revisor)
var _footprint: MeshInstance3D = null   ## la huella en el suelo (como en la referencia)
var _foot_ok: StandardMaterial3D = null
var _foot_bad: StandardMaterial3D = null
var _zone: ZoneRing = null         ## la zona de trabajo de un edificio de oficio, al ubicarlo (paso 9.3)

func setup(p_sites: Sites, p_harvest: Harvest, p_terrain: TerrainData, p_blocked: Array, world: Node3D) -> void:
	sites = p_sites
	harvest = p_harvest
	terrain = p_terrain
	blocked = p_blocked
	layer = 41
	_build()
	_ok_mat = _ghost_mat(Color(0.45, 0.95, 0.45, 0.42))
	_bad_mat = _ghost_mat(Color(0.95, 0.35, 0.3, 0.42))
	_foot_ok = _foot_mat(Color(0.45, 0.95, 0.45))
	_foot_bad = _foot_mat(Color(0.95, 0.35, 0.3))
	_footprint = MeshInstance3D.new()
	_footprint.name = "HuellaObra"
	_footprint.mesh = PlaneMesh.new()
	_footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_footprint.visible = false
	world.add_child(_footprint)
	_zone = ZoneRing.new()
	world.add_child(_zone)
	for o in OPTIONS:
		var g: Node3D = (load(SitesView.MODELS % Sites.model_of(o[0])) as PackedScene).instantiate()
		g.name = "Fantasma_" + String(o[0])
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		world.add_child(g)
		_ghosts[o[0]] = g
	_ghost = _ghosts[tipo]

## El material del fantasma: transparente, con un contorno que brilla del mismo color (una
## segunda pasada inflada y de caras de atrás: el "borde de luz" de la referencia).
func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(c.r * 1.2, c.g * 1.2, c.b * 1.2, 0.95)
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.cull_mode = BaseMaterial3D.CULL_FRONT
	edge.grow = true
	edge.grow_amount = 0.05
	m.next_pass = edge
	return m

func _foot_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func set_active(on: bool, what: String = "") -> void:
	if what != "": tipo = what
	active = on
	for k in _buttons: (_buttons[k] as Button).set_pressed_no_signal(on and k == tipo)
	_hint.visible = on
	for k in _ghosts: (_ghosts[k] as Node3D).visible = false
	_ghost = _ghosts.get(tipo)
	if _footprint: _footprint.visible = false
	if _zone: _zone.hide_ring()
	if on:
		for t in others:
			if t.get("active"): t.set_active(false)
	_sync_soil(on)

## El pozo (10c, panel 3 de docs/referencias/fase10): mientras se pone, el agua de abajo pintada en
## el suelo, como la fertilidad de Manor Lords (azul: hay agua; violeta: salobre). Al salir, vuelve
## lo que se veía.
func _sync_soil(on: bool) -> void:
	var water_view: bool = on and bool(Sites.BUILDINGS[tipo].get("pozo", false))
	if water_view and _soil_before < 0:
		_soil_before = SoilView.view
		SoilView.show(SoilView.WELL)
	elif not water_view and _soil_before >= 0:
		if SoilView.view == SoilView.WELL: SoilView.show(_soil_before)   # si eligieron otra en F8, queda esa
		_soil_before = -1

## Al irse (se carga otra partida con el pozo en la mano): el suelo no queda pintado (el revisor).
func _exit_tree() -> void:
	if _soil_before >= 0 and SoilView.view == SoilView.WELL: SoilView.show(_soil_before)
	_soil_before = -1

## ¿Se puede poner la obra ahí? (puro con los datos del mundo) "" si se puede; si no, por qué.
func check(pos: Vector3) -> String:
	var r: float = Sites.BUILDINGS[tipo].radio
	for k in 9:
		var a := TAU * k / 8.0
		var q := pos + (Vector3(cos(a), 0.0, sin(a)) * r if k < 8 else Vector3.ZERO)
		if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
		if terrain.slope_deg(q.x, q.z) > MAX_SLOPE: return "mucha pendiente"
	for b in blocked:
		var c: Vector3 = b[0]
		if Vector2(c.x - pos.x, c.z - pos.z).length() < r + float(b[1]) + 0.5: return "pisa " + (String(b[2]) if b.size() > 2 else "el campamento")
	for s in sites.sites:
		var rr: float = Sites.BUILDINGS[s.tipo].radio
		if Vector2(s.pos.x - pos.x, s.pos.z - pos.z).length() < r + rr + GAP_SITES: return "pisa otra obra"
	if fields and on_field(fields.fields, pos, r): return "pisa un campo"
	if Sites.piles_on_water({"tipo": tipo, "pos": pos, "yaw": yaw}, terrain): return "su pila cae en el agua"
	var info: Dictionary = Sites.BUILDINGS[tipo]
	if info.has("costa") and harvest:   # la choza del pescador: su zona tiene que tener orilla (sin contar lo que ella misma tapa)
		var cover := Sites.cover_radius(tipo)
		var usable := harvest.ids_in(pos, float(info.zona), "pesca", Clock.day).filter(func(id): return Vector2(harvest.nodes[id].pos.x - pos.x, harvest.nodes[id].pos.z - pos.z).length() >= cover)
		if usable.size() < int(info.costa): return "lejos del agua: va en la costa"
	if info.get("pozo", false):   # el pozo (10c): donde hay agua dulce debajo
		var why := Sites.well_why_not(terrain.soil_at(pos.x, pos.z))
		if why != "": return why
	if info.get("mar", false):   # la salina (11d): en la orilla del mar, casi al nivel del agua
		var sea := ShorePlanner.salt_site(terrain, pos, r)
		if sea != "": return sea
		if ShorePlanner.sea_dir(terrain, pos, r) == Vector3.ZERO: return "con el mar de los dos lados: va en una orilla"   # no se sabe adónde va la compuerta
	if harvest:
		for i in harvest.nodes.size():
			if harvest.gone.has(i) or harvest.nodes[i].tipo in ["bayas", "pesca"]: continue
			var c: Vector3 = harvest.nodes[i].pos
			if absf(c.x - pos.x) > r + 2.0 or absf(c.z - pos.z) > r + 2.0: continue
			if Vector2(c.x - pos.x, c.z - pos.z).length() < r + float(harvest.nodes[i].r): return "hay árboles o rocas: cosechalos primero"
	return ""

## ¿Una obra de radio `r` en `pos` pisa algún campo? (puro; el revisor: se construía encima) El
## rectángulo de cada campo contra el círculo de la obra, como Fields.check con lo que estorba.
static func on_field(list: Array, pos: Vector3, r: float) -> bool:
	var cm := PeopleBalance.CELL_M
	for f in list:
		var local: Vector3 = Basis(Vector3.UP, float(f.yaw)).inverse() * (pos - Vector3(f.pos))
		var dx := maxf(absf(local.x) - int(f.w) * cm * 0.5, 0.0)
		var dz := maxf(absf(local.z) - int(f.h) * cm * 0.5, 0.0)
		if Vector2(dx, dz).length() < r + 0.5: return true
	return false

## La salina (11d) se gira sola: la compuerta (atrás, −Z local) hacia el mar más cerca, como en
## la referencia; la casilla y el rastrillo quedan del lado de tierra.
func _face_sea(pos: Vector3) -> void:
	if not Sites.BUILDINGS[tipo].get("mar", false): return
	var to_sea := ShorePlanner.sea_dir(terrain, pos, float(Sites.BUILDINGS[tipo].radio))
	if to_sea != Vector3.ZERO: yaw = atan2(-to_sea.x, -to_sea.z)

## Pone la obra en `pos` si se puede (lo usan el mouse y las sondas). Devuelve su id o -1.
func place_at(pos: Vector3) -> int:
	_face_sea(pos)
	why_not = check(pos)
	if why_not != "": return -1
	var id := sites.place(tipo, Vector3(pos.x, terrain.ground_height(pos.x, pos.z), pos.z), yaw)
	Events.say("Obra puesta: %s. Los peones le van a llevar %s." % [Sites.BUILDINGS[tipo].nombre, _needs_text()], "info")
	return id

func _needs_text() -> String:
	var parts: PackedStringArray = []
	for k in Sites.BUILDINGS[tipo].pide:
		parts.append("%d %s" % [Sites.BUILDINGS[tipo].pide[k], Stocks.catalog(k).get("nombre", k)])
	return ", ".join(parts)

func _ground_under_mouse(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		for o in OPTIONS:
			if event.keycode == o[2]:
				set_active(not (active and tipo == o[0]), o[0])
				get_viewport().set_input_as_handled()
				return
		if active and event.keycode == KEY_R:
			yaw = fposmod(yaw + PI * 0.5, TAU)
			get_viewport().set_input_as_handled()
		elif active and event.keycode == KEY_ESCAPE:
			set_active(false)
			get_viewport().set_input_as_handled()
		return
	if not active: return
	if event is InputEventMouseMotion:
		ghost_pos = _ground_under_mouse(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # la rueda sigue siendo de la cámara (el revisor)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			set_active(false)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var p := _ground_under_mouse(event.position)
			if p != Vector3.INF:
				if place_at(p) >= 0: set_active(false)
				else: Events.say("Acá no se puede: " + why_not + ".", "warning")
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not active or _ghost == null: return
	if ghost_pos == Vector3.INF:
		_ghost.visible = false
		_footprint.visible = false
		_zone.hide_ring()
		return
	_face_sea(ghost_pos)
	why_not = check(ghost_pos)
	valid = why_not == ""
	_ghost.visible = true
	_ghost.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(ghost_pos.x, terrain.ground_height(ghost_pos.x, ghost_pos.z) + 0.02, ghost_pos.z))
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _ok_mat if valid else _bad_mat
	# La huella: el rectángulo que ocupa (el del corral, o el del radio)
	var info: Dictionary = Sites.BUILDINGS[tipo]
	var size := Vector2(float(info.get("ancho", info.radio * 2.0)) + 0.4, float(info.get("fondo", info.radio * 2.0)) + 0.4)
	(_footprint.mesh as PlaneMesh).size = size
	_footprint.material_override = _foot_ok if valid else _foot_bad
	_footprint.visible = true
	_footprint.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(ghost_pos.x, terrain.ground_height(ghost_pos.x, ghost_pos.z) + 0.05, ghost_pos.z))
	if info.has("zona"):   # la zona y lo que va a juntar (como el fantasma de Farthest Frontier)
		var c := ghost_pos.snapped(Vector3.ONE * 0.5)
		var marks: Array = []
		if harvest:
			for id in harvest.ids_in(c, float(info.zona), String(info.cosecha), Clock.day): marks.append([harvest.mark_pos(id), harvest.nodes[id].tipo])
		_zone.show_at(c, float(info.zona), terrain, valid, marks)
	else: _zone.hide_ring()
	var turn := "se gira sola hacia el mar" if Sites.BUILDINGS[tipo].get("mar", false) else "R gira"   # la salina (11d): la compuerta, siempre al agua
	if Sites.BUILDINGS[tipo].get("pozo", false): turn = "azul: hay agua debajo · violeta: salobre · " + turn   # 10c
	_hint.text = "%s (pide %s) · %s · clic pone la obra · clic derecho sale%s" % [String(Sites.BUILDINGS[tipo].nombre).capitalize(), _needs_text(), turn, "" if valid else " · NO: " + why_not]

func _build() -> void:
	# Los botones los pone la barra de herramientas (Toolbar: el mazo y su menú); acá, la ayuda
	_hint = Label.new()
	_hint.name = "AyudaConstruir"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -380.0
	_hint.offset_right = 380.0
	_hint.offset_top = TopBar.BAR_H + 18.0   # debajo de la barra de arriba (la tapaba: el revisor, 8.2)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
