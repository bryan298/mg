class_name PauseMenu
extends CanvasLayer
## El menú de pausa (8-dic, panel 6 de docs/referencias/inicio/inicio_1.jpg): Esc con nada abierto oscurece la aldea y
## muestra la hoja con Seguir, Guardar, Cargar, Ajustes y Volver a la portada. Mientras está, el reloj no corre (vuelve
## a la velocidad de antes). Guardar y Cargar abren la lista de partidas (SavesPanel). Lo que hace cada uno lo decide
## Main (los Callable): esto es solo la pantalla.

var busy: Callable = Callable()        ## ¿hay algo abierto que se cierra con Esc? (una ficha, una herramienta): entonces Esc es de eso
var on_save: Callable = Callable()     ## (ranura, nombre): Main cierra el menú, espera un cuadro (la foto, sin el menú) y guarda
var on_load: Callable = Callable()     ## (ranura)
var on_settings: Callable = Callable()
var on_title: Callable = Callable()    ## volver a la portada
var on_close: Callable = Callable()    ## al cerrar (los ajustes abiertos desde acá se cierran)
var close_light: Callable = Callable() ## cierra lo que no atiende Esc (el menú de construir, los ajustes): true si cerró algo
var camera_rig = null                  ## sus teclas no mueven la cámara mientras está abierta
var _title_armed := false
var open := false
var buttons := {}                      ## nombre → placa (las sondas)

var _dim: ColorRect = null
var _holder: CenterContainer = null
var _sheet: PanelContainer = null
var _save: SavesPanel = null
var _load: SavesPanel = null
var _speed_before := 1.0

func _ready() -> void:
	layer = 88
	_dim = ColorRect.new()
	_dim.name = "Velo"
	_dim.color = Color(0.03, 0.02, 0.01, 0.5)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	_holder = CenterContainer.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	var parts := Menus.sheet("Pausa", 300.0)
	_sheet = parts[0]
	_sheet.name = "HojaPausa"
	_holder.add_child(_sheet)
	var box: VBoxContainer = parts[1]
	box.add_theme_constant_override("separation", 12)
	for e in [["Seguir", close], ["Guardar", _open_save], ["Cargar", _open_load], ["Ajustes", func(): if on_settings.is_valid(): on_settings.call()],
			["Teclas", _open_keys], ["Volver a la portada", _to_title]]:
		var b := Menus.plaque(String(e[0]), 19, 240.0)
		b.name = "Boton_" + String(e[0]).replace(" ", "_")
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(e[1])
		box.add_child(b)
		buttons[String(e[0])] = b
	_save = SavesPanel.new("guardar")
	_save.closed.connect(_back)
	_save.save_requested.connect(func(slot: String, name: String): if on_save.is_valid(): on_save.call(slot, name))
	_holder.add_child(_save)
	_load = SavesPanel.new("cargar")
	_load.closed.connect(_back)
	_load.load_requested.connect(func(slot: String): if on_load.is_valid(): on_load.call(slot))
	_holder.add_child(_load)
	_build_keys()
	_show(false)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey: return
	var esc: bool = event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	if open:
		if esc:
			if _save.visible or _load.visible or _keys.visible: _back()
			else: close()
			get_viewport().set_input_as_handled()
		elif not (get_viewport().gui_get_focus_owner() is LineEdit):   # el nombre se escribe; lo demás no llega al juego (F5, construir: el revisor)
			get_viewport().set_input_as_handled()
		return
	if not esc: return
	if busy.is_valid() and bool(busy.call()): return   # Esc es primero de lo que está abierto arriba (una ficha, una herramienta, el libro: el revisor)
	if close_light.is_valid() and bool(close_light.call()):   # el menú de construir o los ajustes: Esc los cierra
		get_viewport().set_input_as_handled()
	else:
		show_menu()
		get_viewport().set_input_as_handled()

## Abre el menú: el reloj se para (y vuelve a la velocidad de antes al cerrarlo).
func show_menu() -> void:
	if open: return
	open = true
	_speed_before = Clock.speed   # tal cual: si estaba en pausa, sigue en pausa al salir (el revisor)
	Clock.set_speed(0.0)
	_title_armed = false
	_title_btn_text()
	if camera_rig: camera_rig.keys_locked = true
	_show(true)
	_back()

func close() -> void:
	if not open: return
	open = false
	_show(false)
	Clock.set_speed(_speed_before)
	if camera_rig: camera_rig.keys_locked = false
	if on_close.is_valid(): on_close.call()

func _show(on: bool) -> void:
	_dim.visible = on
	_holder.visible = on

## Volver a la portada pierde lo que no se guardó: con un segundo clic.
func _to_title() -> void:
	if not _title_armed:
		_title_armed = true
		_title_btn_text()
		return
	if on_title.is_valid(): on_title.call()

func _title_btn_text() -> void:
	if buttons.has("Volver a la portada"): buttons["Volver a la portada"].text = "¿Sin guardar? Sí, volver" if _title_armed else "Volver a la portada"

func _back() -> void:
	_save.visible = false
	_load.visible = false
	_keys.visible = false
	_sheet.visible = true

# ── La ayuda de teclas (10-dic, pedido del usuario): todas las teclas del juego, las de construir sacadas de
# BuildTool.OPTIONS y las demás escritas en UIInfo.FIXED_KEYS ─────────────────────────────────────────────
var _keys: PanelContainer = null

func _build_keys() -> void:
	var parts := Menus.sheet("Teclas", 620.0)
	_keys = parts[0]
	_keys.name = "HojaTeclas"
	_holder.add_child(_keys)
	var box: VBoxContainer = parts[1]
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 460)
	UIStyle.style_scroll(scroll)
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "ListaTeclas"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for k in UIInfo.key_help(BuildTool.OPTIONS):
		var key := Label.new()
		key.text = String(k[0])
		key.custom_minimum_size = Vector2(130, 0)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key.add_theme_font_size_override("font_size", 14)
		key.add_theme_color_override("font_color", UIStyle.INK_RED)
		if UIStyle.title_font(): key.add_theme_font_override("font", UIStyle.title_font())
		grid.add_child(key)
		var what := Label.new()
		what.text = String(k[1])
		what.add_theme_font_size_override("font_size", 14)
		what.add_theme_color_override("font_color", UIStyle.INK)
		grid.add_child(what)
	var back := Menus.plaque("Volver", 17, 200.0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back)
	box.add_child(back)
	_keys.visible = false

func _open_keys() -> void:
	_sheet.visible = false
	_keys.visible = true

func _open_save() -> void:
	_sheet.visible = false
	_save.refresh()
	_save.visible = true

func _open_load() -> void:
	_sheet.visible = false
	_load.refresh()
	_load.visible = true
