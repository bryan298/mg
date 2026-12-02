class_name JobFill
extends RefCounted
## Los desocupados se suman solos a los oficios con lugar (lógica pura, con tests).
##
## Cada edificio arranca con un trabajador y el jugador sube el cupo a mano. En la
## partida emulada del 2-dic quedaron 10 de 12 sin hacer nada mientras la aldea se
## moría de hambre. Ahora, si hay más de `RESERVE` adultos desocupados, se abre un
## lugar más en los oficios que lo admiten (primero los de comida). Quedan siempre
## `RESERVE` libres para construir y acarrear, y no se toca el cupo que fijó el jugador.

const RESERVE: int = 2
const PRIORITY: Array[String] = ["farm", "forager", "fisher_hut", "hunter_hut", "lumberjack", "miner_hut"]

## candidates: [{type, cap, max, by_player}] → índices a los que se les abre un lugar
## (uno por edificio en cada pasada), en orden de prioridad.
static func plan(candidates: Array, idle_adults: int, reserve: int = RESERVE) -> Array[int]:
	var free: int = idle_adults - reserve
	var order: Array = []
	for i in candidates.size():
		var c: Dictionary = candidates[i]
		if bool(c.get("by_player", false)): continue
		if int(c.cap) >= int(c.max): continue
		var p: int = PRIORITY.find(c.type)
		order.append([p if p >= 0 else PRIORITY.size(), i])
	order.sort()
	var out: Array[int] = []
	for o in order:
		if free <= 0: break
		out.append(int(o[1]))
		free -= 1
	return out
