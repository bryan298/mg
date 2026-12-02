class_name ControlsPanel
extends CanvasLayer
## Los controles del juego en un pergamino (F1). Antes no había dónde verlos: los
## atajos estaban repartidos por HUD3D, RTSCamera, ArmyPanel, RegionsPanel y LordMode.
## Al empezar la partida, un aviso dice que existe.

const KEYS: Array = [
	["Cámara", ""],
	["W A S D", "mover la cámara"],
	["Rueda del ratón", "acercar y alejar"],
	["Q / E, o botón del medio", "girar la cámara"],
	["Aldea", ""],
	["Clic izquierdo", "elegir un aldeano o un edificio"],
	["Barra de abajo", "construir (vivienda, recursos, almacén, producción, defensa, vías, naval)"],
	["Clic en el muelle", "astillero, barcos, islas y la pestaña Ganado"],
	["Paneles", ""],
	["M", "regiones de la isla e influencia"],
	["J", "el ejército y las compañías"],
	["K", "el Consejo de la Sal"],
	["H", "la crónica de la aldea"],
	["L", "el registro de avisos"],
	["F", "hasta dónde llega la crecida"],
	["G", "plantar el estandarte de reunión"],
	["Partida", ""],
	["Esc", "cancelar lo que estás haciendo, o la pausa"],
	["F5 / F9", "guardado rápido y carga rápida"],
	["Botones de arriba a la derecha", "pausa y velocidad (×1, ×2, ×3, ×5)"],
	["F1", "esta ayuda"],
]

var _panel: PanelContainer = null

func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_panel.visible = false
	await get_tree().create_timer(4.0, true, false, true).timeout
	var gm = get_node_or_null("/root/GameManager3D")
	if gm: gm.game_notification.emit("❔ F1: los controles del juego.", "info")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	_panel.visible = not _panel.visible

func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIStyle.parchment(16))
	_panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_panel.add_child(vb)
	var t := Label.new()
	t.text = "Controles"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", UIStyle.INK)
	var tf := UIStyle.title_font()
	if tf: t.add_theme_font_override("font", tf)
	vb.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	vb.add_child(grid)
	for row in KEYS:
		var k := Label.new()
		var d := Label.new()
		k.text = row[0]
		d.text = row[1]
		if row[1] == "":
			k.add_theme_color_override("font_color", UIStyle.INK_RED)
			k.add_theme_font_size_override("font_size", 15)
			if tf: k.add_theme_font_override("font", tf)
		else:
			k.add_theme_color_override("font_color", UIStyle.INK)
			k.add_theme_font_size_override("font_size", 13)
			d.add_theme_color_override("font_color", UIStyle.INK_SOFT)
			d.add_theme_font_size_override("font_size", 13)
		grid.add_child(k)
		grid.add_child(d)
	var close := Button.new()
	close.text = "Cerrar (F1)"
	close.pressed.connect(toggle)
	vb.add_child(close)
