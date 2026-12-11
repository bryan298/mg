class_name Drying
extends RefCounted
## El secadero de pescado al viento (10-dic, la primera de las fuentes nuevas: docs/FUENTES_COMIDA.md; la propuso
## Gemini en la fase 16). Como los *hjell* de Noruega, Islandia y las Feroe: bastidores de palos al aire donde el
## pescado se seca con el viento frío, sin sal ni leña. El secador cuelga una tanda de pescado fresco (de a TRIP, hasta
## LOAD) y el tiempo hace el resto: con aire entre DRY_MIN_C y DRY_MAX_C y sin lluvia se seca en DRY_H horas (el viento
## lo apura); con lluvia fuerte o calor se arruina de a poco en los palos; con helada no avanza. Cuando está seco, lo
## descuelga a su pila. No cuelga con calor ni con lluvia (como los pescadores de verdad, que colgaban con el frío): la
## apuesta es contra el tiempo que viene, no contra el de ahora. Es la tercera forma de guardar el pescado: el saladero pide sal y verano seco, el ahumadero
## quema leña, el secadero apuesta contra el tiempo y pierde una parte al secar.
##
## Lo de cada secadero vive en su obra: `colgado` (los pescados en los palos), `secado` (0 … 1, cuánto se secó la
## tanda) y `dano` (0 … 1, cuánto se arruinó: lo que se pierde al descolgar). Puro (test/unit/test_secadero.gd). Los
## números los eligió el usuario el 10-dic entre las variantes medidas con el clima del juego (tools/sondas/medir_secadero.gd):
## con los del plan (72 h, 0–10 °C, se arruina sobre 12) daba 8 secos por año, porque las tardes de primavera y otoño
## pasan los 12 °C y el invierno dura 7 días; con estos, unos 36 por año (primavera, otoño e invierno; en verano nada).

const LOAD: int = 12              ## los pescados de una tanda
const TRIP: int = 4               ## los que trae de una vez
const KEEP: float = 10.0 / 12.0   ## lo que queda al secar: 12 frescos dan 10 secos (se encoge, y algo se pierde)
const DRY_H: float = 48.0         ## horas de juego con buen tiempo para secar una tanda (2 días; una estación son 7)
const DRY_MIN_C: float = 0.0      ## con menos, la helada no deja secar
const DRY_MAX_C: float = 12.0     ## con más, no seca (el aire tibio no lo seca) y no cuelga
const SPOIL_C: float = 16.0       ## con más, se arruina en los palos
const RAIN_SPOIL: float = 0.3     ## con lluvia de más, se arruina
const SPOIL_6H: float = 0.25      ## lo que se arruina por cada 6 horas de lluvia o calor
const WIND_BONUS: float = 0.3     ## el viento fuerte (gale 1) lo seca un 30 % más rápido
const HANG_S: float = 12.0        ## lo que tarda en colgar un viaje
const TAKE_S: float = 30.0        ## en descolgar la tanda seca

## En qué está (puro): "cargando" (faltan pescados), "secando" (llena, todavía no está seca) o "seco" (hay que
## descolgarlo).
static func phase(s: Dictionary) -> String:
	if int(s.get("colgado", 0)) < LOAD: return "cargando"
	return "seco" if float(s.get("secado", 0.0)) >= 1.0 else "secando"

## Qué se ve (puro): "vacio", "fresco" (colgado, sin secar) o "seco". Los nodos del modelo: Pescado_Fresco y Pescado_Seco.
static func stage(s: Dictionary) -> String:
	if int(s.get("colgado", 0)) <= 0: return "vacio"
	return "seco" if float(s.get("secado", 0.0)) >= 1.0 else "fresco"

## ¿Seca con este tiempo? (puro)
static func good_weather(air_c: float, rain: float) -> bool:
	return air_c >= DRY_MIN_C and air_c <= DRY_MAX_C and rain < RAIN_SPOIL

## ¿Se arruina con este tiempo? (puro)
static func bad_weather(air_c: float, rain: float) -> bool:
	return rain >= RAIN_SPOIL or air_c > SPOIL_C

