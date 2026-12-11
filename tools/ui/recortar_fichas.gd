extends SceneTree
## Recorta las piezas de la ficha nueva (10-dic, el diseño A con lo de B que eligió el usuario) de las hojas que hizo
## Gemini (docs/referencias/ficha_edificio/): el kit (kit_1.jpg) y los íconos (iconos_1.jpg) vienen sobre magenta, que
## se saca (la transparencia, con el color de la pieza recuperado en el borde); las escenas (banners_tanda*.jpg) vienen
## sobre pergamino y se recortan tal cual. Cada pieza sale ajustada a lo que tiene dibujado. Todo va a
## assets/ui/ficha/ y se puede volver a correr cuando Gemini mande una hoja corregida (pisa lo anterior).
## Uso: Godot --headless --path . --audio-driver Dummy -s tools/ui/recortar_fichas.gd [-- solo=kit|iconos|escenas]
const SRC := "res://docs/referencias/ficha_edificio/"
const OUT := "res://assets/ui/ficha/"

## El kit: nombre → [x0, y0, x1, y1] aproximado en la hoja de 2000 × 1125 (sin los rótulos); se ajusta solo a lo dibujado.
const KIT := {
	"pergamino": [70, 100, 620, 825],
	"esquina_ai": [678, 98, 875, 295], "esquina_ad": [900, 98, 1095, 295],
	"esquina_bi": [678, 305, 875, 500], "esquina_bd": [900, 305, 1095, 500],
	"viga": [1150, 95, 1935, 200],
	"cinta": [1150, 270, 1930, 385],
	"divisor": [1160, 440, 1920, 500],
	"marco": [668, 588, 905, 828], "marco_chico": [920, 640, 1055, 775],
	"aldeano": [1100, 590, 1248, 738], "aldeano_pedido": [1248, 590, 1394, 738], "aldeano_apagado": [1394, 590, 1542, 738],
	"menos": [1588, 586, 1690, 686], 
	"mas": [1588, 722, 1690, 824], 
	"casilla": [72, 958, 154, 1042], "casilla_marcada": [172, 950, 264, 1042],
	"llave": [298, 975, 420, 1040], "llave_prendida": [432, 975, 555, 1040],
	"barra": [670, 918, 1065, 966], "barra_relleno": [680, 1004, 880, 1040], "marca": [915, 1002, 960, 1040], "marca_redonda": [1008, 1002, 1052, 1042],
	"pestana": [1106, 915, 1238, 1046], "pestana_elegida": [1250, 915, 1384, 1046],
	"sello_aviso": [1580, 912, 1695, 1028], "sello_bien": [1700, 912, 1815, 1028], "sello_demoler": [1820, 912, 1935, 1028],
}
## El alto con que se usa cada pieza en la ficha (px): las texturas de 9 partes dibujan sus bordes al tamaño de la
## imagen, así que se achican acá (la viga de 777 × 99 tenía bordes más altos que la ficha entera).
const KIT_H := {"pergamino": 440, "viga": 46, "cinta": 30, "divisor": 12, "marco": 92, "marco_chico": 48,
	"aldeano": 48, "aldeano_pedido": 48, "aldeano_apagado": 48, "menos": 34, "mas": 34, "casilla": 24, "casilla_marcada": 24,
	"llave": 24, "llave_prendida": 24, "barra": 20, "barra_relleno": 12, "marca": 16, "marca_redonda": 16,
	"pestana": 44, "pestana_elegida": 44, "sello_aviso": 30, "sello_bien": 30, "sello_demoler": 40,
	"esquina_ai": 56, "esquina_ad": 56, "esquina_bi": 56, "esquina_bd": 56}

## Los íconos: la grilla de 6 × 4 de iconos_1.jpg, en orden, con el nombre del producto en el juego.
const ICONS := ["bayas", "pescado_fresco", "pescado", "pescado_ahumado", "pescado_seco", "anguila",
	"carne", "carne_ahumada", "pan", "harina", "grano", "gavilla",
	"nabo", "habas", "manzanas", "queso", "leche", "huevos",
	"hierbas", "sal", "leña", "carbon", "madera", "tablones"]
