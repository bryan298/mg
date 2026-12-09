class_name FellingView
extends Node3D
## Lo que se VE al cosechar (pulido de los aldeanos, 3-dic, como en Farthest Frontier):
##   - el árbol talado CAE hacia el lado contrario del que lo talaba, rebota, queda un momento
##     en el suelo y se hunde; en su lugar queda el TOCÓN;
##   - la roca se va ACHICANDO mientras la pican y al final se parte en una nube de polvo;
##     quedan unas piedritas;
##   - en cada golpe que pega (PeopleView.hit) saltan astillas, esquirlas o virutas, y el
##     árbol se sacude;
##   - la mata de bayas juntada se queda sin bayas hasta que vuelve a dar.
## Solo dibuja: lee Harvest, la gente y las obras. Tocones y piedritas salen de `harvest.gone`
## (no se guardan aparte) y lo que queda debajo de una obra no se dibuja (se despejó).

const FALL_S: float = 1.6          ## lo que tarda en caer (acelerando, como de verdad)
const LIE_S: float = 2.4           ## lo que queda acostado
const SINK_S: float = 1.4          ## lo que tarda en hundirse
const FALL_DEG: float = 86.0       ## cuánto se inclina (queda apoyado en la copa)
const CRUMBLE_S: float = 0.5       ## lo que tarda la roca en deshacerse
const ROCK_SHRINK: float = 0.3     ## cuánto se achica la roca mientras la pican (de su escala)
const SHAKE_DEG: float = 2.2       ## cuánto se sacude el árbol con cada hachazo
const SHAKE_S: float = 0.35
const CHIPS := {"arbol": Color("d8b47a"), "roca": Color("b9b2a6"), "obra": Color("c9a46b")}
const STUMP_KIND := "tocon"
const RUBBLE_KINDS := ["piedra_chica_a", "piedra_chica_b"]

var harvest: Harvest = null
var veg: VegetationView = null
var people: People = null
var sites: Sites = null
## Los caminos (13a): lo apisonado no deja asomar tocones ni piedritas.
var roads: Roads = null:
	set(v):
		roads = v
		if roads: roads.changed.connect(func(_id: int): _dirty = true)
var terrain: TerrainData = null
var stats := {"falls": 0, "crumbles": 0, "hits": 0, "stumps": 0, "rubble": 0}
var _falling: Array = []           ## {node, t, axis, kind}
var _crumbling: Array = []         ## {node, t, s0}
var _shaking := {}                 ## id del árbol → segundos que le quedan de sacudón
var _shake_axis := {}              ## id → eje del sacudón
var _shrunk := {}                  ## id de la roca → la escala que se le puso (para volverla)
var _stump_mm: Array = []          ## MultiMeshInstance3D por parte del tocón
var _rubble_mm := {}               ## tipo de piedrita → [MultiMeshInstance3D por parte]
var _chips: Array = []             ## partículas, se reusan
var _chip_i := 0
var _dirty := true
var _site_footprints := {}         ## id → firma de huella: evita reconstruir tocones en cada tick de obra o fuego (fase 10 de Gemini)

static func _footprint_sig(s: Dictionary) -> String:
	if s.is_empty(): return ""
	if Walls.is_wall(String(s.tipo)): return "%s|%s|%s" % [String(s.tipo), str(s.get("a", Vector3.ZERO)), str(s.get("b", Vector3.ZERO))]
	return "%s|%s|%.2f" % [String(s.tipo), str(s.get("pos", Vector3.ZERO)), Sites.cover_radius(String(s.tipo), s)]

func setup(p_harvest: Harvest, p_veg: VegetationView, p_people: People, p_sites: Sites, p_terrain: TerrainData) -> void:
	harvest = p_harvest
	veg = p_veg
	people = p_people
	sites = p_sites
	terrain = p_terrain
	harvest.changed.connect(_on_changed)
	harvest.regrown.connect(func(_id: int): _dirty = true)   # el retoño que creció (replantar): sin tocón
	if sites:
		sites.changed.connect(func(id: int):
			var sig := _footprint_sig(sites.get_site(id))
			if sig != String(_site_footprints.get(id, "")):
				if sig == "": _site_footprints.erase(id)
				else: _site_footprints[id] = sig
				_dirty = true)
		sites.removed.connect(func(id: int):
			_site_footprints.erase(id)
			_dirty = true)
	for i in 10: _chips.append(_make_chips())
	Clock.day_changed.connect(func(_d: int): refresh_fruit())
	refresh_fruit()

