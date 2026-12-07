extends RefCounted
## El reloj de las sondas (docs/ALDEANOS.md 5.26: pasar las sondas a tiempo de juego).
##
## Sin paso fijo devuelve los milisegundos REALES de siempre (`Time.get_ticks_msec()`), así una sonda
## convertida corre igual que antes. Con paso fijo (`Godot --fixed-fps 30 … -- paso=fijo`, SimStep.FIXED)
## cuenta CUADROS: cada uno vale 1000/fps milisegundos, que es exactamente el tiempo de juego que avanza
## (delta = 1/fps × la velocidad). Una espera de 900 ms deja correr el mismo tiempo de juego que con
## reloj, pero sin esperarlo: la sonda va tan rápido como dibuje la máquina.
## Uso en la sonda (sin tipos del juego: regla 8):
##   const Reloj = preload("res://tools/sondas/reloj_sonda.gd")
##   ...y `Reloj.ms()` en vez de `Time.get_ticks_msec()` (esperas, topes de tiempo y TIMEOUT).
## Correr así: tools/sondas/sondas_fijo.sh <sonda> …

static var FIJO: bool = "paso=fijo" in OS.get_cmdline_user_args()
## Los cuadros por segundo del paso fijo. Godot se queda con `--fixed-fps` y el juego no lo ve (sim_step.gd):
## por eso es 30, como lo lanzan los scripts, salvo `fps=NN` después del `--` si se corre a otro.
static var FPS: int = _fps()

static func _fps() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fps=") and int(a.substr(4)) > 0: return int(a.substr(4))
	return 30

## Milisegundos desde que arrancó: reales, o de juego (cuadros × 1000/fps) con paso fijo.
static func ms() -> int:
	if not FIJO: return Time.get_ticks_msec()
	return int(Engine.get_process_frames() * 1000 / FPS)
