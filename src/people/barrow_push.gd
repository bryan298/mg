class_name BarrowPush
extends SkeletonModifier3D
## Empujar la carretilla (paso 10·2; panel 3 de docs/referencias/fase10/logistica_2_carretilla.jpg):
## los dos brazos estirados hacia adelante y abajo, a las manijas, y la espalda apenas inclinada.
## Se suma DESPUÉS de la animación de caminar (las piernas siguen caminando) y antes no hace nada:
## se prende y apaga con `active`. Como el encorvado de los ancianos (Stoop), sin tocar los modelos
## ni sus animaciones (el script de los personajes es compartido con la sesión de la cosecha).

const ARMS := [["mixamorigRightArm", "mixamorigRightForeArm"], ["mixamorigLeftArm", "mixamorigLeftForeArm"]]
const SPINE := "mixamorigSpine"
const DOWN: float = 0.95         ## cuánto bajan los brazos desde la horizontal (rad): las manos a la altura de las manijas
const OUT: float = 0.10          ## y cuánto se abren (las manijas van más separadas que los hombros)
const LEAN: float = 0.14         ## la espalda, un poco adelante (rad)

func _process_modification() -> void:
	apply(get_skeleton())

## Los brazos rectos hacia las manijas (en el espacio del esqueleto: adelante es +Z, arriba +Y; el
## hueso de Mixamo apunta a su hijo por +Y): a cada hueso del brazo se le gira su eje hasta esa
## dirección, sobre lo que dejó la animación.
static func apply(sk: Skeleton3D) -> void:
	if sk == null: return
	var spine := sk.find_bone(SPINE)
	if spine >= 0: sk.set_bone_pose_rotation(spine, sk.get_bone_pose_rotation(spine) * Quaternion(Vector3.RIGHT, LEAN))
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0   # el derecho es −x en estos modelos (miran a +z)
		var dir := Vector3(sx * sin(OUT), -sin(DOWN), cos(DOWN)).normalized()
		for name in ARMS[side]:
			var b := sk.find_bone(String(name))
			if b < 0 or sk.get_bone_parent(b) < 0: continue
			var g := sk.get_bone_global_pose(b).basis.orthonormalized()
			var turned := Basis(Quaternion(g.y.normalized(), dir)) * g
			var parent := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.orthonormalized()
			sk.set_bone_pose_rotation(b, (parent.inverse() * turned).get_rotation_quaternion())
