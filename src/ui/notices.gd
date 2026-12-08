class_name Notices
extends CanvasLayer
## Los avisos del juego a la vista (paso 8.2; antes `Events.say` solo se leía en el panel de
## pruebas F8): papelitos de pergamino a la izquierda, debajo de la barra de arriba, con un
## ícono y una línea; el más nuevo arriba, hasta MAX a la vez; se desvanecen solos y un clic los
## cierra. Como los de Farthest Frontier y la referencia del prompt del 8.2.

const MAX: int = 5
const LIFE_S: float = 9.0          ## s reales que se ve cada uno (las advertencias, el doble)
const FADE_S: float = 1.2
const SEP: float = 6.0
## El grupo de las cartas que se abren abajo a la izquierda (la de la obra o la casa, la del
## aldeano): con una abierta, los avisos llegan solo hasta su borde de arriba. Los que no entran
## (los más viejos, abajo) esperan escondidos SIN descontar su tiempo: en una ventana baja con una
## carta alta no entra ninguno, y una muerte no puede vencer sin que se vea (el revisor, 8.2).
const BELOW := "debajo_de_los_avisos"

var _box: VBoxContainer = null
var _last_us: int = 0              ## tiempo real: a ×5 o en pausa los avisos duran lo mismo
var shown: Array = []               ## [{node, t, life, text}] (para las sondas)

func _ready() -> void:
	layer = 43
	_box = VBoxContainer.new()
	_box.name = "Avisos"
	_box.add_theme_constant_override("separation", int(SEP))
	_box.offset_left = 16.0
	_box.offset_top = 92.0   # debajo de la barra de arriba (74 de alto desde el 8.2)
	_box.custom_minimum_size = Vector2(380, 0)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	Events.notify.connect(add)

func add(text: String, kind: String = "info") -> void:
	if text.strip_edges() == "": return
	for e in shown:   # el mismo aviso otra vez: se renueva y sube arriba, no se repite
		if e.text == text:
			e.t = 0.0
			shown.erase(e)
			shown.push_front(e)   # si esperaba escondido abajo, ahora se ve (el revisor, 8.2)
			_box.move_child(e.node, 0)
			return
	var slip := PanelContainer.new()
	slip.add_theme_stylebox_override("panel", UIStyle.parchment(-14.0))
	slip.mouse_filter = Control.MOUSE_FILTER_STOP
	slip.tooltip_text = "Clic para cerrar"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.add_child(row)
	row.add_child(_medal(icon_for(text, kind), kind, overlay_for(text), badge_for(text)))   # la medalla con su ícono (paso 8.2, panel 3 de la referencia)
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

## El ícono de un aviso (puro, paso 8.2): de qué se trata, por el texto (la casa, la leña, la obra,
## el puesto, la comida…); si no se sabe, la advertencia o la campanita según el tipo. Así ninguno
## de los que avisan tiene que acordarse de elegirlo.
const HUD_ICON := "res://assets/ui/hud/icon_%s.png"
const RES_ICON := "res://assets/ui/icons/resources/icon_%s_resource.png"
## El producto de cada meta por edificio en el texto del aviso (10·1) → su ícono.
const LIMIT_ICONS := {"pescados frescos": "fish", "pescados salados": "salted_fish", "bayas": "berries", "sacos de sal": "salt_sack", "troncos": "wood"}

## Lo que va encima del ícono (puro): el aro tachado de "paró" (10·1, panel 5 de la referencia); "" si nada.
static func overlay_for(text: String) -> String:
	return RES_ICON % "limit_stop" if " paró: " in text.to_lower() else ""

## La señal chica en la esquina de la medalla (puro): la advertencia del buey sin guía (10·3c, panel 5
## de la referencia: el buey con el signo); "" si nada.
static func badge_for(text: String) -> String:
	return RES_ICON % "warning" if "no tiene guía" in text.to_lower() else ""