## Las matas juntadas, sin bayas hasta el día en que vuelven a dar (Harvest.picked).
func refresh_fruit() -> void:
	for id in harvest.picked:
		var n: Dictionary = harvest.nodes[id]
		veg.set_fruit(n.kind, n.idx, fruit_on(harvest, id, Clock.day))

## ¿La mata tiene bayas ese día? (puro) Sí, salvo que la hayan juntado y todavía no vuelva a
## dar. El invierno lo pone el sombreado (no hay bayas en ninguna).
static func fruit_on(h: Harvest, id: int, day: int) -> bool:
	return not h.picked.has(id) or day >= int(h.picked[id])

## Lo que se cosechó: si fue recién (alguien lo estaba trabajando), cae o se parte.
func _on_changed(id: int) -> void:
	if harvest.picked.has(id):
		var bush: Dictionary = harvest.nodes[id]
		veg.set_fruit(bush.kind, bush.idx, fruit_on(harvest, id, Clock.day))
	if not harvest.gone.has(id): return
	_dirty = true
	var n: Dictionary = harvest.nodes[id]
	_shaking.erase(id)
	_shrunk.erase(id)
	var who := _worker_of(id)
	if who == null: return   # se cargó de una partida: ya estaba talado, sin animación
	if n.tipo == "arbol": _fall(n, who)
	elif n.tipo == "roca": _crumble(n)

## Quién está trabajando ese nodo ahora (el que lo taló, en el mismo cuadro del "take").
func _worker_of(id: int) -> Person:
	if people == null: return null
	for p in people.all():
		if p.walking: continue
		var st: Dictionary = p.current_step()
		if st.get("k") == "trabajar" and SaveGame.whole(st, "nodo", -1) == id: return p
	return null

# ── El árbol que cae ─────────────────────────────────────────────────────────

func _fall(n: Dictionary, who: Person) -> void:
	var base := veg.base_of(n.kind, n.idx)
	var node := _copy_of(n.kind, base)
	if node == null: return
	var away := Vector3(base.origin.x - who.position.x, 0.0, base.origin.z - who.position.z)
	away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
	_falling.append({"node": node, "t": 0.0, "axis": Vector3.UP.cross(away).normalized(), "base": base, "dir": away, "dust": false})
	stats.falls += 1

## Una copia suelta del modelo (las mismas mallas que el MultiMesh) en `xf`.
func _copy_of(kind: String, xf: Transform3D) -> Node3D:
	var parts: Array = veg.parts_of(kind)
	if parts.is_empty(): return null
	var root := Node3D.new()
	root.name = "Cae_" + kind
	add_child(root)
	root.transform = xf
	for part in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		root.add_child(mi)
	return root

## Cómo va cayendo (puro): el ángulo en grados a los `t` segundos. Acelera como algo que se
## vuelca (cuadrático), pega, rebota un poco y queda.
static func fall_angle(t: float) -> float:
	if t <= 0.0: return 0.0
	if t < FALL_S: return FALL_DEG * pow(t / FALL_S, 2.0)
	var k := t - FALL_S
	return FALL_DEG - 5.0 * absf(sin(k * 9.0)) * exp(-k * 5.0)

# ── La roca que se parte ─────────────────────────────────────────────────────

func _crumble(n: Dictionary) -> void:
	var base := veg.base_of(n.kind, n.idx)
	var s0 := 1.0 - ROCK_SHRINK
	var node := _copy_of(n.kind, Transform3D(base.basis.scaled(Vector3.ONE * s0), base.origin))
	if node == null: return
	_crumbling.append({"node": node, "t": 0.0, "base": base, "s0": s0})
	_burst(Vector3(n.get("c", n.pos).x, n.pos.y + 0.4, n.get("c", n.pos).z), "roca", Vector3.UP, 2)
	stats.crumbles += 1

