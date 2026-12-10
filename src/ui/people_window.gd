class_name PeopleWindow
extends CanvasLayer
## La lista de la gente (10-dic, pedido del usuario; la de Farthest Frontier y Manor Lords): todos los de la
## aldea con su oficio y cómo están. Se busca por nombre y se filtra (todos, enfermos, sin casa, sin puesto o
## por oficio: UIInfo.filter_people, puro y con prueba). Un clic en una fila elige a la persona (su ficha) y
## lleva la cámara (lo hace Main con `on_pick`). Se abre con su botón de la barra de arriba o con F2.

const KEY := KEY_F2
const WIDTH: float = 420.0

var people: People = null
var sites: Sites = null
var camera_rig = null                ## mientras se escribe en el buscador, WASD no mueve la cámara
var on_pick: Callable = Callable()   ## (id): la ficha y la cámara (Main)
var open := false
var mode := "todos"                  ## el filtro: "todos", "enfermos", "sin_casa", "sin_puesto" u "oficio"
var tipo := ""                       ## con "oficio": el tipo de edificio
var shown: Array = []                ## los ids que muestra (para las sondas)
var _panel: Control = null
var _search: LineEdit = null
var _jobs: OptionButton = null
var _filter_btns := {}
var _list: VBoxContainer = null
var _count: Label = null
var _sig := ""
var _tick := 0.0
var _rt := RealTime.new()

func setup(p_people: People, p_sites: Sites) -> void:
	people = p_people
	sites = p_sites
	layer = 43
	_build()
	_panel.visible = false

func toggle() -> void:
	show_window(not open)

func show_window(on: bool) -> void:
	open = on
	_panel.visible = on
	if not on and _search and _search.has_focus(): _search.release_focus()
	if on:
		_sig = ""
		_refresh()

func set_filter(m: String, t: String = "") -> void:
	mode = m
	tipo = t
	for k in _filter_btns: (_filter_btns[k] as Button).set_pressed_no_signal(k == mode)
	if mode != "oficio" and _jobs: _jobs.select(0)
	_sig = ""
	_refresh()

## Un clic fuera del buscador lo suelta (un LineEdit no suelta el foco solo, y con él la cámara quedaba trabada).
func _input(event: InputEvent) -> void:
	if open and _search and _search.has_focus() and event is InputEventMouseButton and event.pressed \
			and not _search.get_global_rect().has_point(event.position):
		_search.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY:
			toggle()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and open:
			show_window(false)
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not open: return
	_tick -= _rt.step()   # tiempo de verdad: en pausa también se refresca
	if _tick > 0.0: return
	_tick = 0.5
	_refresh()

## El tipo de edificio del puesto de cada uno (id de la obra → tipo), para el filtro por oficio.
func _job_tipos() -> Dictionary:
	var out := {}
	if sites:
		for s in sites.sites: out[int(s.id)] = String(s.tipo)
	return out

func _refresh() -> void:
	if people == null: return
	var day := float(Clock.day)
	var list := UIInfo.filter_people(people.all(), _search.text, mode, tipo, _job_tipos(), day)
	var rows: Array = []
	for p in list: rows.append([p.id, p.name, _state_of(p, day)])
	var sig := str(rows)
	_count.text = "%d de %d" % [list.size(), people.count()]
	if sig == _sig: return   # igual que antes: no se rearma (no salta el scroll ni el mouse)
	_sig = sig
	shown = rows.map(func(r): return r[0])
	for c in _list.get_children(): c.queue_free()
	if rows.is_empty():
		var none := _label("Nadie con ese filtro.", 14, UIStyle.INK_SOFT)
		_list.add_child(none)
		return
	for r in rows: _list.add_child(_row(int(r[0]), String(r[1]), String(r[2])))

## Lo que dice la fila debajo del nombre: la edad, el oficio y lo que le pasa (enfermo, sin casa).
func _state_of(p: Person, day: float) -> String:
	var parts: PackedStringArray = ["%d años" % roundi(p.age(day))]
	if p.in_cradle or p.stage(day) == "nino": parts.append("chica" if p.sex == "f" else "chico")
	elif p.job >= 0 and sites and not sites.get_site(p.job).is_empty(): parts.append(Jobs.title(String(sites.get_site(p.job).tipo), p.sex))
	else: parts.append("peón")
	if p.sick != "": parts.append("enfermo" if p.sex != "f" else "enferma")
	if p.home < 0: parts.append("sin casa")
	return " · ".join(parts)

