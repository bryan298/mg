class_name SiteCard
extends CanvasLayer
## El panel de una obra (paso 9.2), como el de un edificio en Farthest Frontier o Manor Lords:
## con un clic sobre la obra, qué es, el material que llegó y el que viene en camino, cuánto
## avanzó, cuántos la levantan, la prioridad (normal o alta: van primero) y cancelarla (lo que
## ya le llevaron vuelve a la pila). Un anillo la marca. Lee `Sites`; las órdenes van por ahí.
## Terminado un edificio de oficio (paso 9.3): quiénes trabajan (una carita por puesto, vacío en
## gris), "−" y "+" para el cupo, "automático" (el juego lo llena solo), cuánto queda en su zona
## (y si no queda nada, lo dice: lo más criticado de Farthest Frontier) y la zona en el suelo.

signal cancelled(back: Dictionary, at: Vector3)
signal opened

var sites: Sites = null
var terrain: TerrainData = null
var selected: int = -1
var _panel: Control = null
var _name: Label = null
var _state: Label = null
var _mats: Label = null            ## lo mismo que los íconos, en texto (para las sondas)
var _mat_row: HBoxContainer = null
var _portrait: TextureRect = null
var _bar: ProgressBar = null
var _builders: Label = null
var _prio: CheckButton = null
var _cancel: Button = null
var _ring: MeshInstance3D = null
var _tick := 0.0
var people: People = null          ## para los puestos (paso 9.3)
var portraits: Portraits = null    ## las caras de los que trabajan
var harvest: Harvest = null
var stocks: Stocks = null
var _work: VBoxContainer = null    ## la sección de los puestos
var _slots: HBoxContainer = null
var _minus: Button = null
var _plus: Button = null
var _auto: CheckButton = null
var _zone_text: Label = null
var _pile_text: Label = null
var _zone: ZoneRing = null
var moving_zone := false           ## "mover zona": el próximo clic pone la zona de trabajo
var _zone_aim := Vector3.INF
var _move_btn: Button = null
var _slots_key := ""

func setup(p_sites: Sites, p_terrain: TerrainData, world: Node3D) -> void:
	sites = p_sites
	terrain = p_terrain
	layer = 40
	_build(world)
	_panel.visible = false
	sites.removed.connect(func(id: int): if id == selected: close())

## La obra que está bajo el clic (puro con los datos): la más cerca del punto del suelo, si cae
## adentro de su radio con un poco de margen. -1 si ninguna.
static func pick(list: Array, ground: Vector3) -> int:
	var best := -1
	var best_d := INF
	for s in list:
		var d := Vector2(s.pos.x - ground.x, s.pos.z - ground.z).length()
		if d < float(Sites.BUILDINGS[s.tipo].radio) + 1.0 and d < best_d:
			best_d = d
			best = s.id
	return best

func select(id: int) -> void:
	if sites.get_site(id).is_empty():
		close()
		return
	selected = id
	_panel.visible = true
	_ring.visible = true
	opened.emit()
	_refresh()

func close() -> void:
	set_moving(false)
	selected = -1
	if _panel: _panel.visible = false
	if _ring: _ring.visible = false
	if _zone: _zone.hide_ring()

## Un clic que nadie más tomó (la carta del aldeano lo deja pasar si no había nadie debajo).
## Con "mover zona" prendido, el clic pone la zona de trabajo ahí (y clic derecho o Esc sale).
func _unhandled_input(event: InputEvent) -> void:
	if moving_zone and selected >= 0:
		if event is InputEventMouseMotion:
			_zone_aim = _ground(event.position)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var g := _ground(event.position)
				if g != Vector3.INF: move_zone_to(g)
			set_moving(false)
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			set_moving(false)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var g := _ground(event.position)
		var id := pick(sites.sites, g) if g != Vector3.INF else -1
		if id >= 0:
			select(id)
			get_viewport().set_input_as_handled()
		elif selected >= 0:
			close()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and selected >= 0:
		close()
		get_viewport().set_input_as_handled()

## "Mover zona" (el "retarget" de Farthest Frontier): prende o apaga; prendido, la zona sigue al
## mouse y el próximo clic la deja ahí.
func set_moving(on: bool) -> void:
	moving_zone = on and selected >= 0
	_zone_aim = Vector3.INF
	if _move_btn: _move_btn.set_pressed_no_signal(moving_zone)

