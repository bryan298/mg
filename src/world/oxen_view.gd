class_name OxenView
extends Node3D
## Los bueyes dibujados (paso 10·3a; panel 1 de docs/referencias/fase10/logistica_1_bueyes.jpg): el
## modelo de tools/blender/salmar_buey.py con sus animaciones. Caminando, al paso; quietos, pastan y
## miran, y en el corral, de noche, se echan. En la estaca del campamento, con la soga atada al yugo.
##
## La rastra (6b; panel 3 de la referencia; tools/blender/salmar_rastra.py): cada buey del corral
## tiene la suya. Con el yugo puesto, el boyero adelante con la soga, el buey atrás y la rastra
## arrastrada por dos tiros, con los troncos o las piedras que lleva el boyero. La rastra es una cosa
## del mundo: queda donde la sueltan y, al engancharla, se tensa de a poco (no salta).

const MODEL := "res://assets/animals/buey.glb"
const IDLE_CYCLE: float = 70.0   ## s de juego: de pie y quieto, un rato pasta, un rato mira y un rato rumia
const WALK_V: float = 0.849      ## m/s a los que "caminar" no patina (salmar_buey.py: WALK_V, un paso de STRIDE_M cada ciclo)
const WALK_START: float = 0.2    ## m/s: desde acá camina (y deja de caminar por debajo de WALK_STOP: sin parpadeos)
const WALK_STOP: float = 0.08
const TURN_STEP: float = 0.55    ## girando en el lugar, da pasos como si caminara a tanto por cada rad/s
const SLEDGE := "res://assets/props/rastra.glb"
const SLEDGE_L: float = 2.1      ## de la punta (el origen del modelo) a la cola
const HITCH_BACK: float = 1.5    ## de dónde tiran los tiros: tanto detrás del centro del buey
const ROPE_MIN: float = 0.3      ## la soga tensa: la punta de la rastra queda a tanto de ahí
const SLACK_TAKE: float = 1.2    ## al engancharla, la soga se tensa a tanto por s (con menos, el buey le pasaba por encima al salir)
## Dónde se atan las sogas, en el buey en reposo (+Z adelante; los imprime salmar_buey.py) y los huesos que
## los llevan (con su peso, como la malla): así siguen al yugo y a la cabeza cuando pasta o cabecea.
const YOKE_BONES := [["cuello", 0.45], ["nuca", 0.55]]           ## el yugo se mueve como el cuello de abajo (YOKE_W)
const YOKE := Vector3(0, 1.50, 0.91)                             ## el medio del yugo (la soga a la estaca)
const TRACES := [Vector3(0.40, 1.53, 0.91), Vector3(-0.40, 1.53, 0.91)]   ## las puntas del yugo (los tiros)
const NOSE_BONES := [["cabeza", 1.0]]
const NOSE := Vector3(0, 1.41, 1.056)                            ## el nudo entre los cuernos (la soga del boyero)
## Cuánto tarda en pasar de una animación a otra (s): las de quieto, despacio; las de caminar, al paso.
const BLEND := {"caminar": 0.35, "echarse": 0.4, "echado": 0.2, "levantarse": 0.3}
const BLEND_IDLE: float = 0.8
const ONE_SHOT := ["echarse", "levantarse"]

var oxen: Oxen = null
var run: OxenRun = null
var _bodies := {}                ## buey → {node, anim, skel, bones: nombre → índice, yaw, walking}
var _stake: Node3D = null
var _ropes := {}                 ## buey → MeshInstance3D (la soga a la estaca)
var _sledges := {}               ## buey → {node, front, back, slack, hooked, cargas: {madera, piedra}}
var _lead := {}                  ## buey → la soga del boyero al buey
var _traces := {}                ## buey → [tiro izquierdo, tiro derecho] del yugo a la rastra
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
		b.yaw = run.yaw(id) if run else float(b.yaw)
		node.position = ox.pos
		node.rotation.y = float(b.yaw)
		_animate(id, b, delta)
		_rope(id, ox)
		_sledge(id, ox, delta)
	for id in _bodies.keys():
		if not alive.has(id):
			(_bodies[id].node as Node).queue_free()
			_bodies.erase(id)
	for id in _sledges.keys():
		if not alive.has(id):
			(_sledges[id].node as Node).queue_free()
			_sledges.erase(id)

