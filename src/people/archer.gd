class_name Archer
extends SkeletonModifier3D
## El cazador (paso 12b; docs/referencias/fase12/caza_1_cazador.jpg, paneles THE HUNTER y THE HUNT):
## agachado al acechar, y con el arco tenso al apuntar. Como `Stoop` (el anciano encorvado): un giro que
## se suma DESPUÉS de la animación (caminar o quieto), sin tocar los modelos ni sus animaciones (el script
## de los personajes está en dos ramas a la vez: el luto y la cosecha).
##
##   crouch (0 … 1): baja la cadera, dobla las rodillas y lleva el pecho adelante (camina agachado).
##   aim (0 … 1):    el brazo del arco (el izquierdo) estirado hacia adelante, a la altura del hombro.
##   draw (0 … 1):   la mano derecha tira de la cuerda hasta la mejilla (el codo atrás, alto).
## PeopleView los pone cada cuadro, suavizados. Los brazos se apuntan con direcciones del cuerpo (en el
## espacio del esqueleto: +Z adelante, +Y arriba, +X su izquierda), no con giros de cada hueso: así no
## depende del "roll" de los huesos de Mixamo.

const HIPS := "mixamorigHips"
const SPINE := "mixamorigSpine"
const CHEST := "mixamorigSpine2"
const NECK := "mixamorigNeck"
const LEGS := [["mixamorigLeftUpLeg", "mixamorigLeftLeg", "mixamorigLeftFoot"], ["mixamorigRightUpLeg", "mixamorigRightLeg", "mixamorigRightFoot"]]
const BOW_ARM := ["mixamorigLeftArm", "mixamorigLeftForeArm", "mixamorigLeftHand"]
const DRAW_ARM := ["mixamorigRightArm", "mixamorigRightForeArm", "mixamorigRightHand"]

const TWIST: float = 0.95        ## apuntando, cuánto gira el pecho hacia su derecha (rad): el hombro izquierdo al blanco
const DROP: float = 0.2          ## agachado, la cadera baja esta parte de su altura (las piernas se doblan solas: IK)
const LEAN: float = 0.42         ## y el pecho va adelante (rad, entre las dos vértebras)
## Hacia dónde apuntan los huesos (espacio del esqueleto). El arco: el brazo izquierdo derecho al blanco.
const BOW_UPPER := Vector3(0.18, 0.04, 1.0)
const BOW_FORE := Vector3(0.10, 0.06, 1.0)
## La mano derecha con la cuerda en reposo (aim sin draw): junto al arco.
const REST_UPPER := Vector3(-0.35, -0.15, 0.92)
const REST_FORE := Vector3(0.25, 0.05, 1.0)
## Tensado: el codo atrás y alto, el antebrazo vuelve hasta la mejilla.
const DRAW_UPPER := Vector3(-0.42, 0.12, -0.9)
const DRAW_FORE := Vector3(0.62, 0.05, 0.78)

var crouch := 0.0
var aim := 0.0
var draw := 0.0
var body: Node3D = null          ## el nodo de la persona (+Z adelante): de ahí salen las direcciones del cuerpo
var _hips_rest := Vector3.INF

func _process_modification() -> void:
	apply(get_skeleton(), crouch, aim, draw, self)

