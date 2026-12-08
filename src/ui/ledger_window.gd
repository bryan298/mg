class_name LedgerWindow
extends CanvasLayer
## La ventana de cuentas (8-dic, pedido del usuario; referencia docs/referencias/cuentas/cuentas_1.jpg; ALDEANOS 5.56).
## El libro de cuero abierto sobre la aldea, colgado de su viga con la ✕ (panel 1), con tres señaladores a la derecha:
##   - Gente (panel 2): la curva de la gente día por día con las estaciones pintadas debajo y, de la estación elegida, los
##     cuatro números (nacieron, llegaron, murieron, se fueron); en la otra hoja, chicos, adultos y ancianos, y de qué se
##     murió en esa estación.
##   - Producción (panel 4): la tabla de cada cosa en la estación elegida: hecho, usado, comido, podrido, quemado y lo que
##     hay, con la flechita de si subió o bajó contra la estación de antes.
##   - Muertes (panel 3): las causas de toda la partida con su ícono y su barra, y los últimos que murieron.
## Abajo, la vara con las cuatro estaciones del año (panel 5; ‹ › cambia de año). Solo lee el libro de cuentas (Ledger)
## y el registro de muertos: no decide nada. Se abre con su botón (el libro) o Tab; se cierra con la ✕, Tab o Esc.

var ledger: Ledger = null
var deaths: Deaths = null
var open := false
var page := "gente"                  ## "gente", "produccion" o "muertes"
var season := -1                     ## la estación elegida (contada desde el principio; -1: la última con días)

var _root: Control = null
var _left: VBoxContainer = null
var _right: VBoxContainer = null
var _marks := {}                     ## página → su señalador
var _tabs: HBoxContainer = null
var _year_lbl: Label = null
var _title: Label = null

const HUD := "res://assets/ui/hud/%s.png"
const BAND := [Color(0.55, 0.78, 0.45, 0.32), Color(0.95, 0.80, 0.35, 0.32), Color(0.93, 0.58, 0.35, 0.32), Color(0.55, 0.72, 0.92, 0.32)]
const COLS := [["hecho", "hammer", "Hecho"], ["usado", "barrow", "Usado"], ["comido", "stew", "Comido"], ["podrido", "rot", "Podrido"],
	["quemado", "fire", "Quemado"], ["hay", "sack", "Hay"]]

func _ready() -> void:
	layer = 60
	_root = Control.new()
	_root.name = "Cuentas"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP   # el mundo no recibe clics mientras el libro está abierto
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	center.add_child(col)
	var head := PanelContainer.new()   # la viga de la que cuelga el libro, con su ✕
	head.add_theme_stylebox_override("panel", UIStyle.bar_box())
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.custom_minimum_size = Vector2(520, 0)
	col.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	_title = Label.new()
	_title.text = "Cuentas de la aldea"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UIStyle.title_font(): _title.add_theme_font_override("font", UIStyle.title_font())
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", UIStyle.GOLD)
	hrow.add_child(_title)
	var x := Button.new()
	x.name = "Cerrar"
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]: x.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	x.add_theme_font_size_override("font_size", 20)
	x.add_theme_color_override("font_color", UIStyle.GOLD)
	x.pressed.connect(close)
	hrow.add_child(x)
	var book_row := HBoxContainer.new()
	book_row.add_theme_constant_override("separation", 0)
	col.add_child(book_row)
	var book := PanelContainer.new()   # el cuero con las dos hojas
	book.name = "Libro"
	book.add_theme_stylebox_override("panel", _leather())
	book_row.add_child(book)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 4)
	book.add_child(pages)
	_left = _page(pages)
	_right = _page(pages)
	var marks := VBoxContainer.new()   # los señaladores de tela, a la derecha (panel 1)
	marks.add_theme_constant_override("separation", 6)
	marks.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	book_row.add_child(marks)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	marks.add_child(spacer)
	for e in [["gente", HUD % "icon_population", Color(0.32, 0.45, 0.62), "La gente"], ["produccion", Toolbar.ICONS % "sack", Color(0.38, 0.52, 0.28), "Lo que se hace y se gasta"],
			["muertes", Toolbar.ICONS % "cross", Color(0.55, 0.20, 0.15), "Las muertes"]]:
		var b := _bookmark(String(e[1]), e[2], String(e[3]))
		b.name = "Senalador_" + String(e[0])
		var key := String(e[0])
		b.pressed.connect(func(): show_page(key))
		marks.add_child(b)
		_marks[key] = b
	var rod := PanelContainer.new()   # la vara con las estaciones (panel 5)
	rod.add_theme_stylebox_override("panel", UIStyle.beam())
	rod.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(rod)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 8)
	rod.add_child(rrow)
	rrow.add_child(_arrow("‹", -1))
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	rrow.add_child(_tabs)
	_year_lbl = Label.new()
	_year_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
	_year_lbl.add_theme_font_size_override("font_size", 15)
	_year_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rrow.add_child(_year_lbl)
	rrow.add_child(_arrow("›", 1))
	_root.visible = false

