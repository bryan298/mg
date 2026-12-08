class_name Sickness
extends RefCounted
## La enfermedad (paso 12f; docs/ALDEANOS.md 5.21; investigación en docs/investigacion/amenazas_salud.md;
## referencia docs/referencias/fase12/salud_4_curandero.jpg, panel SICK, y interfaz_5, ALERTS). Puro, con
## pruebas; lo corren PeopleSim y el Decider.
##
## Dos enfermedades, cada una con su causa y su defensa a la vista (la propuesta de la investigación: "ni
## ignorable como en Manor Lords ni opaca como en Farthest Frontier"):
##   - la DISENTERÍA, por tomar agua del lago (directo, o la que se trajo del lago a la casa). La defensa: el
##     pozo (Farthest Frontier: "disentería y parásitos, por tomar agua del lago");
##   - el RESFRÍO, por pasar horas con frío. La defensa: el abrigo de piel, la leña y una casa. Adentro de una casa
##     con fuego no se resfría nadie (`exposed`, 7-dic).
## El enfermo no trabaja: hace cama en su casa (o en la carpa) y se levanta a comer y a tomar. La curandera lo
## atiende a su mesa y con hierbas se le pasa antes. En esta versión no mata solo y no se contagia: las dos
## cosas las decide el usuario (docs/ALDEANOS.md). Los números son PROPUESTOS.

const DYSENTERY := "disenteria"
const COLD := "resfrio"
const KINDS := {
	DYSENTERY: {"nombre": "disentería", "dias": 2.0, "causa": "tomó agua del lago", "defensa": "un pozo cerca de las casas lo evita"},
	COLD: {"nombre": "resfrío", "dias": 3.0, "causa": "pasó frío", "defensa": "un abrigo de piel y leña en la casa lo evitan"},
}
const DYSENTERY_P: float = 0.03       ## por trago de agua del lago
const COLD_CATCH_H: float = 3.0       ## horas con frío juntadas antes de poder resfriarse
const COLD_P_PER_H: float = 0.15      ## pasado eso, por hora más con frío
const COLD_DECAY: float = 0.5         ## al calor, las horas de frío juntadas bajan a este ritmo por hora
const COLD_DECAY_HEARTH: float = 4.0  ## al lado del fuego de su casa, más rápido: el tope se va en 2 horas, menos que el rato de calentarse (WARM_UP_MAX_S, 2,5 h; 7-dic). PROPUESTO
const COLD_CAP_H: float = 8.0         ## no junta más que esto
const SPEED: float = 0.8              ## enfermo, camina más lento
const TREAT_HERBS: float = 0.5        ## lo que le queda, con la cura de hierbas de la curandera
const TREAT_PLAIN: float = 0.75       ## lo que le queda, curado sin hierbas
const AGE_FROM: float = 3.0           ## los bebés en la cuna no se enferman (no toman del lago ni salen)
const COLD_FROM_DAY: int = 3          ## los dos primeros días (el naufragio) no se resfría nadie: no hay con qué defenderse todavía (el año emulado: dos de tres semillas perdían dos brazos al arrancar)

## ¿Está enfermo? (puro)
static func is_sick(kind: String, until: float, now: float) -> bool:
	return kind != "" and until > now

## El azar de la enfermedad (regla 13: no gasta el de nadie): sale de la semilla, la persona y el momento.
## Dos tiradas en el mismo `slot` dan lo mismo.
static func roll(seed: int, who: int, what: String, slot: int) -> float:
	var h: int = hash([seed, who, what, slot])
	return float(h & 0xFFFFFF) / float(0x1000000)

## ¿Se enferma de disentería con este trago? (puro)
static func catches_from_drink(lake: bool, r: float) -> bool:
	return lake and r < DYSENTERY_P

## ¿Ese frío cuenta para el resfrío? (puro, 7-dic) Con frío sí, salvo adentro de una casa con fuego (`shelter` "casa",
## el de Climate.felt): ahí el frío juntado afuera se le va al calentarse y no se resfría. Es la regla de Farthest
## Frontier, donde se muere de frío solo en la casa sin leña (docs/investigacion/invierno.md): antes la mitad de los
## resfríos del invierno eran de gente que entraba a su casa con leña con el frío juntado y se enfermaba calentándose.
## En la carpa y en la casa sin leña, cuenta.
static func exposed(cold: bool, shelter: String) -> bool:
	return cold and shelter != "casa"

## Las horas con frío juntadas, después de `hours` horas con frío (`cold`) o al calor (puro). Al calor bajan a
## `decay` por hora: COLD_DECAY, o COLD_DECAY_HEARTH al lado del fuego (`decay_at`).
static func exposure(cold_h: float, hours: float, cold: bool, decay: float = COLD_DECAY) -> float:
	if cold: return minf(cold_h + hours, COLD_CAP_H)
	return maxf(cold_h - hours * decay, 0.0)

## A qué ritmo se le va el frío juntado en ese lugar (puro, 7-dic): en la casa con fuego, rápido; en otro lado, despacio.
static func decay_at(shelter: String) -> float:
	return COLD_DECAY_HEARTH if shelter == "casa" else COLD_DECAY

## ¿Se resfría en estas `hours` horas? (puro): solo con frío ahora, más de COLD_CATCH_H juntadas y pasados los
## días del naufragio.
static func catches_cold(cold_h: float, hours: float, cold: bool, r: float, day: int = COLD_FROM_DAY) -> bool:
	if not cold or cold_h < COLD_CATCH_H or hours <= 0.0 or day < COLD_FROM_DAY: return false
	return r < 1.0 - pow(1.0 - COLD_P_PER_H, hours)

## Hasta cuándo le dura (puro), desde `now` (día con la hora).
static func ends_at(kind: String, now: float) -> float:
	return now + float(KINDS[kind].dias)

## Con la cura de la curandera se le pasa antes (puro): le queda la mitad con hierbas, tres cuartos sin.
static func treated(until: float, now: float, herbs: bool) -> float:
	if until <= now: return until
	return now + (until - now) * (TREAT_HERBS if herbs else TREAT_PLAIN)

## Cuánto le falta, en palabras (puro).
static func left_words(until: float, now: float) -> String:
	var h := (until - now) * 24.0
	if h <= 0.0: return "ya se le pasa"
	if h < 12.0: return "se le pasa hoy"
	var d := int(round(h / 24.0 * 2.0)) / 2.0
	if d <= 1.0: return "le falta un día"
	return "le faltan %s días" % (str(int(d)) if is_equal_approx(d, floorf(d)) else "%.1f" % d).replace(".", ",")

## Lo que dice la carta (puro): qué tiene, por qué y cuánto le falta.
static func words(kind: String, cause: String, until: float, now: float) -> String:
	if not is_sick(kind, until, now): return ""
	return "con %s (%s): %s" % [KINDS[kind].nombre, cause if cause != "" else KINDS[kind].causa, left_words(until, now)]

## El aviso (puro): quién, qué, por qué y qué lo evita.
static func alert(name: String, kind: String, cause: String) -> String:
	var d := String(KINDS[kind].defensa)
	return "%s se enfermó de %s: %s. %s." % [name, KINDS[kind].nombre, cause if cause != "" else KINDS[kind].causa, d.left(1).to_upper() + d.substr(1)]
