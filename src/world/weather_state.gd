class_name WeatherState
extends RefCounted
## El estado del clima de la partida: lo que cae, lo mojado, la nieve del suelo, la niebla,
## la helada, el vendaval, los rayos y el viento. Puro (sin nodos ni autoloads), con tests:
## lo avanza el nodo Weather cada cuadro con el día, la hora y los segundos reales, y lo
## leen Atmosphere (la luz), los efectos (WeatherFx) y el juego (Game.weather: si llueve,
## si hace frío, si hay vendaval). Los cambios los avisa por señales, que Weather pasa a
## Events.
##
## Qué toca hacer viene de WeatherPlanner (los frentes del día, la niebla, la helada) y de
## Seasons (si lo que cae es nieve), salvo que se fuerce un clima (F7, el panel de pruebas
## o las sondas). Lo que se ve llega de a poco: la lluvia en RAIN_FADE s, lo mojado en
## WET_IN s (y se seca en DRY_OUT), la nieve del suelo con las horas de juego.

signal lightning                          ## cae un rayo (en una tormenta eléctrica fuerte)
signal condition_changed(kind: String)    ## cambió lo que domina (ver `condition`)

const RAIN_FADE: float = 18.0    ## s reales que tarda en llegar o irse la lluvia
const WET_IN: float = 20.0       ## s en mojarse
const DRY_OUT: float = 90.0      ## s en secarse
const SLOW_FADE: float = 8.0     ## s de la niebla y la helada (siguen a la hora, no llegan de golpe)
const DROUGHT_FADE: float = 30.0 ## s: la sequía llega y se va despacio (la primera lluvia la corta en medio minuto)
const BOLT_MIN: float = 7.0      ## s entre relámpagos, con tormenta fuerte
const BOLT_MAX: float = 22.0
const WIND_BASE: float = 0.12
const WIND_DIR := Vector3(0.8, 0.0, 0.6)   ## del oeste-suroeste, como el frente de lluvia del GDD
const JUMP_H: float = 1.0        ## si el reloj salta más que esto (horas), se recalcula todo

## Los climas que se pueden forzar ("" = el automático de WeatherPlanner).
const FORCEABLE := ["", "despejado", "lluvia", "tormenta", "nevada", "vendaval", "niebla", "helada", "sequia"]

var seed: int = 0
var forced := ""          ## el clima forzado, o "" (automático)
var rain := 0.0           ## lluvia que cae (0 … 1)
var rain_target := 0.0
var wetness := 0.0        ## qué tan mojado está todo (sigue a la lluvia, más lento)
var snow := 0.0           ## nieve en el suelo (0 … 1)
var snowfall := 0.0       ## nieve que cae (0 … 1)
var mist := 0.0           ## niebla matinal (0 … 1)
var frost := 0.0          ## helada (0 … 1)
var gale := 0.0           ## vendaval (0 … 1)
var drought := 0.0        ## sequía (0 … 1): verano sin lluvia
var electric := false     ## lo que cae es de una tormenta eléctrica
var flash := 0.0          ## el destello del rayo de ahora (0 … 1)
var wind: Dictionary = {"strength": WIND_BASE, "dir": WIND_DIR}
var season_look: Dictionary = {}
var day := 1
var hour := 8.0

var _clock_h := -1.0
var _wind_t := 0.0
var _bolt_wait := 12.0
var _bolt_t := 99.0
var _rng := RandomNumberGenerator.new()
var _condition := ""

func _init(p_seed: int = 0) -> void:
	seed = p_seed
	_rng.seed = p_seed * 31 + 7

