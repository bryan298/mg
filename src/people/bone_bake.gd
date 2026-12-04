class_name BoneBake
extends RefCounted
## Las animaciones de un modelo de bloques horneadas en una textura de huesos, para dibujar a
## cientos con un MultiMesh (docs/ALDEANOS.md, 3.9; PeopleView lejos).
##
## Los modelos de bloques tienen todos sus vértices pegados al 100 % a UN hueso (cada pieza
## se armó sobre su hueso: tools/blender/salmar_personaje_bloques.py). Por eso no hace falta
## guardar cada vértice en cada cuadro (la "animación en textura" clásica): alcanza con
## guardar la matriz de cada hueso en cada cuadro, y el shader mueve cada vértice con la de
## su hueso. Es exacto para estos modelos y 300 veces más chico.
##
## La textura (RGBAF): una fila por cuadro, tres píxeles por hueso (las tres filas de su
## matriz 3×4 = pose global del hueso × pose de enlace de la piel). Las animaciones van una
## debajo de la otra; `rows[anim] = [fila de inicio, cuadros, cuadros por segundo]`.
##
## La malla: las superficies del modelo (piel, ojos, pelo, túnica…) fundidas en UNA, con el
## color de cada material en el color de vértice (lineal) y, en CUSTOM0, el hueso de cada
## vértice y su "papel" para teñirlo por persona (ROLE_*).

const FPS: float = 30.0
const ROLE_KEEP: int = 0
const ROLE_SKIN: int = 1
const ROLE_HAIR: int = 2
const ROLE_CLOTHES: int = 3

## Deja una animación caminando EN EL LUGAR: le saca a la cadera el avance de cada ciclo (lo
## que Mixamo llama "root motion") y le deja el balanceo y el sube y baja. Devuelve cuánto
## avanzaba por segundo, en unidades del modelo: la velocidad a la que camina sin patinar.
## Sin esto, el cuerpo dibujado se adelantaba hasta 1,4 m de la persona y en cada ciclo
## (0,8 s) volvía de golpe: "caminan y retroceden" (lo vio el usuario el 2-dic). La animación
## es compartida por todos los que usan el modelo: se arregla una vez y queda anotada.
static func in_place(a: Animation) -> float:
	if a.has_meta("salmar_avance"): return float(a.get_meta("salmar_avance"))
	var speed := 0.0
	for tr in a.get_track_count():
		if a.track_get_type(tr) != Animation.TYPE_POSITION_3D or not str(a.track_get_path(tr)).ends_with("Hips"): continue
		var n := a.track_get_key_count(tr)
		if n < 2: continue
		var p0: Vector3 = a.track_get_key_value(tr, 0)
		var p1: Vector3 = a.track_get_key_value(tr, n - 1)
		var t_last := maxf(a.track_get_key_time(tr, n - 1), 0.001)
		var drift := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
		for k in n:
			var v: Vector3 = a.track_get_key_value(tr, k)
			a.track_set_key_value(tr, k, v - drift * (a.track_get_key_time(tr, k) / t_last))
		speed = drift.length() / t_last
	a.set_meta("salmar_avance", speed)
	return speed

## Qué papel tiene una superficie según el nombre de su material (puro).
static func role_of(material_name: String) -> int:
	var n := material_name.to_lower()
	if "piel" in n: return ROLE_SKIN
	for k in ["pelo", "barba", "bigote", "trenza", "cabello"]:
		if k in n: return ROLE_HAIR
	for k in ["tunica", "túnica", "vestido", "camisa", "falda"]:
		if k in n: return ROLE_CLOTHES
	return ROLE_KEEP

## La fila de la textura para un tiempo de una animación (puro): [fila, fila siguiente,
## mezcla]. Las animaciones de caminar y estar quieto van en bucle.
static func frame_rows(info: Array, t: float) -> Array:
	var start: int = info[0]
	var count: int = info[1]
	var f := fposmod(t, float(count) / FPS) * FPS
	var a := int(floor(f)) % count
	return [start + a, start + (a + 1) % count, f - floor(f)]

## Hornea un modelo: {texture, rows, mesh, bones}. `host`: un nodo en el árbol (el esqueleto
## tiene que estar en la escena para que la animación lo mueva).
static func bake(scene: PackedScene, anims: Array, host: Node, stoop: float = 0.0) -> Dictionary:
	var inst: Node3D = scene.instantiate()
	inst.visible = false
	host.add_child(inst)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var skin: Skin = mi.skin
	var binds := skin.get_bind_count()
	var bind_bone := PackedInt32Array()
	for i in binds:
		var b := skin.get_bind_bone(i)
		bind_bone.append(b if b >= 0 else sk.find_bone(skin.get_bind_name(i)))
	var rows := {}
	var data := PackedFloat32Array()
	var row := 0
	for a in anims:
		if not ap.has_animation(a): continue
		var count := maxi(int(round(ap.get_animation(a).length * FPS)), 1)
		ap.play(a)
		for k in count:
			ap.seek(k / FPS, true)
			var kept := Stoop.keep(sk) if stoop > 0.0 else {}
			if stoop > 0.0: Stoop.apply(sk, stoop)   # el anciano encorvado también de lejos (11.5·1)
			for i in binds:
				var m: Transform3D = sk.get_bone_global_pose(bind_bone[i]) * skin.get_bind_pose(i)
				data.append_array([m.basis.x.x, m.basis.y.x, m.basis.z.x, m.origin.x,
					m.basis.x.y, m.basis.y.y, m.basis.z.y, m.origin.y,
					m.basis.x.z, m.basis.y.z, m.basis.z.z, m.origin.z])
			if not kept.is_empty(): Stoop.restore(sk, kept)   # sin depender de que el próximo seek los reescriba (el revisor)
		rows[a] = [row, count, FPS]
		row += count
	ap.stop()
	var img := Image.create_from_data(binds * 3, row, false, Image.FORMAT_RGBAF, data.to_byte_array())
	var mesh := merge_surfaces(mi.mesh)
	inst.queue_free()
	return {"texture": ImageTexture.create_from_image(img), "rows": rows, "mesh": mesh, "bones": binds}

## Las superficies en una sola (ver arriba). Cada vértice va con el primer hueso de su piel
## (en estos modelos, el único).
static func merge_surfaces(src: Mesh) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var custom := PackedFloat32Array()
	var index := PackedInt32Array()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var per := bones.size() / maxi(v.size(), 1)
		var mat := src.surface_get_material(s)
		var col := Color(0.6, 0.6, 0.6)
		if mat is BaseMaterial3D: col = (mat as BaseMaterial3D).albedo_color
		var lin := col.srgb_to_linear()
		var role := role_of(mat.resource_name if mat else "")
		var base := verts.size()
		for i in v.size():
			verts.append(v[i])
			normals.append(n[i] if i < n.size() else Vector3.UP)
			colors.append(lin)
			custom.append_array([float(bones[i * per]) if per > 0 else 0.0, float(role), 0.0, 0.0])
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null:
			for i in v.size(): index.append(base + i)
		else:
			for i in (idx as PackedInt32Array): index.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out
