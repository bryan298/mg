class_name WinterForecast
extends RefCounted
## ¿Alcanza la comida para pasar el invierno? (lógica pura, probada en GUT)
##
## En invierno no hay cultivos ni bayas: siete días comiendo de lo guardado. La
## simulación de partidas largas (tools/balance/simular_economia.py) mostró que el
## hambre llega casi siempre en la primavera siguiente, cuando la aldea creció justo
## antes del invierno y el jugador no lo vio venir. Este pronóstico lo avisa desde el
## primer día del otoño.
##
## Consumo por persona y día: el hambre baja ~45 puntos en invierno (0,13/s despierto,
## ×1,15 por el frío; villager_needs.cpp) y una comida repone ~35 en promedio (+25 en
## casa, la nutrición del alimento en el granero), así que ~1,3 comidas por día.

const MEALS_PER_DAY_WINTER: float = 1.3
const WINTER_DAYS: int = 7
const SEASON_DAYS: int = 7
const AUTUMN: int = 2
const WINTER: int = 3
## Por debajo de 3 días de comida por persona, la aldea no tiene hijos.
const BIRTH_MIN_FOOD_DAYS: float = 3.0
const MEALS_PER_DAY: float = 1.2

## Comidas que hacen falta desde hoy hasta el final del invierno (solo los días de
## invierno que quedan: el otoño todavía cosecha).
static func meals_needed(pop: int, season: int, day: int) -> int:
	var winter_days_left: int = WINTER_DAYS
	if season == WINTER:
		winter_days_left = SEASON_DAYS - ((day - 1) % SEASON_DAYS)
	return int(ceil(float(pop) * MEALS_PER_DAY_WINTER * float(winter_days_left)))

## Aviso para el jugador, o "" si no hace falta. Solo en otoño e invierno.
static func message(food: int, pop: int, season: int, day: int) -> String:
	if pop <= 0 or (season != AUTUMN and season != WINTER): return ""
	var need := meals_needed(pop, season, day)
	if food >= need: return ""
	var missing := need - food
	if season == AUTUMN:
		var days_to_winter: int = SEASON_DAYS - ((day - 1) % SEASON_DAYS)
		return "❄️ Para pasar el invierno faltan ~%d comidas (hay %d, %d personas comen ~%d). Quedan %d días de otoño: cosechá, cazá y ahumá carne." % [
			missing, food, pop, need, days_to_winter]
	return "❄️ La despensa no llega al final del invierno: faltan ~%d comidas (hay %d para %d personas)." % [missing, food, pop]

## Días de comida por persona con lo guardado.
static func food_days(food: int, pop: int) -> float:
	if pop <= 0: return 999.0
	return float(food) / float(pop) / MEALS_PER_DAY

## Leña que van a quemar las casas ocupadas en lo que queda del invierno
## (HeatingSystem: ~3 por casa y día de invierno; se cuenta una casa cada 4 personas).
static func firewood_needed(pop: int, season: int, day: int) -> int:
	var winter_days_left: int = WINTER_DAYS
	if season == WINTER:
		winter_days_left = SEASON_DAYS - ((day - 1) % SEASON_DAYS)
	var homes: int = int(ceil(float(pop) / 4.0))
	return homes * 3 * winter_days_left

## Aviso de leña, o "" si alcanza. Solo en otoño.
static func firewood_message(wood: int, pop: int, season: int, day: int) -> String:
	if pop <= 0 or season != AUTUMN: return ""
	var need := firewood_needed(pop, season, day)
	if wood >= need: return ""
	return "🪵 Para calentar las casas en invierno hacen falta ~%d de leña (hay %d)." % [need, wood]

## ¿Puede la aldea tener un hijo? No en hambruna.
static func births_allowed(food: int, pop: int) -> bool:
	return food_days(food, pop) >= BIRTH_MIN_FOOD_DAYS
