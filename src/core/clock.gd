class_name GameClock
extends Node
## El tiempo del juego (autoload "Clock").
##
## Un día tiene 24 horas de juego: las de luz duran SECONDS_PER_DAY_HOUR segundos
## reales a ×1 y las de noche SECONDS_PER_NIGHT_HOUR (la noche pasa más rápido, como
## en Farthest Frontier). Cada estación dura DAYS_PER_SEASON días; el año, cuatro.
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
const SECONDS_PER_NIGHT_HOUR: float = 9.0
const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 3.0, 5.0]
const SEASON_NAMES: Array[String] = ["Primavera", "Verano", "Otoño", "Invierno"]

var day: int = 1
var hour: float = 8.0
var speed: float = 1.0
var running: bool = true   ## false en el menú o en una cinemática: el tiempo no corre

func _process(delta: float) -> void:
	if not running or speed <= 0.0: return
	var prev_hour := int(hour)
	hour += delta / seconds_per_hour(hour)
	if hour >= 24.0:
		hour -= 24.0
		var prev_season := season()
		day += 1
		day_changed.emit(day)
		if season() != prev_season: season_changed.emit(season())
	if int(hour) != prev_hour:
		hour_changed.emit(int(hour))

func set_speed(s: float) -> void:
	speed = maxf(s, 0.0)
	Engine.time_scale = speed if speed > 0.0 else 0.0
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

static func seconds_per_hour(h: float) -> float:
	return SECONDS_PER_NIGHT_HOUR if is_night_hour(h) else SECONDS_PER_DAY_HOUR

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
