class_name ArmyPanel
extends CanvasLayer
## Panel del ejército (tecla J): formar compañías, convocarlas o licenciarlas,
## moverlas (clic en el terreno), formación cerrada o abierta y postura de
## mantener o atacar. Madera y bronce (UIStyle).

var _panel: PanelContainer = null
var _list: VBoxContainer = null
var _head: Label = null
var _gm: Node = null
var _moving_id: int = -1          ## compañía esperando el clic para mover su estandarte
var _hint: Label = null

func _ready() -> void:
	layer = 41
	add_to_group("army_panel")
	_gm = get_node_or_null("/root/GameManager3D")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_J:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if _moving_id < 0: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_stop_moving()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var p := _mouse_ground()
			if p != Vector3.INF and Army.current:
				Army.current.order_move(_moving_id, p)
			_stop_moving()
			get_viewport().set_input_as_handled()
			refresh()

func _mouse_ground() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var w = get_node_or_null("/root/Main/WorldGenerator")
	if cam == null or w == null: return Vector3.INF
	var mp := get_viewport().get_mouse_position()
	var p: Vector3 = RallyBanner.ray_ground(cam.project_ray_origin(mp), cam.project_ray_normal(mp), Callable(w, "get_height"))
	return p

func _stop_moving() -> void:
	_moving_id = -1
	if _hint: _hint.visible = false

