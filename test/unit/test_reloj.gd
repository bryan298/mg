extends GutTest
## El reloj del juego (GameClock): estaciones, años, noche y el sol.

func test_estaciones_de_siete_dias() -> void:
	assert_eq(GameClock.season_of(1), 0, "el día 1 es primavera")
	assert_eq(GameClock.season_of(7), 0)
	assert_eq(GameClock.season_of(8), 1, "el 8 empieza el verano")
	assert_eq(GameClock.season_of(22), 3, "el 22 es invierno")
	assert_eq(GameClock.season_of(29), 0, "y vuelve la primavera")

func test_años() -> void:
	assert_eq(GameClock.year_of(1), 1)
	assert_eq(GameClock.year_of(28), 1)
	assert_eq(GameClock.year_of(29), 2)

func test_noche_y_largo_del_dia() -> void:
	assert_true(GameClock.is_night_hour(3.0))
	assert_false(GameClock.is_night_hour(12.0))
	assert_true(GameClock.is_night_hour(21.0))
	assert_almost_eq(GameClock.day_seconds(), 14.0 * 20.0 + 10.0 * 9.0, 0.001, "370 s reales por día a ×1")

func test_el_sol() -> void:
	assert_almost_eq(GameClock.sun_elevation(13.0), 1.0, 0.001, "arriba al mediodía del día de luz")
	assert_almost_eq(GameClock.sun_elevation(6.0), 0.0, 0.001, "en el horizonte al amanecer")
	assert_lt(GameClock.sun_elevation(1.0), 0.0, "de noche está abajo")
	assert_gt(GameClock.sun_elevation(9.0), 0.3)

## Segundos de juego a horas de juego (la noche es solo visual, 7-dic): todas las horas duran SECONDS_PER_DAY_HOUR
## segundos de juego; la noche se VE pasar más rápido porque el mundo corre NIGHT_PACE veces más rápido.
func test_horas_de_juego_desde_una_hora() -> void:
	assert_almost_eq(GameClock.hours_for(45.0), 2.25, 0.001, "45 s son 2 horas y cuarto, de día y de noche")
	assert_almost_eq(GameClock.hours_for(24.0 * GameClock.SECONDS_PER_DAY_HOUR), 24.0, 0.001, "un día entero")
	assert_eq(GameClock.hours_for(0.0), 0.0)
	assert_almost_eq(GameClock.NIGHT_PACE * GameClock.SECONDS_PER_NIGHT_HOUR, GameClock.SECONDS_PER_DAY_HOUR, 0.001, "de noche el mundo corre lo que hace falta")
	assert_almost_eq(GameClock.day_seconds(), 14.0 * 20.0 + 10.0 * 9.0, 0.001, "el día real a ×1 sigue en 6 min 10 s")
