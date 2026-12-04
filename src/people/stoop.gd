class_name Stoop
extends SkeletonModifier3D
## El anciano encorvado (paso 11.5·1; docs/referencias/fase11/vida_5_edades.jpg: el viejo y la vieja
## van inclinados, con el bastón): un giro que se suma DESPUÉS de la animación, en la espalda (y
## un poco al revés en el cuello, para que mire hacia adelante). Así va encorvado haga lo que
## haga, sin tocar los modelos ni sus animaciones (el script de los personajes es compartido con
## la sesión que pule la cosecha). Lejos, BoneBake hornea el mismo giro (`apply`).

const SPINE := "mixamorigSpine"
const CHEST := "mixamorigSpine2"
const NECK := "mixamorigNeck"
const ARM := "mixamorigRightArm"   ## el brazo del bastón: conserva su giro en el mundo (si no, el bastón se inclina con la espalda)
const ANGLE: float = 0.22        ## cuánto se inclina la espalda (rad, repartido entre los dos huesos; con 0,30 parecía mirar el suelo)
const NECK_BACK: float = 0.55    ## la parte que el cuello devuelve (para mirar adelante)

var angle := ANGLE

func _process_modification() -> void:
	apply(get_skeleton(), angle)

## Las rotaciones de los huesos que toca (para devolverlas después de hornear un cuadro).
static func keep(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for name in [SPINE, CHEST, NECK, ARM]:
		var b := sk.find_bone(name)
		if b >= 0: out[b] = sk.get_bone_pose_rotation(b)
	return out

static func restore(sk: Skeleton3D, kept: Dictionary) -> void:
	for b in kept: sk.set_bone_pose_rotation(int(b), kept[b])

## El giro sobre la pose que dejó la animación (estático: lo usa también el horneado de lejos).
## El eje es la X local del hueso (en estos modelos de Mixamo, adelante es girar sobre X).
## El brazo derecho (el del bastón, tools/blender/salmar_personaje_bloques.py) se queda con el giro
## que tenía en el mundo: el hombro va adelante con el pecho, pero el brazo cuelga igual y el
## bastón sigue derecho hasta el suelo (sin esto se inclinaba con la espalda: el revisor).
static func apply(sk: Skeleton3D, a: float) -> void:
	if sk == null or a <= 0.0: return
	var arm := sk.find_bone(ARM)
	var arm_world := Basis()
	if arm >= 0: arm_world = sk.get_bone_global_pose(arm).basis.orthonormalized()
	for e in [[SPINE, a * 0.5], [CHEST, a * 0.5], [NECK, -a * NECK_BACK]]:
		var b := sk.find_bone(String(e[0]))
		if b < 0: continue
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3.RIGHT, float(e[1])))
	if arm >= 0 and sk.get_bone_parent(arm) >= 0:
		var parent := sk.get_bone_global_pose(sk.get_bone_parent(arm)).basis.orthonormalized()
		sk.set_bone_pose_rotation(arm, (parent.inverse() * arm_world).get_rotation_quaternion())