## Lleva la zona de trabajo del edificio elegido a `pos` (lo usan el clic y las sondas).
func move_zone_to(pos: Vector3) -> void:
	if selected < 0: return
	var c := sites.set_zone(selected, pos)
	if c != Vector3.INF:
		Events.say("La zona de trabajo quedó en el lugar nuevo." if sites.get_site(selected).has("zona_c") else "La zona de trabajo volvió al edificio.", "info")

func _ground(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0))
	return hit.position if not hit.is_empty() else Vector3.INF

func _process(delta: float) -> void:
	if selected < 0: return
	_tick -= delta
	if _tick > 0.0: return
	_tick = 0.25
	_refresh()

func _refresh() -> void:
	var s := sites.get_site(selected)
	if s.is_empty():
		close()
		return
	var info: Dictionary = Sites.BUILDINGS[s.tipo]
	var done: bool = s.estado == "lista"
	_name.text = String(info.nombre).to_upper()
	var path := Toolbar.BUILDING_ICONS % s.tipo
	_portrait.texture = load(path) if ResourceLoader.exists(path) else null
	var items: Array = []
	var lines: PackedStringArray = []
	for k in info.pide:
		var got := int(s.llego.get(k, 0))
		var want := int(info.pide[k])
		items.append([Toolbar.ITEM_ICON.get(k, k), "%d/%d" % [got, want], got >= want or done])
		var coming := sites.incoming(selected, k)
		lines.append("%s %d de %d%s" % [String(Stocks.catalog(k).get("nombre", k)).capitalize(), got, want, "" if coming == 0 or done else " · %d en camino" % coming])
	_mats.text = "\n".join(lines)
	for c in _mat_row.get_children(): c.queue_free()
	var row := UIStyle.amount_row(items, 34, 17)
	var cells := row.get_children()
	for i in cells.size():   # sobre pergamino, en tinta (lo que falta, en rojo)
		var c: Node = cells[i]
		row.remove_child(c)
		for l in c.get_children():
			if l is Label: l.add_theme_color_override("font_color", UIStyle.INK if items[i][2] else UIStyle.INK_RED)
		_mat_row.add_child(c)
	row.free()
	var coming_total := 0
	for k in info.pide: coming_total += sites.incoming(selected, k)
	if done: _state.text = "Terminado" + (" · %d camas" % int(info.camas) if info.has("camas") else "")
	elif sites.supplied(selected): _state.text = "Levantándose"
	else: _state.text = "Juntando material" + (" · %d en camino" % coming_total if coming_total > 0 else "")
	_bar.value = sites.progress(selected) * 100.0
	_bar.visible = not done                # terminado, la obra ya no importa: importan sus puestos
	_mat_row.get_parent().get_child(0).visible = not done   # "MATERIALES"
	_mat_row.visible = not done
	_builders.text = "" if done else "Construyen: %d de %d" % [sites.builders_of(selected), int(info.constructores)]
	_builders.visible = not done
	_prio.get_parent().visible = not done
	_cancel.visible = not done
	_prio.set_pressed_no_signal(int(s.get("prioridad", 0)) == 1)
	_refresh_work(s, info, done)
	_ring.position = Vector3(s.pos.x, (terrain.ground_height(s.pos.x, s.pos.z) if terrain else s.pos.y) + 0.06, s.pos.z)
	var r: float = info.radio + 0.6
	_ring.scale = Vector3(r, 0.2, r)

