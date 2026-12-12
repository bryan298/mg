class_name DayGrade
extends RefCounted
## La corrección de color del día (12-dic, el usuario: quiere un "low poly serio"; el pasto lima y la paja amarillo
## limón se veían "muy para niños"). Va en el LUT de Atmosphere, antes de la noche (NightGrade.lut_layers la aplica
## primero, así el atardecer no salta). Solo toca tonos vivos y de tres familias:
## - el verde lima: se corre hacia el oliva y pierde un poco de brillo;
## - el amarillo limón (la paja de los techos, que viene horneada en los modelos de Gemini): pierde saturación;
## - el rosa caramelo (los cerezos en flor): pierde saturación.
## Lo apagado (la madera, la piedra, la arena, el suelo seco) y el resto de los tonos (el cielo, el agua) quedan
## igual. Puro (un color de pantalla 0 … 1 → otro): se prueba sin GPU. Los números son PROPUESTOS.
const GREEN_HUE := 0.27        ## el centro del verde (lima a verde pasto)
const GREEN_WIDTH := 0.12
const OLIVE_HUE := 0.20        ## hacia dónde se corre
const GREEN_SHIFT := 0.3       ## cuánto del camino al oliva
const GREEN_DESAT := 0.22
const GREEN_DARK := 0.07
const YELLOW_HUE := 0.135      ## el amarillo limón de la paja
const YELLOW_WIDTH := 0.05
const YELLOW_DESAT := 0.32
const YELLOW_DARK := 0.05
const PINK_HUE := 0.93         ## el rosa de los cerezos
const PINK_WIDTH := 0.07
const PINK_DESAT := 0.4

## Cuánto pertenece `h` a una familia de tonos con centro `c` y medio ancho `w` (0 … 1, en el círculo).
static func _family(h: float, c: float, w: float) -> float:
	return clampf(1.0 - absf(wrapf(h - c, -0.5, 0.5)) / w, 0.0, 1.0)

static func grade(c: Color) -> Color:
	var s := c.s
	var vivid := smoothstep(0.3, 0.6, s)   # solo lo vivo: lo apagado (madera, piedra, arena) no se toca
	if vivid <= 0.0: return c
	var h := c.h
	var green := _family(h, GREEN_HUE, GREEN_WIDTH) * vivid
	var yellow := _family(h, YELLOW_HUE, YELLOW_WIDTH) * vivid
	var pink := _family(h, PINK_HUE, PINK_WIDTH) * vivid
	if green + yellow + pink <= 0.0: return c
	h = lerpf(h, OLIVE_HUE, GREEN_SHIFT * green)
	s *= 1.0 - GREEN_DESAT * green - YELLOW_DESAT * yellow - PINK_DESAT * pink
	var v := c.v * (1.0 - GREEN_DARK * green - YELLOW_DARK * yellow)
	return Color.from_hsv(wrapf(h, 0.0, 1.0), clampf(s, 0.0, 1.0), clampf(v, 0.0, 1.0))