# ── Cada cuadro ──────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		_rebuild_leftovers()
	for f in _falling.duplicate():
		f.t += delta
		var node: Node3D = f.node
		var base: Transform3D = f.base
		var a := deg_to_rad(fall_angle(f.t))
		var sink := 0.0
		if f.t > FALL_S + LIE_S: sink = clampf((f.t - FALL_S - LIE_S) / SINK_S, 0.0, 1.0)
		node.transform = Transform3D(Basis(f.axis, a) * base.basis, base.origin + Vector3.DOWN * sink * 1.6)
		if not f.dust and f.t >= FALL_S:   # pegó contra el suelo: hojas y polvo donde cae la copa
			f.dust = true
			_burst(base.origin + f.dir * 3.2 + Vector3.UP * 0.4, "hojas", Vector3.UP, 3)
		if f.t > FALL_S + LIE_S + SINK_S:
			node.queue_free()
			_falling.erase(f)
	for c in _crumbling.duplicate():
		c.t += delta
		var k := clampf(c.t / CRUMBLE_S, 0.0, 1.0)
		var base: Transform3D = c.base
		var s: float = lerpf(c.s0, 0.02, k * k)
		(c.node as Node3D).transform = Transform3D(base.basis.scaled(Vector3.ONE * s), base.origin + Vector3.DOWN * k * 0.3)
		if k >= 1.0:
			(c.node as Node3D).queue_free()
			_crumbling.erase(c)
	_pose_worked(delta)

## Las rocas que están picando se achican con el trabajo; el árbol que tiene un sacudón se mueve.
func _pose_worked(delta: float) -> void:
	var worked := {}
	if people:
		for p in people.all():
			if p.walking: continue
			var st: Dictionary = p.current_step()
			if st.get("k") != "trabajar": continue
			var id := SaveGame.whole(st, "nodo", -1)
			if id < 0 or id >= harvest.nodes.size() or harvest.gone.has(id) or harvest.nodes[id].tipo != "roca": continue
			var prog := clampf(p.step_t / maxf(SaveGame.num(st, "s", 1.0), 0.1), 0.0, 1.0)
			worked[id] = maxf(worked.get(id, 0.0), prog)
	for id in worked:
		var f: float = 1.0 - ROCK_SHRINK * float(worked[id])
		if absf(f - float(_shrunk.get(id, 1.0))) > 0.004:
			_shrunk[id] = f
			veg.pose_instance(harvest.nodes[id].kind, harvest.nodes[id].idx, Basis(), f)
	for id in _shrunk.keys():   # la dejaron a medias: vuelve entera (el trabajo no se guarda)
		if worked.has(id): continue
		_shrunk.erase(id)
		if not harvest.gone.has(id): veg.pose_instance(harvest.nodes[id].kind, harvest.nodes[id].idx, Basis(), 1.0)
	for id in _shaking.keys():
		var left: float = _shaking[id] - delta
		var n: Dictionary = harvest.nodes[id]
		if left <= 0.0 or harvest.gone.has(id):
			_shaking.erase(id)
			if not harvest.gone.has(id): veg.pose_instance(n.kind, n.idx, Basis())
			continue
		_shaking[id] = left
		var k := left / SHAKE_S
		veg.pose_instance(n.kind, n.idx, Basis(_shake_axis[id], deg_to_rad(SHAKE_DEG) * sin(k * PI * 3.0) * k))

# ── Los golpes ───────────────────────────────────────────────────────────────

