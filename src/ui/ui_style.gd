class_name UIStyle
extends RefCounted
# ── Madera, bronce y pergamino (tools/blender/salmar_ui_texturas.py) ─────────
# (Traído del juego viejo el 3-dic para el paso 9.2.) Estilo de Farthest Frontier / Manor Lords: paneles de madera oscura con filete
# y esquineras de bronce; pergamino para la Crónica y las cartas. 9-slice: los
# bordes no se estiran, el centro se repite (madera) o se estira (pergamino).

const THEME_DIR := "res://assets/ui/theme/"
const INK := Color(0.20, 0.13, 0.07)          ## texto sobre pergamino
const INK_SOFT := Color(0.36, 0.26, 0.16)
const INK_RED := Color(0.52, 0.16, 0.08)
static var _tex_cache: Dictionary = {}

## La primera letra en mayúscula y el resto como está (puro). `String.capitalize()` de Godot pone mayúscula a cada
## palabra ("Atados De Leña", "Cabaña Del Cazador"): en castellano no va.
static func first_upper(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)

static func _tex(file: String) -> Texture2D:
	if _tex_cache.has(file): return _tex_cache[file]
	var path := THEME_DIR + file
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[file] = t
	return t

static func _box(file: String, margin: float, content: Vector4, tile: bool, fallback: Color) -> StyleBox:
	# `margin` es lo que no se repite: el marco y su sombra sobre el interior. Si la
	# sombra quedara dentro de lo que se repite, se vería una costura en el medio.
	var t := _tex(file)
	if t == null:
		var f := StyleBoxFlat.new()
		f.bg_color = fallback
		f.content_margin_left = content.x; f.content_margin_top = content.y
		f.content_margin_right = content.z; f.content_margin_bottom = content.w
		return f
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = margin; sb.texture_margin_top = margin
	sb.texture_margin_right = margin; sb.texture_margin_bottom = margin
	sb.content_margin_left = content.x; sb.content_margin_top = content.y
	sb.content_margin_right = content.z; sb.content_margin_bottom = content.w
	var mode := StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if tile else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_horizontal = mode
	sb.axis_stretch_vertical = mode
	return sb

## Panel de madera con marco (paneles laterales, Consejo, bandeja de construcción).
static func wood_panel(pad: float = 8.0) -> StyleBox:
	return _box("ui_madera.png", 31.0, Vector4(18 + pad, 16 + pad, 18 + pad, 16 + pad), true, Color(0.10, 0.07, 0.04, 0.95))

## Hueco de madera más oscura (secciones de la barra de arriba, tarjetas).
static func section_box(pad: float = 0.0) -> StyleBox:
	return _box("ui_seccion.png", 8.0, Vector4(8 + pad, 3 + pad, 8 + pad, 3 + pad), true, Color(0.07, 0.05, 0.03, 0.85))

## Viga fina con filete de bronce (barra de arriba).
static func beam() -> StyleBox:
	return _box("ui_viga.png", 6.0, Vector4(12, 3, 12, 5), true, Color(0.08, 0.05, 0.03, 0.95))

## La barra de arriba (paso 8.2, panel 1 de docs/referencias/fase8/clima_8.2.jpg): madera con marco de
## hierro, filete de bronce y remaches en las esquinas.
static func bar_box() -> StyleBox:
	return _box("ui_barra.png", 16.0, Vector4(16, 6, 16, 6), true, Color(0.09, 0.06, 0.03, 0.97))

## Una textura del tema (los aros de las medallas, el divisor, el engranaje). null si falta.
static func theme_tex(file: String) -> Texture2D:
	return _tex(file)

## Botón redondo de aro de bronce (la velocidad, panel 1): el activo se prende naranja.
static func style_round(b: Button) -> void:
	var states := {"normal": "ui_boton_redondo.png", "hover": "ui_boton_redondo_encima.png", "pressed": "ui_boton_redondo_activo.png",
		"hover_pressed": "ui_boton_redondo_activo.png", "disabled": "ui_boton_redondo.png"}
	for st in states:
		var t := _tex(states[st])
		if t == null:
			style_toggle(b)
			return
		var sb := StyleBoxTexture.new()
		sb.texture = t
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.93, 0.84, 0.62))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.70))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.82))
	b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.96, 0.82))
	if title_font(): b.add_theme_font_override("font", title_font())

