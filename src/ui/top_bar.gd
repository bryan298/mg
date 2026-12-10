class_name TopBar
extends CanvasLayer
## La barra de arriba (paso 8.2, como la de Farthest Frontier; el arte, con la referencia del usuario
## docs/referencias/fase8/clima_8.2.jpg, panel 1): madera con marco de hierro y remaches, en tres
## grupos separados por divisores de bronce, con
##   - la estación (su medallón), el día y la hora;
##   - el clima (su ícono) y la temperatura del aire, en grados y en palabras;
##   - lo que hay: troncos, piedras y raciones (con los días que alcanzan);
##   - la gente;
##   - la velocidad: pausa, ×1, ×2, ×3 y ×5 (el reloj), la elegida encendida;
##   - "Ajustes": la calidad gráfica y el tope de cuadros por segundo (GraphicsSettings).
## Solo lee: el reloj, el clima, las pilas, la gente y la temperatura de PeopleSim.

const HUD := "res://assets/ui/hud/%s.png"
const WEATHER_WORDS := {"despejado": "despejado", "lluvia": "lluvia", "tormenta": "tormenta", "nevada": "nevada",
	"niebla": "niebla", "helada": "helada", "vendaval": "vendaval", "sequia": "sequía"}

var stocks: Stocks = null
var people: People = null
var sim: PeopleSim = null
var weather_state = null
var _season_icon: TextureRect = null
var _date: Label = null
var _hour: Label = null
var _sky_icon: TextureRect = null
var _temp: Label = null
var _temp_word: Label = null       ## "fresco", debajo de los grados (la referencia)
var _food_days: Label = null       ## "8 días", al lado de las raciones
var _firewood_days: Label = null   ## y al lado de la leña, para cuántos días de invierno alcanza (paso 11)
var _food_icon: Control = null     ## el soporte del ícono de la comida (las moscas van encima)
const BAR_H: float = 74.0          ## el alto de la barra (paso 8.2, panel 1 de la referencia)
const MEDAL: float = 64.0          ## las medallas de la estación y el clima
const RES_ICON: float = 44.0       ## los íconos de lo que hay
const ROUND_BTN: float = 44.0      ## los botones redondos de la velocidad
var _wood: Label = null
var _stone: Label = null
var _firewood: Label = null
var _food: Label = null
var _salt: Label = null            ## los sacos de sal (11d)
var _rot: Control = null           ## las moscas junto a las raciones (11c): se pudre rápido
const ROT_SHOWN: float = 3.0        ## desde cuántas raciones podridas por día se ven
var _pop: Label = null
var _mood: Label = null            ## el ánimo de la aldea (11.5·6): la banda, al lado de la gente
var _mood_face: TextureRect = null ## la cara del medallón: contenta, tranquila o triste
var _mood_faces := {}              ## "feliz" / "neutra" / "triste" → textura (se dibujan una vez)
var _speed_btns := {}               ## velocidad → Button
var settings: GraphicsSettings = null
var _settings_btn: Button = null
var _settings_panel: PanelContainer = null
var _quality_btns := {}
var _cap_btns := {}
var _tick := 0.0
var _rt := RealTime.new()
var _season_shown := -1
# La tanda del 10-dic: cuánto falta para el invierno, la insignia de pocos peones y los botones de la gente y del historial
var on_people: Callable = Callable()   ## abre la lista de la gente (Main)
var on_history: Callable = Callable()  ## abre el historial de avisos (Main)
var on_peons: Callable = Callable()    ## la insignia abre la ventana de oficios (Main)
var _winter: Label = null              ## "El invierno llega en 5 días", debajo de la hora
var _peons: Control = null             ## la insignia de pocos peones
var _people_btn: Button = null
var _history_btn: Button = null
var _sky_shown := ""

func setup(p_stocks: Stocks, p_people: People, p_sim: PeopleSim, p_weather) -> void:
	stocks = p_stocks
	people = p_people
	sim = p_sim
	weather_state = p_weather
	layer = 44
	_build()
	_refresh()

func _process(delta: float) -> void:
	_tick -= _rt.step()   # tiempo de verdad: en pausa también se refresca
	if _tick > 0.0: return
	_tick = 0.25
	_refresh()

## La fecha en palabras (puro): "Día 4 de primavera · año 1".
static func date_text(day: int) -> String:
	var n := GameClock.DAYS_PER_SEASON
	var in_season := (maxi(day, 1) - 1) % n + 1
	return "Día %d de %s · año %d" % [in_season, String(GameClock.SEASON_NAMES[GameClock.season_of(day)]).to_lower(), GameClock.year_of(day)]

