class_name DecisionDialog
extends CanvasLayer
## Diálogo de decisión reutilizable (eventos del mundo y escenas de la historia).
## Pausa el juego mientras está abierto. Sin pantalla (tests, sondas) elige solo
## la primera opción para no trabar la simulación.
##
##   DecisionDialog.ask(tree, "Título", "Texto", [
##       {"label": "Aceptar", "hint": "Lo que pasa", "action": func(): ...},
##       {"label": "Rechazar", "action": func(): ...},
##   ], "Ilda Corvo")

static var _open: Array = []

var _options: Array = []
var _gm: Node = null
var _prev_speed: float = 1.0

static func ask(tree: SceneTree, title: String, text: String, options: Array, speaker: String = "") -> void:
	if tree == null or options.is_empty(): return
	if DisplayServer.get_name() == "headless":
		var first: Dictionary = options[0]
		if first.has("action") and first.action is Callable:
			first.action.call()
		return
	var d := DecisionDialog.new()
	d._options = options
	(tree.current_scene if tree.current_scene else tree.root).add_child(d)
	d._build(title, text, speaker)
	_open.append(d)

func _build(title: String, text: String, speaker: String) -> void:
	layer = 60
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		_prev_speed = maxf(float(_gm.game_speed), 1.0)
		_gm.game_speed = 0.0

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.08, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.12, 0.97)
	sb.border_color = Color(0.95, 0.66, 0.23)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 26; sb.content_margin_right = 26
	sb.content_margin_top = 20; sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vb.add_child(t)
	if speaker != "":
		var sp := Label.new()
		sp.text = speaker
		sp.add_theme_font_size_override("font_size", 13)
		sp.add_theme_color_override("font_color", Color(0.47, 0.76, 0.79))
		vb.add_child(sp)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(570, 0)
	body.add_theme_color_override("font_color", Color(0.87, 0.91, 0.90))
	vb.add_child(body)

	for i in _options.size():
		var o: Dictionary = _options[i]
		var b := Button.new()
		b.text = o.get("label", "Aceptar") + (("\n" + o.hint) if o.has("hint") else "")
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(570, 44)
		var idx := i
		b.pressed.connect(func(): _choose(idx))
		vb.add_child(b)

func _choose(i: int) -> void:
	var o: Dictionary = _options[i]
	if _gm:
		_gm.game_speed = _prev_speed
	if o.has("action") and o.action is Callable:
		o.action.call()
	_open.erase(self)
	queue_free()