## Placa de madera para botones: "normal", "hover" o "pressed".
static func wood_button(state: String = "normal") -> StyleBox:
	var file: String = {"normal": "ui_boton.png", "hover": "ui_boton_encima.png", "pressed": "ui_boton_apretado.png"}.get(state, "ui_boton.png")
	return _box(file, 10.0, Vector4(10, 5, 10, 5), true, Color(0.30, 0.20, 0.11))

## Hoja de pergamino con bordes quemados (Crónica, cartas y diálogos). Texto en INK.
static func parchment(pad: float = 10.0) -> StyleBox:
	return _box("ui_pergamino.png", 40.0, Vector4(30 + pad, 26 + pad, 30 + pad, 26 + pad), false, Color(0.84, 0.77, 0.60))

## Botón de dos estados (decretos, edictos): el elegido con el borde de bronce encendido.
static func style_toggle(b: Button) -> void:
	style_button(b)
	b.add_theme_stylebox_override("pressed", wood_button("hover"))
	b.add_theme_stylebox_override("hover_pressed", wood_button("hover"))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.50))

## Casilla sobre el pergamino (paso 11a, panel 5 de docs/referencias/fase11/lena_11a.jpg): un
## recuadro un poco más claro con borde de tinta, para un dato con su ícono ("Leña 5 / 8").
static func field(pad: float = 6.0) -> StyleBox:
	var sb := StyleBoxFlat.new()   # el marco de bronce de las filas del panel 7 de la referencia del 8.2
	sb.bg_color = Color(0.93, 0.86, 0.70, 0.6)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.66, 0.48, 0.22, 0.95)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.25, 0.16, 0.07, 0.35)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(1, 2)
	sb.content_margin_left = pad + 4.0
	sb.content_margin_right = pad + 4.0
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

## Tira de pergamino para avisos (bordes finos).
static func slip() -> StyleBox:
	return _box("ui_tira.png", 10.0, Vector4(8, 5, 12, 5), false, Color(0.84, 0.77, 0.60, 0.95))

## Aplica las placas de madera a un botón (normal, encima, apretado y deshabilitado).
static func style_button(b: Button, font_color: Color = Color(0.93, 0.86, 0.68)) -> void:
	b.add_theme_stylebox_override("normal", wood_button("normal"))
	b.add_theme_stylebox_override("hover", wood_button("hover"))
	b.add_theme_stylebox_override("pressed", wood_button("pressed"))
	b.add_theme_stylebox_override("hover_pressed", wood_button("pressed"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var dis := wood_button("normal").duplicate()
	if dis is StyleBoxTexture: (dis as StyleBoxTexture).modulate_color = Color(0.6, 0.6, 0.6, 0.7)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.70))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.80, 0.45))

## Canal hundido de una barra de medida (necesidades del aldeano): madera casi
## negra con un filete de bronce, como las barras finas de Manor Lords.
static func meter_track() -> StyleBox:
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0.06, 0.04, 0.025, 0.92)
	f.set_border_width_all(1)
	f.border_color = Color(0.56, 0.41, 0.21, 0.85)
	f.set_corner_radius_all(2)
	f.shadow_color = Color(0, 0, 0, 0.45)
	f.shadow_size = 1
	f.shadow_offset = Vector2(0, 1)
	f.content_margin_left = 0; f.content_margin_right = 0
	f.content_margin_top = 0; f.content_margin_bottom = 0
	return f

static var _sheen: GradientTexture2D = null

## Relleno de las barras: degradé vertical blanco (claro arriba, sombra abajo) que se
## tiñe con `self_modulate`. Uno solo para todas: cambiar de color no crea estilos.
static func meter_sheen() -> Texture2D:
	if _sheen: return _sheen
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1.25, 1.25, 1.2), Color(1.0, 1.0, 1.0), Color(0.82, 0.82, 0.82), Color(0.55, 0.55, 0.55)])
	_sheen = GradientTexture2D.new()
	_sheen.gradient = g
	_sheen.width = 4
	_sheen.height = 16
	_sheen.fill_from = Vector2(0, 0)
	_sheen.fill_to = Vector2(0, 1)
	return _sheen

const TITLE_FONT := "res://assets/fonts/Cinzel.ttf"
const GOLD := Color(0.93, 0.80, 0.52)          ## títulos sobre madera

