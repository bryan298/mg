class_name Menus
extends RefCounted
## Las piezas de la portada y del menú de pausa (8-dic, pedido del usuario; referencia docs/referencias/inicio/
## inicio_1.jpg): la placa de pergamino con canto de madera (panel 2), la hoja con su viga (paneles 3 a 6) y el mapa
## chico de una isla para elegir semilla (panel 3). El mapa es puro (test_partidas).

const PLAQUE_FILL := Color(0.91, 0.84, 0.66)
const PLAQUE_EDGE := Color(0.30, 0.19, 0.09)
const GLOW := Color(1.0, 0.78, 0.32)

## Una placa (panel 2): pergamino con canto de madera; señalada, el filo dorado que brilla.
static func plaque(text: String, font_size: int = 22, width: float = 236.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, font_size * 2.1)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = PLAQUE_FILL if state != "disabled" else PLAQUE_FILL.darkened(0.25)
		s.set_corner_radius_all(7)
		s.set_border_width_all(4)
		s.border_color = PLAQUE_EDGE
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 3
		s.shadow_offset = Vector2(0, 2)
		if state in ["hover", "pressed", "hover_pressed"]:
			s.bg_color = Color(0.99, 0.90, 0.66)
			s.border_color = Color(0.72, 0.48, 0.16)
			s.shadow_color = Color(GLOW.r, GLOW.g, GLOW.b, 0.6)
			s.shadow_size = 9
			s.shadow_offset = Vector2.ZERO
		s.content_margin_left = 12
		s.content_margin_right = 12
		b.add_theme_stylebox_override(state, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if UIStyle.title_font(): b.add_theme_font_override("font", UIStyle.title_font())
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, UIStyle.INK)
	b.add_theme_color_override("font_disabled_color", Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, 0.45))
	return b

## Una hoja de pergamino con su viga y su título (paneles 3 a 6): [la hoja, la caja de adentro].
static func sheet(title: String, width: float = 460.0) -> Array:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	panel.custom_minimum_size = Vector2(width, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UIStyle.beam())
	box.add_child(head)
	var t := Label.new()
	t.name = "Titulo"
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UIStyle.title_font(): t.add_theme_font_override("font", UIStyle.title_font())
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", UIStyle.GOLD)
	head.add_child(t)
	return [panel, box]

## Un texto sobre pergamino.
static func ink(text: String, size: int = 15, soft := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIStyle.INK_SOFT if soft else UIStyle.INK)
	return l

# ── El mapa chico de la isla (panel 3) ─────────────────────────────────────────

const SEA_DEEP := Color(0.13, 0.33, 0.47)
const SEA_SHALLOW := Color(0.26, 0.62, 0.66)
const SAND := Color(0.86, 0.77, 0.55)
const GRASS_LOW := Color(0.45, 0.62, 0.30)
const GRASS_HIGH := Color(0.33, 0.47, 0.24)
const ROCK := Color(0.58, 0.56, 0.52)
const LAKE := Color(0.30, 0.58, 0.70)

## El color de una celda (puro): el mar hondo y el de la orilla, la arena, el pasto que se oscurece al subir, la roca
## de arriba y los lagos.
static func cell_color(h: float, sea: float, lake: bool) -> Color:
	if lake: return LAKE
	var d := h - sea
	if d < -6.0: return SEA_DEEP
	if d < 0.0: return SEA_SHALLOW.lerp(SEA_DEEP, clampf(-d / 6.0, 0.0, 1.0))
	if d < 1.4: return SAND
	if d > 13.0: return ROCK
	return GRASS_LOW.lerp(GRASS_HIGH, clampf((d - 1.4) / 11.6, 0.0, 1.0))

## El mapa de una isla (puro): una imagen de `px` × `px` con el campamento marcado (un punto rojo).
static func island_image(t: TerrainData, px: int = 256) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	var w := t.world_size()
	for j in px:
		for i in px:
			var x := (float(i) + 0.5) / float(px) * w
			var z := (float(j) + 0.5) / float(px) * w
			img.set_pixel(i, j, cell_color(t.get_height(x, z), t.sea_level, t.is_lake(x, z)))
	var c := Vector2i(int(t.spawn.x / w * px), int(t.spawn.z / w * px))
	for dj in range(-2, 3):
		for di in range(-2, 3):
			var q := c + Vector2i(di, dj)
			if q.x >= 0 and q.y >= 0 and q.x < px and q.y < px and di * di + dj * dj <= 5: img.set_pixelv(q, Color(0.72, 0.12, 0.08))
	return img
