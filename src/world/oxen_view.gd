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
const TURN_RATE: float = 3.0
const IDLE_CYCLE: float = 70.0   ## s de juego: un rato pasta, un rato mira
const SLEDGE := "res://assets/props/rastra.glb"
const SLEDGE_L: float = 2.1      ## de la punta (el origen del modelo) a la cola
const HITCH_BACK: float = 1.5    ## de dónde tiran los tiros: tanto detrás del centro del buey
const ROPE_MIN: float = 0.3      ## la soga tensa: la punta de la rastra queda a tanto de ahí
const SLACK_TAKE: float = 1.2    ## al engancharla, la soga se tensa a tanto por s (con menos, el buey le pasaba por encima al salir)
const YOKE := Vector3(0, 1.25, 0.98)   ## el yugo, en coordenadas del buey (+Z adelante)

var oxen: Oxen = null
var run: OxenRun = null
var _bodies := {}                ## buey → {node, anim, yaw}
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
		_sledge(id, ox, delta)
	for id in _bodies.keys():
		if not alive.has(id):
			(_bodies[id].node as Node).queue_free()
			_bodies.erase(id)
	for id in _sledges.keys():
		if not alive.has(id):
			(_sledges[id].node as Node).queue_free()
			_sledges.erase(id)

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
		r = _new_rope(0.015)
		_ropes[id] = r
	r.visible = true
	var b: Dictionary = _bodies[id]
	_stretch(r, ox.pos + Basis(Vector3.UP, float(b.yaw)) * YOKE, oxen.stake + Vector3(0, 0.95, 0))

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
		if run.led(id): rest = _behind(ox, float(_bodies[id].yaw))   # cargada a mitad de un arrastre: ya detrás del buey
		var n: Node3D = (load(SLEDGE) as PackedScene).instantiate() if ResourceLoader.exists(SLEDGE) else Node3D.new()
		add_child(n)
		sl = {"node": n, "front": rest[0], "back": rest[1], "slack": ROPE_MIN, "hooked": false,
			"cargas": {"madera": n.find_child("Carga_madera", true, false), "piedra": n.find_child("Carga_piedra", true, false)}}
		_sledges[id] = sl
	var node: Node3D = sl.node
	node.visible = true
	var led := run != null and run.led(id)
	var b: Dictionary = _bodies[id]
	var ob := Basis(Vector3.UP, float(b.yaw))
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
				var bh := _behind(ox, float(b.yaw))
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
		var side := -1.0 if i == 0 else 1.0
		_stretch(tr[i], ox.pos + ob * Vector3(side * 0.52, 0.95, 0.8), (sl.front as Vector3) + sb * Vector3(side * 0.45, 0.22, -0.18))   # por los costados del buey, no a través
	if guide == null: return
	var nose: Vector3 = ox.pos + ob * Vector3(0, 1.15, 1.25)
	var away := Vector3(guide.position.x - nose.x, 0.0, guide.position.z - nose.z)
	var back_dir := -away.normalized() if away.length() > 0.05 else -(ob * Vector3.BACK)
	var hand: Vector3 = guide.position + Vector3(0, 0.95, 0) + back_dir * 0.25   # la mano de atrás, con la soga
	_stretch(lead, hand, nose)
