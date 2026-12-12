class_name NightGrade
extends RefCounted
## La noche de las referencias de la fase 0 (puro, con tests): el mundo entero azul de
## luna, con las luces cálidas (ventanas, fuego, la lámpara del faro) que siguen cálidas,
## y el cielo lleno de estrellas.
##
## Por qué una corrección de color y no más luz azul: el pasto casi no refleja azul
## (0.20 en sRGB ≈ 0.03 lineal), así que bajo cualquier luna sigue verde. El cine lo
## resuelve igual ("noche americana"): se graba de día y se vuelve azul en la imagen.
## Atmosphere usa `lut()` como `adjustment_color_correction` (después del tonemap).

const LUT_SIZE: int = 17
## Pasos entre el día y la noche: el Environment no tiene "fuerza" del LUT, así que se
## arman de antemano y se cambia de uno a otro con la hora (un paso = 1/16 de la noche).
const STEPS: int = 16
const NAVY := Color(0.02, 0.05, 0.16)        ## lo más oscuro de la noche: azul, no negro
const MOON_TINT := Color(0.62, 0.96, 1.62)   ## cómo se reparte la luz de luna por canal: azul profundo como la referencia (más parejo daba gris pizarra)
const HUE_KEEP: float = 0.35                 ## cuánto del color propio se conserva (bosque ≠ pasto ≠ arena)
const HIGHLIGHT_SOFT: float = 0.6            ## cuánto se aplastan las luces altas de noche

## Un color de pantalla (0 … 1) a la noche `n` (0 día … 1 noche cerrada).
static func grade(c: Color, n: float) -> Color:
	if n <= 0.0: return c
	var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	# La luz de luna: la luminancia repartida en azul, sobre un piso azul marino. Las luces
	# altas se comprimen: sin eso la arena a la luz de la luna parecía nieve
	var lm := l / (1.0 + HIGHLIGHT_SOFT * l)
	var night := Color(NAVY.r + lm * MOON_TINT.r, NAVY.g + lm * MOON_TINT.g, NAVY.b + lm * MOON_TINT.b)
	# Lo que distingue un color de otro (sin su brillo), para que se lea qué es cada cosa
	night = Color(night.r + (c.r - l) * HUE_KEEP, night.g + (c.g - l) * HUE_KEEP, night.b + (c.b - l) * HUE_KEEP)
	# Las luces cálidas y fuertes no se tocan: son las que cuentan que hay gente de noche.
	# Una luz es mucho más brillante y saturada que cualquier cosa bajo la luna (con el
	# corte en 0.08/0.35 la arena ocre a la luz de la luna quedaba gris parda, sin azul)
	var warm := smoothstep(0.28, 0.45, c.r - c.b) * smoothstep(0.5, 0.75, l)
	night = night.lerp(c, warm)
	var out := c.lerp(night, clampf(n, 0.0, 1.0))
	return Color(clampf(out.r, 0.0, 1.0), clampf(out.g, 0.0, 1.0), clampf(out.b, 0.0, 1.0))

## El paso (0 … STEPS) que corresponde a una noche `n`.
static func step_of(n: float) -> int:
	return clampi(roundi(n * STEPS), 0, STEPS)

## LUT 3D de `grade(·, n)`. Godot lo lee sin corregir medio texel (textureLod(lut, color)),
## así que cada texel guarda el color de SU centro: así el interior es exacto.
static func lut(n: float, size: int = LUT_SIZE) -> ImageTexture3D:
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, size, size, size, false, lut_layers(n, size))
	return tex

## Las capas del LUT (una imagen por valor de azul), sin GPU: es lo que se prueba.
static func lut_layers(n: float, size: int = LUT_SIZE) -> Array[Image]:
	var layers: Array[Image] = []
	for b in size:
		var bytes := PackedByteArray()
		bytes.resize(size * size * 3)
		var k := 0
		for g in size:
			for r in size:
				# Primero la corrección del día (DayGrade: el lima, la paja limón y el rosa, apagados), después la noche
				var c := grade(DayGrade.grade(Color((r + 0.5) / size, (g + 0.5) / size, (b + 0.5) / size)), n)
				bytes[k] = int(round(c.r * 255.0)); bytes[k + 1] = int(round(c.g * 255.0)); bytes[k + 2] = int(round(c.b * 255.0))
				k += 3
		layers.append(Image.create_from_data(size, size, false, Image.FORMAT_RGB8, bytes))
	return layers

## El cielo de estrellas en proyección equirectangular (lo que pide `sky_cover`): la mitad
## de arriba con estrellas parejas por la esfera, casi todas tenues, unas pocas fuertes y
## con un tinte azul o cálido, más una franja de la galaxia; se apagan cerca del horizonte
## (ahí está la bruma). Negro = sin estrella (el cielo las suma).
static func star_image(seed: int, w: int = 2048, h: int = 1024, count: int = 2600) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color.BLACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 3
	# La franja de la galaxia: un círculo máximo inclinado
	var band_n := Vector3(0.35, 0.55, 0.76).normalized()
	for i in count:
		var z := rng.randf()                       # seno de la altura: parejo sobre la esfera
		var az := rng.randf() * TAU
		if i % 3 == 0:                             # un tercio, pegadas a la galaxia
			var d := Vector3(cos(az), 0.0, sin(az))
			var p := (d - band_n * d.dot(band_n)).normalized() + band_n * rng.randfn(0.0, 0.09)
			p = p.normalized()
			if p.y < 0.0: p = -p
			z = p.y
			az = atan2(p.z, p.x)
		var alt := asin(clampf(z, 0.0, 1.0))
		var x := int(fposmod(az / TAU, 1.0) * w) % w
		var y := clampi(int((0.5 - alt / PI) * h), 0, h / 2 - 1)
		# La franja de cielo que muestra la cámara es baja (hasta ~10°): las estrellas se
		# apagan solo en los últimos grados, donde está la bruma
		var bright := (0.2 + pow(rng.randf(), 4.0) * 0.8) * smoothstep(0.0, 0.07, z)
		if i % 3 == 0: bright *= 0.6               # las de la galaxia, finitas
		var tint := Color(0.80, 0.88, 1.0) if rng.randf() < 0.6 else Color(1.0, 0.92, 0.78)
		var col := Color(tint.r * bright, tint.g * bright, tint.b * bright)
		img.set_pixel(x, y, _brighter(img.get_pixel(x, y), col))
		if bright > 0.62:                          # las fuertes, en cruz chica
			var halo := col * 0.45
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i((x + o.x + w) % w, clampi(y + o.y, 0, h - 1))
				img.set_pixelv(q, _brighter(img.get_pixelv(q), halo))
	return img

static func _brighter(a: Color, b: Color) -> Color:
	return Color(maxf(a.r, b.r), maxf(a.g, b.g), maxf(a.b, b.b))