## Tab abre y cierra; Esc cierra. Abierto, las demás teclas no llegan al juego (el revisor: H, B, P prendían herramientas
## debajo del velo). Con una línea de texto con foco (el nombre de la partida), Tab no es del libro.
func _input(event: InputEvent) -> void:
	if not event is InputEventKey: return
	if get_viewport().gui_get_focus_owner() is LineEdit: return
	var down: bool = event.pressed and not event.echo
	if down and (event.keycode == KEY_TAB or (open and event.keycode == KEY_ESCAPE)):
		toggle()
		get_viewport().set_input_as_handled()
	elif open:
		get_viewport().set_input_as_handled()

func toggle() -> void:
	if open: close()
	else: show_book()

func show_book() -> void:
	open = true
	_root.visible = true
	season = -1
	refresh()

func close() -> void:
	open = false
	_root.visible = false

func show_page(p: String) -> void:
	page = p
	refresh()

## Vuelve a dibujar las dos hojas con lo de ahora.
func refresh() -> void:
	if ledger == null: return
	var seasons := Ledger.seasons_of(ledger.days)
	if season < 0 or not seasons.has(season): season = seasons.back() if not seasons.is_empty() else 0
	for k in _marks: (_marks[k] as Button).set_pressed_no_signal(k == page)
	_fill_tabs(seasons)
	for c in _left.get_children(): c.queue_free()
	for c in _right.get_children(): c.queue_free()
	if ledger.days.is_empty():
		_left.add_child(_ink("Todavía no terminó el primer día: las cuentas se anotan al cambiar de día.", 15, true, 440.0))
		return
	match page:
		"gente": _people_pages()
		"produccion": _goods_pages()
		_: _deaths_pages()

# ── Las hojas ────────────────────────────────────────────────────────────────

func _people_pages() -> void:
	var sum := Ledger.season_sum(ledger.days, season)
	_left.add_child(_heading("La gente"))
	var chart := Chart.new()
	chart.name = "Curva"
	chart.records = ledger.days
	chart.mark = season
	chart.custom_minimum_size = Vector2(430, 250)
	_left.add_child(chart)
	var tally := HBoxContainer.new()   # los cuatro números de la estación (panel 2)
	tally.name = "Numeros"
	tally.alignment = BoxContainer.ALIGNMENT_CENTER
	tally.add_theme_constant_override("separation", 8)
	_left.add_child(tally)
	var died := 0
	for k in sum.muertes: died += int(sum.muertes[k])
	for e in [["baby", sum.nac, "Nacieron"], ["boat", sum.lleg, "Llegaron"], ["cross", died, "Murieron"], ["homeless_hud", sum.fueron, "Se fueron"]]:
		tally.add_child(_tally(String(e[0]), int(e[1]), String(e[2])))
	_right.add_child(_heading(Ledger.season_name(season)))
	var last: Dictionary = _last_day_of(season)
	_right.add_child(_ink("Al terminar: %d personas (%d chicos, %d adultos, %d ancianos)." % [int(last.get("gente", 0)), int(last.get("ninos", 0)), int(last.get("adultos", 0)), int(last.get("ancianos", 0))], 15, false, 440.0))
	_right.add_child(_ink("Entre %d y %d en la estación." % [int(sum.gente_min), int(sum.gente_max)], 14, true))
	_right.add_child(_heading("De qué se murió"))
	if sum.muertes.is_empty(): _right.add_child(_ink("Nadie, en esta estación.", 14, true))
	else: _causes(_right, sum.muertes)