## Pasan `hours` horas con este tiempo (puro, cambia la obra): la tanda llena se seca; colgado, llena o a medias, se
## arruina con lluvia o calor (a medias no se secaba ni se arruinaba: en verano quedaba pescado fresco guardado gratis,
## el revisor del 10-dic). Devuelve los pescados que se perdieron enteros (la tanda arruinada del todo: hay que
## contarlos como podridos), 0 si no.
static func tick(s: Dictionary, hours: float, air_c: float, rain: float, gale: float) -> int:
	if hours <= 0.0 or int(s.get("colgado", 0)) <= 0 or phase(s) == "seco": return 0
	if phase(s) == "secando" and good_weather(air_c, rain):
		s["secado"] = minf(float(s.get("secado", 0.0)) + hours / DRY_H * (1.0 + WIND_BONUS * clampf(gale, 0.0, 1.0)), 1.0)
	elif bad_weather(air_c, rain):
		s["dano"] = minf(float(s.get("dano", 0.0)) + SPOIL_6H * hours / 6.0, 1.0)
	if float(s.get("dano", 0.0)) >= 1.0:   # se arruinó toda: se tira y se empieza de nuevo
		var lost := int(s.get("colgado", 0))
		clear(s)
		return lost
	return 0

## Los secos que da la tanda al descolgarla (puro): lo que queda al secar, menos lo arruinado.
static func yield_of(s: Dictionary) -> int:
	return floori(float(int(s.get("colgado", 0))) * KEEP * (1.0 - clampf(float(s.get("dano", 0.0)), 0.0, 1.0)))

## La obra vuelve a vacía (al descolgar o al perderse la tanda).
static func clear(s: Dictionary) -> void:
	s["colgado"] = 0
	s.erase("secado")
	s.erase("dano")

## ¿Se cuelga con este tiempo? (puro) Con frío y sin lluvia: con calor o lluvia, el secador espera.
static func can_hang(air_c: float, rain: float) -> bool:
	return air_c <= DRY_MAX_C and rain < RAIN_SPOIL

## Qué toca (puro): "colgar" (falta pescado, hay fresco libre y el tiempo deja), "descolgar" (está seco y su pila tiene
## lugar) o "". `fish`: pescado fresco libre cerca; `own`: lo que tiene su pila de pescado seco.
static func task(s: Dictionary, fish: int, own: int, air_c: float, rain: float) -> String:
	match phase(s):
		"cargando": return "colgar" if fish > 0 and can_hang(air_c, rain) else ""
		"seco": return "descolgar" if own < Crafts.FULL else ""
	return ""

## Cuántos trae en el viaje (puro): los que faltan para la tanda, de a TRIP, sin más de los que hay.
static func trip(s: Dictionary, fish: int) -> int:
	return mini(mini(TRIP, LOAD - int(s.get("colgado", 0))), fish)

## Las horas de buen tiempo que le faltan a la tanda (puro).
static func hours_left(s: Dictionary) -> float:
	return maxf(1.0 - float(s.get("secado", 0.0)), 0.0) * DRY_H

## Por qué espera el secador (puro; "" si tiene qué hacer).
static func wait_why(s: Dictionary, fish: int, own: int, air_c: float, rain: float) -> String:
	match phase(s):
		"cargando":
			if fish <= 0: return "no hay pescado fresco para colgar"
			if rain >= RAIN_SPOIL: return "llueve: espera para colgar el pescado"
			if air_c > DRY_MAX_C: return "hace calor para colgar pescado: se arruinaría"
			return ""
		"seco": return "" if own < Crafts.FULL else "su pila está llena"
	if bad_weather(air_c, rain): return "llueve o hace calor: el pescado se arruina en los palos"
	if air_c < DRY_MIN_C: return "con la helada no se seca"
	if not good_weather(air_c, rain): return "con el aire tibio no se seca"
	return "se seca al viento: le faltan unas %d horas" % ceili(hours_left(s))

## Lo que dice la ficha (puro).
static func state_text(s: Dictionary, air_c: float, rain: float) -> String:
	var n := int(s.get("colgado", 0))
	var lost := roundi(clampf(float(s.get("dano", 0.0)), 0.0, 1.0) * 100.0)
	match phase(s):
		"cargando": return "Cuelga pescado fresco: %d de %d en los palos%s." % [n, LOAD, (" (se arruinó el %d %%)" % lost) if lost > 0 else ""]
		"seco": return "La tanda está seca: da %d pescados secos al descolgarla%s." % [yield_of(s), (" (se arruinó el %d %%)" % lost) if lost > 0 else ""]
	var why := wait_why(s, 0, 0, air_c, rain)
	return "Tanda colgada: %d %% seca%s. %s." % [roundi(float(s.get("secado", 0.0)) * 100.0), (", se arruinó el %d %%" % lost) if lost > 0 else "", why.substr(0, 1).to_upper() + why.substr(1)]
