class_name ArrivalBoatView
extends Node3D
## El bote de los que llegan por mar (paso 11.5·2; panel 4 de docs/referencias/fase11/vida_6_familias.jpg):
## sale de mar adentro, se mece y avanza hasta la playa; al tocar la arena avisa (`landed`) y queda
## ahí, varado. Los que ya están en la arena se ponen con `place`. El modelo sale de
## tools/blender/salmar_barcos.py ("bote").

const MODEL := "res://assets/boats/bote.glb"
const BOB_H: float = 0.06        ## cuánto se mece navegando
const BEACH_TILT: float = 0.08   ## varado, la proa un poco más alta

signal landed

var sea_y := 0.0
var _sailing: Node3D = null
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t := 0.0
var _dur := 1.0

func _boat() -> Node3D:
	var n: Node3D = (load(MODEL) as PackedScene).instantiate() if ResourceLoader.exists(MODEL) else Node3D.new()
	add_child(n)
	return n

## Uno varado en la arena (al cargar una partida, o el que acaba de llegar).
func place(pos: Vector3, yaw: float) -> Node3D:
	var b := _boat()
	b.position = pos
	b.rotation = Vector3(-BEACH_TILT, yaw, 0.0)
	return b

## Que navegue de `from` (mar adentro) a `to` (la orilla) en `seconds` de juego, con la proa adelante.
func sail(from: Vector3, to: Vector3, seconds: float) -> void:
	if _sailing: _sailing.queue_free()
	_sailing = _boat()
	_from = Vector3(from.x, sea_y, from.z)
	_to = Vector3(to.x, sea_y, to.z)
	_t = 0.0
	_dur = maxf(seconds, 0.1)
	_sailing.position = _from
	_sailing.rotation = Vector3(0.0, atan2(_to.x - _from.x, _to.z - _from.z), 0.0)   # la proa (+Z del modelo) hacia la orilla

func sailing() -> bool:
	return _sailing != null

func _process(delta: float) -> void:
	if _sailing == null: return
	_t += delta
	var k := clampf(_t / _dur, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 2.0)   # frena al llegar
	var p := _from.lerp(_to, e)
	p.y = sea_y + sin(_t * 2.2) * BOB_H * (1.0 - k)
	_sailing.position = p
	_sailing.rotation.z = sin(_t * 1.7) * 0.05 * (1.0 - k)
	if k >= 1.0:
		_sailing.queue_free()
		_sailing = null
		landed.emit()