func _goods_pages() -> void:
	var sum := Ledger.season_sum(ledger.days, season)
	var base = ledger.hay_before(season)   # lo que había al empezar la estación (null: no se sabe, sin flechitas)
	var rows := Ledger.goods_rows(sum, base if base is Dictionary else {}, base is Dictionary)
	_left.add_child(_heading("Lo que se hizo y se gastó · " + Ledger.season_name(season)))
	if rows.is_empty():
		_left.add_child(_ink("Nada se movió en esta estación.", 14, true))
		return
	var half := int(ceil(rows.size() / 2.0))
	_table(_left, rows.slice(0, half))
	_right.add_child(_heading(" "))
	_table(_right, rows.slice(half))

func _deaths_pages() -> void:
	var tot := ledger.totals()
	_left.add_child(_heading("De qué se murió (toda la partida)"))
	if tot.muertes.is_empty(): _left.add_child(_ink("Nadie murió todavía.", 14, true))
	else: _causes(_left, tot.muertes)
	_left.add_child(_ink("Nacieron %d · llegaron %d · se fueron %d." % [int(tot.nac), int(tot.lleg), int(tot.fueron)], 14, true, 440.0))
	_right.add_child(_heading("Los últimos que murieron"))
	var list: Array = (deaths.dead if deaths else []).filter(func(d): return not bool(d.get("enemigo", false)))
	if list.is_empty(): _right.add_child(_ink("Nadie.", 14, true))
	var shown := list.slice(maxi(list.size() - 9, 0))
	shown.reverse()
	for d in shown:
		var day := int(floor(float(d.get("murio", 0.0))))
		_right.add_child(_ink("%s, %d años · %s · día %d" % [String(d.nombre), int(float(d.get("edad", 0.0))), _cause_words(String(d.causa)), day], 14, false, 440.0))

# ── Piezas ───────────────────────────────────────────────────────────────────

## La tabla (panel 4): una fila por cosa con su ícono y las columnas con su ícono arriba; la flechita en "hay".
func _table(parent: Control, rows: Array) -> void:
	var scroll := ScrollContainer.new()   # con muchas cosas, la hoja no crece fuera de la pantalla (el revisor)
	scroll.custom_minimum_size = Vector2(440, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	parent = scroll
	var grid := GridContainer.new()
	grid.name = "Tabla"
	grid.columns = COLS.size() + 1
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	grid.add_child(Control.new())
	for c in COLS:
		var h := _icon(Toolbar.ICONS % String(c[1]), 30)
		h.tooltip_text = String(c[2])
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(h)
	for r in rows:
		var t := String(r.tipo)
		var ic := _icon(Toolbar.ICONS % String(Toolbar.ITEM_ICON.get(t, "sack")), 30)
		ic.tooltip_text = String(Stocks.catalog(t).get("nombre", t)).capitalize()
		ic.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(ic)
		for c in COLS:
			var v = r.get(String(c[0]), 0)
			var txt := ("%.1f" % float(v)) if v is float and absf(float(v) - round(float(v))) > 0.05 else str(int(round(float(v))))
			if String(c[0]) == "hay" and int(r.tendencia) != 0: txt += " ↑" if int(r.tendencia) > 0 else " ↓"
			var l := _ink(txt, 16)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			l.custom_minimum_size = Vector2(48, 0)
			if String(c[0]) == "hay" and int(r.tendencia) != 0: l.add_theme_color_override("font_color", Color(0.25, 0.48, 0.18) if int(r.tendencia) > 0 else UIStyle.INK_RED)
			elif float(v) == 0.0: l.add_theme_color_override("font_color", Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, 0.35))
			grid.add_child(l)

## Las causas (panel 3): ícono, número y barra.
func _causes(parent: Control, causes: Dictionary) -> void:
	var most := 1
	for k in causes: most = maxi(most, int(causes[k]))
	var keys := causes.keys()
	keys.sort_custom(func(a, b): return int(causes[a]) > int(causes[b]))
	for k in keys:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		parent.add_child(row)
		var ic := _icon(_cause_icon(String(k)), 26)
		ic.tooltip_text = _cause_words(String(k))
		ic.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(ic)
		var n := _ink(str(int(causes[k])), 16)
		n.custom_minimum_size = Vector2(30, 0)
		row.add_child(n)
		var bar := ColorRect.new()
		bar.color = Color(0.25, 0.17, 0.10, 0.85)
		bar.custom_minimum_size = Vector2(maxf(130.0 * float(causes[k]) / float(most), 6.0), 7)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var w := _ink(_cause_words(String(k)), 13, true)
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		w.clip_text = true
		w.custom_minimum_size = Vector2(150, 0)
		w.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(w)