## El día en palabras (puro): "Día 4 de primavera" (el año va con la hora, debajo).
static func day_text(day: int) -> String:
	var n := GameClock.DAYS_PER_SEASON
	return "Día %d de %s" % [(maxi(day, 1) - 1) % n + 1, String(GameClock.SEASON_NAMES[GameClock.season_of(day)]).to_lower()]

## La hora como en un reloj (puro): "07:30".
static func hour_text(h: float) -> String:
	var hh := int(floor(fposmod(h, 24.0)))
	var mm := int(floor((fposmod(h, 24.0) - hh) * 60.0))
	return "%02d:%02d" % [hh, mm]

func _refresh() -> void:
	var day: int = Clock.day
	_date.text = day_text(day)
	_hour.text = "%s · año %d" % [hour_text(Clock.hour), GameClock.year_of(day)]
	_winter.text = UIInfo.winter_text(day)   # 10-dic: cuánto falta para el invierno (o para que termine)
	var cold_soon: bool = GameClock.season_of(day) == 3 or UIInfo.winter_days(day) <= 3
	_winter.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0) if cold_soon else Color(0.86, 0.80, 0.66))
	var s := GameClock.season_of(day)
	if s != _season_shown:
		_season_shown = s
		var path := HUD % ("icon_season_%d" % s)
		if ResourceLoader.exists(path): _season_icon.texture = load(path)
	var sky: String = weather_state.condition() if weather_state else "despejado"
	if sky != _sky_shown:
		_sky_shown = sky
		var path := Toolbar.ICONS % ("w_" + sky)
		if ResourceLoader.exists(path): _sky_icon.texture = load(path)
		_sky_icon.tooltip_text = UIStyle.first_upper(String(WEATHER_WORDS.get(sky, sky)))
	var air: float = sim.air_c if sim else 15.0
	_temp.text = "%d°" % roundi(air)
	_temp_word.text = Climate.words(air)
	_temp.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0) if air < 4.0 else (Color(1.0, 0.78, 0.5) if air > 24.0 else UIStyle.GOLD))
	if stocks:
		_wood.text = str(stocks.amount("madera"))
		_stone.text = str(stocks.amount("piedra"))
		# La leña: la de las pilas y la guardada en las casas, y para cuántos días de invierno alcanza
		# (paso 11, el barril de Manor Lords)
		var homes: int = sim.sites.homes_count() if sim and sim.sites else 0
		var wood_have: float = sim.sites.firewood_total(stocks) if sim and sim.sites else float(stocks.amount("leña"))
		var wd := Sites.winter_days(wood_have, homes)
		_firewood.text = str(int(floor(wood_have)))
		_firewood_days.text = "" if homes <= 0 else (("%d días" % int(wd)) if wd < 99.0 else "de sobra")
		var short: bool = homes > 0 and wd < float(GameClock.DAYS_PER_SEASON)
		_firewood.add_theme_color_override("font_color", Color(0.95, 0.45, 0.32) if short else UIStyle.GOLD)
		_firewood_days.add_theme_color_override("font_color", Color(0.95, 0.55, 0.40) if short else Color(0.86, 0.80, 0.66))
		(_firewood.get_parent().get_parent() as Control).tooltip_text = "Leña: en las pilas y en las casas" + ("" if homes <= 0 else "\nCon %d %s, alcanza para %s de invierno (el invierno dura %d)." % [homes, "casa" if homes == 1 else "casas", ("%d días" % int(wd)) if wd < 99.0 else "mucho", GameClock.DAYS_PER_SEASON])
		_salt.text = str(stocks.amount("sal"))
		var n: int = people.count() if people else 0
		var stored: int = sim.sites.stored_food() if sim and sim.sites else 0   # las despensas de las casas (10a)
		var days := stocks.days_left(n, stored)
		_food.text = str(stocks.total() + stored)
		_food_days.text = ("%d días" % int(days)) if days < 99.0 else "de sobra"
		_food.add_theme_color_override("font_color", Color(0.95, 0.45, 0.32) if days < 3.0 else UIStyle.GOLD)
		_food_days.add_theme_color_override("font_color", Color(0.95, 0.55, 0.40) if days < 3.0 else Color(0.86, 0.80, 0.66))
		var rot := stocks.rot_rate_all(sim.air_c if sim else 15.0, float(weather_state.wetness) if weather_state else 0.0)
		# El globo va en la celda entera: también sobre el ícono y las moscas (el revisor, 8.2)
		(_food.get_parent().get_parent() as Control).tooltip_text = "Raciones (y cuántos días alcanzan)" + ("" if rot < 0.5 else "\nCon este tiempo se pudren %s por día." % ("una" if rot < 1.5 else "unas %d" % roundi(rot)))
		_rot.visible = rot >= ROT_SHOWN
	if people: _pop.text = str(people.count())
	if people and sim and sim.sites and _peons:   # 10-dic: la insignia de pocos peones, con su porqué en el globo
		var idle := int(ProfessionsWindow.summary(people.all(), sim.sites, float(day)).peones)
		var why := UIInfo.peon_badge(idle, people.count())
		_peons.visible = why != ""
		_peons.tooltip_text = why
		_pop.add_theme_color_override("font_color", Color(0.95, 0.45, 0.32) if why != "" else UIStyle.GOLD)   # el número también, en rojo
	if people and _mood:   # el ánimo de la aldea (11.5·6): la cara, la banda y en el globo las razones y lo que causa
		var all: Array = people.all()
		var v := Mood.village(all, float(Clock.day) + Clock.hour / 24.0)
		if v >= 0.0:
			_mood.text = Mood.band(v)
			_mood_face.texture = _face("feliz" if v >= Mood.CONTENT else ("triste" if v < Mood.LOW else "neutra"))
			(_mood.get_parent().get_parent() as Control).tooltip_text = "\n".join(Mood.village_lines(v, village_parts(all)))
	for sp in _speed_btns:   # sincroniza los botones de velocidad (fase 9 de Gemini: estaba después del return de _face)
		(_speed_btns[sp] as Button).set_pressed_no_signal(is_equal_approx(Clock.speed, float(sp)))

