class_name DebugPanel
extends CanvasLayer
## El panel de pruebas (F8): para recorrer el año y el clima sin esperar. Elige el día (con
## atajos a cada estación), la hora y la velocidad del reloj, fuerza un clima (o vuelve al
## automático), hace caer un rayo, y muestra el clima de ahora con sus números y los
## últimos cambios (Events.weather_changed). Lo que hace pasa por las mismas vías que el
## juego: el reloj (Clock), el clima (Weather.force_now) y los eventos; no toca nada más.
## También prende las capas del suelo (SoilView: fertilidad, agua de pozo) y dice cómo es el
## suelo en el centro de la pantalla (donde mira la cámara). Y guarda o carga la partida
## rápida (lo mismo que F5 y F9), con el último aviso del juego abajo.

const WIDTH: float = 300.0
const BG := Color(0.07, 0.08, 0.1, 0.86)
const TEXT := Color(0.92, 0.9, 0.84)
const DIM := Color(0.66, 0.66, 0.62)
const ACCENT := Color(0.95, 0.74, 0.36)
const NAMES := {"": "Automático", "despejado": "Despejado", "lluvia": "Lluvia", "tormenta": "Tormenta",
	"nevada": "Nevada", "vendaval": "Vendaval", "niebla": "Niebla", "helada": "Helada", "sequia": "Sequía"}

var weather: Weather = null
var terrain: TerrainData = null
var focus: Node3D = null      ## lo que la cámara mira (su posición es el centro de la pantalla)
var _soil_buttons: Dictionary = {}
var _soil: Label = null
var saves: SaveFlow = null
var people_sim: PeopleSim = null   ## para las pruebas de daño (lo pone main.gd)
var _notice: Label = null
var _panel: PanelContainer = null
var _day: HSlider = null
var _hour: HSlider = null
var _day_label: Label = null
var _hour_label: Label = null
var _state: Label = null
var _log: Label = null
var _weather_buttons: Dictionary = {}
var _speed_buttons: Array = []
var _history: Array = []

func setup(p_weather: Weather, p_terrain: TerrainData = null, p_focus: Node3D = null, p_saves: SaveFlow = null) -> void:
	weather = p_weather
	terrain = p_terrain
	focus = p_focus
	saves = p_saves
	layer = 50
	_build()
	_panel.visible = false
	Events.weather_changed.connect(_on_weather_changed)
	Events.notify.connect(func(text: String, _kind: String): if _notice: _notice.text = "Aviso: " + text)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not _panel.visible or weather == null: return
	_day.set_value_no_signal(Clock.day)
	_hour.set_value_no_signal(Clock.hour)
	_day_label.text = day_text(Clock.day)
	_hour_label.text = hour_text(Clock.hour)
	for i in _speed_buttons.size():
		(_speed_buttons[i] as Button).set_pressed_no_signal(is_equal_approx(GameClock.SPEEDS[i], Clock.speed))
	var s := weather.state
	for k in _weather_buttons:
		(_weather_buttons[k] as Button).set_pressed_no_signal(k == s.forced)
	_state.text = state_text(s, Clock.day, Clock.hour)
	for k in _soil_buttons:
		(_soil_buttons[k] as Button).set_pressed_no_signal(k == SoilView.view)
	if terrain and focus:
		_soil.text = soil_text(terrain, focus.position)

## Prueba de daño: lastima a los `count` más cercanos al centro de la pantalla.
func _hurt(count: int, amount: float) -> void:
	if people_sim == null or focus == null: return
	var list: Array = people_sim.people.all().duplicate()
	var c := focus.position
	list.sort_custom(func(a, b): return a.position.distance_to(c) < b.position.distance_to(c))
	for i in mini(count, list.size()): people_sim.hurt(list[i], amount, "un ataque de prueba", true)

## El suelo en un punto, en palabras (puro): "Al centro: Tierra buena (64 %) · agua cerca…".
static func soil_text(t: TerrainData, p: Vector3) -> String:
	if t.is_water(p.x, p.z): return "Al centro: agua"
	return "Al centro: " + SoilPlanner.describe(t.soil_at(p.x, p.z))

## "Día 22 · Invierno, día 1 (año 1)" (puro).
static func day_text(day: int) -> String:
	var season := GameClock.season_of(day)
	var in_season := (day - 1) % GameClock.DAYS_PER_SEASON + 1
	return "Día %d · %s, día %d (año %d)" % [day, GameClock.SEASON_NAMES[season], in_season, GameClock.year_of(day)]

## "13:45" (puro).
static func hour_text(h: float) -> String:
	var m := int(round(fposmod(h, 24.0) * 60.0)) % (24 * 60)
	return "%02d:%02d" % [m / 60, m % 60]