static func title_font() -> Font:
	return load(TITLE_FONT) if ResourceLoader.exists(TITLE_FONT) else null

## Título en Cinzel, dorado, con sombra (paneles de madera).
static func title(text: String, size: int = 20) -> Label:
	var l := Label.new()
	l.text = text
	var f := title_font()
	if f: l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## Raya de bronce para separar grupos dentro de un panel de madera.
static func rule(strength: float = 0.7) -> HSeparator:
	var s := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(0.62, 0.46, 0.24, strength)
	line.thickness = 1
	line.grow_begin = -6; line.grow_end = -6
	s.add_theme_stylebox_override("separator", line)
	s.add_theme_constant_override("separation", 10)
	return s

static var _knob: ImageTexture = null

## Perilla de bronce de los deslizadores (se dibuja una vez, sin archivos).
static func _knob_tex() -> ImageTexture:
	if _knob: return _knob
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length()
			var a := clampf(7.2 - d, 0.0, 1.0)
			var shade := clampf(1.15 - (x + y) / float(2 * n) * 0.7, 0.55, 1.15)
			var col := Color(0.70, 0.52, 0.26) * shade
			if d > 5.6: col = Color(0.18, 0.11, 0.05)          # borde oscuro
			col.a = a
			img.set_pixel(x, y, col)
	_knob = ImageTexture.create_from_image(img)
	return _knob

## Deslizador con canal hundido, lo recorrido en bronce y una perilla de bronce.
static func style_slider(sl: HSlider) -> void:
	var track := meter_track() as StyleBoxFlat
	track.content_margin_top = 3; track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.60, 0.44, 0.22)
	fill.set_corner_radius_all(2)
	fill.content_margin_top = 3; fill.content_margin_bottom = 3
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = Color(0.74, 0.56, 0.30)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	sl.add_theme_icon_override("grabber", _knob_tex())
	sl.add_theme_icon_override("grabber_highlight", _knob_tex())

const RES_ICON_DIR := "res://assets/ui/icons/resources/"
const RES_EMOJI := {"wood": "🪵", "stone": "🪨", "planks": "🪚", "iron_ingot": "⛏", "tools": "🔧", "food": "🍖"}

