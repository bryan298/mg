class_name TopBar
extends CanvasLayer
## La barra de arriba (paso 8.2, como la de Farthest Frontier y la del prompt de referencias
## docs/referencias/prompt_8.2_clima.md): una viga de madera a lo ancho con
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
var _wood: Label = null
var _stone: Label = null
var _firewood: Label = null
var _food: Label = null
var _salt: Label = null            ## los sacos de sal (11d)
var _rot: Control = null           ## las moscas junto a las raciones (11c): se pudre rápido
const ROT_SHOWN: float = 3.0        ## desde cuántas raciones podridas por día se ven
var _pop: Label = null
var _speed_btns := {}               ## velocidad → Button
var settings: GraphicsSettings = null
var _settings_btn: Button = null
var _settings_panel: PanelContainer = null
var _quality_btns := {}
var _cap_btns := {}
var _tick := 0.0
var _rt := RealTime.new()
var _season_shown := -1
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

## La hora como en un reloj (puro): "07:30".
static func hour_text(h: float) -> String:
	var hh := int(floor(fposmod(h, 24.0)))
	var mm := int(floor((fposmod(h, 24.0) - hh) * 60.0))
	return "%02d:%02d" % [hh, mm]

func _refresh() -> void:
	var day: int = Clock.day
	_date.text = date_text(day)
	_hour.text = hour_text(Clock.hour)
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
		_sky_icon.tooltip_text = String(WEATHER_WORDS.get(sky, sky)).capitalize()
	var air: float = sim.air_c if sim else 15.0
	_temp.text = "%d° %s" % [roundi(air), Climate.words(air)]
	_temp.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0) if air < 4.0 else (Color(1.0, 0.78, 0.5) if air > 24.0 else UIStyle.GOLD))
	if stocks:
		_wood.text = str(stocks.amount("madera"))
		_stone.text = str(stocks.amount("piedra"))
		_firewood.text = str(stocks.amount("leña"))
		_salt.text = str(stocks.amount("sal"))
		var n: int = people.count() if people else 0
		var stored: int = sim.sites.stored_food() if sim and sim.sites else 0   # las despensas de las casas (10a)
		var days := stocks.days_left(n, stored)
		_food.text = "%d · %s" % [stocks.total() + stored, ("%d días" % int(days)) if days < 99.0 else "de sobra"]
		_food.add_theme_color_override("font_color", Color(0.95, 0.45, 0.32) if days < 3.0 else UIStyle.GOLD)
		var rot := stocks.rot_rate_all(sim.air_c if sim else 15.0, float(weather_state.wetness) if weather_state else 0.0)
		(_food.get_parent() as Control).tooltip_text = "Raciones (y cuántos días alcanzan)" + ("" if rot < 0.5 else "\nCon este tiempo se pudren %s por día." % ("una" if rot < 1.5 else "unas %d" % roundi(rot)))
		_rot.visible = rot >= ROT_SHOWN
	if people: _pop.text = str(people.count())
	for sp in _speed_btns:
		(_speed_btns[sp] as Button).set_pressed_no_signal(is_equal_approx(Clock.speed, float(sp)))

# ── Armado ───────────────────────────────────────────────────────────────────

func _build() -> void:
	var bar := PanelContainer.new()
	bar.name = "BarraDeArriba"
	bar.add_theme_stylebox_override("panel", UIStyle.beam())
	bar.anchor_right = 1.0
	bar.offset_left = 12.0
	bar.offset_right = -12.0
	bar.offset_top = 8.0
	bar.custom_minimum_size = Vector2(0, 52)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)
	# La estación, el día y la hora
	var when := _section(row)
	_season_icon = _medallion(when, "")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	when.add_child(col)
	_date = _text(col, 15, true)
	_hour = _text(col, 13, false)
	# El clima y la temperatura
	var sky := _section(row)
	_sky_icon = _medallion(sky, "")
	_temp = _text(sky, 16, true)
	# Lo que hay
	var have := _section(row)
	_wood = _resource(have, "wood", "Troncos")
	_stone = _resource(have, "stone", "Piedras")
	_firewood = _resource(have, "firewood", "Leña (en atados, en las pilas)")
	_salt = _resource(have, "salt_sack", "Sal (en sacos, en las pilas de las salinas)")
	_food = _resource(have, "food", "Raciones (y cuántos días alcanzan)")
	_rot = UIStyle.resource_icon("rot", 22)   # pegado a las raciones: el globo es el de ellas
	_rot.visible = false
	_food.get_parent().add_child(_rot)
	# La gente
	var pop := _section(row)
	var pi := TextureRect.new()
	var pp := HUD % "icon_population"
	if ResourceLoader.exists(pp): pi.texture = load(pp)
	pi.custom_minimum_size = Vector2(28, 28)
	pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pi.tooltip_text = "La gente de la aldea"
	pop.add_child(pi)
	_pop = _text(pop, 16, true)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)
	# La velocidad
	var speed := _section(row)
	for v in GameClock.SPEEDS:
		var b := Button.new()
		b.name = "Velocidad_%s" % ("pausa" if v == 0.0 else str(int(v)))
		b.text = "II" if v == 0.0 else "×%d" % int(v)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 32)
		b.tooltip_text = "Pausa" if v == 0.0 else "Velocidad ×%d" % int(v)
		UIStyle.style_toggle(b)
		var speed_v: float = v
		b.pressed.connect(func(): Clock.set_speed(speed_v))
		speed.add_child(b)
		_speed_btns[v] = b
	_settings_btn = Button.new()   # los ajustes gráficos
	_settings_btn.name = "Ajustes"
	_settings_btn.text = "Ajustes"
	_settings_btn.toggle_mode = true
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.custom_minimum_size = Vector2(0, 32)
	_settings_btn.tooltip_text = "Calidad gráfica y cuadros por segundo"
	UIStyle.style_toggle(_settings_btn)
	_settings_btn.toggled.connect(func(on: bool):
		_settings_panel.visible = on
		if on: _refresh_settings())
	speed.add_child(_settings_btn)
	_build_settings()

## La hoja de los ajustes: la calidad y el tope de cuadros (lo que más calienta la placa).
func _build_settings() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "PanelAjustes"
	_settings_panel.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	_settings_panel.anchor_left = 1.0
	_settings_panel.anchor_right = 1.0
	_settings_panel.offset_left = -380.0
	_settings_panel.offset_right = -14.0
	_settings_panel.offset_top = 66.0
	_settings_panel.visible = false
	_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_settings_panel)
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
		var b := _choice(String(q).capitalize())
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

func _resource(parent: Control, icon: String, tip: String) -> Label:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 4)
	cell.tooltip_text = tip
	parent.add_child(cell)
	cell.add_child(UIStyle.resource_icon(icon, 24))
	return _text(cell, 15, true)

func _text(parent: Control, size: int, title: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.GOLD if title else Color(0.86, 0.80, 0.66))
	if title and UIStyle.title_font(): l.add_theme_font_override("font", UIStyle.title_font())
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(l)
	return l