## Avanza `delta` segundos reales con el reloj en `p_day` / `p_hour`.
func step(p_day: int, p_hour: float, delta: float) -> void:
	day = p_day
	hour = p_hour
	var now := float(p_day) * 24.0 + p_hour
	var dh := now - _clock_h
	var jumped := _clock_h < 0.0 or dh < -0.01 or dh > JUMP_H
	_clock_h = now
	season_look = Seasons.look(p_day, p_hour)
	var t := targets(seed, p_day, p_hour, forced)
	rain_target = t.rain
	electric = t.electric
	if jumped:
		snow = WeatherPlanner.snow_at(seed, p_day, p_hour) if forced != "nevada" else snow
		snowfall = t.snowfall
		mist = t.mist
		frost = t.frost
		gale = t.gale
		drought = t.drought
	else:
		snowfall = move_toward(snowfall, t.snowfall, delta / RAIN_FADE)
		snow = WeatherPlanner.snow_step(snow, maxf(snowfall, rain), t.snows, maxf(dh, 0.0))
		mist = move_toward(mist, t.mist, delta / SLOW_FADE)
		frost = move_toward(frost, t.frost, delta / SLOW_FADE)
		gale = move_toward(gale, t.gale, delta / RAIN_FADE)
		drought = move_toward(drought, t.drought, delta / DROUGHT_FADE)
	rain = move_toward(rain, rain_target, delta / RAIN_FADE)
	wetness = move_toward(wetness, rain, delta / (WET_IN if rain > wetness else DRY_OUT))
	# Los rayos: solo con tormenta eléctrica fuerte (y no nevando)
	_bolt_t += delta
	if rain > 0.7 and snowfall < 0.05 and electric:
		_bolt_wait -= delta
		if _bolt_wait <= 0.0:
			_bolt_wait = _rng.randf_range(BOLT_MIN, BOLT_MAX)
			_bolt_t = 0.0
			lightning.emit()
	flash = lightning_flash(_bolt_t) * smoothstep(0.7, 1.0, rain)
	# El viento: ráfagas que suben y bajan; con tormenta sopla fuerte y con vendaval más
	_wind_t += delta
	wind = wind_at(_wind_t)
	wind.strength = minf(float(wind.strength) * (1.0 + 1.6 * rain + 1.8 * gale) + 0.12 * gale, 0.75)
	_check_condition()

func _check_condition() -> void:
	var c := condition()
	if c != _condition:
		_condition = c
		condition_changed.emit(c)

## Fuerza un clima (uno de FORCEABLE; "" vuelve al automático). Llega de a poco, como el
## de verdad; `settle` lo pone ya.
func force(kind: String) -> void:
	assert(kind in FORCEABLE, "clima desconocido: " + kind)
	forced = kind

## Todo en su valor de destino ya, con lo mojado al día (para las sondas y el panel).
func settle() -> void:
	_clock_h = -1.0
	step(day, hour, 0.0)
	rain = rain_target
	wetness = rain
	flash = 0.0
	_check_condition()

## F7: sin clima forzado trae una tormenta (o la corta si ya está cayendo algo); con uno
## forzado, vuelve al automático.
func toggle_storm() -> void:
	if forced != "":
		force("")
	else:
		force("despejado" if precipitation() > 0.5 else "tormenta")

## Lo que cae ahora, lluvia o nieve (0 … 1).
func precipitation() -> float:
	return maxf(rain, snowfall)

## Lo que domina ahora, para el juego y los avisos: "tormenta", "nevada", "lluvia",
## "vendaval", "niebla", "helada", "sequia" o "despejado".
func condition() -> String:
	if snowfall > 0.3: return "nevada"
	if rain > 0.3: return "tormenta" if electric else "lluvia"
	if gale > 0.4: return "vendaval"
	if mist > 0.4: return "niebla"
	if frost > 0.4: return "helada"
	if drought > 0.5: return "sequia"
	return "despejado"

## Hacia dónde va el clima a esa hora (puro): {rain, snowfall, snows, electric, mist,
## frost, gale, drought}. Con `forced` vacío sale de WeatherPlanner; si no, del clima forzado.
static func targets(p_seed: int, p_day: int, p_hour: float, p_forced: String = "") -> Dictionary:
	var snows := Seasons.snows(p_day, p_hour)
	var precip := 0.0
	var out := {"electric": false, "mist": 0.0, "frost": 0.0, "gale": 0.0, "drought": 0.0}
	match p_forced:
		"":
			var w := WeatherPlanner.weather_at(p_seed, p_day, p_hour)
			precip = w.precip
			out.electric = w.electric
			out.gale = w.gale
			out.mist = WeatherPlanner.mist_at(p_seed, p_day, p_hour)
			out.frost = WeatherPlanner.frost_at(p_seed, p_day, p_hour)
			out.drought = WeatherPlanner.drought_at(p_seed, p_day, p_hour)
		"lluvia":
			precip = 1.0
			snows = false
		"tormenta":
			precip = 1.0
			out.electric = true
		"nevada":
			precip = 1.0
			snows = true
		"vendaval":
			out.gale = 1.0
		"niebla":
			out.mist = 1.0
		"helada":
			out.frost = 1.0
		"sequia":
			out.drought = 1.0
	out["snows"] = snows
	out["rain"] = 0.0 if snows else precip
	out["snowfall"] = precip if snows else 0.0
	return out

