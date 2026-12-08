class_name GameClock
extends Node
## El tiempo del juego (autoload "Clock").
##
## Un día tiene 24 horas de juego, todas de SECONDS_PER_DAY_HOUR segundos de juego. La noche se VE pasar más
## rápido (SECONDS_PER_NIGHT_HOUR segundos reales por hora a ×1) porque de noche todo el mundo corre NIGHT_PACE
## veces más rápido (Engine.time_scale): por hora de juego se camina, se trabaja y se gasta lo mismo de día y de
## noche (decisión del usuario, 7-dic: la noche es solo visual, como en Manor Lords; antes de noche se caminaba
## menos de la mitad por hora y el hambre bajaba igual: el que trabajaba lejos perdía la noche y el día siguiente).
## Cada estación dura DAYS_PER_SEASON días; el año, cuatro.
## La velocidad (pausa, ×1, ×2, ×3, ×5) se aplica con Engine.time_scale, así física,
## animaciones y temporizadores van todos al mismo paso. La cámara y la interfaz usan
## tiempo real (ver RtsCamera).
## Las cuentas (estación, año, hora del sol) son funciones puras con tests.

signal hour_changed(hour: int)
signal day_changed(day: int)
signal season_changed(season: int)
signal speed_changed(speed: float)

const DAYS_PER_SEASON: int = 7
const DAWN: float = 6.0
const DUSK: float = 20.0
const SECONDS_PER_DAY_HOUR: float = 20.0
const SECONDS_PER_NIGHT_HOUR: float = 9.0   ## segundos REALES a ×1 que se ve pasar una hora de noche
const NIGHT_PACE: float = SECONDS_PER_DAY_HOUR / SECONDS_PER_NIGHT_HOUR   ## de noche el mundo corre así de rápido
const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 3.0, 5.0]
const SEASON_NAMES: Array[String] = ["Primavera", "Verano", "Otoño", "Invierno"]

var day: int = 1
var hour: float = 8.0
var speed: float = 1.0
var running: bool = true   ## false en el menú o en una cinemática: el tiempo no corre

func _process(delta: float) -> void:
	if not running or speed <= 0.0: return
	var prev_hour := int(hour)
	hour += delta / SECONDS_PER_DAY_HOUR   # `delta` ya viene acelerado de noche (_apply_pace)
	if hour >= 24.0:
		hour -= 24.0
		var prev_season := season()
		day += 1
		day_changed.emit(day)
		if season() != prev_season: season_changed.emit(season())
	if int(hour) != prev_hour:
		hour_changed.emit(int(hour))
	_apply_pace()

## La velocidad del motor: la del jugador, y de noche NIGHT_PACE veces más (la noche pasa rápido a la vista).
func _apply_pace() -> void:
	var want := speed * (NIGHT_PACE if is_night_hour(hour) else 1.0) if speed > 0.0 else 0.0
	if not is_equal_approx(Engine.time_scale, want): Engine.time_scale = want

func set_speed(s: float) -> void:
	speed = maxf(s, 0.0)
	_apply_pace()
	speed_changed.emit(speed)

func reset(start_day: int = 1, start_hour: float = 8.0) -> void:
	day = start_day
	hour = start_hour
	set_speed(1.0)

# ── Guardar y cargar (SaveFlow, sección "reloj") ────────────────────────────

func save_state() -> Dictionary:
	return {"dia": day, "hora": hour, "velocidad": speed}

## Pone el reloj como se guardó. Sin emitir day_changed: no es un día nuevo.
func load_state(d: Dictionary) -> void:
	day = maxi(SaveGame.whole(d, "dia", 1), 1)
	hour = clampf(SaveGame.num(d, "hora", 8.0), 0.0, 23.999)
	var s := SaveGame.num(d, "velocidad", 1.0)
	set_speed(s if s in SPEEDS else 1.0)
	running = true

func season() -> int: return season_of(day)
func year() -> int: return year_of(day)
func is_night() -> bool: return is_night_hour(hour)

# ── Cuentas puras ───────────────────────────────────────────────────────────

static func season_of(d: int) -> int:
	return int(floor(float(maxi(d, 1) - 1) / DAYS_PER_SEASON)) % 4

static func year_of(d: int) -> int:
	return int(floor(float(maxi(d, 1) - 1) / (DAYS_PER_SEASON * 4))) + 1

static func is_night_hour(h: float) -> bool:
	return h < DAWN or h >= DUSK

## Cuántas horas de juego pasan en `secs` segundos de juego (puro): todas las horas duran SECONDS_PER_DAY_HOUR
## (la noche es solo visual, 7-dic; a la vista pasa NIGHT_PACE veces más rápido).
static func hours_for(secs: float) -> float:
	return maxf(secs, 0.0) / SECONDS_PER_DAY_HOUR

## Cuánto dura un día entero en segundos reales a ×1.
static func day_seconds() -> float:
	var day_h: float = DUSK - DAWN
	return day_h * SECONDS_PER_DAY_HOUR + (24.0 - day_h) * SECONDS_PER_NIGHT_HOUR

## Altura del sol (−1 medianoche … 1 mediodía) y su rumbo (radianes) para una hora.
## Sale al este a las 6 y se pone al oeste a las 20.
static func sun_elevation(h: float) -> float:
	var t := (h - DAWN) / (DUSK - DAWN)          # 0 amanecer … 1 atardecer
	if t >= 0.0 and t <= 1.0:
		return sin(t * PI)
	var night_len := 24.0 - (DUSK - DAWN)
	var tn := fposmod(h - DUSK, 24.0) / night_len  # 0 anochecer … 1 madrugada
	return -sin(tn * PI)

static func sun_azimuth(h: float) -> float:
	return fposmod(h - 12.0, 24.0) / 24.0 * TAU
