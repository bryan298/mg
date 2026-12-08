class_name Climate
extends RefCounted
## La temperatura (paso 8.2 de docs/ALDEANOS.md; puro, con tests): la del aire, la que siente
## cada uno y lo que eso le hace al calor de una persona.
##   - El aire: la media de la estación (que pasa de una a otra sin saltos en el último tercio),
##     más fresco de madrugada y más tibio a media tarde, y lo que baja el clima de verdad
##     (WeatherState): la lluvia, la nevada, la helada, el vendaval y la niebla.
##   - Lo que siente: adentro de la carpa (lona de vela: algo) o de la choza (con su fuego:
##     mucho); afuera, el viento y estar mojado. El friolento y el robusto, unos grados.
##     Caminar o trabajar abriga un poco.
## Como en Farthest Frontier, el frío se pasa con techo: el primer invierno en carpas es duro.
## La leña de cada casa llega con el invierno (paso 11); hasta entonces la choza tiene su fuego.

## La media del día de cada estación (°C): primavera, verano, otoño, invierno.
const SEASON_C := [11.0, 19.0, 9.0, -2.0]
const DAY_SWING: float = 5.0       ## cuánto más tibio a las 15:00 y más fresco de madrugada (3:00)
const WARMEST_H: float = 15.0
## Cuánto baja el aire cada clima, a pleno (0 … 1 en WeatherState)
const WEATHER_C := {"rain": 3.0, "snowfall": 4.0, "frost": 5.0, "gale": 2.0, "mist": 1.0}
## Lo que abriga cada lugar (°C sobre el aire)
const SHELTER_C := {"afuera": 0.0, "carpa": 2.0, "casa": 20.0, "casa_fria": 9.0}   ## casa_fria: sin leña, las paredes solas; "carpa" es al raso sobre la manta (8-dic: sin carpas; antes la lona daba 8)
## Con leña, adentro nunca hace menos que esto: el fuego de una choza chica la mantiene tibia aunque
## afuera hiele (quemando más: burn_rate). Sin esto, con −9° a −11° afuera (el final del primer
## invierno) adentro se sentían 9° a 11°, debajo de COMFORT_LOW, y se morían de frío al lado del fuego
## (el año emulado del 4-dic, en las dos sesiones).
const HEARTH_C: float = 20.0   ## con el friolento (−3) se sienten 17: también entra en calor (con 18, 15 apenas; el revisor)
const WIND_CHILL: float = 4.0      ## afuera, con vendaval a pleno
const WET_CHILL: float = 3.0       ## afuera, bajo la lluvia a pleno
const ACTIVE_C: float = 2.0        ## caminando o trabajando
const BLANKETS_C: float = 4.0      ## durmiendo, tapado
const TRAIT_C := {"friolento": -3.0, "robusto": 3.0}
## El calor de una persona (0 … 100): baja por debajo de COMFORT_LOW y sube por encima de
## COMFORT_HIGH; en el medio, apenas sube.
const COMFORT_LOW: float = 12.0
const COMFORT_HIGH: float = 16.0
const COLD_PER_DEGREE: float = 0.9 ## lo que baja por hora de juego cada grado bajo COMFORT_LOW
const WARM_PER_DEGREE: float = 2.0 ## lo que sube por hora cada grado sobre COMFORT_HIGH
const WARM_MAX_RATE: float = 30.0

## El aire a esa hora (puro). `w`: {rain, snowfall, frost, gale, mist} de 0 a 1 (WeatherState).
static func air(day: int, hour: float, w: Dictionary = {}) -> float:
	var t := season_mean(day)
	t += DAY_SWING * cos((hour - WARMEST_H) / 24.0 * TAU)   # máximo a las 15, mínimo a las 3
	for k in WEATHER_C: t -= float(w.get(k, 0.0)) * float(WEATHER_C[k])
	return t

## La media de la estación ese día (puro). Sin saltos: en el último tercio va hacia el punto
## medio con la siguiente y en el primero viene desde el punto medio con la anterior.
static func season_mean(day: int) -> float:
	var d := maxi(day, 1) - 1
	var n := GameClock.DAYS_PER_SEASON
	var s := (d / n) % 4
	var f := (float(d % n) + 0.5) / float(n)
	var cur := float(SEASON_C[s])
	if f > 0.66: return lerpf(cur, (cur + float(SEASON_C[(s + 1) % 4])) * 0.5, smoothstep(0.66, 1.0, f))
	if f < 0.34: return lerpf((cur + float(SEASON_C[(s + 3) % 4])) * 0.5, cur, smoothstep(0.0, 0.34, f))
	return cur

## Lo que siente alguien (puro): el aire, el lugar ("afuera", "carpa", "casa"), el clima de
## afuera, sus rasgos y si se está moviendo.
static func felt(air_c: float, shelter: String, w: Dictionary, traits: Array, active: bool) -> float:
	var t := air_c + float(SHELTER_C.get(shelter, 0.0))
	if shelter == "casa": t = maxf(t, HEARTH_C)
	if shelter == "afuera" or shelter == "carpa":   # al raso, la lluvia y el viento pegan igual (8-dic)
		t -= float(w.get("gale", 0.0)) * WIND_CHILL
		t -= float(w.get("rain", 0.0)) * WET_CHILL
		if active: t += ACTIVE_C
	for tr in TRAIT_C:
		if tr in traits: t += float(TRAIT_C[tr])
	return t

## Lo que cambia el calor por hora de juego con esa temperatura sentida (puro).
static func warmth_rate(felt_c: float) -> float:
	if felt_c < COMFORT_LOW: return -(COMFORT_LOW - felt_c) * COLD_PER_DEGREE
	if felt_c > COMFORT_HIGH: return minf((felt_c - COMFORT_HIGH) * WARM_PER_DEGREE + 4.0, WARM_MAX_RATE)
	return 2.0

## Lo que quema una casa por hora de juego con ese aire, en atados (puro): con templado nada; con
## frío, más (en invierno ~1,4 por día). Paso 11a; la mitad desde el paso 11 (el usuario, 4-dic:
## calentar una casa un invierno costaba más troncos que construirla, docs/ALDEANOS.md 5.12).
const BURN_FROM: float = 15.0
const BURN_PER_DEGREE_DAY: float = 1.0 / 12.0   ## atados por día por cada grado bajo BURN_FROM
const BURN_MAX_DAY: float = 2.0                  ## tope por día (con helada fuerte)
static func burn_rate(air_c: float) -> float:
	if air_c >= BURN_FROM: return 0.0
	return clampf((BURN_FROM - air_c) * BURN_PER_DEGREE_DAY, 0.1, BURN_MAX_DAY) / 24.0

## La temperatura en palabras (para la barra de arriba y la carta).
static func words(t: float) -> String:
	if t < -3.0: return "helado"
	if t < 4.0: return "frío"
	if t < 11.0: return "fresco"
	if t < 20.0: return "templado"
	if t < 27.0: return "cálido"
	return "caluroso"

## El clima de ahora en un diccionario para las cuentas (de un WeatherState).
static func weather_of(ws) -> Dictionary:
	if ws == null: return {}
	return {"rain": ws.rain, "snowfall": ws.snowfall, "frost": ws.frost, "gale": ws.gale, "mist": ws.mist}