## El clima de ahora en palabras y números (puro).
static func state_text(s: WeatherState, day: int, hour: float) -> String:
	var lines := [
		"Ahora: %s%s" % [NAMES.get(s.condition(), s.condition()), "" if s.forced == "" else "  (forzado)"],
		"lluvia %.2f · mojado %.2f · nieve que cae %.2f" % [s.rain, s.wetness, s.snowfall],
		"nieve en el suelo %.2f · niebla %.2f · helada %.2f" % [s.snow, s.mist, s.frost],
		"vendaval %.2f · sequía %.2f · viento %.2f" % [s.gale, s.drought, float(s.wind.strength)],
		"luna %d %% · sol al mediodía %.0f°" % [roundi(100.0 * (0.5 - 0.5 * cos(TAU * Atmosphere.moon_phase(day, hour)))), Atmosphere.sun_max_alt(day, 12.0)],
	]
	return "\n".join(lines)

func _on_weather_changed(kind: String) -> void:
	_history.push_front("%s %s" % [hour_text(Clock.hour), NAMES.get(kind, kind)])
	if _history.size() > 5: _history.pop_back()
	if _log: _log.text = "Cambios: " + ("  ·  ".join(_history) if not _history.is_empty() else "—")

# ── Armado ──────────────────────────────────────────────────────────────────

func _build() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	sb.border_color = Color(ACCENT, 0.5)
	sb.set_border_width_all(1)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(16, 16)
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	box.add_child(_label("Panel de pruebas  (F8)", ACCENT, 15))

	_day_label = _label("", TEXT)
	box.add_child(_day_label)
	_day = _slider(1, GameClock.DAYS_PER_SEASON * 4, 1)
	_day.value_changed.connect(func(v): Clock.day = int(v))
	box.add_child(_day)
	var seasons := HBoxContainer.new()
	for i in 4:
		var b := _button(GameClock.SEASON_NAMES[i])
		var first := i * GameClock.DAYS_PER_SEASON + 1
		b.pressed.connect(func(): Clock.day = first + 2)   # tercer día: la estación ya entrada
		seasons.add_child(b)
	box.add_child(seasons)

	_hour_label = _label("", TEXT)
	box.add_child(_hour_label)
	_hour = _slider(0.0, 23.75, 0.25)
	_hour.value_changed.connect(func(v): Clock.hour = v)
	box.add_child(_hour)
	var speeds := HBoxContainer.new()
	for i in GameClock.SPEEDS.size():
		var sp: float = GameClock.SPEEDS[i]
		var b := _button("⏸" if sp == 0.0 else "×%d" % int(sp))
		b.toggle_mode = true
		b.pressed.connect(func(): Clock.set_speed(sp))
		speeds.add_child(b)
		_speed_buttons.append(b)
	box.add_child(speeds)

	box.add_child(_label("Clima", DIM))
	var grid := GridContainer.new()
	grid.columns = 3
	for k in WeatherState.FORCEABLE:
		var b := _button(NAMES[k])
		b.toggle_mode = true
		b.pressed.connect(func(): weather.force_now(k))
		grid.add_child(b)
		_weather_buttons[k] = b
	box.add_child(grid)
	var bolt := _button("Rayo ahora")
	bolt.pressed.connect(func(): weather.state.strike_now())
	box.add_child(bolt)

	box.add_child(_label("Suelo", DIM))
	var soil_row := HBoxContainer.new()
	for k in SoilView.NAMES:
		var b := _button(SoilView.NAMES[k])
		b.toggle_mode = true
		b.pressed.connect(func(): SoilView.show(k))
		soil_row.add_child(b)
		_soil_buttons[k] = b
	box.add_child(soil_row)
	_soil = _label("", TEXT, 12)
	_soil.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_soil.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_child(_soil)

	if saves:
		box.add_child(_label("Partida", DIM))
		var save_row := HBoxContainer.new()
		var sv := _button("Guardar (F5)")
		sv.pressed.connect(func(): saves.save_to(SaveFlow.QUICK_SLOT))
		save_row.add_child(sv)
		var ld := _button("Cargar (F9)")
		ld.pressed.connect(func(): saves.load_from(SaveFlow.QUICK_SLOT))
		save_row.add_child(ld)
		box.add_child(save_row)
		var hurt_row := HBoxContainer.new()
		var h1 := _button("Ataque a uno")
		h1.pressed.connect(func(): _hurt(1, 35.0))
		hurt_row.add_child(h1)
		var h2 := _button("Ataque a todos")
		h2.pressed.connect(func(): _hurt(9999, 20.0))
		hurt_row.add_child(h2)
		box.add_child(hurt_row)
		_notice = _label("Aviso: —", DIM, 11)
		_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_notice.custom_minimum_size = Vector2(WIDTH, 0)
		box.add_child(_notice)

	_state = _label("", TEXT, 12)
	box.add_child(_state)
	_log = _label("Cambios: —", DIM, 11)
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_child(_log)

func _label(text: String, color: Color, size: int = 13) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

func _slider(lo: float, hi: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(WIDTH, 18)
	return s

func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE   # que las teclas sigan yendo a la cámara
	b.add_theme_font_size_override("font_size", 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