## Ícono pintado de un recurso (assets/ui/icons/resources); emoji si falta la imagen.
static func resource_icon(res: String, px: int = 20) -> Control:
	var path := RES_ICON_DIR + "icon_%s_resource.png" % res
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(px, px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var l := Label.new()
	l.text = String(RES_EMOJI.get(res, res))
	return l

## Fila "ícono cantidad  ícono cantidad…": `items` = [[recurso, texto, alcanza?], …].
## Lo que no alcanza va en rojo.
static func amount_row(items: Array, px: int = 18, font_size: int = 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for it in items:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 3)
		cell.add_child(resource_icon(String(it[0]), px))
		var l := Label.new()
		l.text = String(it[1])
		l.add_theme_font_size_override("font_size", font_size)
		var ok: bool = it.size() < 3 or bool(it[2])
		l.add_theme_color_override("font_color", Color(0.90, 0.83, 0.66) if ok else Color(0.95, 0.42, 0.32))
		cell.add_child(l)
		row.add_child(cell)
	return row

static var _has_word: RegEx = null

## Saca los emojis sueltos de un texto ("😠 Hostil: arma su flota" → "Hostil: arma
## su flota"): se van las palabras sin ninguna letra ni número. Los textos del juego
## vienen con emojis de antes; en los paneles de madera se leen mejor sin ellos. El "+" y el "−" de los botones se
## quedan, con su punto si lo tienen: "Sumá gente con el +." perdía el "+." en el historial de avisos (la partida
## jugada del 10-dic).
static func plain(text: String) -> String:
	if _has_word == null:
		_has_word = RegEx.create_from_string("[\\p{L}\\p{N}]")
	var lines: PackedStringArray = []
	for line in text.split("\n"):
		var keep: PackedStringArray = []
		for tok in line.split(" ", false):
			if _has_word.search(tok) != null or tok in ["·", "—", "-", "|", "/", "%"] or tok.rstrip(".,:;)") in ["+", "−"]:
				keep.append(tok)
		lines.append(" ".join(keep))
	return "\n".join(lines)

static var _check_on: ImageTexture = null
static var _check_off: ImageTexture = null

## Casilla de bronce: hundida y vacía, o con una placa de bronce encendida adentro.
static func _check_tex(on: bool) -> ImageTexture:
	if on and _check_on: return _check_on
	if not on and _check_off: return _check_off
	var n := 18
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d: int = mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			var col := Color(0.05, 0.035, 0.02, 0.95)                 # fondo hundido
			if d == 0: col = Color(0.62, 0.46, 0.24)                 # filete de bronce
			elif d == 1: col = Color(0.02, 0.01, 0.0, 0.95)          # sombra interior
			elif on and d >= 4:
				var shade: float = 1.15 - (x + y) / float(2 * n) * 0.6
				col = Color(0.86, 0.66, 0.32) * shade
				col.a = 1.0
			img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	if on: _check_on = t
	else: _check_off = t
	return t

## Casillas y llaves (CheckBox, CheckButton) con la casilla de bronce: las de Godot
## eran blancas y la llave oscura no se veía sobre la madera.
static func style_check(b: Button) -> void:
	for k in ["checked", "radio_checked"]:
		b.add_theme_icon_override(k, _check_tex(true))
	for k in ["unchecked", "radio_unchecked"]:
		b.add_theme_icon_override(k, _check_tex(false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static var _paper_on: ImageTexture = null
static var _paper_off: ImageTexture = null

## La casilla sobre el pergamino (11a): la de bronce es para la madera oscura; sobre el pergamino
## el filete no se veía y quedaba un cuadrado negro. Esta tiene borde de tinta, el fondo apenas
## más oscuro que el papel y, prendida, una tilde de tinta.
static func _paper_tex(on: bool) -> ImageTexture:
	if on and _paper_on: return _paper_on
	if not on and _paper_off: return _paper_off
	var n := 20
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ink := Color(0.30, 0.20, 0.11)
	for y in n:
		for x in n:
			var d: int = mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			var col := Color(0.86, 0.78, 0.60)                    # el hueco, un poco más oscuro que el papel
			if d <= 1: col = ink                                  # el borde de tinta
			elif d == 2: col = Color(0.74, 0.64, 0.46)           # la sombra de adentro
			img.set_pixel(x, y, col)
	if on:   # la tilde: dos trazos de 2 px, de (5,10) a (8,14) y de ahí a (15,5)
		var pts: Array = []
		for t in 13: pts.append(Vector2(5, 10).lerp(Vector2(8, 14), t / 12.0))
		for t in 21: pts.append(Vector2(8, 14).lerp(Vector2(15, 5), t / 20.0))
		for p in pts:
			for dx in [0, 1]:
				for dy in [0, 1]:
					img.set_pixel(clampi(int(p.x) + dx, 0, n - 1), clampi(int(p.y) + dy, 0, n - 1), Color(0.22, 0.30, 0.12))
	var t := ImageTexture.create_from_image(img)
	if on: _paper_on = t
	else: _paper_off = t
	return t

## Las casillas de los paneles de pergamino (el panel de obra).
static func style_check_paper(b: Button) -> void:
	for k in ["checked", "radio_checked"]:
		b.add_theme_icon_override(k, _paper_tex(true))
	for k in ["unchecked", "radio_unchecked"]:
		b.add_theme_icon_override(k, _paper_tex(false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

## Barra de desplazamiento fina: canal hundido y agarradera de bronce (la gris de
## Godot desentonaba en los paneles de madera).
static func style_scroll(sc: ScrollContainer) -> void:
	for bar in [sc.get_v_scroll_bar(), sc.get_h_scroll_bar()]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.04, 0.025, 0.015, 0.75)
		track.set_corner_radius_all(3)
		track.content_margin_left = 3; track.content_margin_right = 3
		track.content_margin_top = 3; track.content_margin_bottom = 3
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(0.58, 0.43, 0.22, 0.9)
		grab.set_corner_radius_all(3)
		var grab_hi := grab.duplicate() as StyleBoxFlat
		grab_hi.bg_color = Color(0.76, 0.58, 0.31)
		bar.add_theme_stylebox_override("scroll", track)
		bar.add_theme_stylebox_override("scroll_focus", track)
		bar.add_theme_stylebox_override("grabber", grab)
		bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
		bar.add_theme_stylebox_override("grabber_pressed", grab_hi)
