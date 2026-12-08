class_name Charcoal
extends RefCounted
## La carbonera (7-dic, pedido del usuario; referencia docs/referencias/carbonera/carbonera_1.jpg, el modelo en
## tools/blender/salmar_carbonera.py). Como las de verdad, y como la etapa de la referencia: el carbonero apila la
## leña en un cono alrededor del palo del medio (de a TRIP atados, hasta LOAD), la tapa con tierra y pasto y la
## prende; el montículo arde solo BURN_H horas de juego (la tanda tiene su propio reloj, no es un paso del que
## trabaja: un paso de horas sin cortar lo dejaba sin comer ni tomar); mientras arde, el carbonero la vigila cerca
## (un paso corto que se repite: lo cortan el hambre y la sed). Cuando termina, la abre y rastrilla el carbón a su
## pila. El realista (decisión del usuario): una bolsa de cada dos atados, que calienta como CHARCOAL_HEAT atados
## (PeopleBalance): no gana calor, gana viajes. Los números son PROPUESTOS.
##
## Lo de cada carbonera vive en su obra: `carga` (los atados apilados), `arde_hasta` (la hora de juego en que
## termina de arder; sin él no está prendida) y `abierta` (ya se rastrilló y no se empezó otra: el modelo muestra
## el montículo abierto). Esto es lo puro (con pruebas): en qué está, qué toca, por qué espera.

const LOAD: int = 12          ## los atados de un montículo
const GIVES: int = 6          ## las bolsas que da (una de cada dos atados)
const TRIP: int = 4           ## los atados que trae de una vez
const BURN_H: float = 12.0    ## horas de juego que arde tapada
const STACK_S: float = 10.0   ## lo que tarda en apilar un viaje
const LIGHT_S: float = 25.0   ## en taparla con tierra y prenderla
const OPEN_S: float = 40.0    ## en abrirla y rastrillar el carbón
const WATCH_S: float = 20.0   ## una vuelta de vigilarla (una hora de juego); después decide de nuevo

## En qué está (puro): "cargando" (falta leña), "lista" (llena, sin prender), "ardiendo" o "hecha" (terminó de
## arder: hay que abrirla). `now` en horas de juego (día × 24 + hora).
static func phase(s: Dictionary, now: float) -> String:
	if s.has("arde_hasta"):
		return "ardiendo" if now < float(s.arde_hasta) else "hecha"
	return "lista" if int(s.get("carga", 0)) >= LOAD else "cargando"

## Qué se ve (puro): "vacia" (el palo solo), "cono" (la leña apilada), "tapada" (arde, o terminó y espera que la
## abran) o "abierta" (el carbón rastrillado, hasta que se empieza a apilar la siguiente). Los nombres son los de
## los nodos del modelo: Etapa_vacia, Etapa_cono, Etapa_tapada, Etapa_abierta.
static func stage(s: Dictionary) -> String:
	if s.has("arde_hasta"): return "tapada"
	if int(s.get("carga", 0)) > 0: return "cono"
	return "abierta" if bool(s.get("abierta", false)) else "vacia"

## ¿Humea? Mientras está tapada (arde, o ya terminó y todavía no la abrieron: sigue caliente).
static func smoking(s: Dictionary) -> bool:
	return s.has("arde_hasta")

## Lo que le toca al carbonero (puro): "apilar", "prender", "vigilar" o "abrir", o "" si no hay nada que hacer.
## `wood` los atados libres en la pila de leña más cerca; `own` lo que hay en su pila de carbón.
static func task(s: Dictionary, now: float, wood: int, own: int) -> String:
	match phase(s, now):
		"ardiendo": return "vigilar"
		"hecha": return "abrir" if own < Crafts.FULL else ""
		"lista": return "prender"
	if own >= Crafts.FULL and int(s.get("carga", 0)) == 0: return ""   # con la pila llena no empieza otra (como los talleres)
	return "apilar" if wood > 0 else ""

## Por qué espera (puro), "" si tiene qué hacer: la misma regla que `task`, dicha.
static func wait_why(s: Dictionary, now: float, wood: int, own: int) -> String:
	if task(s, now, wood, own) != "": return ""
	if own >= Crafts.FULL: return "su pila está llena"
	return "no hay leña para la carbonera"

## Los atados que trae en el próximo viaje (puro): lo que falta para el montículo, de a TRIP.
static func trip(s: Dictionary, wood: int) -> int:
	return mini(mini(TRIP, LOAD - int(s.get("carga", 0))), wood)

## Las bolsas que salen de `load` atados (puro): una de cada dos.
static func yield_of(load: int) -> int:
	return int(floor(float(load) * float(GIVES) / float(LOAD)))

## Las horas que le faltan para terminar de arder (0 si no arde o ya terminó).
static func hours_left(s: Dictionary, now: float) -> float:
	return maxf(float(s.get("arde_hasta", now)) - now, 0.0)

## Lo que dice la ficha (puro): en qué está, con las horas que le faltan.
static func state_text(s: Dictionary, now: float) -> String:
	match phase(s, now):
		"ardiendo":
			var h := int(ceil(hours_left(s, now)))
			return "Arde tapada: le %s %d %s." % ["falta" if h == 1 else "faltan", h, "hora" if h == 1 else "horas"]
		"hecha": return "Terminó de arder: hay que abrirla y rastrillar el carbón."
		"lista": return "La leña está apilada: falta taparla y prenderla."
	var n := int(s.get("carga", 0))
	return "Apilando leña: %d de %d atados." % [n, LOAD] if n > 0 else "Vacía: espera la leña para el próximo montículo."
