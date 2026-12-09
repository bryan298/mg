class_name SimStep
extends RefCounted
## El tiempo de la simulación (puro, con tests). Ver docs/ARQUITECTURA.md, "El tiempo".
##
## Hay un solo tiempo de juego: el `delta` de `_process`, que ya viene multiplicado por la
## velocidad (Engine.time_scale). Lo que simula avanza con él y nunca pierde ni duplica
## tiempo, aunque se actualice cada tantos cuadros (lo lejano) o el cuadro sea largo (×5,
## un tirón). Dos herramientas:
##   - `split`: parte un cuadro largo en pasos de hasta MAX_STEP segundos de juego, para que
##     una decisión (llegar, doblar una esquina, comer) no se saltee;
##   - `Lod`: lo lejano piensa cada `every` cuadros, pero con TODO el tiempo juntado desde la
##     última vez. (En el juego viejo lo lejano avanzaba un cuadro de cada 8 con el delta de
##     un cuadro: caminaba a 1/8 de la velocidad y se le acababan los tiempos antes de llegar.)

const MAX_STEP: float = 0.25   ## segundos de juego por paso, como mucho

## El paso fijo (`Godot --fixed-fps 30 … -- paso=fijo`, las emulaciones sin ventana): cada cuadro avanza exactamente lo
## mismo y no espera al reloj, así la partida corre tan rápido como dé la máquina y, con la misma semilla,
## sale igual. Para eso nada de la simulación puede depender del reloj real ni de un hilo: con FIXED, la
## fila de caminos atiende por cantidad y no por microsegundos (PathQueue); la malla de navegación se hornea
## y se rehace en el mismo cuadro, y ni el mapa ni cada región se ponen al día en hilos (NavBuilder); y las
## sondas no tienen tope de cuadros (GraphicsSettings). Al tocar algo de esto: las cuatro semillas DOS veces
## y comparar los registros (`tools/sondas/anio.sh`; docs/ALDEANOS.md 5.26).
## (Godot se queda con `--fixed-fps` y el juego no lo ve: por eso se avisa además con `paso=fijo`, después del `--`.)
static var FIXED: bool = "paso=fijo" in OS.get_cmdline_user_args()

## Los pasos en que se parte `delta` (todos iguales, ninguno mayor que `max_step`; suman
## exactamente `delta`). Sin tiempo, ninguno.
static func split(delta: float, max_step: float = MAX_STEP) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if delta <= 0.0: return out
	var n := maxi(1, int(ceil(delta / max_step - 0.000001)))
	var s := delta / n
	for i in n - 1: out.append(s)
	out.append(delta - s * (n - 1))
	return out

## ¿A esta entidad le toca pensar en este cuadro? Las entidades se reparten por `slot`, así
## no piensan todas en el mismo cuadro.
static func due(frame: int, slot: int, every: int) -> bool:
	return every <= 1 or posmod(frame + slot, every) == 0

## El tiempo juntado de una entidad que piensa cada tantos cuadros.
class Lod extends RefCounted:
	var acc: float = 0.0    ## tiempo de juego que todavía no gastó
	var walked: float = 0.0   ## lo que ya caminó (PeopleSim._walk_only): el plan no lo vuelve a gastar, las necesidades sí (revisión de Gemini, 8-dic)
	var slot: int = 0
	func _init(p_slot: int = 0) -> void:
		slot = p_slot
	## Suma el cuadro y, si le toca, devuelve todo lo juntado (y lo vacía); si no, 0.
	func take(delta: float, frame: int, every: int) -> float:
		acc += delta
		if not SimStep.due(frame, slot, every): return 0.0
		var dt := acc
		acc = 0.0
		return dt