## Las razones del ánimo de la aldea (pura): [clave, texto, el promedio de cada una] entre los que no son bebés.
static func village_parts(all: Array) -> Array:
	var sums := {}
	var labels := {}
	var n := 0
	for p in all:
		if p.in_cradle: continue
		n += 1
		for e in Needs.mood_parts(p):
			sums[e[0]] = float(sums.get(e[0], 0.0)) + float(e[2])
			labels[e[0]] = e[1]
	var out: Array = []
	for k in sums: out.append([k, labels[k], float(sums[k]) / maxf(float(n), 1.0)])
	return out

## La cara del medallón (se dibuja una vez): un disco de bronce con los ojos y la boca.
func _face(kind: String) -> Texture2D:
	if _mood_faces.has(kind): return _mood_faces[kind]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rim := Color(0.45, 0.30, 0.15)
	var disc := Color(0.86, 0.66, 0.34) if kind == "feliz" else (Color(0.78, 0.62, 0.38) if kind == "neutra" else Color(0.62, 0.52, 0.42))
	var ink := Color(0.22, 0.13, 0.06)
	var c := Vector2(32, 32)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			if d < 30.0: img.set_pixel(x, y, rim)
			if d < 26.0: img.set_pixel(x, y, disc)
			if Vector2(x, y).distance_to(Vector2(23, 26)) < 3.2 or Vector2(x, y).distance_to(Vector2(41, 26)) < 3.2: img.set_pixel(x, y, ink)   # los ojos
			# La boca: sonríe, recta o triste (una parábola de 2 px de grosor)
			if x >= 21 and x <= 43:
				var u := float(x - 32) / 11.0
				var curve := 4.0 * u * u
				var my := (38.0 + (4.0 - curve)) if kind == "feliz" else (41.0 if kind == "neutra" else 38.0 + curve)   # y crece hacia abajo: la sonrisa baja en el medio (la primera salió al revés)
				if absf(float(y) - my) < 1.4: img.set_pixel(x, y, ink)
	_mood_faces[kind] = ImageTexture.create_from_image(img)
	return _mood_faces[kind]

# ── Armado ───────────────────────────────────────────────────────────────────