## El ícono de una causa (por palabras: las causas son frases, "las mordidas de los lobos").
static func cause_icon_name(cause: String) -> String:
	var c := cause.to_lower()
	if c.contains("frío") or c.contains("resfr"): return "cold"
	if c.contains("hambre"): return "stew"
	if c.contains("sed"): return "water"
	if c.contains("vejez"): return "cane"
	if c.contains("lobo") or c.contains("jabal") or c.contains("saquead"): return "sword"
	if c.contains("herida"): return "heart"
	if c.contains("disent") or c.contains("enferm"): return "herbs"
	return "cross"

func _cause_icon(cause: String) -> String:
	var n := cause_icon_name(cause)
	return HUD % "icon_sword" if n == "sword" else Toolbar.ICONS % n

static func _cause_words(cause: String) -> String:
	return {"frío": "de frío", "hambre": "de hambre", "sed": "de sed", "vejez": "de vejez"}.get(cause, cause)

func _tally(icon: String, n: int, tip: String) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UIStyle.field(4.0))
	box.tooltip_text = tip
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	row.add_child(_icon(HUD % "icon_homeless" if icon == "homeless_hud" else Toolbar.ICONS % icon, 26))
	var l := _ink(str(n), 18)
	if UIStyle.title_font(): l.add_theme_font_override("font", UIStyle.title_font())
	row.add_child(l)
	return box

func _fill_tabs(seasons: Array) -> void:
	for c in _tabs.get_children(): c.queue_free()
	var year := int(season / 4)
	_year_lbl.text = "año %d" % (year + 1)
	for s in 4:
		var i := year * 4 + s
		var b := Button.new()
		b.name = "Estacion_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(54, 60)
		b.disabled = not seasons.has(i)
		b.tooltip_text = Ledger.season_name(i)
		b.icon = load(HUD % ("icon_season_%d" % s)) if ResourceLoader.exists(HUD % ("icon_season_%d" % s)) else null
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 34)
		b.text = str(year + 1)
		b.add_theme_font_size_override("font_size", 14)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb := StyleBoxFlat.new()   # el estandarte que cuelga de la vara
			sb.bg_color = Color(0.92, 0.85, 0.68) if st != "disabled" else Color(0.70, 0.64, 0.52, 0.6)
			sb.corner_radius_bottom_left = 10
			sb.corner_radius_bottom_right = 10
			sb.set_border_width_all(2)
			sb.border_color = Color(0.45, 0.32, 0.17)
			if st in ["pressed", "hover_pressed"]:
				sb.border_color = Color(0.98, 0.78, 0.32)
				sb.set_border_width_all(3)
				sb.shadow_color = Color(1.0, 0.75, 0.28, 0.55)
				sb.shadow_size = 7
			b.add_theme_stylebox_override(st, sb)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, UIStyle.INK)
		b.set_pressed_no_signal(i == season)
		b.pressed.connect(func():
			season = i
			refresh())
		_tabs.add_child(b)

func _arrow(glyph: String, step: int) -> Button:
	var b := Button.new()
	b.name = "Anio_%d" % step
	b.text = glyph
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", UIStyle.GOLD)
	b.pressed.connect(func():
		var seasons := Ledger.seasons_of(ledger.days)
		var want := season + step * 4
		if want < 0: return   # no hay año antes del primero (el revisor: la división entera llevaba a la primavera)
		var pick := -1
		for i in seasons: if floori(i / 4.0) == floori(want / 4.0) and (pick < 0 or absi(i - want) < absi(pick - want)): pick = i
		if pick >= 0:
			season = pick
			refresh())
	return b

func _last_day_of(i: int) -> Dictionary:
	var out := {}
	for r in ledger.days:
		if Ledger.season_index(int(r.d)) == i: out = r
	return out

func _page(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.parchment(-10.0))
	p.custom_minimum_size = Vector2(480, 470)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v

