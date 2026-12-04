class_name OxenView
extends Node3D
## Los bueyes dibujados (paso 10·3a; panel 1 de docs/referencias/fase10/logistica_1_bueyes.jpg): el
## modelo de tools/blender/salmar_buey.py con sus animaciones. Caminando, al paso; quietos, pastan y
## miran, y en el corral, de noche, se echan. En la estaca del campamento, con la soga atada al yugo.

const MODEL := "res://assets/animals/buey.glb"
const TURN_RATE: float = 3.0
const IDLE_CYCLE: float = 70.0   ## s de juego: un rato pasta, un rato mira

var oxen: Oxen = null
var run: OxenRun = null
var _bodies := {}                ## buey → {node, anim, yaw}
var _stake: Node3D = null
var _ropes := {}                 ## buey → MeshInstance3D (la soga a la estaca)
var _t := 0.0

func setup(p_oxen: Oxen, p_run: OxenRun) -> void:
	oxen = p_oxen
	run = p_run

func _process(delta: float) -> void:
	if oxen == null: return
	_t += delta
	_draw_stake()
	var alive := {}
	for ox in oxen.oxen:
		var id := int(ox.id)
		alive[id] = true
		var b: Dictionary = _bodies.get(id, {})
		if b.is_empty():
			b = _make(id)
			_bodies[id] = b
		var node: Node3D = b.node
		var walk := run != null and run.walking(id)
		var head := run.heading(id) if run else Vector3.ZERO
		if walk and head.length() > 0.01:
			b.yaw = lerp_angle(float(b.yaw), atan2(head.x, head.z), clampf(delta * TURN_RATE, 0.0, 1.0))
		node.position = ox.pos
		node.rotation.y = float(b.yaw)
		var ap: AnimationPlayer = b.anim
		var want := "caminar" if walk else idle_anim(id, _t, int(ox.corral) >= 0, Clock.hour)
		if ap and ap.current_animation != want and ap.has_animation(want): ap.play(want, 0.4)
		_rope(id, ox, walk)
	for id in _bodies.keys():
		if not alive.has(id):
			(_bodies[id].node as Node).queue_free()
			_bodies.erase(id)

## Qué hace quieto (puro): en el corral de noche, echado; si no, un rato pasta y un rato mira
## (cada uno a su tiempo).
static func idle_anim(id: int, t: float, in_pen: bool, hour: float) -> String:
	if in_pen and (hour >= 20.0 or hour < 6.0): return "echado"
	var k := fposmod(t + float(id) * 23.0, IDLE_CYCLE) / IDLE_CYCLE
	if in_pen and k > 0.8: return "echado"
	return "pastar" if k < 0.55 else "quieto"

func _make(id: int) -> Dictionary:
	var n: Node3D = (load(MODEL) as PackedScene).instantiate() if ResourceLoader.exists(MODEL) else Node3D.new()
	add_child(n)
	var aps: Array = n.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if not aps.is_empty() else null
	if ap:
		for a in ap.get_animation_list(): ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return {"node": n, "anim": ap, "yaw": float(id) * 1.7}

## La estaca del campamento (mientras haya alguno atado).
func _draw_stake() -> void:
	var tied := oxen.oxen.any(func(ox): return int(ox.corral) < 0)
	if not tied or oxen.stake == Vector3.INF:
		if _stake: _stake.visible = false
		return
	if _stake == null:
		_stake = MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.07
		m.bottom_radius = 0.09
		m.height = 1.1
		m.radial_segments = 6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("6b4527")
		mat.roughness = 0.9
		m.material = mat
		(_stake as MeshInstance3D).mesh = m
		add_child(_stake)
	_stake.visible = true
	_stake.position = oxen.stake + Vector3(0, 0.5, 0)

## La soga de la estaca al yugo, para el que vive atado ahí y está quieto.
func _rope(id: int, ox: Dictionary, walk: bool) -> void:
	var on := int(ox.corral) < 0 and not walk and oxen.stake != Vector3.INF
	var r: MeshInstance3D = _ropes.get(id)
	if not on:
		if r: r.visible = false
		return
	if r == null:
		r = MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.015
		m.bottom_radius = 0.015
		m.height = 1.0
		m.radial_segments = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("a58a5c")
		m.material = mat
		r.mesh = m
		add_child(r)
		_ropes[id] = r
	r.visible = true
	var b: Dictionary = _bodies[id]
	var neck: Vector3 = ox.pos + Basis(Vector3.UP, float(b.yaw)) * Vector3(0, 1.25, 0.98)   # el yugo, adelante (+Z) y arriba
	var top := oxen.stake + Vector3(0, 0.95, 0)
	var mid := (neck + top) * 0.5
	var dir := neck - top
	r.position = mid
	r.basis = Basis(Quaternion(Vector3.UP, dir.normalized())) * Basis.from_scale(Vector3(1.0, dir.length(), 1.0))   # el largo, en el eje del cilindro (`scaled` estira en los del mundo: la soga casi horizontal salía corta)
