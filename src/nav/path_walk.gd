class_name PathWalk
extends RefCounted
## Caminar un camino gastando distancia (puro, con tests). Lo usa quien camine por la isla
## (el agente de prueba, los aldeanos, los animales): avanza `distancia = velocidad × tiempo`
## a lo largo de los puntos, pasando las esquinas sin cortarlas ni pasarse.
##
## El resultado no depende de cómo se reparte el tiempo: caminar 10 s de una vez o en 600
## cuadros termina en el mismo lugar. Esa es la regla del tiempo para el movimiento (ver
## docs/ARQUITECTURA.md, "El tiempo"): da igual ×1 o ×5, 30 o 120 FPS.
## La altura de los puntos es la de la malla de navegación; quien dibuja pone la del terreno.
##
## La posición se calcula cada vez desde la esquina del tramo y los metros andados en él (un
## float de 64 bits), no sumándole un pedacito por cuadro: los Vector3 son de 32 bits y a
## 600 m del origen cada suma redondea. Sumando, 2.400 cuadros a ×1 terminaban 3 cm lejos de
## 460 cuadros a ×5; así, no.

var points := PackedVector3Array()
var factors := PackedFloat32Array()   ## lo que rinde cada pedazo (el que termina en el punto i): sobre un camino, más (13b); vacío, todo 1
var index: int = 1               ## el próximo punto a alcanzar
var position := Vector3.ZERO
var walked: float = 0.0          ## metros caminados
var _along: float = 0.0          ## metros andados en el tramo de ahora

func _init(p_points: PackedVector3Array = PackedVector3Array(), p_factors: PackedFloat32Array = PackedFloat32Array()) -> void:
	points = p_points
	factors = p_factors if p_factors.size() == p_points.size() else PackedFloat32Array()
	position = points[0] if points.size() > 0 else Vector3.ZERO

## Lo que rinde el pedazo que termina en el punto `i` (1 sin factores).
func factor(i: int) -> float:
	return maxf(factors[i], 0.01) if i < factors.size() else 1.0

## Camina `t` segundos a `speed` m/s, cada pedazo con su factor (13b: sobre un camino, más rápido).
## Devuelve el tiempo que sobra si llegó al final (0 si no llegó). Como `advance`, no depende de cómo
## se reparte el tiempo: 10 s de una vez o en 600 cuadros terminan en el mismo lugar.
func advance_time(t: float, speed: float) -> float:
	if speed <= 0.0: return 0.0
	while t > 0.0 and index < points.size():
		var a := points[index - 1]
		var b := points[index]
		var seg := a.distance_to(b)
		var v := speed * factor(index)
		var rest := seg - _along
		var need := rest / v
		if need <= t:
			position = b
			t -= need
			walked += rest
			index += 1
			_along = 0.0
		else:
			var d := v * t
			_along += d
			walked += d
			t = 0.0
			position = a.lerp(b, _along / seg)
	return t if done() else 0.0

func done() -> bool:
	return index >= points.size()

## Avanza `dist` metros. Devuelve lo que sobra si llegó al final (0 si no llegó).
func advance(dist: float) -> float:
	while dist > 0.0 and index < points.size():
		var a := points[index - 1]
		var b := points[index]
		var seg := a.distance_to(b)
		var rest := seg - _along
		if rest <= dist:
			position = b
			dist -= rest
			walked += rest
			index += 1
			_along = 0.0
		else:
			_along += dist
			walked += dist
			dist = 0.0
			position = a.lerp(b, _along / seg)
	return dist if done() else 0.0

## Hacia dónde mira (horizontal); hacia el último tramo si ya llegó.
func heading() -> Vector3:
	if points.size() < 2: return Vector3.FORWARD
	var a := points[mini(index, points.size() - 1) - 1]
	var b := points[mini(index, points.size() - 1)]
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return d.normalized() if d.length() > 0.001 else Vector3.FORWARD

## Lo que falta caminar.
func remaining() -> float:
	if done(): return 0.0
	var r := points[index - 1].distance_to(points[index]) - _along
	for i in range(index, points.size() - 1): r += points[i].distance_to(points[i + 1])
	return r