## Como el panel de la referencia: el nombre en una viga de madera, el cuerpo de pergamino con
## el medallón del edificio y lo que pide (íconos y "4/6"), la barra verde, quiénes construyen,
## la prioridad con su llave y el botón rojo de cancelar.
func _build(world: Node3D) -> void:
	var holder := VBoxContainer.new()
	holder.name = "PanelObra"
	holder.add_theme_constant_override("separation", -6)
	holder.custom_minimum_size = Vector2(330, 0)
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = 16.0
	holder.offset_bottom = -16.0
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = holder
	add_child(holder)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UIStyle.beam())
	head.z_index = 1
	holder.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	_name = UIStyle.title("", 22)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(_name)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.flat = true
	x.add_theme_color_override("font_color", UIStyle.GOLD)
	x.pressed.connect(close)
	hrow.add_child(x)
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	holder.add_child(body)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	body.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(92, 92)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(col)
	col.add_child(_label("MATERIALES", 13, UIStyle.INK_SOFT))
	_mat_row = HBoxContainer.new()
	_mat_row.add_theme_constant_override("separation", 12)
	col.add_child(_mat_row)
	_mats = _label("", 12, UIStyle.INK_SOFT)
	_mats.visible = false
	col.add_child(_mats)
	_state = _label("", 14, UIStyle.INK)
	box.add_child(_state)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.add_theme_stylebox_override("background", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.36, 0.62, 0.25)
	fill.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_builders = _label("", 13, UIStyle.INK_SOFT)
	box.add_child(_builders)
	_build_work(box)
	var prow := HBoxContainer.new()
	box.add_child(prow)
	prow.add_child(_label("PRIORIDAD ALTA", 13, UIStyle.INK))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(spacer)
	_prio = CheckButton.new()
	_prio.focus_mode = Control.FOCUS_NONE
	UIStyle.style_check(_prio)
	_prio.toggled.connect(func(on: bool): sites.set_priority(selected, 1 if on else 0))
	prow.add_child(_prio)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(brow)
	_cancel = Toolbar.round_button("", Color(0.62, 0.16, 0.12), "Cancelar la obra (lo que le llevaron vuelve a la pila)")
	_cancel.toggle_mode = false
	_cancel.custom_minimum_size = Vector2(44, 44)
	var xl := Label.new()
	xl.text = "✕"
	xl.add_theme_font_size_override("font_size", 22)
	xl.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	xl.set_anchors_preset(Control.PRESET_FULL_RECT)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cancel.add_child(xl)
	_cancel.pressed.connect(func():
		var s := sites.get_site(selected)
		if s.is_empty(): return
		var at: Vector3 = s.pos
		var back := sites.cancel(selected)
		cancelled.emit(back, at)
		Events.say("Obra cancelada: lo que le habían llevado vuelve a la pila.", "info"))
	brow.add_child(_cancel)
	_ring = MeshInstance3D.new()
	_ring.name = "AnilloObra"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	_ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.82, 0.35)
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	world.add_child(_ring)
	_zone = ZoneRing.new()
	world.add_child(_zone)

## Los puestos de un edificio de oficio terminado (paso 9.3).
func _refresh_work(s: Dictionary, info: Dictionary, done: bool) -> void:
	var has_jobs: bool = done and int(info.get("puestos", 0)) > 0
	_work.visible = has_jobs
	if info.has("zona"):   # también a medio hacer: dónde va a trabajar, y lo que va a juntar
		var c: Vector3 = Sites.zone_center(s)
		var ok := true
		if moving_zone and _zone_aim != Vector3.INF:   # moviéndola: sigue al mouse (roja si se pasa de lejos)
			c = _zone_aim.snapped(Vector3.ONE * 0.5)
			ok = Vector2(c.x - s.pos.x, c.z - s.pos.z).length() <= Sites.ZONE_MOVE_MAX
		var marks: Array = []
		if harvest:
			for id in harvest.ids_in(c, float(info.zona), String(info.cosecha), Clock.day): marks.append([harvest.nodes[id].pos, harvest.nodes[id].tipo])
		_zone.show_at(c, float(info.zona), terrain, ok, marks)
	else: _zone.hide_ring()
	if not has_jobs: return
	var max_n: int = int(info.puestos)
	var workers: Array = Jobs.workers_of(people.all(), int(s.id)) if people else []
	var cupo: int = int(s.get("cupo", 0))
	# Una carita por puesto: los que trabajan con sus colores; los vacíos del cupo, en gris; los
	# que el cupo no pide, apenas marcados (se suben con "+")
	var ready: Array = workers.map(func(p): return portraits != null and portraits.get_for(p) != null)
	ready.append(portraits != null and portraits.silhouette() != null)
	var key := "%s|%d|%d|%s" % [str(workers.map(func(p): return p.id)), cupo, max_n, str(ready)]
	if key != _slots_key:
		_slots_key = key
		for c in _slots.get_children(): c.queue_free()
		for k in max_n:
			var p: Person = workers[k] if k < workers.size() else null
			_slots.add_child(_face(p, k < cupo, String(s.tipo)))
	_minus.disabled = cupo <= 0
	_plus.disabled = cupo >= max_n
	_auto.set_pressed_no_signal(bool(s.get("auto", true)))
	var tipo: String = String(info.cosecha)
	var left: int = harvest.left_in(Sites.zone_center(s), float(info.zona), tipo, Clock.day) if harvest else 0
	var what: Array = {"arbol": ["árbol", "árboles"], "bayas": ["mata con bayas", "matas con bayas"], "roca": ["roca", "rocas"]}.get(tipo, [tipo, tipo])
	if left == 0:
		_zone_text.text = "No queda nada en su zona: ponela en otro lado o mové la zona."
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED)
	else:
		_zone_text.text = "En su zona: %d %s." % [left, what[0] if left == 1 else what[1]]
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	var parts: PackedStringArray = []
	if stocks:
		for i in stocks.piles.size():
			var pile: Dictionary = stocks.piles[i]
			if int(pile.get("obra", -1)) == int(s.id):
				parts.append("%d %s" % [int(pile.n), String(Stocks.catalog(pile.tipo).get("nombre", pile.tipo))])
	_pile_text.text = "En su pila: " + (", ".join(parts) if not parts.is_empty() else "nada")

