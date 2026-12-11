class_name Traps
extends RefCounted
## Las nasas de anguilas (10-dic, la tercera de las fuentes nuevas: docs/FUENTES_COMIDA.md; la propuso Gemini en la
## fase 16). Nasas de mimbre en la orilla de un lago, como las de los ríos y lagos de la Europa medieval (el Domesday
## Book cuenta cientos de miles de anguilas por año). La nasa es una obra menor, sin puesto: la revisa el pescador de la
## choza cuya zona la cubre, entre pesca y pesca. Pica poco en primavera y verano, mucho en otoño (más con lluvia) y
## nada en invierno (el lago se hiela). Lo que nadie saca en ROT_H horas se pudre adentro. Cada revisión la gasta: con
## LIFE revisiones se rompe y no pesca hasta que el pescador la repara con lino (el mismo de la ropa y los arcos).
##
## Lo de cada nasa vive en su obra: `atrapado` (las anguilas adentro, con la fracción que va picando), `desde` (la hora
## de juego en que entró la primera anguila entera: de ahí cuenta lo que se pudre; −1 vacía), `uso` (las revisiones
## desde la última reparación) y `podridas` (las que se pudrieron adentro, para la ficha). Puro
## (test/unit/test_nasas.gd). Los números son PROPUESTOS (docs/FUENTES_COMIDA.md).

const RATE := [0.5, 0.5, 1.75, 0.0]   ## anguilas por nasa y día, por estación (primavera … invierno: el lago helado)
const RAIN_X: float = 1.5             ## con lluvia pican más (salen las noches de lluvia)
const RAIN_AT: float = 0.3
const ROT_H: float = 48.0             ## lo que queda adentro más de esto se pudre
const CHECK_AT: int = 2               ## la revisa con dos o más adentro
const LATE_H: float = 36.0            ## o con una sola que ya lleva tanto adentro (antes de que se pudra)
const LIFE: int = 10                  ## las revisiones que aguanta hasta romperse
const REPAIR_LINO: int = 1            ## lo que pide la reparación
const CHECK_S: float = 20.0           ## lo que tarda en levantarla, sacar las anguilas y volver a hundirla
const REPAIR_S: float = 40.0          ## en remendar el mimbre con el lino
const SHORE_M: float = 3.0            ## la nasa va a menos de esto de un lugar de pesca de lago

## ¿Está rota? (puro)
static func broken(s: Dictionary) -> bool:
	return int(s.get("uso", 0)) >= LIFE

## Las anguilas enteras que hay adentro (puro).
static func inside(s: Dictionary) -> int:
	return floori(float(s.get("atrapado", 0.0)) + 0.0001)

## Lo que pica por día con esta estación y esta lluvia (puro).
static func rate(season: int, rain: float) -> float:
	return float(RATE[clampi(season, 0, 3)]) * (RAIN_X if rain >= RAIN_AT else 1.0)

## Pasan `hours` horas (puro, cambia la obra): pica lo que da la estación (rota, nada) y lo que lleva ROT_H horas
## adentro se pudre. `now`: la hora de juego al final del tramo. Devuelve las anguilas que se pudrieron.
static func tick(s: Dictionary, hours: float, season: int, rain: float, now: float) -> int:
	if hours <= 0.0: return 0
	if not broken(s): s["atrapado"] = float(s.get("atrapado", 0.0)) + rate(season, rain) * hours / 24.0
	if float(s.get("desde", -1.0)) < 0.0 and inside(s) >= 1: s["desde"] = now
	var since := float(s.get("desde", -1.0))
	if since < 0.0 or now - since < ROT_H: return 0
	var lost := inside(s)   # nadie la revisó a tiempo: se pudre todo lo de adentro (queda la fracción que va picando)
	s["atrapado"] = float(s.atrapado) - float(lost)
	s["desde"] = -1.0
	s["podridas"] = int(s.get("podridas", 0)) + lost
	return lost

## Las horas que le quedan a lo de adentro antes de pudrirse (puro; −1 si no hay nada).
static func hours_left(s: Dictionary, now: float) -> float:
	var since := float(s.get("desde", -1.0))
	return -1.0 if since < 0.0 else maxf(ROT_H - (now - since), 0.0)

## ¿Toca revisarla? (puro) Con CHECK_AT adentro, o con una que ya lleva LATE_H horas.
static func ripe(s: Dictionary, now: float) -> bool:
	var n := inside(s)
	if n >= CHECK_AT: return true
	return n >= 1 and float(s.get("desde", -1.0)) >= 0.0 and now - float(s.desde) >= LATE_H

## Qué toca (puro): "revisar" (hay anguilas para sacar y su pila tiene lugar), "reparar" (rota y hay lino) o "".
## `room`: lo que entra en su pila; `lino`: el lino libre cerca. Lo de adentro va antes: se pudre.
static func task(s: Dictionary, now: float, room: int, lino: int) -> String:
	if ripe(s, now) and room > 0: return "revisar"
	if broken(s) and lino >= REPAIR_LINO: return "reparar"
	return ""

## Saca lo de adentro (puro, cambia la obra): devuelve cuántas anguilas salen (hasta `room`) y la gasta.
static func collect(s: Dictionary, room: int) -> int:
	var n := mini(inside(s), maxi(room, 0))
	if n <= 0: return 0
	s["atrapado"] = float(s.get("atrapado", 0.0)) - float(n)
	s["desde"] = -1.0 if inside(s) < 1 else float(s.get("desde", -1.0))
	s["uso"] = int(s.get("uso", 0)) + 1
	return n

## La repara (puro, cambia la obra).
static func repair(s: Dictionary) -> void:
	s["uso"] = 0

## Por qué no hay nada que hacer en una nasa (puro; "" si hay). Para la ficha y el cartel.
static func wait_why(s: Dictionary, now: float, room: int, lino: int, season: int) -> String:
	if task(s, now, room, lino) != "": return ""
	if ripe(s, now) and room <= 0: return "su pila está llena"
	if broken(s): return "está rota: hay que repararla con lino"
	if float(RATE[clampi(season, 0, 3)]) <= 0.0: return "en invierno el lago está helado: no pican"
	return "espera que piquen"

## Lo que dice la ficha (puro). `nobody`: por qué nadie la revisa ("" si un pescador la revisa); `room`: lo que entra
## en su pila.
static func state_text(s: Dictionary, season: int, rain: float, now: float, nobody: String, room: int) -> String:
	var lines: Array = []
	if nobody != "": lines.append(nobody)
	if ripe(s, now) and room <= 0: lines.append("Su pila está llena: lo de adentro se pudre si nadie se la lleva.")
	if broken(s): lines.append("Está rota: el pescador la repara con %d de lino." % REPAIR_LINO)
	elif rate(season, rain) <= 0.0: lines.append("En invierno el lago está helado: no pican.")
	else: lines.append("Pican unas %s anguilas por día." % str(snappedf(rate(season, rain), 0.01)))
	var n := inside(s)
	if n > 0: lines.append("Adentro: %d (se pudren en %d horas si nadie las saca)." % [n, ceili(hours_left(s, now))])
	var left := LIFE - int(s.get("uso", 0))
	if not broken(s): lines.append("Aguanta %d %s más." % [left, "revisión" if left == 1 else "revisiones"])
	if int(s.get("podridas", 0)) > 0: lines.append("Se pudrieron adentro: %d." % int(s.podridas))
	return "\n".join(lines)