## Un golpe que pega (PeopleView.hit): astillas del árbol, esquirlas de la roca, virutas de la
## obra; el árbol se sacude.
func on_hit(p: Person) -> void:
	if p.walking: return
	var st: Dictionary = p.current_step()
	var look := Plan.facing(st)
	if look == Vector2.INF: return
	var to := Vector3(look.x - p.position.x, 0.0, look.y - p.position.z)
	var dist := to.length()
	if dist < 0.01: return
	var dir := to / dist
	var back := -dir + Vector3.UP * 0.8
	stats.hits += 1
	match st.get("k"):
		"trabajar":
			var id := SaveGame.whole(st, "nodo", -1)
			if id < 0 or id >= harvest.nodes.size(): return
			var n: Dictionary = harvest.nodes[id]
			if n.tipo == "arbol":
				_burst(Vector3(n.pos.x, 0.0, n.pos.z) - dir * 0.22 + Vector3.UP * (_ground(n.pos) + 0.75), "arbol", back, 1)
				_shaking[id] = SHAKE_S
				_shake_axis[id] = Vector3.UP.cross(dir).normalized()
			elif n.tipo == "roca":
				var c: Vector3 = n.get("c", n.pos)
				var e := Harvest.edge(n, -dir) * float(_shrunk.get(id, 1.0))
				_burst(Vector3(c.x, 0.0, c.z) - dir * e + Vector3.UP * (_ground(c) + 0.25), "roca", back, 1)
		"construir":
			_burst(p.position + dir * 0.9 + Vector3.UP * 0.5, "obra", back, 1)
		"partir":   # el tronco en el tajo (11a)
			_burst(Vector3(look.x, 0.0, look.y) + Vector3.UP * (_ground(p.position) + 0.55), "arbol", back, 1)

func _ground(at: Vector3) -> float:
	return terrain.ground_height(at.x, at.z) if terrain else at.y

## Un puñado de partículas (de las que se reusan) en `at`, saliendo hacia `dir`. `size` 1 es un
## golpe; 2 y 3, la roca que se parte y el árbol que pega contra el suelo.
func _burst(at: Vector3, what: String, dir: Vector3, size: int) -> void:
	var cp: CPUParticles3D = _chips[_chip_i]
	_chip_i = (_chip_i + 1) % _chips.size()
	cp.global_position = at
	cp.direction = dir.normalized()
	var leaves := what == "hojas"
	cp.amount = [8, 8, 18, 26][clampi(size, 0, 3)]
	cp.color = Color("6f8a3a") if leaves else CHIPS.get(what, CHIPS["obra"])
	cp.spread = 70.0 if size == 1 else 160.0
	cp.initial_velocity_min = 1.6 if size == 1 else 1.0
	cp.initial_velocity_max = 3.2 if size == 1 else 2.6
	cp.scale_amount_min = 0.6 if size == 1 else 0.9
	cp.scale_amount_max = 1.2 if size == 1 else (2.4 if leaves else 1.8)
	cp.restart()
	cp.emitting = true

func _make_chips() -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.name = "Astillas"
	cp.one_shot = true
	cp.emitting = false
	cp.explosiveness = 0.95
	cp.lifetime = 0.7
	cp.local_coords = false
	cp.gravity = Vector3(0, -9.0, 0)
	cp.angular_velocity_min = -540.0
	cp.angular_velocity_max = 540.0
	cp.damping_min = 0.5
	cp.damping_max = 1.5
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.02, 0.035)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	box.material = mat
	cp.mesh = box
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cp)
	return cp

# ── Tocones y piedritas ──────────────────────────────────────────────────────