## La animación de cada cuadro: la de la postura (echarse, echado, levantarse); de pie, caminar al paso
## que va (y al girar en el lugar, pasos cortos), o lo que hace quieto. Pasa de una a otra mezclando.
func _animate(id: int, b: Dictionary, delta: float) -> void:
	var ap: AnimationPlayer = b.anim
	if ap == null: return
	var v := run.speed(id) if run else 0.0
	var w := absf(run.turn_rate(id)) if run else 0.0
	var want := anim_for(run.posture(id) if run else "pie", v, w, bool(b.walking), idle_anim(id, _t))
	b.walking = want == "caminar"
	if not ap.has_animation(want): want = _fallback(ap, want)
	if want != "" and ap.assigned_animation != want:   # (una de una vez que ya terminó queda asignada: no se vuelve a empezar)
		ap.play(want, float(BLEND.get(want, BLEND_IDLE)))
	# La caminata, al paso que se mueve: los cascos no patinan
	ap.speed_scale = clampf(maxf(v, w * TURN_STEP) / WALK_V, 0.3, 1.7) if want == "caminar" else 1.0
	ap.advance(delta)

## Qué animación (pura): la de la postura; de pie, caminar si se mueve (arranca a WALK_START y frena
## debajo de WALK_STOP, así no parpadea entre caminar y quieto) o gira en el lugar; si no, `idle`.
static func anim_for(posture: String, v: float, w: float, was_walking: bool, idle: String) -> String:
	match posture:
		"echandose": return "echarse"
		"echado": return "echado"
		"levantandose": return "levantarse"
	var moving := v > (WALK_STOP if was_walking else WALK_START) or w * TURN_STEP > (WALK_STOP if was_walking else WALK_START)
	return "caminar" if moving else idle

## Lo que hace de pie y quieto (puro): un rato pasta, un rato mira y un rato rumia (cada uno a su tiempo).
static func idle_anim(id: int, t: float) -> String:
	var k := fposmod(t + float(id) * 23.0, IDLE_CYCLE) / IDLE_CYCLE
	if k < 0.45: return "pastar"
	if k < 0.65: return "quieto"
	if k < 0.85: return "rumiar"
	return "quieto"

func _fallback(ap: AnimationPlayer, want: String) -> String:
	for a in {"echarse": ["echado"], "levantarse": ["quieto"], "rumiar": ["quieto"]}.get(want, []):
		if ap.has_animation(a): return a
	return ap.assigned_animation if ap.assigned_animation != "" else (ap.get_animation_list()[0] if not ap.get_animation_list().is_empty() else "")

func _make(id: int) -> Dictionary:
	var n: Node3D = (load(MODEL) as PackedScene).instantiate() if ResourceLoader.exists(MODEL) else Node3D.new()
	add_child(n)
	var aps: Array = n.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if not aps.is_empty() else null
	if ap:
		for a in ap.get_animation_list(): ap.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ONE_SHOT else Animation.LOOP_LINEAR
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL   # lo avanza _animate: las sogas leen el hueso ya movido
	var sks: Array = n.find_children("*", "Skeleton3D", true, false)
	var sk: Skeleton3D = sks[0] if not sks.is_empty() else null
	var bones := {}
	if sk:
		for i in sk.get_bone_count(): bones[sk.get_bone_name(i)] = i
	return {"node": n, "anim": ap, "skel": sk, "bones": bones, "yaw": float(id) * 1.7, "walking": false}

## Un punto del buey en reposo (en su espacio: +Z adelante) llevado por sus huesos ([[nombre, peso], …],
## como la piel de la malla) según la pose de este cuadro, en el mundo.
func _bone_point(id: int, bones: Array, at: Vector3) -> Vector3:
	var b: Dictionary = _bodies[id]
	var node: Node3D = b.node
	var rest: Vector3 = node.global_transform * at
	var sk: Skeleton3D = b.skel
	if sk == null: return rest
	var sg := sk.global_transform
	var local := sg.affine_inverse() * rest
	var out := Vector3.ZERO
	var total := 0.0
	for bw in bones:
		var i: int = int(b.bones.get(bw[0], -1))
		if i < 0: continue
		out += (sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse() * local) * float(bw[1])
		total += float(bw[1])
	return sg * (out / total) if total > 0.0 else rest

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
func _rope(id: int, ox: Dictionary) -> void:
	var on := int(ox.corral) < 0 and not (run != null and run.walking(id)) and oxen.stake != Vector3.INF
	var r: MeshInstance3D = _ropes.get(id)
	if not on:
		if r: r.visible = false
		return
	if r == null:
		r = _new_rope(0.015)
		_ropes[id] = r
	r.visible = true
	_stretch(r, _bone_point(id, YOKE_BONES, YOKE), oxen.stake + Vector3(0, 0.95, 0))

