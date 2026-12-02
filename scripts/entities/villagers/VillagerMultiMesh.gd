extends Node3D
## La gente lejana (LOD 2): un MultiMesh por pose y por género, sin esqueleto.
##
## Antes había una sola malla quieta por género y se apagó: "sin animación se ven como
## figuras estáticas teleportándose", y la gente a más de 60 m de la cámara desaparecía
## (el zoom llega a 100). Ahora no se ven como estatuas:
##   - Caminan: tools/blender/aldeano_lod.py hornea la pose quieta y 6 cuadros de la
##     caminata de los modelos de bloques (`aldeano_lod.glb`, `aldeana_lod.glb`). Cada
##     aldeano que se mueve muestra el cuadro que le toca por la hora y su propio desfase
##     (no pisan todos a la vez). El que no se mueve, la pose quieta.
##   - No saltan: en LOD 2 la simulación avanza 1 de cada 8 cuadros (Villager3D), así
##     que la posición da saltos de ~7 por segundo. Acá se dibuja suavizada: cada salto
##     se recorre durante un paso de simulación.
## Lo que se elige por aldeano es pura aritmética (`walk_frame`, `smooth`, con tests).

const LOD_MALE := "res://assets/characters/aldeano_lod.glb"
const LOD_FEMALE := "res://assets/characters/aldeana_lod.glb"
const WALK_FRAMES: int = 6
const WALK_FPS: float = 7.0          ## cuadros de la caminata por segundo (paso tranquilo)
## Lo que tarda un paso de la simulación en LOD 2: 8 cuadros de física a 60 por segundo.
const SIM_STEP: float = 8.0 / 60.0
const MAX_INSTANCES: int = 500

## pose ("quieto", "camina_0"…) → MultiMeshInstance3D, por género
var _mm := {"male": {}, "female": {}}
var _villagers: Array = []
## id del aldeano → {from, to, t, dir, moving}
var _track := {}
var _time := 0.0

func _ready() -> void:
	for g in ["male", "female"]:
		var meshes := _extract_meshes(LOD_MALE if g == "male" else LOD_FEMALE)
		for pose in meshes:
			_mm[g][pose] = _create_mm_instance(meshes[pose], "MMI_%s_%s" % [g, pose])

## Las poses del glb por nombre de nodo ("quieto", "camina_0"…).
func _extract_meshes(path: String) -> Dictionary:
	var out := {}
	if not ResourceLoader.exists(path): return out
	var packed = load(path)
	if not packed: return out
	var temp: Node = packed.instantiate()
	for mi in temp.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh:
			out[String(mi.name)] = (mi as MeshInstance3D).mesh
	temp.free()
	return out

func _create_mm_instance(mesh: Mesh, inst_name: String) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = inst_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 0
	mm.visible_instance_count = 0
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	return mmi

## La lista de aldeanos la pasa VillagerManager3D; el dibujo se hace en cada cuadro.
func update_instances(villagers: Array) -> void:
	_villagers = villagers

## Cuadro de la caminata (0…frames-1) para una hora y un desfase propio del aldeano (0…1).
static func walk_frame(time: float, phase: float, frames: int = WALK_FRAMES, fps: float = WALK_FPS) -> int:
	return posmod(int(floor(time * fps + phase * frames)), frames)

## Posición suavizada: recorre el último salto (from → to) durante un paso de simulación.
static func smooth(from: Vector3, to: Vector3, t: float, step: float = SIM_STEP) -> Vector3:
	return from.lerp(to, clampf(t / step, 0.0, 1.0))

func _process(delta: float) -> void:
	_time += delta
	var lists := {"male": {}, "female": {}}
	var seen := {}
	for v in _villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v._lod_level != 2: continue
		if v.state in [v.State.SLEEPING, v.State.HIDING]: continue   # adentro de una casa: no se ve
		var id: int = v.get_instance_id()
		seen[id] = true
		var p: Vector3 = v.global_position
		var tr: Dictionary = _track.get(id, {})
		if tr.is_empty():
			tr = {"from": p, "to": p, "t": SIM_STEP, "moving": 0.0,
				"dir": Vector3.BACK.rotated(Vector3.UP, v.rotation.y)}
			_track[id] = tr
		if p.distance_squared_to(tr.to) > 0.0001:
			var shown: Vector3 = smooth(tr.from, tr.to, tr.t)
			var step := Vector3(p.x - shown.x, 0.0, p.z - shown.z)
			if step.length_squared() > 0.0004:
				tr.dir = step.normalized()
			tr.from = shown; tr.to = p; tr.t = 0.0
			tr.moving = SIM_STEP * 2.5      # sigue caminando un poco después del último salto
		else:
			tr.t += delta
			tr.moving = maxf(0.0, tr.moving - delta)
		var pos: Vector3 = smooth(tr.from, tr.to, tr.t)
		var g := "female" if v.gender == "female" else "male"
		var pose := "quieto"
		if tr.moving > 0.0:
			pose = "camina_%d" % walk_frame(_time, float(id % 97) / 97.0)
		if not _mm[g].has(pose): pose = "quieto"
		if not _mm[g].has(pose): continue
		var basis := Basis.looking_at(tr.dir, Vector3.UP, true).scaled(v.body_scale_vec())   # el modelo mira a +Z
		if not lists[g].has(pose): lists[g][pose] = []
		lists[g][pose].append(Transform3D(basis, pos))
	for id in _track.keys():
		if not seen.has(id): _track.erase(id)
	for g in _mm:
		for pose in _mm[g]:
			_fill(_mm[g][pose], lists[g].get(pose, []))

func _fill(mmi: MultiMeshInstance3D, xs: Array) -> void:
	var mm := mmi.multimesh
	var n: int = mini(xs.size(), MAX_INSTANCES)
	if mm.instance_count < n:
		mm.instance_count = mini(maxi(n, mm.instance_count * 2), MAX_INSTANCES)
	mm.visible_instance_count = n
	for i in n:
		mm.set_instance_transform(i, xs[i])
	mmi.visible = n > 0