static func _leather() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()   # las tapas de cuero (panel 1)
	sb.bg_color = Color(0.36, 0.13, 0.07)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(4)
	sb.border_color = Color(0.22, 0.07, 0.03)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

func _bookmark(icon: String, cloth: Color, tip: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(54, 50)
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := StyleBoxFlat.new()   # la cinta de tela que asoma del libro
		var on: bool = st in ["pressed", "hover_pressed"]
		sb.bg_color = cloth.lightened(0.15 if st == "hover" or on else 0.0)
		sb.corner_radius_top_right = 8
		sb.corner_radius_bottom_right = 8
		sb.set_border_width_all(2)
		sb.border_color = Color(0.98, 0.78, 0.32) if on else cloth.darkened(0.4)
		sb.content_margin_left = 6
		b.add_theme_stylebox_override(st, sb)
	var tr := _icon(icon, 34)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(tr)
	return b

static func _icon(path: String, px: int) -> TextureRect:
	var tr := TextureRect.new()
	if ResourceLoader.exists(path): tr.texture = load(path)
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr

## Un texto sobre la hoja; `wrap` > 0: se corta en renglones de ese ancho (sin ancho, un Label que corta se parte letra
## por letra en una columna: la primera foto).
static func _ink(text: String, size: int, soft := false, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.INK_SOFT if soft else UIStyle.INK)
	return l

static func _heading(text: String) -> Label:
	var l := _ink(text, 17)
	if UIStyle.title_font(): l.add_theme_font_override("font", UIStyle.title_font())
	return l

## La curva de la gente (panel 2): las bandas de las estaciones, la grilla con sus números, la línea y la estación
## elegida un poco más marcada.
class Chart extends Control:
	var records: Array = []
	var mark := -1

	func _draw() -> void:
		if records.is_empty(): return
		var font := get_theme_default_font()
		var pad := Vector2(34, 22)
		var area := Rect2(Vector2(pad.x, 6), size - Vector2(pad.x + 8, pad.y + 6))
		var d0 := int(records[0].d)
		var d1 := maxi(int(records[records.size() - 1].d), d0 + 1)
		var top := 10
		for r in records: top = maxi(top, int(r.gente))
		top = int(ceil(float(top) / 8.0)) * 8   # de a 8: los cuatro renglones de la grilla caen en números enteros (el revisor)
		var xof := func(d: float) -> float: return area.position.x + (d - float(d0)) / float(d1 - d0) * area.size.x
		var yof := func(n: float) -> float: return area.end.y - n / float(top) * area.size.y
		# Las estaciones, pintadas (la elegida, más fuerte)
		for i in range(Ledger.season_index(d0), Ledger.season_index(d1) + 1):
			var a := maxf(xof.call(float(i * GameClock.DAYS_PER_SEASON) + 0.5), area.position.x)
			var b := minf(xof.call(float((i + 1) * GameClock.DAYS_PER_SEASON) + 0.5), area.end.x)
			if b <= a: continue
			var col: Color = LedgerWindow.BAND[posmod(i, 4)]
			if i == mark: col.a = 0.6
			draw_rect(Rect2(a, area.position.y, b - a, area.size.y), col)
		# La grilla y sus números
		var ink := Color(0.20, 0.13, 0.07)
		for k in 5:
			var n := float(top) * k / 4.0
			var y: float = yof.call(n)
			draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(ink, 0.18), 1.0)
			draw_string(font, Vector2(2, y + 5), str(int(n)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ink, 0.8))
		var step := maxi(int(ceil(float(d1 - d0) / 6.0)), 1)
		for d in range(d0, d1 + 1, step):
			var x: float = xof.call(float(d))
			draw_string(font, Vector2(x - 8, area.end.y + 16), str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ink, 0.8))
		draw_line(area.position, Vector2(area.position.x, area.end.y), Color(ink, 0.7), 1.5)
		draw_line(Vector2(area.position.x, area.end.y), area.end, Color(ink, 0.7), 1.5)
		# La línea de la gente
		var pts := PackedVector2Array()
		for r in records: pts.append(Vector2(xof.call(float(r.d)), yof.call(float(r.gente))))
		if pts.size() >= 2: draw_polyline(pts, ink, 2.2, true)
		elif pts.size() == 1: draw_circle(pts[0], 3.0, ink)
