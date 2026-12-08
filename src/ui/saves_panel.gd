class_name SavesPanel
extends PanelContainer
## La lista de partidas (8-dic, paneles 4 y 5 de docs/referencias/inicio/inicio_1.jpg), para cargar o para guardar:
## una fila por partida con su foto, su nombre, la estación y el año, y cuánta gente tenía; la elegida con el borde
## dorado; borrar pide confirmar (un segundo clic). Para guardar, arriba el nombre (tocar una fila copia su nombre: se
## sobrescribe esa, salvo el autoguardado y el guardado rápido, que dan una ranura nueva). Lo usan la portada
## (TitleScreen) y el menú de pausa (PauseMenu).

signal load_requested(slot: String)
signal save_requested(slot: String, name: String)
signal closed

var mode := "cargar"                ## "cargar" o "guardar"
var _rows: VBoxContainer = null
var _name: LineEdit = null
var _go: Button = null
var _selected := ""
var _entries: Array = []
var _armed_delete := ""             ## la ranura que espera el segundo clic para borrarse
var _title: Label = null

func _init(p_mode: String = "cargar") -> void:
	mode = p_mode
	name = "Partidas_" + mode
	var parts := Menus.sheet("Cargar partida" if mode == "cargar" else "Guardar partida", 520.0)
	var sheet: PanelContainer = parts[0]
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(sheet)
	var box: VBoxContainer = parts[1]
	_title = box.find_child("Titulo", true, false)
	if mode == "guardar":   # el nombre (panel 5)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		row.add_child(Menus.ink("Nombre:", 16))
		_name = LineEdit.new()
		_name.name = "Nombre"
		_name.placeholder_text = "Mi aldea"
		_name.max_length = 40
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.add_theme_stylebox_override("normal", UIStyle.field(4.0))
		_name.add_theme_stylebox_override("focus", UIStyle.field(4.0))
		_name.add_theme_color_override("font_color", UIStyle.INK)
		_name.add_theme_font_size_override("font_size", 16)
		_name.text_changed.connect(func(_t): _refresh_go())
		_name.text_submitted.connect(func(_t): _go_pressed())
		row.add_child(_name)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(480, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.name = "Filas"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	var back := Menus.plaque("Volver", 17, 120.0)
	back.name = "Volver"
	back.pressed.connect(func(): closed.emit())
	foot.add_child(back)
	_go = Menus.plaque("Cargar" if mode == "cargar" else "Guardar", 17, 150.0)
	_go.name = "Hacer"
	_go.pressed.connect(_go_pressed)
	foot.add_child(_go)

## Vuelve a leer las partidas de la carpeta.
func refresh() -> void:
	_entries = SaveStore.list()
	_armed_delete = ""
	if mode == "cargar" and (_selected == "" or not _entries.any(func(e): return e.slot == _selected)):
		_selected = String(_entries[0].slot) if not _entries.is_empty() and _entries[0].ok else ""
	for c in _rows.get_children(): c.queue_free()
	if _entries.is_empty():
		_rows.add_child(Menus.ink("Todavía no hay partidas guardadas.", 15, true))
	for e in _entries: _rows.add_child(_row(e))
	_refresh_go()

func _row(e: Dictionary) -> Control:
	var slot := String(e.slot)
	var b := Button.new()
	b.name = "Fila_" + slot
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(470, 70)
	var on := slot == _selected
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := UIStyle.field(3.0) as StyleBoxFlat
		if on or state != "normal":
			sb.border_color = Color(0.98, 0.78, 0.32) if on else Color(0.80, 0.60, 0.28)
			sb.set_border_width_all(3 if on else 2)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.offset_top = 4
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 10)
	b.add_child(row)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(100, 56)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if String(e.get("foto", "")) != "":
		var img := Image.load_from_file(String(e.foto))
		if img: pic.texture = ImageTexture.create_from_image(img)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	var fila: Dictionary = e.get("fila", {})
	var nm := Menus.ink(String(fila.get("nombre", slot)), 17)
	if UIStyle.title_font(): nm.add_theme_font_override("font", UIStyle.title_font())
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(nm)
	var date := Menus.ink(String(fila.get("fecha", "")), 13, true)
	date.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(date)
	if int(fila.get("gente", -1)) >= 0:   # la gente (el ícono de la barra de arriba)
		var g := HBoxContainer.new()
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var gi := TextureRect.new()
		var gp := TopBar.HUD % "icon_population"
		if ResourceLoader.exists(gp): gi.texture = load(gp)
		gi.custom_minimum_size = Vector2(22, 22)
		gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(gi)
		var gn := Menus.ink(str(int(fila.gente)), 16)
		gn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(gn)
		row.add_child(g)
	if not SaveStore.RESERVED.has(slot) or mode == "cargar":
		var del := Button.new()   # borrar: con un segundo clic (no se deshace)
		del.name = "Borrar_" + slot
		del.focus_mode = Control.FOCUS_NONE
		del.text = "¿Borrar?" if _armed_delete == slot else "✕"
		del.tooltip_text = "Borrar esta partida (no se puede deshacer)"
		del.custom_minimum_size = Vector2(36 if _armed_delete != slot else 86, 34)
		del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ds := StyleBoxFlat.new()
		ds.bg_color = Color(0.62, 0.16, 0.12)
		ds.set_corner_radius_all(5)
		ds.set_border_width_all(2)
		ds.border_color = Color(0.25, 0.08, 0.05)
		for st in ["normal", "hover", "pressed"]: del.add_theme_stylebox_override(st, ds)
		del.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
		del.add_theme_font_size_override("font_size", 15)
		del.pressed.connect(func():
			if _armed_delete == slot:
				SaveStore.remove(slot)
				if _selected == slot: _selected = ""
				refresh()
			else:
				_armed_delete = slot
				_redraw())
		row.add_child(del)
	b.disabled = not bool(e.ok)
	b.pressed.connect(func():
		_selected = slot
		_armed_delete = ""
		if mode == "guardar" and _name: _name.text = String(fila.get("nombre", slot))
		_redraw())
	return b

func _redraw() -> void:
	for c in _rows.get_children(): c.queue_free()
	if _entries.is_empty(): _rows.add_child(Menus.ink("Todavía no hay partidas guardadas.", 15, true))
	for e in _entries: _rows.add_child(_row(e))
	_refresh_go()

## El botón de abajo: cargar la elegida, o guardar con el nombre (y si ese nombre ya es de una, "Sobrescribir").
func _refresh_go() -> void:
	if mode == "cargar":
		_go.disabled = _selected == ""
		return
	var n := _name.text.strip_edges()
	_go.disabled = n == ""
	var slot := SaveStore.slot_for_name(n)
	_go.text = "Sobrescribir" if n != "" and _entries.any(func(e): return e.slot == slot) else "Guardar"

func _go_pressed() -> void:
	if _go.disabled: return
	if mode == "cargar": load_requested.emit(_selected)
	else:
		var n := _name.text.strip_edges()
		save_requested.emit(SaveStore.slot_for_name(n), n)
