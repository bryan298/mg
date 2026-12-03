class_name WeatherPlanner
extends RefCounted
## El clima de cada día (puro, determinista por semilla, con tests): si llega un frente,
## a qué hora, cuánto dura, con qué fuerza y de qué tipo. Más frentes en otoño e invierno
## que en verano (el GDD: "un frente de lluvia avanza desde la isla del oeste: lo ves
## venir"). Los tipos del GDD:
##   lluvia     llueve (en invierno, nieva: Seasons.snows)
##   tormenta   tormenta eléctrica: lluvia con rayos (sobre todo en verano)
##   vendaval   viento fuerte sin lluvia (sobre todo en otoño)
## Y además, sin frente: la niebla matinal en lo bajo, la helada de las mañanas frías y la
## sequía de los veranos sin lluvia.
## Atmosphere lo sigue (F7 fuerza una tormenta).

## Probabilidad de que un día traiga un frente, por estación (primavera … invierno).
const CHANCE := [0.35, 0.22, 0.45, 0.5]
## Qué parte de los frentes de cada estación es tormenta eléctrica y qué parte vendaval
## (el resto, lluvia). En invierno no hay rayos: nieva.
const STORM_SHARE := [0.15, 0.5, 0.15, 0.0]
const GALE_SHARE := [0.1, 0.15, 0.35, 0.25]
const RAMP_H: float = 1.0       ## horas que tarda en llegar del todo y en irse

## El frente de un día: {} si no hay; si no {start, length (horas), strength (0 … 1),
## kind ("lluvia", "tormenta" o "vendaval")}.
## El primer día del juego, despejado (que la isla se vea al llegar). El primer día del
## invierno trae SIEMPRE una nevada larga de día: el invierno entra con su tormenta de
## nieve y el suelo se pone blanco mientras se mira (pedido del usuario, 2-dic: "que no
## aparezca el mapa lleno de nieve, que se note con la tormenta").
static func front(seed: int, day: int) -> Dictionary:
	if day <= 1: return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + day * 104729 + 13
	if first_winter_day(day):
		return {"start": rng.randf_range(8.0, 11.0), "length": rng.randf_range(5.5, 7.0), "strength": rng.randf_range(0.85, 1.0), "kind": "lluvia"}
	var season := GameClock.season_of(day)
	if rng.randf() >= float(CHANCE[season]): return {}
	var f := {
		"start": rng.randf_range(1.0, 21.0),
		"length": rng.randf_range(2.5, 6.5),
		"strength": rng.randf_range(0.55, 1.0),
	}
	var k := rng.randf()
	f["kind"] = "tormenta" if k < float(STORM_SHARE[season]) else ("vendaval" if k < float(STORM_SHARE[season]) + float(GALE_SHARE[season]) else "lluvia")
	return f

static func first_winter_day(day: int) -> bool:
	return GameClock.season_of(day) == 3 and GameClock.season_of(day - 1) == 2

## El tiempo a esa hora de ese día (un frente de ayer puede seguir pasada la medianoche):
## {precip (lo que cae, 0 … 1), gale (vendaval, 0 … 1), electric (true si lo que cae es
## de una tormenta eléctrica)}.
static func weather_at(seed: int, day: int, hour: float) -> Dictionary:
	var out := {"precip": 0.0, "gale": 0.0, "electric": false}
	for back in 2:
		var d := day - back
		if d < 1: continue
		var f := front(seed, d)
		if f.is_empty(): continue
		var h := hour + 24.0 * back - float(f.start)
		var L: float = f.length
		if h < 0.0 or h > L: continue
		var v := smoothstep(0.0, RAMP_H, h) * (1.0 - smoothstep(L - RAMP_H, L, h)) * float(f.strength)
		if f.kind == "vendaval":
			out.gale = maxf(out.gale, v)
		elif v > out.precip:
			out.precip = v
			out.electric = f.kind == "tormenta"
	return out

## Cuánto cae del cielo (0 … 1) a esa hora de ese día.
static func precip_at(seed: int, day: int, hour: float) -> float:
	return weather_at(seed, day, hour).precip

## La niebla matinal (0 … 1; el GDD la nombra entre los climas): en lo bajo, los valles,
## los lagos y el mar, de madrugada; se levanta con el sol (se va a las 9:30). Más en
## otoño. No los días que amanecen lloviendo. El primer día del juego siempre: la isla
## aparece entre la neblina y se despeja en el primer medio minuto.
const MIST_CHANCE := [0.35, 0.15, 0.55, 0.3]
static func mist_at(seed: int, day: int, hour: float) -> float:
	if hour > 10.0 or hour < 3.0: return 0.0
	var strength := 0.85
	if day > 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 4421 + day * 7717 + 5
		if rng.randf() >= float(MIST_CHANCE[GameClock.season_of(day)]): return 0.0
		strength = rng.randf_range(0.55, 1.0)
		if precip_at(seed, day, 6.0) > 0.05 or precip_at(seed, day, 8.0) > 0.05: return 0.0
	return strength * smoothstep(3.5, 5.5, hour) * (1.0 - smoothstep(7.0, 9.5, hour))