func _build() -> void:
	var bar := PanelContainer.new()
	bar.name = "BarraDeArriba"
	bar.add_theme_stylebox_override("panel", UIStyle.bar_box())
	bar.anchor_right = 1.0
	bar.offset_left = 10.0
	bar.offset_right = -10.0
	bar.offset_top = 6.0
	bar.custom_minimum_size = Vector2(0, BAR_H)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	# 1. La estación, el día y la hora; el clima y la temperatura (medallas grandes, como la referencia)
	_season_icon = _ring_medallion(row, "ui_aro_bronce.png", MEDAL)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	_date = _text(col, 18, true)
	_hour = _text(col, 14, false)
	_winter = _text(col, 12, false)   # 10-dic: "El invierno llega en 5 días"
	_winter.name = "Invierno"
	_sky_icon = _ring_medallion(row, "ui_aro_acero.png", MEDAL)
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", -4)
	tcol.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(tcol)
	_temp = _text(tcol, 22, true)
	_temp_word = _text(tcol, 13, false)
	_divider(row)
	# 2. Lo que hay y la gente: el ícono grande arriba y el número abajo
	_wood = _resource(row, "wood", "Troncos")
	_rule(row)
	_stone = _resource(row, "stone", "Piedras")
	_rule(row)
	_firewood = _resource(row, "firewood", "Leña: en las pilas y en las casas")
	_firewood_days = _text(_firewood.get_parent(), 12, false)   # "6 días" de invierno, al lado del número (paso 11)
	_rule(row)
	_salt = _resource(row, "salt_sack", "Sal (en sacos, en las pilas de las salinas)")
	_rule(row)
	_food = _resource(row, "food", "Raciones (y cuántos días alcanzan)")
	_food_days = _text(_food.get_parent(), 12, false)   # "8 días", al lado del número
	_rot = UIStyle.resource_icon("rot", 20)   # las moscas, arriba a la derecha de la comida (la referencia)
	_rot.visible = false
	_rot.position = Vector2(RES_ICON * 0.72, -4.0)
	_food_icon.add_child(_rot)
	_rule(row)
	_pop = _resource(row, "", "La gente de la aldea", HUD % "icon_population")
	_rule(row)
	_mood = _resource(row, "", "El ánimo de la aldea")   # el medallón con la cara (11.5·6; referencia fase12/interfaz_5, "Village mood")
	_mood_face = TextureRect.new()
	_mood_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mood_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mood_face.custom_minimum_size = Vector2(RES_ICON, RES_ICON)
	_mood_face.size = Vector2(RES_ICON, RES_ICON)
	_mood_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := _mood.get_parent().get_parent().get_child(0) as Control
	for c in holder.get_children(): c.queue_free()
	holder.add_child(_mood_face)
	_peons = _peon_badge(_pop.get_parent().get_parent().get_child(0) as Control)   # 10-dic: pocos peones libres, sobre el ícono de la gente (escondida si hay)
	_divider(row)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)
	_divider(row)
	# 3. La velocidad: botones redondos, el elegido prendido; y los ajustes (el engranaje)
	var speed := HBoxContainer.new()
	speed.add_theme_constant_override("separation", 6)
	speed.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(speed)
	for v in GameClock.SPEEDS:
		var b := Button.new()
		b.name = "Velocidad_%s" % ("pausa" if v == 0.0 else str(int(v)))
		b.text = "II" if v == 0.0 else "%dx" % int(v)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(ROUND_BTN, ROUND_BTN)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = "Pausa" if v == 0.0 else "Velocidad ×%d" % int(v)
		UIStyle.style_round(b)
		b.remove_theme_font_override("font")   # "1x" como la referencia (la letra de los títulos va en versalitas)
		var speed_v: float = v
		b.pressed.connect(func(): Clock.set_speed(speed_v))
		speed.add_child(b)
		_speed_btns[v] = b
	var pair := VBoxContainer.new()   # 10-dic: la gente y los avisos, uno arriba del otro (que la barra no se ensanche)
	pair.add_theme_constant_override("separation", 2)
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	speed.add_child(pair)
	_people_btn = _bar_button(pair, "Gente", "La gente de la aldea: buscar y filtrar (F2)", HUD % "icon_population")
	_people_btn.pressed.connect(func(): if on_people.is_valid(): on_people.call())
	_history_btn = _bar_button(pair, "Avisos", "Los últimos avisos, para releerlos (un clic en uno con lugar lleva ahí)", Toolbar.ICONS % "bell")
	_history_btn.pressed.connect(func(): if on_history.is_valid(): on_history.call())
	_settings_btn = Button.new()   # los ajustes gráficos: el engranaje con su nombre abajo (la referencia)
	_settings_btn.name = "Ajustes"
	_settings_btn.text = "Ajustes"
	_settings_btn.icon = UIStyle.theme_tex("ui_engranaje.png")
	_settings_btn.expand_icon = true
	_settings_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_btn.toggle_mode = true
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.custom_minimum_size = Vector2(62, BAR_H - 14)
	_settings_btn.add_theme_font_size_override("font_size", 12)
	_settings_btn.add_theme_constant_override("icon_max_width", 34)
	_settings_btn.tooltip_text = "Calidad gráfica y cuadros por segundo"
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]: _settings_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_settings_btn.add_theme_color_override("font_color", Color(0.93, 0.84, 0.62))
	_settings_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.70))
	_settings_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.75, 0.35))
	_settings_btn.add_theme_color_override("icon_pressed_color", Color(1.0, 0.8, 0.45))
	_settings_btn.add_theme_color_override("icon_hover_color", Color(1.15, 1.05, 0.9))
	_settings_btn.toggled.connect(func(on: bool): show_settings(on))
	speed.add_child(_settings_btn)
	_build_settings()

