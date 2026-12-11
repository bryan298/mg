class_name CardSkin
extends RefCounted
## Las piezas de la ficha nueva (10-dic, el diseño A con lo de B que eligió el usuario; docs/referencias/
## ficha_edificio/): las de Gemini, recortadas por tools/ui/recortar_fichas.gd en assets/ui/ficha/, como estilos de
## Godot. Si una pieza no está (otra rama, un recorte a medias), devuelve null y la ficha usa el estilo de antes.

const DIR := "res://assets/ui/ficha/"

static var _cache := {}

## Una pieza por su nombre (null si no está).
static func tex(name: String) -> Texture2D:
	if _cache.has(name): return _cache[name]
	var path := DIR + name + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[name] = t
	return t

## La escena pintada de un edificio (null si todavía no hay).
static func scene(tipo: String) -> Texture2D:
	return tex("escenas/" + tipo)

## El ícono pintado de un producto (null si todavía no hay).
static func icon(kind: String) -> Texture2D:
	return tex("iconos/" + kind)

## Una pieza estirable en 9 partes: `m` los bordes de la imagen que no se estiran [izq, arr, der, aba]; `c` el aire
## de adentro para lo que va encima.
static func box(name: String, m: Array, c: Array, modulate := Color.WHITE) -> StyleBoxTexture:
	var t := tex(name)
	if t == null: return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = float(m[0])
	sb.texture_margin_top = float(m[1])
	sb.texture_margin_right = float(m[2])
	sb.texture_margin_bottom = float(m[3])
	sb.content_margin_left = float(c[0])
	sb.content_margin_top = float(c[1])
	sb.content_margin_right = float(c[2])
	sb.content_margin_bottom = float(c[3])
	sb.modulate_color = modulate
	return sb

## La viga del título.
static func header() -> StyleBoxTexture:
	return box("viga", [15, 14, 15, 14], [20, 6, 18, 8])

## El pergamino del cuerpo.
static func parchment() -> StyleBoxTexture:
	return box("pergamino", [28, 28, 28, 28], [18, 16, 18, 18])

## La cinta de una sección ("◆ TRABAJAN").
static func ribbon() -> StyleBoxTexture:
	return box("cinta", [26, 8, 22, 8], [30, 3, 24, 5])

## Una pestaña: elegida o no.
static func tab(selected: bool) -> StyleBoxTexture:
	return box("pestana_elegida" if selected else "pestana", [12, 12, 12, 12], [10, 4, 10, 6], Color.WHITE if selected else Color(0.80, 0.74, 0.64))   # la de atrás, más oscura

## Viste un botón con una pieza redonda (el − y el +, el sello de demoler): la misma imagen, más clara al pasar el
## mouse, más oscura al apretarla y gris apagada (el brillo de la hoja de Gemini traía el magenta pegado). false si no está.
static func dress_button(b: Button, name: String) -> bool:
	var t := tex(name)
	if t == null: return false
	var states := {"normal": Color.WHITE, "hover": Color(1.18, 1.12, 0.95), "pressed": Color(0.82, 0.78, 0.72),
		"hover_pressed": Color(0.9, 0.85, 0.78), "disabled": Color(0.62, 0.60, 0.58, 0.65), "focus": Color(1, 1, 1, 0)}
	for st in states:
		var sb := StyleBoxTexture.new()
		sb.texture = t
		sb.modulate_color = states[st]
		b.add_theme_stylebox_override(st, sb)
	b.custom_minimum_size = Vector2(t.get_width(), t.get_height())
	b.text = ""
	for c in b.get_children():   # el ícono o el signo que traía el botón de antes
		if c is TextureRect or c is Label:
			b.remove_child(c)
			c.queue_free()
	return true
