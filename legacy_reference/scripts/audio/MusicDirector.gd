class_name MusicDirector
extends RefCounted
## Qué música suena y cuándo (lógica pura: MusicManager la ejecuta, GUT la prueba).
##
## La música de un juego de gestión cansa si no para: acá suena una pieza, después
## hay un silencio largo (solo el ambiente) y recién entonces la siguiente.
##   - En calma: rotan la pieza de la estación, el tema de Salmar y la de la
##     estación vecina (ver next_calm_track).
##   - Si aparece una amenaza (velas negras avisadas, barcos enemigos, la alarma de
##     la aldea) la pieza que suena se apaga en 2,5 s y entra el bucle de tensión.
##   - La tensión se va recién cuando la amenaza lleva THREAT_RELEASE segundos
##     terminada (si no, cada bandido que aparece y desaparece la cortaba); se apaga
##     despacio y sigue un silencio corto antes de volver a la calma.
## tick() devuelve órdenes: {"cmd": "play", "track", "fade", "loop"} o {"cmd": "stop", "fade"}.

enum State { SILENCE, CALM, TENSION }

const SEASON_TRACKS: Array[String] = ["primavera", "verano", "otono", "invierno"]
## La segunda pieza de cada estación ("" = no hay: se usa la primera).
const SEASON_TRACKS_B: Array[String] = ["primavera_b", "verano_b", "otono_b", "invierno_b"]
const THEME := "tema"
const TENSION := "velas_negras"
const FIRST_SILENCE := 6.0
const SILENCE_MIN := 50.0
const SILENCE_MAX := 110.0
const AFTER_TENSION_SILENCE := 25.0
const THREAT_RELEASE := 12.0
const FADE_IN := 3.0
const FADE_TO_TENSION := 2.5
const FADE_OUT_TENSION := 6.0

var state: int = State.SILENCE
var current: String = ""
var silence_left: float = FIRST_SILENCE
var calm_count: int = 0
var _calm_for: float = 0.0
var _rng: RandomNumberGenerator

func _init(rng: RandomNumberGenerator = null) -> void:
	_rng = rng if rng else RandomNumberGenerator.new()

## Estación vecina (mismo clima): primavera ↔ verano, otoño ↔ invierno.
const NEIGHBOR: Array[int] = [1, 0, 3, 2]

## La pieza de calma que toca ahora. Rotación de cuatro: la primera de la estación, el
## tema, la segunda de la estación y la de la estación vecina. Nunca la misma dos veces seguidas.
func next_calm_track(season: int) -> String:
	var s := clampi(season, 0, 3)
	var b := SEASON_TRACKS_B[s] if SEASON_TRACKS_B[s] != "" else SEASON_TRACKS[s]
	var rot: Array[String] = [SEASON_TRACKS[s], THEME, b, SEASON_TRACKS[NEIGHBOR[s]]]
	var t := rot[calm_count % 4]
	calm_count += 1
	if t == current:
		t = rot[calm_count % 4]
		calm_count += 1
	return t

## delta en segundos reales. finished = la pieza de calma terminó de sonar.
func tick(delta: float, season: int, threat: bool, finished: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if threat:
		_calm_for = 0.0
		if state != State.TENSION:
			state = State.TENSION
			current = TENSION
			out.append({"cmd": "play", "track": TENSION, "fade": FADE_TO_TENSION, "loop": true})
		return out
	match state:
		State.TENSION:
			_calm_for += delta
			if _calm_for >= THREAT_RELEASE:
				state = State.SILENCE
				silence_left = AFTER_TENSION_SILENCE
				current = ""
				out.append({"cmd": "stop", "fade": FADE_OUT_TENSION})
		State.CALM:
			if finished:
				state = State.SILENCE
				silence_left = _rng.randf_range(SILENCE_MIN, SILENCE_MAX)
		State.SILENCE:
			silence_left -= delta
			if silence_left <= 0.0:
				var t := next_calm_track(season)
				current = t
				state = State.CALM
				out.append({"cmd": "play", "track": t, "fade": FADE_IN, "loop": false})
	return out