func toggle() -> void:
	if _panel == null: _build()
	_panel.visible = not _panel.visible
	if _panel.visible: refresh()

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.position = Vector2(16, 90)
	_panel.custom_minimum_size = Vector2(470, 0)
	_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(4))
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)
	var title := UIStyle.title("Ejército de Salmar", 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(title)
	_head = Label.new()
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_head.custom_minimum_size.x = 430
	_head.add_theme_font_size_override("font_size", 12)
	_head.add_theme_color_override("font_color", Color(0.90, 0.84, 0.68))
	vb.add_child(_head)
	var make := HBoxContainer.new()
	make.add_theme_constant_override("separation", 6)
	vb.add_child(make)
	for kind in Army.ORDER:
		var b := Button.new()
		b.text = "Formar %s" % ("séquito" if kind == "espadachines" else String(Army.KINDS[kind].name).to_lower())
		b.add_theme_font_size_override("font_size", 12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 30
		UIStyle.style_button(b, UIStyle.GOLD)
		var k: String = kind
		b.pressed.connect(func():
			var why := Army.current.create_company(k) if Army.current else "Sin ejército."
			if why != "" and _gm: _gm.game_notification.emit(why, "warning")
			refresh())
		make.add_child(b)
	_hint = Label.new()
	_hint.text = "Hacé clic en el terreno donde va el estandarte (clic derecho cancela)."
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_hint.visible = false
	vb.add_child(_hint)
	vb.add_child(UIStyle.rule(0.5))
	var sc := ScrollContainer.new()
	UIStyle.style_scroll(sc)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(440, 300)
	vb.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	vb.add_child(bottom)
	var all := Button.new()
	all.text = "Convocar a todas"
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(all, UIStyle.GOLD)
	all.pressed.connect(func():
		if Army.current: Army.current.raise_all()
		refresh())
	bottom.add_child(all)
	var close := Button.new()
	close.text = "Cerrar (J)"
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(close)
	close.pressed.connect(func(): _panel.visible = false; _stop_moving())
	bottom.add_child(close)
	_panel.visible = false

## Verde con la moral alta, ámbar a media, rojo cerca del desbande.
static func morale_color(m: float) -> Color:
	if m >= 60.0: return Color(0.45, 0.72, 0.36)
	if m >= Army.ROUT_AT + 15.0: return Color(0.86, 0.66, 0.28)
	return Color(0.82, 0.32, 0.24)

## "En sus casas", "Formada" o "Desbandada".
static func status_label(c: Dictionary) -> String:
	if bool(c.get("routed", false)): return "desbandada"
	return "formada" if bool(c.get("raised", false)) else "en sus casas"

func refresh() -> void:
	var army := Army.current
	if army == null or _list == null: return
	var tier: int = SettlementTiers.current.tier if SettlementTiers.current else 0
	_head.text = "Milicia: %d de %d (cada cuartel entrena dos compañías; la leva lo duplica). Una compañía nueva se lleva hasta la mitad de los adultos libres. Séquito: %d de %d (sube con el nivel de la aldea; cobra %d de oro por día cada uno). Las compañías trabajan en la aldea hasta que se las convoca; la alarma convoca a todas." % [
		army.soldiers_of(false), Army.militia_cap(army.barracks_slots()), army.soldiers_of(true), Army.retinue_cap(tier), Army.RETINUE_GOLD_PER_DAY]
	for c in _list.get_children(): c.queue_free()
	if army.companies.is_empty():
		var none := Label.new()
		none.text = "Todavía no hay compañías. Con un cuartel se forman lanceros y arqueros; con una herrería o acero de sal, el séquito."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size.x = 420
		none.add_theme_color_override("font_color", Color(0.78, 0.70, 0.54))
		_list.add_child(none)
		return
	for c in army.companies:
		_list.add_child(_card(army, c))

func _small(text: String, cb: Callable, on: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 11)
	b.custom_minimum_size = Vector2(0, 26)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(b)
	if on:
		b.add_theme_stylebox_override("normal", UIStyle.wood_button("hover"))
		b.add_theme_color_override("font_color", UIStyle.GOLD)
	b.pressed.connect(cb)
	return b

func _card(army: Army, c: Dictionary) -> Control:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.055, 0.032, 0.92)
	sb.set_border_width_all(1)
	sb.border_color = Army.KIND_COLOR.get(c.kind, Color(0.5, 0.4, 0.25)).lerp(Color(0.58, 0.43, 0.22), 0.4)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 6; sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	var name_lbl := Label.new()
	name_lbl.text = String(c.name)
	var f := UIStyle.title_font()
	if f: name_lbl.add_theme_font_override("font", f)
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_lbl)
	var st := Label.new()
	st.text = status_label(c)
	st.add_theme_font_size_override("font_size", 11)
	st.add_theme_color_override("font_color", Color(0.95, 0.55, 0.45) if c.routed else Color(0.86, 0.79, 0.62))
	top.add_child(st)
	var det := Label.new()
	det.text = "%d soldados  ·  formación %s  ·  %s  ·  moral %d" % [c.members.size(), c.formation, c.stance, int(c.morale)]
	det.add_theme_font_size_override("font_size", 11)
	det.add_theme_color_override("font_color", Color(0.86, 0.79, 0.62))
	vb.add_child(det)
	var bar := ProgressBar.new()
	bar.min_value = 0; bar.max_value = 100; bar.value = float(c.morale)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("background", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = morale_color(float(c.morale))
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)
	var id: int = int(c.id)
	if c.raised:
		row.add_child(_small("Licenciar", func(): army.disband(id); refresh()))
		row.add_child(_small("Mover", func():
			_moving_id = id
			if _hint: _hint.visible = true))
	else:
		var b := _small("Convocar", func(): army.raise(id); refresh())
		b.disabled = bool(c.routed)
		b.tooltip_text = "Se rearma cuando recupera la moral." if c.routed else "Dejan el trabajo y forman detrás del estandarte."
		row.add_child(b)
	row.add_child(_small("Cerrada", func(): army.set_formation(id, "cerrada"); refresh(), c.formation == "cerrada"))
	row.add_child(_small("Abierta", func(): army.set_formation(id, "abierta"); refresh(), c.formation == "abierta"))
	row.add_child(_small("Mantener", func(): army.set_stance(id, "mantener"); refresh(), c.stance == "mantener"))
	row.add_child(_small("Atacar", func(): army.set_stance(id, "atacar"); refresh(), c.stance == "atacar"))
	return card
