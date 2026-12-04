class_name RealTime
extends RefCounted
## El tiempo de verdad entre dos llamadas, aunque el juego esté en pausa o acelerado. La interfaz
## se refresca con esto y no con el `delta` del cuadro, que va escalado por la velocidad del juego:
## en pausa vale 0 y los paneles quedaban congelados (el panel de la casa no pedía los retratos y
## los mostraba vacíos; lo encontró la sonda de la despensa, paso 10b).

var _last_ms := -1

## Los segundos de verdad desde la última vez (0 la primera).
func step() -> float:
	var now := Time.get_ticks_msec()
	var dt := 0.0 if _last_ms < 0 else float(now - _last_ms) / 1000.0
	_last_ms = now
	return dt
