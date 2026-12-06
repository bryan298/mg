class_name PathQueue
extends RefCounted
## Los caminos que se piden al servidor de navegación, con presupuesto por cuadro (con
## tests). Acelerar el juego no multiplica la física (Godot hace 60 pasos por segundo real a
## cualquier velocidad): multiplica lo que PASA por segundo real. A ×5 la gente llega cinco
## veces más seguido y pide cinco veces más caminos; sin presupuesto, un cuadro con cuarenta
## llegadas se traba. Acá se atienden por cuadro los que entran en el presupuesto, en orden,
## y cada uno sabe cuántos cuadros esperó. El presupuesto es de TIEMPO (microsegundos por cuadro), no de cantidad:
## un camino largo en la malla de la isla cuesta ~1,8 ms, así que doce por cuadro eran 21 ms
## de tirón. Siempre se atiende al menos uno por cuadro, para que la fila avance.
##
## Un mismo pedido (`id`) que vuelve a pedir reemplaza al anterior: no se calcula un camino
## que ya nadie quiere.

var _pending: Array = []     ## [id, desde, hasta, cuadro en que se pidió, la consulta de ese pedido (o vacía: la de process)]
var served: int = 0
var max_wait: int = 0        ## la espera más larga atendida, en cuadros

func request(id: int, from: Vector3, to: Vector3, frame: int, own_query: Callable = Callable()) -> void:
	for i in _pending.size():
		if _pending[i][0] == id:
			_pending[i] = [id, from, to, _pending[i][3], own_query]   # conserva su lugar en la fila
			return
	_pending.append([id, from, to, frame, own_query])

func size() -> int:
	return _pending.size()

func cancel(id: int) -> void:
	_pending = _pending.filter(func(p): return p[0] != id)

## Atiende pedidos con `query.call(desde, hasta) -> PackedVector3Array` hasta gastar
## `budget_us` microsegundos (al menos uno) o `max_count` pedidos. Devuelve [[id, camino,
## cuadros que esperó], …], en el orden en que se pidieron.
func process(budget_us: int, query: Callable, frame: int, max_count: int = 64) -> Array:
	var out: Array = []
	var t0 := Time.get_ticks_usec()
	var n := 0
	while n < _pending.size() and n < max_count:
		if n > 0 and not SimStep.FIXED and Time.get_ticks_usec() - t0 >= budget_us: break   # con paso fijo, por cantidad: el reloj real no decide
		var p: Array = _pending[n]
		var wait: int = frame - int(p[3])
		max_wait = maxi(max_wait, wait)
		var q: Callable = p[4] if p.size() > 4 and (p[4] as Callable).is_valid() else query   # el pedido que trae su consulta (la gente que huye va derecho, 6-dic)
		out.append([p[0], q.call(p[1], p[2]), wait])
		n += 1
	_pending = _pending.slice(n)
	served += n
	return out
