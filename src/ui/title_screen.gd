class_name TitleScreen
extends CanvasLayer
## La portada (8-dic, pedido del usuario; referencia docs/referencias/inicio/inicio_1.jpg). De fondo, la isla de verdad:
## la última partida guardada (así "Continuar" no vuelve a cargar: saca la portada y sigue) o, si no hay, una isla
## nueva, con la cámara girando despacio y el reloj quieto. A la izquierda, la tabla de madera con el cartel tallado y
## las placas (panel 2): Continuar, Nueva partida, Cargar, Ajustes, Salir. Nueva partida: el mapa chico de la isla de
## la semilla, la semilla y el dado (panel 3). Cargar: la lista de partidas (SavesPanel). Lo que hace cada botón lo
## decide Main (los Callable de `setup`): esto es solo la pantalla.

signal continued                       ## el jugador sigue con la partida de fondo

var can_continue := false              ## de fondo hay una partida cargada
var on_new_game: Callable = Callable() ## (semilla) → empieza una partida nueva con esa isla
var on_load: Callable = Callable()     ## (ranura) → carga esa partida
var on_settings: Callable = Callable() ## abre los ajustes
var camera_rig = null                  ## la cámara: gira despacio mientras está la portada

var _plank: PanelContainer = null
var _holder: CenterContainer = null
var _new_panel: PanelContainer = null
var _saves: SavesPanel = null
var _map: TextureRect = null
var _map_note: Label = null
var _seed: LineEdit = null
var _go: Button = null
var _task := -1
var _task_seed := 0
var _box: Array = []                   ## lo que deja el hilo del mapa (un arreglo propio de cada pedido, no un miembro del nodo)
var _rng := RandomNumberGenerator.new()
var _last_us := 0
var buttons := {}                      ## nombre → placa (las sondas)

const ORBIT: float = 0.012             ## radianes por segundo de verdad (una vuelta en casi nueve minutos)

func _ready() -> void:
	layer = 90
	_rng.randomize()
	_last_us = Time.get_ticks_usec()
	var block := Control.new()   # la isla de fondo no recibe clics mientras está la portada
	block.name = "Tapa"
	block.set_anchors_preset(Control.PRESET_FULL_RECT)
	block.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(block)
	var shade := ColorRect.new()   # un velo suave a la izquierda, para que la tabla se lea sobre la isla
	shade.color = Color(0.05, 0.03, 0.02, 0.18)
	shade.anchor_bottom = 1.0
	shade.offset_right = 420.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_plank()
	_holder = CenterContainer.new()
	_holder.name = "Hojas"
	_holder.anchor_right = 1.0
	_holder.anchor_bottom = 1.0
	_holder.offset_left = 380.0
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_build_new_game()
	_saves = SavesPanel.new("cargar")
	_saves.visible = false
	_saves.closed.connect(func(): _saves.visible = false)
	_saves.load_requested.connect(func(slot: String): if on_load.is_valid(): on_load.call(slot))
	_holder.add_child(_saves)

## Con la portada, las teclas no son del juego (construir, cosechar, el panel de pruebas): se quedan acá. Escribir la
## semilla sí (la línea tiene el foco y las toma antes).
func _input(event: InputEvent) -> void:
	if not event is InputEventKey: return
	var fkey: bool = event.keycode >= KEY_F1 and event.keycode <= KEY_F12   # F3, F7, F8: nunca (el revisor: con la semilla escrita, F7 forzaba tormenta)
	if fkey or not (_seed and _seed.has_focus()): get_viewport().set_input_as_handled()

## Que el hilo del mapa no escriba en una portada que ya no está (el revisor).
func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_us) / 1_000_000.0, 0.0, 0.1)
	_last_us = now
	if camera_rig: camera_rig.yaw += ORBIT * dt
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if not _box.is_empty() and _box[0] != null:
			_map.texture = ImageTexture.create_from_image(_box[0])
			_map_note.visible = false
		if _task_seed != int(_seed.text.to_int()): _preview()   # cambiaron la semilla mientras se generaba

