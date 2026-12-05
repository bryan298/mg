class_name Clothing
extends RefCounted
## El abrigo de piel y la curtiduría (paso 12e; docs/ALDEANOS.md 5.21; investigación en
## docs/investigacion/caza_pieles_ropa.md; referencia docs/referencias/fase12/caza_2_cuero_ropa.jpg).
## Puro, con pruebas; los pasos los corren PeopleSim y el Decider.
##
## Como Farthest Frontier: la curtiduría hace un abrigo con una piel y dos baldes de agua ("Hide Coat":
## 1 piel + 2 de agua), cada aldeano usa uno, dura años y abriga de verdad ("hide coats reduce the risk
## of developing hypothermia"). Lo que no se toma: el abrigo no es una necesidad nueva que castigue al que
## no lo tiene (el frío ya mata en el primer invierno): es una ventaja. Quién arranca con abrigo (los ocho
## del naufragio, los que llegan por mar) lo decide el usuario. Los números son PROPUESTOS.

const COAT_C: float = 6.0          ## °C que suma afuera, en la carpa o en una casa sin leña (con fuego no hace falta)
const COAT_DAYS: float = 56.0      ## dura dos años de juego (Farthest Frontier: 120 meses; acá 1 año de juego son 5 de vida)
const COAT_WARN_DAYS: float = 3.0  ## si le queda menos que esto, va a buscar otro (si hay)
const TAN_S: float = 90.0          ## s de juego: raspar la piel, remojarla en las tinas y coser el abrigo
const WATER_PER_COAT: int = 2      ## baldes de agua por abrigo ("agua_tinas" cuenta BALDES: uno por viaje)
const WATER_CAP: int = 6           ## baldes que entran en las tinas
const COATS_CAP: int = 6           ## la pila de abrigos de la curtiduría (lleno, espera)
const WEAR_REACH_M: float = 150.0  ## a buscar un abrigo va hasta tanto (más lejos, no deja lo suyo)
const WARM_SHELTERS := ["afuera", "carpa", "casa_fria"]

## Lo que suma el abrigo a lo que siente (puro): nada adentro de una casa con fuego.
static func warmth(shelter: String, has_coat: bool) -> float:
	return COAT_C if has_coat and shelter in WARM_SHELTERS else 0.0

## ¿Tiene un abrigo que le dure? (puro)
static func wearing(coat_until: float, now: float) -> bool:
	return coat_until > now

## ¿Va a buscar uno? (puro): no tiene, o al suyo le queda poco.
static func wants_coat(coat_until: float, now: float) -> bool:
	return coat_until - now < COAT_WARN_DAYS

## Cuántos días le dura (puro), para la carta.
static func days_left(coat_until: float, now: float) -> int:
	return maxi(int(floor(coat_until - now)), 0)

## Lo que dice la carta del aldeano (puro).
static func words(coat_until: float, now: float, female: bool) -> String:
	if not wearing(coat_until, now): return "sin abrigo"
	var d := days_left(coat_until, now)
	if d < 1: return "con abrigo de piel, gastado: se le rompe hoy"
	return "con abrigo de piel (le dura %d %s)" % [d, "día" if d == 1 else "días"]

## Por qué espera el curtidor (puro): "" si puede trabajar.
static func tan_wait(hides: int, water: int, coats: int, water_reachable: bool) -> String:
	if coats >= COATS_CAP: return "la pila de abrigos está llena (%d)" % COATS_CAP
	if hides <= 0: return "no hay pieles: hace falta un cazador"
	if water < WATER_PER_COAT and not water_reachable: return "no tiene de dónde traer agua para las tinas"
	return ""