func _new_rope(radius: float) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 1.0
	m.radial_segments = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a58a5c")
	mat.roughness = 0.95
	m.material = mat
	r.mesh = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(r)
	return r

## Un cilindro de 1 m estirado de `a` a `b`.
static func _stretch(r: Node3D, a: Vector3, b: Vector3) -> void:
	var dir := a - b
	r.position = (a + b) * 0.5
	if dir.length() < 0.01: return
	r.basis = Basis(Quaternion(Vector3.UP, dir.normalized())) * Basis.from_scale(Vector3(1.0, dir.length(), 1.0))   # el largo, en el eje del cilindro (`scaled` estira en los del mundo: la soga casi horizontal salía corta)

# ── La rastra (6b) ───────────────────────────────────────────────────────────

## Dónde queda la rastra de un buey del corral que nunca la usó (puro): echada delante de la cerca,
## a un costado de la tranquera (el primero a la izquierda, el segundo a la derecha), a lo largo.
static func rest_of(pen: Dictionary, k: int) -> Array:
	var b := Basis(Vector3.UP, float(pen.get("yaw", 0.0)))
	var d: float = float(Sites.BUILDINGS[pen.tipo].get("fondo", 4.0)) * 0.5
	var side := -1.0 if k % 2 == 0 else 1.0
	var front: Vector3 = pen.pos + b * Vector3(side * 1.7, 0.0, d + 0.9)
	return [front, front + b * Vector3(side * SLEDGE_L, 0.0, 0.0)]

## La rastra justo detrás del buey (puro): [punta, cola].
static func _behind(ox: Dictionary, yaw: float) -> Array:
	var ob := Basis(Vector3.UP, yaw)
	var f: Vector3 = ox.pos - ob * Vector3(0, 0, HITCH_BACK + ROPE_MIN)
	return [f, f - ob * Vector3(0, 0, SLEDGE_L)]

## La rastra tirada (pura): la punta se acerca a `hitch` hasta quedar a `slack`, y la cola la sigue a
## SLEDGE_L (como un acoplado). Devuelve [punta, cola].
static func drag(front: Vector3, back: Vector3, hitch: Vector3, slack: float) -> Array:
	var f := front
	var dv := Vector3(f.x - hitch.x, 0.0, f.z - hitch.z)
	if dv.length() > slack: f = Vector3(hitch.x, f.y, hitch.z) + dv.normalized() * slack
	var bv := Vector3(back.x - f.x, 0.0, back.z - f.z)
	var bk := f + (bv.normalized() if bv.length() > 0.01 else Vector3.BACK) * SLEDGE_L
	return [f, bk]