const ICON_COLS := [0, 355, 680, 1000, 1320, 1650, 2000]
const ICON_ROWS := [0, 305, 570, 830, 1125]
const ICON_PX := 128
## Las escenas: cada hoja, sus seis edificios en orden (fila de arriba, fila de abajo).
const SCENES := {
	"banners_tanda1.jpg": ["cazador", "granja", "molino", "panaderia", "gallinero", "corral_cabras"],
	"banners_tanda2.jpg": ["secadero", "ahumadero", "nasa", "salina", "lenador", "lenera"],
	"banners_tanda3.jpg": ["aserradero", "cantera", "barrero", "horno_tejas", "carbonera", "mina_hierro"],
	"banners_tanda4.jpg": ["horno_metales", "curtiduria", "tejedor", "sastre", "zapatero", "curandera"],
	"banners_tanda5.jpg": ["deposito", "almacen", "granero", "corral", "arqueria", "torre_vigia"],
	"banners_tanda6.jpg": ["puesto", "recolectora", "pescador", "saladero", "choza", "pozo"],
}
const SCENE_COLS := [0, 680, 1320, 2000]
const SCENE_ROWS := [[40, 478], [560, 955]]   # sin el rótulo de abajo de cada una
const SCENE_W := 660                           # el doble del ancho de la ficha

func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("solo="): only = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "iconos"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "escenas"))
	var n := 0
	if only in ["", "kit"]: n += _kit()
	if only in ["", "iconos"]: n += _icons()
	if only in ["", "escenas"]: n += _scenes()
	print("RECORTE: %d piezas en %s" % [n, OUT])
	quit()

func _load(file: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + file))
	if img == null or img.is_empty():
		print("FALTA ", SRC + file)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img