static func icon_for(text: String, kind: String) -> String:
	var t := text.to_lower()
	if " se juntaron" in t: return RES_ICON % "couple"   # la pareja (11.5·3)
	if t.begins_with("nació "): return RES_ICON % "baby"   # el bebé (11.5·3)
	if "carretilla" in t: return RES_ICON % "barrow"
	if _word(t, "buey") or _word(t, "bueyes"): return RES_ICON % "ox"   # los bueyes (10·3)   # el depósito o el granero con sus carretillas (10·2)
	if t.begins_with("camino trazado"): return RES_ICON % "road_tool"   # los caminos (13a)
	if t.begins_with("camino terminado") or t.begins_with("el camino ") or "tramo de camino" in t: return RES_ICON % "road_dirt"
	if " no avanza" in t: return RES_ICON % "hammer"   # la obra que nadie construye (antes que "pesca", "choza"…)
	# La enfermedad (12f): el ícono es la causa (el agua del lago, el frío); la curandera, sus hierbas; sano, el corazón
	if "se enfermó de disentería" in t: return RES_ICON % "water"
	if "se enfermó de resfrío" in t: return RES_ICON % "cold"
	if " atiende a " in t: return RES_ICON % "herbs"
	if " ya está repuest" in t: return RES_ICON % "heart"
	if " bote " in t: return RES_ICON % "boat"   # los que llegan por mar (11.5·2): "Se ve un bote", "Llegó un bote con…"
	if "murió de viej" in t: return RES_ICON % "cross"   # de viejo: la cruz, tranquila (11.5·1, como Farthest Frontier 1.0)
	if "murió" in t: return RES_ICON % "warning"
	if " paró: " in t:   # una meta por edificio (10·1): el producto, con el aro tachado encima (overlay_for)
		for k in LIMIT_ICONS:
			if k in t: return RES_ICON % LIMIT_ICONS[k]
		return RES_ICON % "limit_stop"
	# La siembra (panel 4 de docs/referencias/fase11/siembra_6_interfaz.jpg): antes que "cosechar" y "puesto"
	if "helar" in t or "heló" in t: return RES_ICON % "frost_leaf"
	if "semilla" in t: return RES_ICON % "seed_bag"
	if "la era" in t or "trill" in t: return RES_ICON % "flail"
	if "gavilla" in t: return RES_ICON % "sheaf"
	if _word(t, "campo") or "cosechar ya" in t: return RES_ICON % "plowed"
	if "se mudan" in t or "se muda" in t or "mudó" in t: return HUD_ICON % "houses"   # antes que el puesto o el lugar: "…cerca de su puesto en la salina"
	if "pudri" in t: return RES_ICON % "rot"
	if "en su zona" in t: return RES_ICON % ("fish" if "peces" in t else ("basket" if "matas" in t else "axe"))   # la zona agotada (paso 11)
	if _word(t, "leña") or "frío" in t: return RES_ICON % "firewood"   # la palabra entera: "leñador" no
	if "se terminó" in t:   # una obra terminada: la casa si es una choza para vivir, el martillo si es un edificio de oficio
		return HUD_ICON % "houses" if ("choza" in t and not "choza de" in t and not "choza del" in t) else RES_ICON % "hammer"
	if "comida" in t or "raciones" in t or "comer" in t or "pilas se están acabando" in t: return RES_ICON % "food"
	if "estanques" in t or "salina" in t: return RES_ICON % "salt_sack"
	if "pesca" in t: return RES_ICON % "fish"
	if "obra" in t: return RES_ICON % "hammer"   # antes que la choza y los peones: "Obra puesta: choza. Los peones le van a llevar…"
	if "puesto" in t or "peón" in t or "peones" in t: return RES_ICON % "axe"
	if "mudan" in t or "mudó" in t or "casa" in t or "choza" in t: return HUD_ICON % "houses"
	if "marcadas" in t or "cosechar" in t: return RES_ICON % "basket"
	return RES_ICON % ("warning" if kind in ["warning", "danger"] else "bell")

## ¿Está `w` como palabra entera en `t`? (que la siga algo que no sea una letra)
static func _word(t: String, w: String) -> bool:
	var at := t.find(w)
	while at >= 0:
		var after := t.substr(at + w.length(), 1)
		if after == "" or not after.to_lower() in "abcdefghijklmnñopqrstuvwxyzáéíóúü": return true
		at = t.find(w, at + 1)
	return false

## La medalla redonda del aviso: el disco de pergamino con borde de bronce (rojizo si advierte) y el ícono.
func _medal(path: String, kind: String, over: String = "", badge: String = "") -> Control:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.71, 0.52)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.62, 0.22, 0.14) if kind in ["warning", "danger"] else Color(0.62, 0.45, 0.20)
	sb.set_corner_radius_all(17)
	sb.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(34, 34)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	if ResourceLoader.exists(path): tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(28, 28)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tr)
	if over != "" and ResourceLoader.exists(over):   # encima, del mismo tamaño (el contenedor los apila)
		var ov := TextureRect.new()
		ov.texture = load(over)
		ov.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ov.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ov.custom_minimum_size = Vector2(28, 28)
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(ov)
	if badge != "" and ResourceLoader.exists(badge):   # chica, arriba a la derecha (el contenedor respeta el tamaño)
		var bd := TextureRect.new()
		bd.texture = load(badge)
		bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bd.custom_minimum_size = Vector2(15, 15)
		bd.size_flags_horizontal = Control.SIZE_SHRINK_END
		bd.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(bd)
	return frame

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var delta := 0.0 if _last_us == 0 else clampf((now - _last_us) / 1_000_000.0, 0.0, 0.25)
	_last_us = now
	tick(delta)

## Un paso del tiempo real (aparte para las pruebas): envejecen los que se ven, se van los vencidos
## y se decide cuáles entran arriba de la carta abierta.
func tick(delta: float) -> void:
	for e in shown.duplicate():
		if (e.node as Control).is_visible_in_tree(): e.t += delta   # el que espera escondido (o con la portada encima) no gasta su tiempo
		var node: Control = e.node
		var left: float = float(e.life) - float(e.t)
		node.modulate.a = clampf(left / FADE_S, 0.0, 1.0)
		if left <= 0.0:
			shown.erase(e)
			node.queue_free()
	# Con una carta abierta debajo, solo los que entran arriba de ella (el 8.2: con la barra nueva
	# los cinco bajaban hasta el título de la carta de la casa y le tapaban la cruz)
	var heights: Array = []
	for e in shown: heights.append((e.node as Control).get_combined_minimum_size().y)
	var n := fit(heights, _box.offset_top, _floor())
	for i in shown.size(): (shown[i].node as Control).visible = i < n

## Cuántos avisos entran (puro): los más nuevos primero, apilados desde `top` con su separación,
## sin pasar de `floor_y`. Cuando uno no entra, tampoco los más viejos: el orden no se salta.
static func fit(heights: Array, top: float, floor_y: float) -> int:
	var y := top
	for i in heights.size():
		y += float(heights[i])
		if y > floor_y: return i
		y += SEP
	return heights.size()

## El borde de arriba de la carta abierta más alta que cae debajo de los avisos (o el piso de la
## pantalla), con un respiro.
func _floor() -> float:
	var y := get_viewport().get_visible_rect().size.y
	for c in get_tree().get_nodes_in_group(BELOW):
		var card := c as Control
		if card == null or not card.is_visible_in_tree(): continue
		var r := card.get_global_rect()
		if r.position.x < _box.offset_left + _box.size.x and r.end.x > _box.offset_left:
			y = minf(y, r.position.y - 10.0)
	return y