## Los giros sobre la pose de la animación (estático: lo puede usar el horneado de lejos).
static func apply(sk: Skeleton3D, c: float, a: float, d: float, me: Archer = null) -> void:
	if sk == null or (c <= 0.001 and a <= 0.001): return
	# Del cuerpo (+Z adelante) al espacio del esqueleto (el de Mixamo viene girado y escalado adentro)
	var conv := Basis()
	if me and me.body and me.body.is_inside_tree():
		conv = sk.global_transform.basis.orthonormalized().inverse() * me.body.global_transform.basis.orthonormalized()
	if c > 0.001:
		# Los pies donde los dejó la animación (en el suelo) y su giro, antes de bajar la cadera
		var feet: Array = []
		for leg in LEGS:
			var f := sk.find_bone(String(leg[2]))
			feet.append(sk.get_bone_global_pose(f) if f >= 0 else Transform3D())
		var hips := sk.find_bone(HIPS)
		if hips >= 0:
			var rest := sk.get_bone_rest(hips).origin
			var p := sk.get_bone_pose_position(hips)
			# Abajo en el espacio del esqueleto, pasado al del padre de la cadera
			var down := conv * Vector3.DOWN * rest.length() * DROP * c
			var par := sk.get_bone_parent(hips)
			if par >= 0: down = sk.get_bone_global_pose(par).basis.inverse() * down
			sk.set_bone_pose_position(hips, p + down)
		for e in [[SPINE, LEAN * 0.5 * c], [CHEST, LEAN * 0.5 * c], [NECK, -LEAN * 0.6 * c]]:
			_tilt(sk, String(e[0]), float(e[1]))
		# Cada pierna, con IK de dos huesos: la rodilla adelante, el pie donde estaba y plano
		for i in LEGS.size():
			_leg_ik(sk, LEGS[i], feet[i], conv * Vector3(0.0, 0.25, 1.0))
	if a > 0.001:
		# De costado al blanco, como los arqueros: el pecho gira (el hombro izquierdo adelante) y la cabeza
		# vuelve a mirarlo; los brazos se apuntan después, en el cuerpo ya girado
		for e in [[SPINE, -TWIST * 0.45 * a], [CHEST, -TWIST * 0.55 * a], [NECK, TWIST * 0.85 * a]]:
			var b := sk.find_bone(String(e[0]))
			if b >= 0: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3.UP, float(e[1])))
		_point(sk, BOW_ARM[0], conv * BOW_UPPER, a)
		_point(sk, BOW_ARM[1], conv * BOW_FORE, a)
		_point(sk, DRAW_ARM[0], conv * REST_UPPER.lerp(DRAW_UPPER, d).normalized(), a)
		_point(sk, DRAW_ARM[1], conv * REST_FORE.lerp(DRAW_FORE, d).normalized(), a)

## La pierna `leg` ([muslo, pierna, pie]) con la cadera ya baja: la rodilla sale hacia `pole` (adelante) y
## el pie llega a `foot` (su pose de antes, en el espacio del esqueleto) con el mismo giro.
static func _leg_ik(sk: Skeleton3D, leg: Array, foot: Transform3D, pole: Vector3) -> void:
	var up_b := sk.find_bone(String(leg[0]))
	var lo_b := sk.find_bone(String(leg[1]))
	var ft_b := sk.find_bone(String(leg[2]))
	if up_b < 0 or lo_b < 0 or ft_b < 0: return
	var l1 := sk.get_bone_rest(lo_b).origin.length()
	var l2 := sk.get_bone_rest(ft_b).origin.length()
	var h := sk.get_bone_global_pose(up_b).origin
	var to := foot.origin - h
	var d := clampf(to.length(), absf(l1 - l2) + 0.0001, l1 + l2 - 0.0001)
	var dir := to.normalized()
	# La rodilla: a lo largo de dir y hacia el polo (ley del coseno)
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var hgt := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var side := (pole - dir * pole.dot(dir)).normalized()
	var knee := h + dir * a + side * hgt
	_point(sk, String(leg[0]), knee - h, 1.0)
	_point(sk, String(leg[1]), foot.origin - knee, 1.0)
	# El pie con el giro que tenía (plano en el suelo)
	var parent := sk.get_bone_global_pose(lo_b).basis.orthonormalized()
	sk.set_bone_pose_rotation(ft_b, (parent.inverse() * foot.basis.orthonormalized()).get_rotation_quaternion())

## Un giro adelante sobre la X local del hueso (en estos modelos de Mixamo, adelante es girar sobre X).
static func _tilt(sk: Skeleton3D, bone: String, ang: float) -> void:
	var b := sk.find_bone(bone)
	if b < 0: return
	sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3.RIGHT, ang))

## Lleva el hueso a apuntar a lo largo de `dir` (espacio del esqueleto), mezclando con la pose que tenía.
static func _point(sk: Skeleton3D, bone: String, dir: Vector3, w: float) -> void:
	var b := sk.find_bone(bone)
	if b < 0: return
	var parent := sk.get_bone_parent(b)
	if parent < 0: return
	var g := sk.get_bone_global_pose(b).basis.orthonormalized()
	var along := g.y.normalized()   # los huesos de Mixamo van a lo largo de su +Y
	var want := Basis(Quaternion(along, dir.normalized())) * g
	var pb := sk.get_bone_global_pose(parent).basis.orthonormalized()
	var local := (pb.inverse() * want).get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(local, clampf(w, 0.0, 1.0)))