func _sledge(id: int, ox: Dictionary, delta: float) -> void:
	var sl: Dictionary = _sledges.get(id, {})
	if int(ox.corral) < 0:   # en la estaca no hay rastra
		if not sl.is_empty(): (sl.node as Node3D).visible = false
		return
	if sl.is_empty():
		var pen: Dictionary = run.sites.get_site(int(ox.corral)) if run and run.sites else {}
		if pen.is_empty(): return
		var rest := rest_of(pen, oxen.in_pen(int(ox.corral)).find(ox))
		if run.led(id): rest = _behind(ox, run.yaw(id))   # cargada a mitad de un arrastre: ya detrás del buey
		var n: Node3D = (load(SLEDGE) as PackedScene).instantiate() if ResourceLoader.exists(SLEDGE) else Node3D.new()
		add_child(n)
		sl = {"node": n, "front": rest[0], "back": rest[1], "slack": ROPE_MIN, "hooked": false,
			"cargas": {"madera": n.find_child("Carga_madera", true, false), "piedra": n.find_child("Carga_piedra", true, false)}}
		_sledges[id] = sl
	var node: Node3D = sl.node
	node.visible = true
	var led := run != null and run.led(id)
	var yaw := run.yaw(id) if run else 0.0
	var ob := Basis(Vector3.UP, yaw)
	var pen: Dictionary = run.sites.get_site(int(ox.corral)) if run and run.sites else {}
	# Suelto lejos de su corral (interrumpieron al boyero), vuelve arrastrándola hasta la tranquera: así la
	# rastra siempre queda junto al corral y no aparece de golpe en el próximo viaje (el revisor)
	var towing := led or (bool(sl.hooked) and not pen.is_empty() and not Oxen.inside_pen(pen, ox.pos)
		and Vector2(ox.pos.x - Oxen.gate_points(pen)[0].x, ox.pos.z - Oxen.gate_points(pen)[0].z).length() > 4.0)
	if towing:
		var hitch: Vector3 = ox.pos - ob * Vector3(0, 0, HITCH_BACK)
		var far := Vector2(sl.front.x - hitch.x, sl.front.z - hitch.z).length()
		if not bool(sl.hooked):   # recién enganchada: la soga arranca floja, como está
			sl.hooked = true
			sl.slack = clampf(far, ROPE_MIN, 8.0)
			if far > 8.0:   # quedó lejos (una partida cargada): aparece detrás del buey, no a 8 m de un salto
				var bh := _behind(ox, yaw)
				sl.front = bh[0]
				sl.back = bh[1]
				sl.slack = ROPE_MIN
		if not pen.is_empty() and Oxen.inside_pen(pen, ox.pos):
			sl.slack = maxf(float(sl.slack), far)   # todavía adentro: la rastra espera afuera, no se la tira por la cerca
		else:
			sl.slack = maxf(ROPE_MIN, float(sl.slack) - SLACK_TAKE * delta)
		var fb := drag(sl.front, sl.back, hitch, float(sl.slack))
		sl.front = fb[0]
		sl.back = fb[1]
	else:
		sl.hooked = false
	var t: TerrainData = run.terrain if run else null
	if t:
		sl.front = Vector3(sl.front.x, t.ground_height(sl.front.x, sl.front.z), sl.front.z)
		sl.back = Vector3(sl.back.x, t.ground_height(sl.back.x, sl.back.z), sl.back.z)
	var dir: Vector3 = sl.front - sl.back
	if dir.length() > 0.01: node.transform = Transform3D(Basis.looking_at(-dir.normalized(), Vector3.UP), sl.front)
	# Lo que lleva su boyero va en la rastra
	var guide: Person = _guide_of(id) if led else null
	var kind: String = guide.carry if guide and guide.carry_n > 0 else ""
	for k in sl.cargas:
		if sl.cargas[k]: (sl.cargas[k] as Node3D).visible = k == kind
	_draw_hitch(id, ox, ob, sl, guide, towing)

func _guide_of(id: int) -> Person:
	var who := oxen.leader_of(id)
	if who < 0 or run == null or run.people_sim == null: return null
	return run.people_sim.people.get_person(who)

## La soga del boyero y los dos tiros a la rastra, mientras lo lleva (y los tiros solos, si vuelve solo
## arrastrándola).
func _draw_hitch(id: int, ox: Dictionary, ob: Basis, sl: Dictionary, guide: Person, towing: bool) -> void:
	var on := towing
	var lead: MeshInstance3D = _lead.get(id)
	if lead == null and guide != null:
		lead = _new_rope(0.018)
		_lead[id] = lead
	var tr: Array = _traces.get(id, [])
	if tr.is_empty() and on:
		tr = [_new_rope(0.025), _new_rope(0.025)]
		_traces[id] = tr
	if lead: lead.visible = guide != null
	for r in tr: (r as Node3D).visible = on
	if not on: return
	var sb := Basis.looking_at(-(sl.front - sl.back).normalized(), Vector3.UP) if (sl.front - sl.back).length() > 0.01 else Basis()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_stretch(tr[i], _bone_point(id, YOKE_BONES, TRACES[i]), (sl.front as Vector3) + sb * Vector3(side * 0.45, 0.22, -0.18))   # de las puntas del yugo, por los costados del buey
	if guide == null: return
	var nose := _bone_point(id, NOSE_BONES, NOSE)
	var away := Vector3(guide.position.x - nose.x, 0.0, guide.position.z - nose.z)
	var back_dir := -away.normalized() if away.length() > 0.05 else -(ob * Vector3.BACK)
	var hand: Vector3 = guide.position + Vector3(0, 0.95, 0) + back_dir * 0.25   # la mano de atrás, con la soga
	_stretch(lead, hand, nose)