## La sequía (0 … 1): en verano (y el comienzo del otoño), después de DRY_DAYS días sin
## lluvia el pasto se agosta y la tierra se pone ocre; la primera lluvia la corta. El GDD
## la nombra entre los climas, y en los veranos secos un rayo podrá encender un incendio.
const DRY_DAYS: float = 2.0      ## días sin lluvia antes de que empiece
const DRY_FULL: float = 6.0      ## días sin lluvia para la sequía plena
static func drought_at(seed: int, day: int, hour: float) -> float:
	var S := float(GameClock.DAYS_PER_SEASON)
	var t := Seasons.year_t(day, hour)
	var heat := smoothstep(S * 0.8, S * 1.2, t) * (1.0 - smoothstep(S * 2.1, S * 2.4, t))
	if heat <= 0.0: return 0.0
	return heat * smoothstep(DRY_DAYS, DRY_FULL, dry_days(seed, day, hour))

## Cuántos días (con fracción) pasaron desde la última lluvia, hasta 10.
static func dry_days(seed: int, day: int, hour: float) -> float:
	for back in 11:
		var d := day - back
		if d < 1: return 10.0
		var f := front(seed, d)
		if f.is_empty() or f.kind == "vendaval": continue
		var end: float = float(f.start) + float(f.length)
		if back == 0 and float(f.start) > hour: continue   # el de hoy todavía no llegó
		return maxf(float(back) + hour / 24.0 - minf(end, 24.0 if back > 0 else hour) / 24.0, 0.0)
	return 10.0

## La helada (0 … 1): las mañanas frías y despejadas (desde la segunda mitad del otoño y
## todo el invierno) el pasto amanece blanco de escarcha y se deshiela con el sol (a las
## 10). No si llovió o nevó de noche (las nubes abrigan).
static func frost_at(seed: int, day: int, hour: float) -> float:
	if hour > 10.5 or hour < 1.0: return 0.0
	var cold := smoothstep(2.4, 2.75, Seasons.year_t(day, 12.0) / float(GameClock.DAYS_PER_SEASON))
	cold *= 1.0 - smoothstep(3.75, 3.95, Seasons.year_t(day, 12.0) / float(GameClock.DAYS_PER_SEASON))
	if cold <= 0.0: return 0.0
	for h in [2.0, 4.0, 6.0]:
		if precip_at(seed, day, h) > 0.05: return 0.0
	if precip_at(seed, day - 1, 22.0) > 0.05: return 0.0
	return cold * smoothstep(1.0, 5.0, hour) * (1.0 - smoothstep(8.0, 10.5, hour))

## Cuánta nieve hay en el suelo (0 … 1): se junta mientras nieva (SNOW_BUILD_H horas de
## nevada fuerte la cubren entera) y se derrite cuando el invierno se va (MELT_H horas) o
## cuando llueve encima. Atmosphere la sigue cuadro a cuadro con `snow_step`; esta, que
## repasa el invierno entero, es para cuando el reloj salta (cargar una partida, las sondas).
const SNOW_BUILD_H: float = 4.0
const MELT_H: float = 7.0
const RAIN_MELT: float = 2.5   ## la lluvia derrite así de más rápido
const STEP_H: float = 0.25

static func snow_at(seed: int, day: int, hour: float) -> float:
	# Desde el primer día del invierno de este año (o del anterior, si estamos en el deshielo)
	var D := GameClock.DAYS_PER_SEASON
	var year0 := (maxi(day, 1) - 1) / (D * 4) * (D * 4)   # día 0 del año (base 0)
	var start := year0 + 3 * D + 1                         # primer día del invierno (base 1)
	if day < start: start -= D * 4
	if start < 1: return 0.0
	if day - start > D + 2: return 0.0                     # el deshielo ya pasó
	var snow := 0.0
	var t := 0.0
	var total := float(day - start) * 24.0 + hour
	while t < total:
		var d := start + int(t / 24.0)
		var h := fmod(t, 24.0)
		snow = snow_step(snow, precip_at(seed, d, h), Seasons.snows(d, h), STEP_H)
		t += STEP_H
	return snow

## Un paso de la nieve del suelo: `dh` horas de juego con `precip` cayendo (nieve si `snows`).
static func snow_step(snow: float, precip: float, snows: bool, dh: float) -> float:
	if snows:
		return minf(snow + precip * dh / SNOW_BUILD_H, 1.0)
	return maxf(snow - dh / MELT_H * (1.0 + RAIN_MELT * precip), 0.0)