## Saca el magenta (puro de imagen): lo magenta se vuelve transparente y el borde mezclado recupera el color de la pieza.
static func key_magenta(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var m := minf(c.r, c.b) - c.g   # cuánto se parece al magenta: 1 el puro, ≤ 0 lo demás
			var a := 1.0 - clampf((m - 0.06) / 0.40, 0.0, 1.0)   # desde poco magenta: los bordes finos (los tallos) quedaban rosados
			if a <= 0.02:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if a < 1.0:   # c = a·pieza + (1 − a)·magenta → la pieza
				c = Color(clampf((c.r - (1.0 - a)) / a, 0.0, 1.0), clampf(c.g / a, 0.0, 1.0), clampf((c.b - (1.0 - a)) / a, 0.0, 1.0), a)
			img.set_pixel(x, y, c)

## La viga sin los nudos tallados del medio (10-dic): el título quedaba encima de ellos. Los extremos de bronce
## (BEAM_CAP de cada lado) y, entre ellos, la madera lisa del centro estirada.
const BEAM_CAP := 15
static func plain_beam(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(0, 0, BEAM_CAP, h), Vector2i.ZERO)
	out.blit_rect(img, Rect2i(w - BEAM_CAP, 0, BEAM_CAP, h), Vector2i(w - BEAM_CAP, 0))
	var mid := img.get_region(Rect2i(int(w * 0.30), 0, int(w * 0.40), h))
	mid.resize(w - 2 * BEAM_CAP, h, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(mid, Rect2i(Vector2i.ZERO, mid.get_size()), Vector2i(BEAM_CAP, 0))
	return out

## Lo dibujado dentro de `r` (lo que no es transparente), con `pad` de aire.
static func tight(img: Image, r: Rect2i, pad: int = 2) -> Rect2i:
	var x0 := r.end.x
	var y0 := r.end.y
	var x1 := r.position.x
	var y1 := r.position.y
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if img.get_pixel(x, y).a > 0.15:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	if x1 < x0: return Rect2i()
	return Rect2i(x0 - pad, y0 - pad, x1 - x0 + 1 + 2 * pad, y1 - y0 + 1 + 2 * pad).intersection(Rect2i(Vector2i.ZERO, img.get_size()))

func _kit() -> int:
	var img := _load("kit_1.jpg")
	if img == null: return 0
	key_magenta(img)
	var n := 0
	for k in KIT:
		var a: Array = KIT[k]
		var r := tight(img, Rect2i(a[0], a[1], a[2] - a[0], a[3] - a[1]))
		if r.size.x <= 0:
			print("VACÍO ", k)
			continue
		var part := img.get_region(r)
		var h := int(KIT_H.get(k, part.get_height()))
		part.resize(maxi(1, roundi(float(part.get_width()) * float(h) / float(part.get_height()))), h, Image.INTERPOLATE_LANCZOS)
		if k == "viga": part = plain_beam(part)
		part.save_png(ProjectSettings.globalize_path(OUT + k + ".png"))
		print("KIT %s %s" % [k, str(r)])
		n += 1
	return n

func _icons() -> int:
	var img := _load("iconos_1.jpg")
	if img == null: return 0
	key_magenta(img)
	var n := 0
	for i in ICONS.size():
		var cx := i % 6
		var cy := i / 6
		var cell := Rect2i(ICON_COLS[cx], ICON_ROWS[cy], ICON_COLS[cx + 1] - ICON_COLS[cx], ICON_ROWS[cy + 1] - ICON_ROWS[cy])
		var r := tight(img, cell, 4)
		if r.size.x <= 0: continue
		var part := img.get_region(r)
		var side := maxi(part.get_width(), part.get_height())   # cuadrado, centrado
		var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
		sq.fill(Color(0, 0, 0, 0))
		sq.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i((side - part.get_width()) / 2, (side - part.get_height()) / 2))
		sq.resize(ICON_PX, ICON_PX, Image.INTERPOLATE_LANCZOS)
		sq.save_png(ProjectSettings.globalize_path(OUT + "iconos/%s.png" % String(ICONS[i])))
		n += 1
	print("ICONOS %d" % n)
	return n

func _scenes() -> int:
	var n := 0
	for file in SCENES:
		var img := _load(String(file))
		if img == null: continue
		var paper := _paper(img)
		for i in (SCENES[file] as Array).size():
			var cx := i % 3
			var row: Array = SCENE_ROWS[i / 3]
			var cell := Rect2i(SCENE_COLS[cx], int(row[0]), SCENE_COLS[cx + 1] - SCENE_COLS[cx], int(row[1]) - int(row[0]))
			var r := _drawn(img, cell, paper)
			if r.size.x <= 0: continue
			var part := img.get_region(r)
			part.resize(SCENE_W, roundi(float(SCENE_W) * float(part.get_height()) / float(part.get_width())), Image.INTERPOLATE_LANCZOS)
			part.save_png(ProjectSettings.globalize_path(OUT + "escenas/%s.png" % String(SCENES[file][i])))
			n += 1
		print("ESCENAS %s" % file)
	return n

## El color del pergamino de la hoja: el promedio de una franja del borde izquierdo.
static func _paper(img: Image) -> Color:
	var acc := Color(0, 0, 0, 0)
	var k := 0
	for y in range(200, 900, 20):
		for x in range(4, 24, 4):
			acc += img.get_pixel(x, y)
			k += 1
	return acc / float(k)

## Lo pintado dentro de `r`: lo que se aparta del pergamino (la escena se esfuma en los bordes: se toma lo que se nota).
static func _drawn(img: Image, r: Rect2i, paper: Color) -> Rect2i:
	var x0 := r.end.x
	var y0 := r.end.y
	var x1 := r.position.x
	var y1 := r.position.y
	for y in range(r.position.y, r.end.y, 2):
		for x in range(r.position.x, r.end.x, 2):
			var c := img.get_pixel(x, y)
			if absf(c.r - paper.r) + absf(c.g - paper.g) + absf(c.b - paper.b) > 0.28:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	if x1 < x0: return Rect2i()
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
