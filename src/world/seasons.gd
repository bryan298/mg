class_name Seasons
extends RefCounted
## Cómo se ve cada momento del año (puro, con tests). Las estaciones no saltan de un día
## para otro: cada rasgo sube y baja con rampas de días (pedido del usuario, 2-dic). El año
## dura 4 × Clock.DAYS_PER_SEASON días (primavera, verano, otoño, invierno).
##   bloom   algunos árboles en flor rosada (mediados de primavera; el almendro del GDD)
##   fresh   pasto verde fresco (primavera, #7FBF6A del GDD)
##   dry     el pasto se seca hacia el trigo (#C9B458) a fin de verano y en otoño
##   autumn  robles y abedules dorados, naranjas y rojizos (#C8662E)
##   winter  pasto dormido y copas apagadas; el lago se congela en lo hondo del invierno.
##           Se deshiela el último día: el día 1 de primavera ya es verde.
## La nieve del suelo NO sale de acá: se junta mientras nieva y se derrite al terminar el
## invierno (Atmosphere).

static func year_days() -> float:
	return float(GameClock.DAYS_PER_SEASON * 4)

## Momento del año en días (0 = el amanecer del día 1 … year_days()).
static func year_t(day: int, hour: float) -> float:
	return fposmod(float(maxi(day, 1) - 1) + hour / 24.0, year_days())

static func look(day: int, hour: float) -> Dictionary:
	var t := year_t(day, hour)
	var S := float(GameClock.DAYS_PER_SEASON)   # 7: primavera 0–7, verano 7–14, otoño 14–21, invierno 21–28
	return {
		"bloom": smoothstep(0.8, 1.8, t) * (1.0 - smoothstep(S * 0.65, S * 0.9, t)),
		"fresh": smoothstep(0.0, 1.0, t) * (1.0 - smoothstep(S * 0.85, S * 1.3, t)),
		"dry": smoothstep(S * 1.45, S * 1.95, t) * (1.0 - smoothstep(S * 2.9, S * 3.15, t)),
		"autumn": smoothstep(S * 2.05, S * 2.4, t) * (1.0 - smoothstep(S * 3.0, S * 3.2, t)),
		"winter": smoothstep(S * 2.95, S * 3.15, t) * (1.0 - smoothstep(S * 3.8, S * 3.98, t)),
	}

## ¿Lo que cae del cielo es nieve? (en invierno)
static func snows(day: int, hour: float) -> bool:
	return float(look(day, hour).winter) > 0.5