func _row(id: int, name: String, state: String) -> Control:
	var row := PanelContainer.new()
	row.name = "Persona_%d" % id
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.42, 0.25, 0.0)
	sb.set_content_margin_all(4)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.55, 0.42, 0.25, 0.18)
	row.add_theme_stylebox_override("panel", sb)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.tooltip_text = "Clic: su ficha y la cámara"
	row.mouse_entered.connect(func(): row.add_theme_stylebox_override("panel", hover))
	row.mouse_exited.connect(func(): row.add_theme_stylebox_override("panel", sb))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var n := _label(name, 15, UIStyle.INK)
	if UIStyle.title_font(): n.add_theme_font_override("font", UIStyle.title_font())
	col.add_child(n)
	col.add_child(_label(state, 12, UIStyle.INK_SOFT))
	row.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and on_pick.is_valid():
			_search.release_focus()   # el clic en una fila suelta el buscador: WASD vuelve a mover la cámara
			on_pick.call(id)
			row.accept_event())
	return row

func _build() -> void:
	var holder := VBoxContainer.new()
	holder.name = "VentanaGente"
	holder.add_theme_constant_override("separation", -6)
	holder.custom_minimum_size = Vector2(WIDTH, 0)
	holder.anchor_left = 1.0
	holder.anchor_right = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = -386.0 - WIDTH   # a la izquierda de la de oficios: se pueden ver las dos
	holder.offset_right = -386.0
	holder.offset_top = 90.0
	holder.offset_bottom = -96.0
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = holder
	add_child(holder)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UIStyle.beam())
	head.z_index = 1
	holder.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	var title := UIStyle.title("LA GENTE", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title)
	var x := Button.new()
	x.text = "✕"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.add_theme_color_override("font_color", UIStyle.GOLD)
	x.pressed.connect(func(): show_window(false))
	hrow.add_child(x)
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(body)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(box)
	# El buscador y cuántos se ven
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	box.add_child(srow)
	_search = LineEdit.new()
	_search.name = "Buscar"
	_search.placeholder_text = "Buscar por nombre…"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.add_theme_stylebox_override("normal", UIStyle.field())
	_search.add_theme_stylebox_override("focus", UIStyle.field())
	_search.add_theme_color_override("font_color", UIStyle.INK)
	_search.add_theme_color_override("font_placeholder_color", UIStyle.INK_SOFT)
	_search.add_theme_color_override("caret_color", UIStyle.INK)
	_search.text_changed.connect(func(_t: String):
		_sig = ""
		_refresh())
	_search.focus_entered.connect(func(): if camera_rig: camera_rig.keys_locked = true)   # escribir no mueve la cámara
	_search.focus_exited.connect(func(): if camera_rig: camera_rig.keys_locked = false)
	_search.text_submitted.connect(func(_t: String): _search.release_focus())   # Enter: listo, a mirar
	srow.add_child(_search)
	_count = _label("", 13, UIStyle.INK_SOFT)
	srow.add_child(_count)
	# Los filtros: todos, enfermos, sin casa, sin puesto; y por oficio
	var frow := HFlowContainer.new()
	frow.add_theme_constant_override("h_separation", 6)
	frow.add_theme_constant_override("v_separation", 6)
	box.add_child(frow)
	for f in UIInfo.FILTERS:
		var b := Button.new()
		b.name = "Filtro_" + String(f[0])
		b.text = String(f[1])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 28)
		UIStyle.style_toggle(b)
		var key: String = f[0]
		b.pressed.connect(func(): set_filter(key))
		frow.add_child(b)
		_filter_btns[key] = b
	_jobs = OptionButton.new()
	_jobs.name = "PorOficio"
	_jobs.focus_mode = Control.FOCUS_NONE
	_jobs.add_item("Por oficio…")
	for r in ProfessionsWindow.ROWS: _jobs.add_item(String(r[2]))
	UIStyle.style_button(_jobs)
	_jobs.item_selected.connect(func(i: int):
		if i <= 0: set_filter("todos")
		else: set_filter("oficio", String(ProfessionsWindow.ROWS[i - 1][0])))
	frow.add_child(_jobs)
	(_filter_btns["todos"] as Button).set_pressed_no_signal(true)
	box.add_child(UIStyle.rule())
	var scroll := ScrollContainer.new()
	scroll.name = "ListaGente"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 220)
	UIStyle.style_scroll(scroll)
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
