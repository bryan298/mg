class_name BarrowLook
extends RefCounted
## La carretilla dibujada (paso 10·2): el modelo de tools/blender/salmar_carretilla.py con su carga
## prendida, la rueda que gira y cómo se pone: empujada (las manijas arriba, la rueda en el suelo)
## o estacionada (apoyada contra la pared, las manijas para arriba). La usan PeopleView (la que se
## empuja) y BarrowsView (las estacionadas).

const MODEL := "res://assets/props/carretilla.glb"
const WHEEL_R: float = 0.22       ## el radio de la rueda: el origen del modelo está en el eje
const PUSH_PITCH: float = 0.30    ## empujada: las manijas arriba (rad, sobre el eje; positivo levanta las manijas, que van a −Z)
const PUSH_AHEAD: float = 1.5     ## a cuánto adelante de los pies va el eje de la rueda (el puño queda 1,07 m detrás del eje: así cae en las manos, ~0,45 m adelante; con 1,05 quedaba en la cadera, el revisor)
const PARK_PITCH: float = 1.15    ## estacionada: casi parada, apoyada en la pared

## Qué carga se ve para lo que lleva (puro): madera → troncos, piedra → piedras, leña → leña, comida → sacos.
static func load_of(kind: String) -> String:
	if kind == "": return ""
	if kind == "madera": return "Carga_madera"
	if kind == "piedra": return "Carga_piedra"
	if kind == "leña" or kind == "lena": return "Carga_lena"
	return "Carga_sacos"

static func make(parent: Node) -> Node3D:
	var n: Node3D = (load(MODEL) as PackedScene).instantiate() if ResourceLoader.exists(MODEL) else Node3D.new()
	parent.add_child(n)
	show_load(n, "")
	return n

## Prende la carga de `kind` y apaga las otras.
static func show_load(n: Node3D, kind: String) -> void:
	var want := load_of(kind)
	for c in n.find_children("Carga_*", "", true, false):
		(c as Node3D).visible = String(c.name) == want

## La rueda gira `angle` (rad) sobre el eje.
static func spin(n: Node3D, angle: float) -> void:
	var w := n.find_child("Rueda", true, false) as Node3D
	if w: w.rotation.x = angle

## Empujada por alguien parado en `feet` que mira a `forward` (horizontal): el eje adelante, a la
## altura de la rueda sobre el suelo (`ground_y`), y las manijas arriba.
static func pushed(feet: Vector3, forward: Vector3, ground_y: float, ahead: float = PUSH_AHEAD) -> Transform3D:
	var f := Vector3(forward.x, 0.0, forward.z)
	f = f.normalized() if f.length() > 0.001 else Vector3.FORWARD
	var yaw := atan2(f.x, f.z)
	var axle := feet + f * ahead
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PUSH_PITCH), Vector3(axle.x, ground_y + WHEEL_R, axle.z))

## Estacionada en `slot` (el lugar del edificio, Barrows.slot_of): la rueda afuera, las manijas
## para arriba contra la pared del edificio (que queda a −x del lugar).
static func parked(slot: Transform3D, ground_y: float) -> Transform3D:
	var b := slot.basis * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PARK_PITCH)
	return Transform3D(b, Vector3(slot.origin.x, ground_y + WHEEL_R, slot.origin.z))

## Quieta adelante de quien carga o descarga: apoyada en sus patas (sin inclinar), las manijas hacia él.
static func resting(feet: Vector3, forward: Vector3, ground_y: float) -> Transform3D:
	var f := Vector3(forward.x, 0.0, forward.z)
	f = f.normalized() if f.length() > 0.001 else Vector3.FORWARD
	var axle := feet + f * (PUSH_AHEAD + 0.15)
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), Vector3(axle.x, ground_y + WHEEL_R, axle.z))