## Un botón chico de la barra (10-dic: la gente y los avisos): el ícono a la izquierda y su nombre, en el dorado
## de los ajustes.
func _bar_button(parent: Control, text: String, tip: String, icon_path: String) -> Button:
	var b := Button.new()
	b.name = text
	b.text = text
	if ResourceLoader.exists(icon_path): b.icon = load(icon_path)
	b.expand_icon = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(74, 28)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_constant_override("icon_max_width", 22)
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.93, 0.84, 0.62))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.70))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.75, 0.35))
	b.add_theme_color_override("icon_hover_color", Color(1.15, 1.05, 0.9))
	parent.add_child(b)
	return b

## La insignia de pocos peones (10-dic): la advertencia arriba a la derecha del ícono de la gente (como las moscas
## de la comida: no ocupa lugar en la barra); el globo dice por qué y un clic abre los oficios. Escondida mientras
## haya Jobs.KEEP_FREE libres.
func _peon_badge(holder: Control) -> Control:
	var ic := UIStyle.resource_icon("warning", 26)
	ic.name = "PocosPeones"
	ic.position = Vector2(RES_ICON * 0.6, -3.0)
	ic.mouse_filter = Control.MOUSE_FILTER_STOP
	ic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ic.visible = false
	holder.add_child(ic)
	ic.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and on_peons.is_valid(): on_peons.call())
	return ic

## Abre o cierra los ajustes (el engranaje, la portada o la pausa). La hoja vive en su propia capa, arriba de la portada
## y de la pausa (8-dic; el revisor: subir la barra entera dejaba la velocidad a mano sobre el velo de la pausa).
func show_settings(on: bool) -> void:
	_settings_panel.visible = on
	_settings_btn.set_pressed_no_signal(on)
	if on: _refresh_settings()

## La barra sola (la portada la esconde; los ajustes siguen andando).
func set_bar_visible(on: bool) -> void:
	var bar := find_child("BarraDeArriba", false, false)
	if bar: (bar as Control).visible = on

## La hoja de los ajustes: la calidad y el tope de cuadros (lo que más calienta la placa).
func _build_settings() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "PanelAjustes"
	_settings_panel.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	_settings_panel.anchor_left = 1.0
	_settings_panel.anchor_right = 1.0
	_settings_panel.offset_left = -380.0
	_settings_panel.offset_right = -14.0
	_settings_panel.offset_top = BAR_H + 20.0   # con margen: el alto real de la barra depende de la letra
	_settings_panel.visible = false
	_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var over := CanvasLayer.new()   # su capa, arriba de la portada (90) y la pausa (88)
	over.name = "CapaAjustes"
	over.layer = 97
	add_child(over)
	over.add_child(_settings_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_settings_panel.add_child(box)
	var title := Label.new()
	title.text = "Ajustes gráficos"
	if UIStyle.title_font(): title.add_theme_font_override("font", UIStyle.title_font())
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", UIStyle.INK)
	box.add_child(title)
	box.add_child(_ink("Calidad", 14))
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	box.add_child(qrow)
	for q in GraphicsSettings.QUALITIES:
		var b := _choice(UIStyle.first_upper(String(q)))
		b.name = "Calidad_" + q
		var qv: String = q
		b.pressed.connect(func():
			if settings: settings.set_quality(qv)
			_refresh_settings())
		qrow.add_child(b)
		_quality_btns[q] = b
	box.add_child(_ink("Cuadros por segundo", 14))
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	box.add_child(frow)
	for f in GraphicsSettings.FPS_CAPS:
		var b := _choice(GraphicsSettings.cap_text(f))
		b.name = "Tope_%d" % f
		var fv: int = f
		b.pressed.connect(func():
			if settings: settings.set_fps_cap(fv)
			_refresh_settings())
		frow.add_child(b)
		_cap_btns[f] = b
	var note := _ink("Sin límite, la placa de video trabaja al máximo todo el tiempo. Si la computadora se calienta o se apaga, bajá el tope a 60 o 30 y la calidad a media.", 12)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(330, 0)
	box.add_child(note)

func _refresh_settings() -> void:
	if settings == null: return
	for q in _quality_btns: (_quality_btns[q] as Button).set_pressed_no_signal(q == settings.quality)
	for f in _cap_btns: (_cap_btns[f] as Button).set_pressed_no_signal(f == settings.fps_cap)

func _choice(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 30)
	UIStyle.style_toggle(b)
	return b

func _ink(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	return l

func _section(parent: Control) -> HBoxContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UIStyle.section_box(2.0))
	parent.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	return row

## Un medallón redondo de madera con el ícono adentro (los de la referencia).
func _medallion(parent: Control, icon: String) -> TextureRect:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.86, 0.78, 0.6)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.72, 0.53, 0.25)
	sb.set_corner_radius_all(20)
	sb.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(40, 40)
	parent.add_child(frame)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(34, 34)
	frame.add_child(tr)
	if icon != "" and ResourceLoader.exists(Toolbar.ICONS % icon): tr.texture = load(Toolbar.ICONS % icon)
	return tr

