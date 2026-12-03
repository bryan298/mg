class_name Notices
extends CanvasLayer
## Los avisos del juego a la vista (paso 8.2; antes `Events.say` solo se leía en el panel de
## pruebas F8): papelitos de pergamino a la izquierda, debajo de la barra de arriba, con un
## ícono y una línea; el más nuevo arriba, hasta MAX a la vez; se desvanecen solos y un clic los
## cierra. Como los de Farthest Frontier y la referencia del prompt del 8.2.

const MAX: int = 5
const LIFE_S: float = 9.0          ## s reales que se ve cada uno (las advertencias, el doble)
const FADE_S: float = 1.2

var _box: VBoxContainer = null
var _last_us: int = 0              ## tiempo real: a ×5 o en pausa los avisos duran lo mismo
var shown: Array = []               ## [{node, t, life, text}] (para las sondas)

func _ready() -> void:
	layer = 43
	_box = VBoxContainer.new()
	_box.name = "Avisos"
	_box.add_theme_constant_override("separation", 6)
	_box.offset_left = 16.0
	_box.offset_top = 74.0
	_box.custom_minimum_size = Vector2(380, 0)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	Events.notify.connect(add)

func add(text: String, kind: String = "info") -> void:
	if text.strip_edges() == "": return
	for e in shown:   # el mismo aviso otra vez: se renueva, no se repite
		if e.text == text:
			e.t = 0.0
			return
	var slip := PanelContainer.new()
	slip.add_theme_stylebox_override("panel", UIStyle.parchment(-14.0))
	slip.mouse_filter = Control.MOUSE_FILTER_STOP
	slip.tooltip_text = "Clic para cerrar"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.add_child(row)
	var dot := Label.new()   # la marca: un rombo de color (azul: aviso; rojo: advertencia)
	dot.text = "◆"
	dot.add_theme_font_size_override("font_size", 14)
	dot.add_theme_color_override("font_color", UIStyle.INK_RED if kind != "info" else Color(0.22, 0.36, 0.52))
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	var l := Label.new()
	l.text = UIStyle.plain(text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330, 0)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", UIStyle.INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	_box.add_child(slip)
	_box.move_child(slip, 0)
	var e := {"node": slip, "t": 0.0, "life": LIFE_S * (2.0 if kind != "info" else 1.0), "text": text}
	shown.push_front(e)
	slip.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed: e.t = e.life)
	while shown.size() > MAX:
		var old: Dictionary = shown.pop_back()
		(old.node as Node).queue_free()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var delta := 0.0 if _last_us == 0 else clampf((now - _last_us) / 1_000_000.0, 0.0, 0.25)
	_last_us = now
	for e in shown.duplicate():
		e.t += delta
		var node: Control = e.node
		var left: float = float(e.life) - float(e.t)
		node.modulate.a = clampf(left / FADE_S, 0.0, 1.0)
		if left <= 0.0:
			shown.erase(e)
			node.queue_free()