## Lo que queda de cada árbol talado y de cada roca picada (puro con los datos): [[tipo,
## Transform3D], …]. El tocón va al pie del árbol, girado y del tamaño de su tronco; las
## piedritas, desparramadas en la huella de la roca. Lo que cae adentro de `clear` ([centro,
## radio]: las obras) no va.
static func leftovers(h: Harvest, base_of: Callable, clear: Array) -> Array:
	var out: Array = []
	for id in h.gone:
		var n: Dictionary = h.nodes[id]
		var at: Vector3 = n.get("c", n.pos)
		var hidden := false
		for c in clear:
			var r_c := float(c[1])
			if Vector2(at.x - c[0].x, at.z - c[0].z).length_squared() < r_c * r_c:
				hidden = true
				break
		if hidden: continue
		var seed := int(id) * 7919 + 17
		var base: Transform3D = base_of.call(n.kind, n.idx)
		if n.tipo == "arbol":
			var s := stump_size(String(n.kind)) * base.basis.get_scale().x
			var yaw := fposmod(float(seed) * 0.618, 1.0) * TAU
			out.append([STUMP_KIND, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(n.pos.x, n.pos.y - 0.04, n.pos.z))])
		elif n.tipo == "roca":
			var count := 3 + seed % 3
			for k in count:
				var a := fposmod(float(seed + k * 131) * 0.618, 1.0) * TAU
				var rr := 0.35 + fposmod(float(seed + k * 57) * 0.371, 1.0) * 0.55
				var dir := Vector3(cos(a), 0.0, sin(a))
				var e := Harvest.edge(n, dir) * rr
				var s2 := 1.2 + fposmod(float(seed + k * 29) * 0.53, 1.0) * 1.3
				var q := Vector3(at.x, n.pos.y, at.z) + dir * e
				out.append([RUBBLE_KINDS[(seed + k) % 2], Transform3D(Basis(Vector3.UP, a * 2.3).scaled(Vector3.ONE * s2), q)])
	return out

## De qué tamaño es el tocón de cada árbol (puro): el modelo del tocón mide 1,23 m con las
## raíces; el abedul tiene el tronco fino, el roble grueso, y los chicos menos.
static func stump_size(kind: String) -> float:
	var sp := 0.34 if kind.begins_with("birch") else (0.52 if kind.begins_with("oak") else 0.46)
	var cl := 1.0 if kind.ends_with("large") else (0.86 if kind.ends_with("medium") else 0.72)
	return sp * cl

func _rebuild_leftovers() -> void:
	var clear: Array = []
	if sites:
		for s in sites.sites:
			if Walls.is_wall(String(s.tipo)):   # la empalizada (7-dic): a lo largo
				clear.append_array(Sites.blockers_of(s, 0.8, "").map(func(c): return [c[0], c[1]]))
				continue
			clear.append([s.pos, maxf(Sites.cover_radius(s.tipo, s), Sites.clearing_radius(String(s.tipo)))])   # toda la huella que se limpia: la planta, la tierra pisada y las pilas (el revisor: el tocón asomaba en las esquinas)
	if roads:   # lo apisonado (13a): el tocón no asoma en el medio del camino
		for r in roads.roads:
			for t in r.tramos:
				if int(t.nivel) < 0: continue
				for i in Roads.samples_of(r.puntos, float(t.a), float(t.b)):
					if int(i) % 2 == 0: clear.append([r.puntos[int(i)], Roads.HALF + 0.8])
	var list := leftovers(harvest, veg.base_of, clear)
	var by_kind := {}
	for e in list:
		if not by_kind.has(e[0]): by_kind[e[0]] = []
		var xf: Transform3D = e[1]
		if terrain: xf.origin.y = terrain.ground_height(xf.origin.x, xf.origin.z) - (0.04 if e[0] == STUMP_KIND else 0.03)
		by_kind[e[0]].append(xf)
	stats.stumps = by_kind.get(STUMP_KIND, []).size()
	stats.rubble = list.size() - stats.stumps
	for kind in [STUMP_KIND] + RUBBLE_KINDS:
		if not _rubble_mm.has(kind): _rubble_mm[kind] = _make_mm(kind)
		var xfs: Array = by_kind.get(kind, [])
		var parts: Array = veg.parts_of(kind)
		var mms: Array = _rubble_mm[kind]
		for k in mms.size():
			var mm: MultiMesh = (mms[k] as MultiMeshInstance3D).multimesh
			mm.instance_count = xfs.size()
			for i in xfs.size(): mm.set_instance_transform(i, (xfs[i] as Transform3D) * (parts[k][1] as Transform3D))

func _make_mm(kind: String) -> Array:
	var out: Array = []
	for part in veg.parts_of(kind):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = part[0]
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Restos_" + kind
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == STUMP_KIND else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		out.append(mmi)
	return out