## Un recurso como en la referencia: el ícono grande arriba y el número abajo (`hud`: un ícono del
## HUD en vez de uno de recursos). Devuelve el número (en una fila, para sumarle algo al lado).
func _resource(parent: Control, icon: String, tip: String, hud: String = "") -> Label:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", -2)
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.tooltip_text = tip
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(cell)
	var holder := Control.new()   # el ícono va en un soporte: encima se le pueden poner cosas (las moscas)
	holder.custom_minimum_size = Vector2(RES_ICON, RES_ICON)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(holder)
	var ic: Control
	if hud != "":
		var tr := TextureRect.new()
		if ResourceLoader.exists(hud): tr.texture = load(hud)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic = tr
	else:
		ic = UIStyle.resource_icon(icon, RES_ICON)
	ic.custom_minimum_size = Vector2(RES_ICON, RES_ICON)
	ic.size = Vector2(RES_ICON, RES_ICON)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ic)
	if icon == "food": _food_icon = holder
	var nums := HBoxContainer.new()
	nums.add_theme_constant_override("separation", 5)
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_child(nums)
	return _text(nums, 18, true)

## La raya fina entre un recurso y otro (la referencia).
func _rule(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = Color(0.05, 0.03, 0.02, 0.55)
	r.custom_minimum_size = Vector2(1, BAR_H - 26)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

## El divisor de bronce entre grupos (las volutas de las uniones de la referencia).
func _divider(parent: Control) -> void:
	var tr := TextureRect.new()
	tr.texture = UIStyle.theme_tex("ui_divisor.png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.custom_minimum_size = Vector2(18, BAR_H - 8)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)

## Una medalla grande: el disco de pergamino, el ícono y el aro encima (bronce con estrella para la
## estación, acero con remaches para el clima). Devuelve el ícono.
func _ring_medallion(parent: Control, ring: String, size: float) -> TextureRect:
	var box := Control.new()
	box.custom_minimum_size = Vector2(size, size)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(box)
	var disk := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.88, 0.81, 0.64)
	sb.set_corner_radius_all(int(size * 0.4))
	disk.add_theme_stylebox_override("panel", sb)
	var inset := size * 0.14
	disk.position = Vector2(inset, inset)
	disk.size = Vector2(size - 2.0 * inset, size - 2.0 * inset)
	disk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(disk)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ii := size * 0.1   # el ícono llena la medalla (traen su propio margen)
	tr.position = Vector2(ii, ii)
	tr.size = Vector2(size - 2.0 * ii, size - 2.0 * ii)
	tr.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(tr)
	var rr := TextureRect.new()
	rr.texture = UIStyle.theme_tex(ring)
	rr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rr.stretch_mode = TextureRect.STRETCH_SCALE
	rr.position = Vector2.ZERO
	rr.size = Vector2(size, size)
	rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rr)
	return tr

func _text(parent: Control, size: int, title: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.GOLD if title else Color(0.86, 0.80, 0.66))
	if title and UIStyle.title_font(): l.add_theme_font_override("font", UIStyle.title_font())
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(l)
	return l