## La tabla de la izquierda (paneles 1 y 2): el cartel tallado y las placas.
func _build_plank() -> void:
	_plank = PanelContainer.new()
	_plank.name = "Tabla"
	_plank.add_theme_stylebox_override("panel", UIStyle.bar_box())
	_plank.anchor_bottom = 1.0
	_plank.offset_left = 40.0
	_plank.offset_right = 340.0
	_plank.offset_top = 0.0
	_plank.offset_bottom = 0.0
	add_child(_plank)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 16)
	_plank.add_child(col)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 56)
	col.add_child(gap)
	var sign := PanelContainer.new()   # el cartel tallado con remaches (panel 1)
	sign.name = "Cartel"
	sign.add_theme_stylebox_override("panel", UIStyle.beam())
	col.add_child(sign)
	var title := Label.new()
	title.text = "SALMAR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UIStyle.title_font(): title.add_theme_font_override("font", UIStyle.title_font())
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 3)
	sign.add_child(title)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 30)
	col.add_child(gap2)
	for e in [["Continuar", _continue], ["Nueva partida", _open_new], ["Cargar", _open_load], ["Ajustes", func(): if on_settings.is_valid(): on_settings.call()], ["Salir", func(): get_tree().quit()]]:
		var b := Menus.plaque(String(e[0]))
		b.name = "Boton_" + String(e[0]).replace(" ", "_")
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(e[1])
		col.add_child(b)
		buttons[String(e[0])] = b

## Que la placa de Continuar diga si hay con qué (lo llama Main después de armar).
func refresh() -> void:
	buttons["Continuar"].disabled = not can_continue
	buttons["Continuar"].tooltip_text = "" if can_continue else "Todavía no hay una partida guardada"

func _continue() -> void:
	if can_continue: continued.emit()

## Nueva partida (panel 3): el mapa chico, la semilla y el dado.
func _build_new_game() -> void:
	var parts := Menus.sheet("Nueva partida", 420.0)
	_new_panel = parts[0]
	_new_panel.name = "NuevaPartida"
	_new_panel.visible = false
	_holder.add_child(_new_panel)
	var box: VBoxContainer = parts[1]
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.field(4.0))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(frame)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(300, 300)
	frame.add_child(stack)
	_map = TextureRect.new()
	_map.name = "Mapa"
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stack.add_child(_map)
	_map_note = Menus.ink("Dibujando la isla…", 15, true)
	_map_note.set_anchors_preset(Control.PRESET_CENTER)
	stack.add_child(_map_note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	row.add_child(Menus.ink("Semilla:", 16))
	_seed = LineEdit.new()
	_seed.name = "Semilla"
	_seed.custom_minimum_size = Vector2(150, 0)
	_seed.max_length = 7
	_seed.add_theme_stylebox_override("normal", UIStyle.field(4.0))
	_seed.add_theme_stylebox_override("focus", UIStyle.field(4.0))
	_seed.add_theme_color_override("font_color", UIStyle.INK)
	_seed.add_theme_font_size_override("font_size", 17)
	_seed.text_changed.connect(func(t: String):
		var digits := ""
		for c in t: if c >= "0" and c <= "9": digits += c
		if digits != t:
			_seed.text = digits
			_seed.caret_column = digits.length()
		_preview())
	row.add_child(_seed)
	var dice := Menus.plaque("Al azar", 15, 96.0)
	dice.name = "Azar"
	dice.tooltip_text = "Otra isla"
	dice.pressed.connect(func():
		_seed.text = str(_rng.randi_range(1, 999_999))
		_preview())
	row.add_child(dice)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	box.add_child(foot)
	var back := Menus.plaque("Volver", 17, 120.0)
	back.name = "Volver"
	back.pressed.connect(func(): _new_panel.visible = false)
	foot.add_child(back)
	_go = Menus.plaque("Empezar", 19, 170.0)
	var go := _go
	go.name = "Empezar"
	go.pressed.connect(func():
		var s := _seed.text.to_int()
		if s > 0 and on_new_game.is_valid(): on_new_game.call(s))
	foot.add_child(go)

func _open_new() -> void:
	_saves.visible = false
	_new_panel.visible = true
	if _seed.text == "": _seed.text = str(_rng.randi_range(1, 999_999))
	_preview()

func _open_load() -> void:
	_new_panel.visible = false
	_saves.refresh()
	_saves.visible = true

## El mapa de la semilla, generado en otro hilo (la isla tarda casi un segundo: la pantalla no se traba).
func _preview() -> void:
	var s := _seed.text.to_int()
	_go.disabled = s <= 0
	if s <= 0:   # sin semilla: sin mapa, y lo dice
		_map.texture = null
		_map_note.text = "Escribí una semilla"
		_map_note.visible = true
		return
	if _task >= 0: return
	_task_seed = s
	_map_note.text = "Dibujando la isla…"
	_map_note.visible = true
	var box: Array = [null]
	_box = box
	_task = WorkerThreadPool.add_task(func(): box[0] = Menus.island_image(IslandGenerator.generate(s), 256))