## El viento a los `t` segundos (puro): una brisa de base (WIND_BASE) con ráfagas que suben
## y bajan en tandas de medio minuto a un par de minutos, y la dirección que gira hasta
## ±25° alrededor del viento dominante.
static func wind_at(t: float) -> Dictionary:
	var g := 0.5 + 0.5 * sin(t * 0.21) * sin(t * 0.077 + 1.3)          # tandas de ráfagas
	g += 0.25 * sin(t * 0.93 + 0.4) * (0.5 + 0.5 * sin(t * 0.13))      # golpes cortos
	var strength := clampf(WIND_BASE + 0.16 * g, 0.04, 0.34)
	var turn := deg_to_rad(25.0) * sin(t * 0.017) * cos(t * 0.0061)
	var d := WIND_DIR.normalized().rotated(Vector3.UP, turn)
	return {"strength": strength, "dir": d}

## El destello de un relámpago a los `t` segundos de caer (0 … 1; puro): un golpe fuerte,
## un apagón corto y un segundo parpadeo más débil; dura menos de medio segundo.
static func lightning_flash(t: float) -> float:
	if t < 0.0 or t > 0.5: return 0.0
	var first := exp(-t * 28.0)
	var second := 0.6 * exp(-absf(t - 0.2) * 40.0)
	return clampf(maxf(first, second), 0.0, 1.0)

# ── Guardar y cargar (SaveFlow, sección "clima") ────────────────────────────
## Se guarda lo que llega de a poco (lo mojado, la nieve del suelo, la niebla…) y lo que
## sigue andando (las ráfagas, la espera del próximo rayo y el azar de los rayos). Lo demás
## (hacia dónde va, la estación, el viento de ahora) sale de nuevo de la semilla y la hora.

func save_state() -> Dictionary:
	return {"forzado": forced, "lluvia": rain, "mojado": wetness, "nieve": snow, "nevada": snowfall,
		"niebla": mist, "helada": frost, "vendaval": gale, "sequia": drought,
		"reloj_h": _clock_h, "viento_t": _wind_t, "rayo_espera": _bolt_wait, "azar": SaveGame.big(_rng.state)}

## Pone el clima como se guardó. `reloj_h` es la hora de juego del guardado (día × 24 +
## hora): con ella el paso siguiente NO cuenta como un salto del reloj, que recalcularía la
## nieve del suelo desde cero (el error del juego viejo: lo cargado, pisado al arrancar).
func load_state(d: Dictionary) -> void:
	var k := SaveGame.text(d, "forzado")
	forced = k if k in FORCEABLE else ""
	rain = clampf(SaveGame.num(d, "lluvia"), 0.0, 1.0)
	wetness = clampf(SaveGame.num(d, "mojado"), 0.0, 1.0)
	snow = clampf(SaveGame.num(d, "nieve"), 0.0, 1.0)
	snowfall = clampf(SaveGame.num(d, "nevada"), 0.0, 1.0)
	mist = clampf(SaveGame.num(d, "niebla"), 0.0, 1.0)
	frost = clampf(SaveGame.num(d, "helada"), 0.0, 1.0)
	gale = clampf(SaveGame.num(d, "vendaval"), 0.0, 1.0)
	drought = clampf(SaveGame.num(d, "sequia"), 0.0, 1.0)
	_wind_t = maxf(SaveGame.num(d, "viento_t"), 0.0)
	_bolt_wait = clampf(SaveGame.num(d, "rayo_espera", 12.0), 0.0, BOLT_MAX)
	_bolt_t = 99.0
	var st := SaveGame.text(d, "azar")
	if st.is_valid_int(): _rng.state = st.to_int()
	var ch := SaveGame.num(d, "reloj_h", -1.0)
	if ch >= 0.0:
		_clock_h = ch
		step(int(floor(ch / 24.0)), fposmod(ch, 24.0), 0.0)   # lo que se deriva, sin mover nada

## Para las sondas: un rayo ya, sin esperar el temporizador.
func strike_now() -> void:
	_bolt_t = 0.01
	flash = lightning_flash(_bolt_t)
	lightning.emit()