## El retrato de un trabajador (como los de la referencia): su cara, dibujada desde su modelo
## (Portraits). Un puesto vacío que el cupo pide, la silueta oscura; uno que no pide, apagado.
func _face(p: Person, wanted: bool, tipo: String) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(46, 46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.29, 0.21, 0.14) if p else Color(0.22, 0.16, 0.11)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.72, 0.53, 0.25) if (p or wanted) else Color(0.45, 0.36, 0.24)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", sb)
	var tex: Texture2D = null
	if portraits: tex = portraits.get_for(p) if p else portraits.silhouette()
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = Vector2(40, 40)
	frame.add_child(tr)
	if not p and not wanted: frame.modulate = Color(1, 1, 1, 0.45)
	frame.tooltip_text = ("%s, %s" % [p.name, Jobs.title(tipo, p.sex)]) if p else ("Puesto libre" if wanted else "Puesto sin pedir: subilo con +")
	return frame

## La sección de los puestos: "TRABAJAN", las caritas entre "−" y "+", automático, lo que queda
## en la zona y lo que hay en su pila.
func _build_work(box: VBoxContainer) -> void:
	_work = VBoxContainer.new()
	_work.name = "Puestos"
	_work.add_theme_constant_override("separation", 5)
	_work.visible = false
	box.add_child(_work)
	_work.add_child(_label("TRABAJAN", 13, UIStyle.INK_SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_work.add_child(row)
	_minus = _sign_button("−", "Uno menos (lo fija: deja de ser automático)")
	_minus.name = "Menos"
	_minus.pressed.connect(func(): sites.set_cupo(selected, int(sites.get_site(selected).get("cupo", 0)) - 1))
	row.add_child(_minus)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 4)
	row.add_child(_slots)
	_plus = _sign_button("+", "Uno más (lo fija: deja de ser automático)")
	_plus.name = "Mas"
	_plus.pressed.connect(func(): sites.set_cupo(selected, int(sites.get_site(selected).get("cupo", 0)) + 1))
	row.add_child(_plus)
	var arow := HBoxContainer.new()
	_work.add_child(arow)
	arow.add_child(_label("AUTOMÁTICO", 13, UIStyle.INK))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arow.add_child(sp)
	_auto = CheckButton.new()
	_auto.name = "Automatico"
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.tooltip_text = "El juego lo llena solo con los peones, dejando siempre dos libres para construir"
	UIStyle.style_check(_auto)
	_auto.toggled.connect(func(on: bool): sites.set_auto(selected, on))
	arow.add_child(_auto)
	_zone_text = _label("", 13, UIStyle.INK_SOFT)
	_zone_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_zone_text.custom_minimum_size = Vector2(290, 0)
	_work.add_child(_zone_text)
	_pile_text = _label("", 13, UIStyle.INK_SOFT)
	_work.add_child(_pile_text)
	var zrow := HBoxContainer.new()   # "zona de trabajo" (la de la referencia): moverla
	zrow.alignment = BoxContainer.ALIGNMENT_CENTER
	_work.add_child(zrow)
	_move_btn = Button.new()
	_move_btn.name = "MoverZona"
	_move_btn.text = "  Mover la zona de trabajo  "
	_move_btn.toggle_mode = true
	_move_btn.focus_mode = Control.FOCUS_NONE
	_move_btn.tooltip_text = "La zona sigue al mouse; clic la deja ahí (hasta %d m del edificio). Clic sobre el edificio la vuelve a poner alrededor." % int(Sites.ZONE_MOVE_MAX)
	UIStyle.style_button(_move_btn)
	_move_btn.toggled.connect(func(on: bool): set_moving(on))
	zrow.add_child(_move_btn)

## Un botón redondo chico con un signo (como los de la referencia).
func _sign_button(sign: String, tip: String) -> Button:
	var b := Toolbar.round_button("", Color(0.42, 0.30, 0.17), tip)
	b.toggle_mode = false
	b.custom_minimum_size = Vector2(34, 34)
	var l := Label.new()
	l.text = sign
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", UIStyle.GOLD)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

