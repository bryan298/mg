class_name AnimProbe
extends RefCounted
## Mediciones sobre las animaciones de un modelo, sin correrlas (10-dic, para los modelos de Gemini y los que vengan): la
## pose de un hueso se arma desde las pistas, hueso por hueso desde la cadera (seek no pone la pose hasta que corre el
## esqueleto). Las usa PeopleView al cargar un modelo (el momento del golpe) y sirven para revisar una entrega nueva.

const HIT_BAND: float = 0.1   ## el golpe: la primera fase, después de lo más alto, en que la mano entra en este tanto de abajo de su recorrido

## La pose global (en el esqueleto) del hueso `b` en el tiempo `time` de `anim` (puro con los datos).
static func bone_global(sk: Skeleton3D, anim: Animation, b: int, time: float) -> Transform3D:
	var chain: Array = []
	var i := b
	while i >= 0:
		chain.push_front(i)
		i = sk.get_bone_parent(i)
	var g := Transform3D()
	for j in chain:
		var rest := sk.get_bone_rest(j)
		var rot := rest.basis.get_rotation_quaternion()
		var pos := rest.origin
		var path_end := ":" + sk.get_bone_name(j)
		for t in anim.get_track_count():
			if not String(anim.track_get_path(t)).ends_with(path_end): continue
			match anim.track_get_type(t):
				Animation.TYPE_ROTATION_3D: rot = anim.rotation_track_interpolate(t, time)
				Animation.TYPE_POSITION_3D: pos = anim.position_track_interpolate(t, time)
		g = g * Transform3D(Basis(rot), pos)
	return g

## La altura de un hueso en `n` muestras de la animación (puro con los datos).
static func heights(sk: Skeleton3D, anim: Animation, bone: String, n: int = 40) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var b := sk.find_bone(bone)
	if b < 0 or anim == null: return out
	for k in n: out.append(bone_global(sk, anim, b, anim.length * float(k) / float(n)).origin.y)
	return out

## En qué fase pega el golpe (puro): después de lo más alto de la mano, la primera muestra que entra en el HIT_BAND más bajo
## de su recorrido. Con el talar viejo da 0,525 (el HIT_AT medido a mano era 0,52); con el de Gemini, 0,475; con su
## martillar (Building_6), 0,425. `fallback` si no hay recorrido.
static func hit_phase(ys: PackedFloat32Array, fallback: float) -> float:
	if ys.size() < 4: return fallback
	var top := 0
	for k in ys.size():
		if ys[k] > ys[top]: top = k
	var low := INF
	for k in range(top, ys.size()): low = minf(low, ys[k])
	var span := ys[top] - low
	if span < 0.05: return fallback
	for k in range(top, ys.size()):
		if ys[k] <= low + span * HIT_BAND: return float(k) / float(ys.size())
	return fallback
