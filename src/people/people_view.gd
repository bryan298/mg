class_name PeopleView
extends Node3D
## El dibujo de la gente por distancia (docs/ALDEANOS.md, 3.9). Lee los datos (People) y lo
## que hace cada uno (PeopleSim); nunca decide nada.
##   - CERCA: los NEAR_MAX más cercanos a la cámara (a menos de NEAR_IN m) con su modelo de
##     bloques y esqueleto de verdad (AnimationPlayer): es lo que después lleva los pies sobre
##     el terreno y las capas de cansancio y frío. Sin nombres arriba (pedido del usuario: el
##     nombre va en la carta del aldeano, paso 8.1); la vida, en HealthBars.
##   - LEJOS: todos los demás, con UN MultiMesh por modelo (chico, adulto o anciano, por sexo)
##     y la animación horneada en una textura de huesos (BoneBake + people_far.gdshader).
## Las dos capas usan el mismo tiempo de animación por persona (el de juego), así al pasar de
## una a otra no salta la pose; y el mismo aspecto (pelo, piel y ropa de cada uno).

const MODELS := {
	"m_nino": "res://assets/characters/aldeano_nino_bloques.glb", "f_nino": "res://assets/characters/aldeana_nino_bloques.glb",
	"m_adulto": "res://assets/characters/aldeano_bloques.glb", "f_adulto": "res://assets/characters/aldeana_bloques.glb",
	"m_anciano": "res://assets/characters/aldeano_anciano_bloques.glb", "f_anciano": "res://assets/characters/aldeana_anciano_bloques.glb",
}
const ANIM_WALK := "Walking_4"
const ANIM_IDLE := "Idle_3"
const ANIM_TAKE := "Take_2"        ## agarrar de la pila, subir el balde (paso 8.1)
const ANIM_EAT := "comer"          ## comer, tomar
const ANIM_CHOP := "talar"         ## talar y picar (9.1)
const ANIMS := [ANIM_WALK, ANIM_IDLE, ANIM_TAKE, ANIM_EAT, ANIM_CHOP]
const LOOPED := [ANIM_WALK, ANIM_IDLE, ANIM_EAT, ANIM_CHOP]   ## agarrar se hace una vez
const NEAR_MAX: int = 24           ## cuántos con esqueleto, como mucho
## Lo que llevan (9.1), de cerca: el tronco o la piedra al hombro, la canasta o la ración en la
## mano. Colgado del hueso, así sigue al cuerpo; el ajuste se calcula sobre la pose de caminar.
const SHOULDER_BONE := "mixamorigRightShoulder"
const HAND_BONE := "mixamorigRightHand"
const CARRY_COLORS := {"madera": Color("6b4a2e"), "piedra": Color("c7bda9"), "bayas": Color("94603a"),
	"galleta": Color("dcb878"), "pescado": Color("a9aeab"), "queso": Color("eec35c"), "manzanas": Color("b8312a")}
const NEAR_IN: float = 38.0        ## a menos de esto de la cámara, pasa a la capa de cerca
const NEAR_OUT: float = 46.0       ## y vuelve a la de lejos recién pasado esto (que no parpadee)
const TURN_RATE: float = 8.0       ## qué tan rápido gira hacia donde camina (por segundo)
const SHIVER_M: float = 0.018      ## cuánto tiembla el que tirita de frío (paso 8.2)
## En qué parte del golpe pega el hacha, el pico o el martillo (medido en "talar": la mano baja
## de 1,7 a 0,8 m entre los 0,35 y los 0,55 s de su segundo). Ahí saltan las astillas.
const HIT_AT: float = 0.52

signal hit(p: Person)              ## un golpe que pega, de alguien que se ve de cerca (FellingView)

var people: People = null
var sim: PeopleSim = null
var terrain: TerrainData = null
var force_tier := ""               ## para las sondas: "cerca" o "lejos" para todos
var stats := {"near": 0, "far": 0, "us": 0, "frames": 0, "bake_ms": 0}
var _state := {}                   ## id → Pose

## Cómo se dibuja cada uno (lo que cambia por día, guardado; la animación y el giro, cada cuadro).
class Pose extends RefCounted:
	var anim := ANIM_IDLE
	var t := 0.0
	var yaw := 0.0
	var day := -1
	var key := ""
	var code := 0
	var s := 1.0
	var rate := 1.0
	var px := INF
	var pz := INF
	var y := 0.0
	var tri: Array = []        ## la cara del suelo donde está parado (para no buscarla cada vez)
	var d := 0.0
	var hidden := false        ## adentro de la carpa: no se dibuja
	var play := 1.0            ## a qué velocidad va la animación quieta (agarrar de la pila, más rápido)
	var looped := true         ## la animación va en bucle (todas menos agarrar)
	var last_ph := -1.0        ## por dónde iba el golpe en el cuadro anterior (para saber cuándo pega)
var _take_end: float = 4.7         ## dónde termina "agarrar" (el largo de la animación)
var _chop_len: float = 1.0         ## lo que dura un golpe ("talar")
var _near := {}                    ## id → cuerpo {node, anim, mesh, key, code}
var _pool := {}                    ## clave de modelo → cuerpos libres
var _scenes := {}
var _travel := {}                  ## clave de modelo → m/s (en unidades del modelo) a los que camina sin patinar
var _bakes := {}                   ## clave de modelo → BoneBake.bake(...)
var _mm := {}                      ## clave de modelo → MultiMeshInstance3D
var _mats := {}                    ## "clave|aspecto" → materiales teñidos de cada superficie
var _bufs := {}                    ## clave de modelo → los números del MultiMesh (se reusan)

func setup(p_people: People, p_sim: PeopleSim, p_terrain: TerrainData) -> void:
	people = p_people
	sim = p_sim
	terrain = p_terrain
	people.changed.connect(rebuild)
	people.removed.connect(func(id: int):
		_release(id)
		_state.erase(id))
	rebuild()

func rebuild() -> void:
	for id in _near.keys(): _release(id)
	_state.clear()

## Qué se trabaja en un paso "trabajar" (para el hacha o el pico): "roca" si el texto lo dice.
static func harvest_type(st: Dictionary) -> String:
	return "roca" if "pica" in String(st.get("que", "")) else "arbol"

## Qué animación le toca (puro): caminando, caminar; agarrando, agarrar; comiendo, comer; al
## pozo, primero sube el balde (agarrar) y después toma (comer); si no, quieto.
static func anim_for(walking: bool, st: Dictionary, step_t: float) -> String:
	if walking: return ANIM_WALK
	match st.get("k", ""):
		"tomar": return ANIM_TAKE
		"comer": return ANIM_EAT
		"beber": return ANIM_TAKE if step_t < PeopleBalance.PULL_S else ANIM_EAT
		"trabajar": return ANIM_TAKE if st.get("anim") == ANIM_TAKE else ANIM_CHOP
		"dejar", "entregar": return ANIM_TAKE
		"construir": return ANIM_CHOP
	return ANIM_IDLE

## Qué modelo le toca: sexo y etapa ("f_nino").
static func model_key(p: Person, day: float) -> String:
	return "%s_%s" % [p.sex, p.stage(day)]

## El aspecto en un número para el shader (puro): pelo·64 + piel·8 + ropa.
static func look_code(look: Array) -> int:
	return int(look[0]) * 64 + int(look[1]) * 8 + int(look[2])

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else Vector3.INF
	var day: int = Clock.day
	var list: Array = people.all()
	# 1. Estado de cada uno: lo que cambia una vez por día (modelo, aspecto, tamaño, paso) se
	#    guarda; la animación y el giro avanzan con el tiempo de juego (el mismo en las capas)
	var near_cand: Array = []
	for p in list:
		var st: Pose = _state.get(p.id)
		if st == null:
			st = Pose.new()
			st.t = float(p.id) * 0.37
			_state[p.id] = st
		if st.day != day:
			st.day = day
			st.key = model_key(p, day)
			st.code = look_code(p.look_now(day))
			var a := Person.age_scale(p.age(day))
			st.s = PeopleBalance.MODEL_SCALE * a
			_scene(st.key)
			# El paso acompaña la velocidad: el modelo, a su tamaño, camina a `_travel` × escala
			# (por m/s: la velocidad de cada cuadro la pone p.speed, que baja cansado)
			st.rate = 1.0 / maxf(_travel[st.key] * st.s * p.build.x, 0.1)
		var walking: bool = p.walking
		var cur: Dictionary = {} if walking else p.current_step()   # quien camina, camina: no hace falta mirar el paso
		var want := ANIM_WALK if walking else anim_for(false, cur, p.step_t)
		if st.anim != want:
			st.anim = want
			st.t = 0.0
		# Agarrar se hace una vez, sin volver a empezar, y entera en lo que dura el paso (de la
		# pila es más rápido que subir el balde): se agacha Y se levanta
		st.play = _take_end / maxf(SaveGame.num(cur, "s", _take_end), 0.5) if want == ANIM_TAKE and cur.get("k") in ["tomar", "dejar", "trabajar"] else 1.0
		if want == ANIM_TAKE: st.t = minf(st.t + delta * st.play, _take_end)
		else: st.t += delta * (st.rate * p.speed if walking else 1.0)
		if walking and p.heading != Vector3.ZERO:
			st.yaw = lerp_angle(st.yaw, atan2(p.heading.x, p.heading.z), clampf(delta * TURN_RATE, 0.0, 1.0))
		elif not walking:
			var f := Plan.facing(cur)   # mira la pila o el pozo mientras agarra o toma
			if f != Vector2.INF and Vector2(f.x - p.position.x, f.y - p.position.z).length() > 0.2:
				st.yaw = lerp_angle(st.yaw, atan2(f.x - p.position.x, f.y - p.position.z), clampf(delta * TURN_RATE * 0.6, 0.0, 1.0))
		st.hidden = not walking and cur.get("k") in ["dormir", "abrigarse"]
		st.looped = want != ANIM_TAKE
		var pos: Vector3 = p.position
		if absf(pos.x - st.px) > 0.005 or absf(pos.z - st.pz) > 0.005:
			st.px = pos.x
			st.pz = pos.z
			st.y = _ground(pos, st)   # el suelo que se ve
		var dx: float = pos.x - cam_pos.x
		var dz: float = pos.z - cam_pos.z
		st.d = sqrt(dx * dx + dz * dz) if cam else 0.0
		if force_tier == "" and not st.hidden and st.d < (NEAR_OUT if _near.has(p.id) else NEAR_IN): near_cand.append(p)
	# 2. Quiénes van cerca: los más cercanos, hasta NEAR_MAX
	var want_near := {}
	if force_tier == "cerca":
		for p in list:
			if not _state[p.id].hidden: want_near[p.id] = true
	elif force_tier == "":
		near_cand.sort_custom(func(a, b): return _state[a.id].d < _state[b.id].d)
		for i in mini(near_cand.size(), NEAR_MAX): want_near[near_cand[i].id] = true
	for id in _near.keys():
		if not want_near.has(id) or people.get_person(id) == null: _release(id)
	# 3. Cerca: esqueletos. 4. Lejos: un MultiMesh por modelo
	var far_by_key := {}
	var shown := 0
	for p in list:
		var st: Pose = _state[p.id]
		if st.hidden: continue   # durmiendo en su carpa
		shown += 1
		if want_near.has(p.id):
			var body: Dictionary = _near.get(p.id, {})
			if not body.is_empty() and (body.key != st.key or body.code != st.code):
				_release(p.id)
				body = {}
			if body.is_empty(): body = _acquire(p, st.key, st.code)
			_place_near(p, body, cam_pos)
			if st.anim == ANIM_CHOP:
				var ph := fposmod(st.t, _chop_len) / _chop_len
				if st.last_ph >= 0.0 and st.last_ph < HIT_AT and ph >= HIT_AT: hit.emit(p)
				st.last_ph = ph
			else:
				st.last_ph = -1.0
		else:
			if not far_by_key.has(st.key): far_by_key[st.key] = []
			far_by_key[st.key].append(p)
	for key in MODELS:
		_draw_far(key, far_by_key.get(key, []))
	stats.near = _near.size()
	stats.far = shown - _near.size()
	stats.us += Time.get_ticks_usec() - t0
	stats.frames += 1

## La altura del suelo que se ve bajo una persona (TerrainFacets), empezando por su última cara.
func _ground(pos: Vector3, st: Pose) -> float:
	if terrain == null: return pos.y
	if terrain.facets == null: return terrain.ground_height(pos.x, pos.z)
	var r := terrain.facets.height_hint(pos.x, pos.z, st.tri)
	st.tri = r[1]
	return terrain.ground_height(pos.x, pos.z) if is_nan(r[0]) else r[0]

## Dónde y cómo se dibuja (el paso acompaña la velocidad: `st.rate`, guardado por día).
func _transform(p: Person, st: Pose) -> Transform3D:
	var s: float = st.s
	return Transform3D(Basis(Vector3.UP, st.yaw).scaled(Vector3(s * p.build.y, s * p.build.x, s * p.build.y)), Vector3(p.position.x, st.y, p.position.z))

# ── Cerca ────────────────────────────────────────────────────────────────────

func _acquire(p: Person, key: String, code: int) -> Dictionary:
	var pool: Array = _pool.get(key, [])
	var body: Dictionary = pool.pop_back() if not pool.is_empty() else _new_body(key)
	body.code = code
	var node: Node3D = body.node
	node.visible = true
	_tint(body, key, code)
	var st: Pose = _state[p.id]
	var ap: AnimationPlayer = body.anim
	ap.play(st.anim)
	ap.seek(fposmod(st.t, ap.get_animation(st.anim).length), true)
	_near[p.id] = body
	return body

func _release(id: int) -> void:
	var body: Dictionary = _near.get(id, {})
	if body.is_empty(): return
	_near.erase(id)
	var st: Pose = _state.get(id)
	var ap: AnimationPlayer = body.anim
	if st != null and ap.current_animation == st.anim: st.t = ap.current_animation_position
	(body.node as Node3D).visible = false
	if not _pool.has(body.key): _pool[body.key] = []
	_pool[body.key].append(body)

func _new_body(key: String) -> Dictionary:
	var node: Node3D = _scene(key).instantiate()
	add_child(node)
	var body := {"node": node, "anim": node.find_children("*", "AnimationPlayer", true, false)[0],
		"mesh": node.find_children("*", "MeshInstance3D", true, false)[0], "key": key, "code": -1, "carry": ""}
	_add_carry_slots(body)
	return body

## Dos lugares para lo que lleva: el hombro (tronco, piedra) y la mano (canasta, ración). El
## ajuste se mide con el cuerpo en la pose de caminar (la de reposo del modelo va inclinada).
func _add_carry_slots(body: Dictionary) -> void:
	var sks: Array = (body.node as Node).find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return
	var sk: Skeleton3D = sks[0]
	var ap: AnimationPlayer = body.anim
	ap.play(ANIM_WALK)
	ap.seek(0.0, true)
	for slot in [["hombro", SHOULDER_BONE], ["mano", HAND_BONE]]:
		var bi := sk.find_bone(slot[1])
		if bi < 0: continue
		var att := BoneAttachment3D.new()
		att.bone_name = slot[1]
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		att.add_child(mi)
		var pose := sk.get_bone_global_pose(bi)
		var want := Transform3D(Basis(), pose.origin + (Vector3(0.0, 0.13, 0.0) if slot[0] == "hombro" else Vector3(0.0, -0.08, 0.04)))
		mi.transform = pose.affine_inverse() * want
		mi.visible = false
		body[slot[0]] = mi

## Muestra lo que lleva (o nada): tronco o piedra al hombro, canasta o ración en la mano; y
## mientras tala o pica, el hacha o el pico en la mano.
func _show_carry(body: Dictionary, kind: String, n: int, tool: String = "") -> void:
	if tool != "":
		kind = tool
		n = 1
	var want := "%s:%d:%s" % [kind, mini(n, 2), tool]
	if body.get("carry", "") == want: return
	body.carry = want
	var sh: MeshInstance3D = body.get("hombro")
	var hd: MeshInstance3D = body.get("mano")
	if sh == null or hd == null: return
	sh.visible = kind in ["madera", "piedra"]
	hd.visible = kind != "" and not sh.visible
	if sh.visible: sh.mesh = _carry_mesh(kind)
	if hd.visible: hd.mesh = _tool_mesh(kind) if kind in ["hacha", "pico", "martillo"] else _carry_mesh("canasta" if n > 1 else kind)

## El hacha o el pico (9.1): el mango sale del puño hacia adelante y la cabeza va en la punta.
func _tool_mesh(kind: String) -> Mesh:
	if _carry_meshes.has(kind): return _carry_meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("7a5634").srgb_to_linear()
	var iron := Color("5b5b5e").srgb_to_linear()
	_box_into(st, Vector3(0.0, 0.0, 0.32), Vector3(0.045, 0.045, 0.78), wood)   # el mango, de 0.78 m
	if kind == "hacha":
		_box_into(st, Vector3(0.0, -0.08, 0.66), Vector3(0.035, 0.2, 0.14), iron)   # la hoja, para abajo
	elif kind == "martillo":
		_box_into(st, Vector3(0.0, 0.0, 0.7), Vector3(0.09, 0.16, 0.09), wood)       # un mazo de madera
	else:
		_box_into(st, Vector3(0.0, 0.0, 0.68), Vector3(0.04, 0.42, 0.05), iron)     # el pico, de punta a punta
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	st.set_material(mat)
	var m := st.commit()
	_carry_meshes[kind] = m
	return m

static func _box_into(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)], [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)], [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)], [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]]
	for f in faces:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(c + (f[k] as Vector3) * h)

var _carry_meshes := {}
func _carry_mesh(kind: String) -> Mesh:
	if _carry_meshes.has(kind): return _carry_meshes[kind]
	if kind == "piedra":   # una piedra de verdad (la del suelo, gris), no una caja del color de la piel
		var stone := _stone_mesh()
		if stone:
			_carry_meshes[kind] = stone
			return stone
	var mat := StandardMaterial3D.new()
	mat.albedo_color = CARRY_COLORS.get(kind, CARRY_COLORS["bayas"]).srgb_to_linear()
	mat.roughness = 0.9
	var m: PrimitiveMesh
	match kind:
		"madera":   # un tronco de 1,1 m a lo largo del cuerpo (de adelante hacia atrás)
			var c := CylinderMesh.new()
			c.top_radius = 0.09
			c.bottom_radius = 0.1
			c.height = 1.1
			c.radial_segments = 7
			c.rings = 1
			m = c
		"canasta":
			var c := CylinderMesh.new()
			c.top_radius = 0.15
			c.bottom_radius = 0.11
			c.height = 0.17
			c.radial_segments = 8
			c.rings = 1
			m = c
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.13, 0.08, 0.1)
			m = b
	m.material = mat
	if kind == "madera":   # acostado: el eje del cilindro (Y) va hacia adelante (Z)
		var am := ArrayMesh.new()
		var arr := m.get_mesh_arrays()
		var rot := Basis(Vector3.RIGHT, PI * 0.5)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in vs.size():
			vs[i] = rot * vs[i]
			ns[i] = rot * ns[i]
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_TANGENT] = null
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, mat)
		_carry_meshes[kind] = am
		return am
	_carry_meshes[kind] = m
	return m

## La piedra que se lleva al hombro: la piedrita del suelo (piedra_chica_a) agrandada, con su
## material de roca. Se mira contra la cabeza: tiene que leerse gris, no piel.
func _stone_mesh() -> Mesh:
	var path := "res://assets/ground/salmar/piedra_chica_a.glb"
	if not ResourceLoader.exists(path): return null
	var n: Node = (load(path) as PackedScene).instantiate()
	var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
	var out: Mesh = null
	if not mis.is_empty():
		var src: Mesh = (mis[0] as MeshInstance3D).mesh
		var am := ArrayMesh.new()
		var k := 1.0   # 0,41 × 0,2 × 0,39 m
		# Afuera del hombro derecho (el derecho es −x en el modelo, que mira a +z): en el hueso
		# quedaba adentro de la cabeza, que es ancha
		var off := Vector3(-0.21, 0.1, 0.0)
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in vs.size(): vs[i] = vs[i] * k + off
			arr[Mesh.ARRAY_VERTEX] = vs
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("a9a7ab") if si == 0 else Color("858388")   # el gris lila de las rocas del suelo
			mat.roughness = 0.95
			am.surface_set_material(si, mat)
		out = am
	n.free()
	return out

func _place_near(p: Person, body: Dictionary, cam_pos: Vector3) -> void:
	var st: Pose = _state[p.id]
	var xf := _transform(p, st)
	if not p.walking and Needs.value(p, Needs.WARMTH) < PeopleBalance.COLD:   # tirita (paso 8.2)
		var k := float(Time.get_ticks_msec()) * 0.001 * 47.0 + float(p.id)
		xf.origin += xf.basis.x.normalized() * sin(k) * SHIVER_M
	(body.node as Node3D).transform = xf
	var cur := p.current_step() if not p.walking else {}
	var tool := ""
	if cur.get("k") == "trabajar" and cur.get("anim") == ANIM_CHOP:
		tool = "pico" if harvest_type(cur) == "roca" else "hacha"
	elif cur.get("k") == "construir":
		tool = "martillo"
	_show_carry(body, p.carry, p.carry_n, tool)
	var ap: AnimationPlayer = body.anim
	if ap.current_animation != st.anim:
		ap.play(st.anim, 0.2)
		if st.anim == ANIM_TAKE: ap.seek(st.t, true)
	ap.speed_scale = st.rate * p.speed if st.anim == ANIM_WALK else st.play

## Tiñe pelo, piel y ropa con el aspecto de la persona (materiales compartidos por aspecto).
func _tint(body: Dictionary, key: String, code: int) -> void:
	var mi: MeshInstance3D = body.mesh
	var ck := "%s|%d" % [key, code]
	if not _mats.has(ck):
		var hair: int = code / 64
		var skin: int = (code / 8) % 8
		var clothes: int = code % 8
		var mats: Array = []
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			var role := BoneBake.role_of(base.resource_name if base else "")
			if role == BoneBake.ROLE_KEEP or not base is BaseMaterial3D:
				mats.append(null)
				continue
			var m: BaseMaterial3D = base.duplicate()
			m.albedo_color = [Color.WHITE, PeopleBalance.SKIN[skin], PeopleBalance.HAIR[hair], PeopleBalance.CLOTHES[clothes]][role]
			mats.append(m)
		_mats[ck] = mats
	var list: Array = _mats[ck]
	for i in list.size(): mi.set_surface_override_material(i, list[i])

func _scene(key: String) -> PackedScene:
	if not _scenes.has(key):
		var sc: PackedScene = load(MODELS[key])
		# Caminar y estar quieto van en bucle (el modelo las trae sin bucle), y caminar va en el
		# lugar (BoneBake.in_place): el avance lo pone la persona, no la animación
		var probe: Node = sc.instantiate()
		_travel[key] = 1.0
		for ap in probe.find_children("*", "AnimationPlayer", true, false):
			for a in ANIMS:
				if not (ap as AnimationPlayer).has_animation(a): continue
				var anim := (ap as AnimationPlayer).get_animation(a)
				anim.loop_mode = Animation.LOOP_LINEAR if a in LOOPED else Animation.LOOP_NONE
				if a == ANIM_TAKE: _take_end = anim.length - 0.05
				if a == ANIM_CHOP: _chop_len = maxf(anim.length, 0.1)
				var v := BoneBake.in_place(anim)
				if a == ANIM_WALK: _travel[key] = v
		probe.free()
		_scenes[key] = sc
	return _scenes[key]

# ── Lejos ────────────────────────────────────────────────────────────────────

func _draw_far(key: String, list: Array) -> void:
	var mmi: MultiMeshInstance3D = _mm.get(key)
	if list.is_empty():
		if mmi: mmi.multimesh.visible_instance_count = 0
		return
	if mmi == null: mmi = _make_far(key)
	var mm := mmi.multimesh
	if mm.instance_count < list.size():
		mm.instance_count = ((list.size() + 63) / 64) * 64
		_bufs.erase(key)
	var buf: PackedFloat32Array = _bufs.get(key, PackedFloat32Array())
	if buf.size() != mm.instance_count * 16:
		buf.resize(mm.instance_count * 16)
	var rows_of: Dictionary = _bakes[key].rows
	var o := 0
	for p in list:
		var st: Pose = _state[p.id]
		var c := cos(st.yaw)
		var sn := sin(st.yaw)
		var sh: float = st.s * p.build.y   # ancho
		var sv: float = st.s * p.build.x   # alto
		var info: Array = rows_of[st.anim]
		var count: int = info[1]
		var f := fposmod(st.t * BoneBake.FPS, float(count)) if st.looped else clampf(st.t * BoneBake.FPS, 0.0, float(count) - 1.001)
		var a := int(f)
		# Basis(UP, yaw) con escala: x = (c, 0, -s)·ancho, y = (0, 1, 0)·alto, z = (s, 0, c)·ancho
		buf[o] = c * sh; buf[o + 1] = 0.0; buf[o + 2] = sn * sh; buf[o + 3] = p.position.x
		buf[o + 4] = 0.0; buf[o + 5] = sv; buf[o + 6] = 0.0; buf[o + 7] = st.y
		buf[o + 8] = -sn * sh; buf[o + 9] = 0.0; buf[o + 10] = c * sh; buf[o + 11] = p.position.z
		buf[o + 12] = float(int(info[0]) + a)
		buf[o + 13] = float(int(info[0]) + (a + 1) % count)
		buf[o + 14] = float(st.code) + minf(f - a, 0.999)
		buf[o + 15] = 0.0
		o += 16
	_bufs[key] = buf
	mm.buffer = buf
	mm.visible_instance_count = list.size()

func _make_far(key: String) -> MultiMeshInstance3D:
	var t0 := Time.get_ticks_msec()
	var bake := BoneBake.bake(_scene(key), ANIMS, self)
	stats.bake_ms += Time.get_ticks_msec() - t0
	_bakes[key] = bake
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bake.mesh
	mm.instance_count = 64
	mm.visible_instance_count = 0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/people/people_far.gdshader")
	mat.set_shader_parameter("bones", bake.texture)
	mat.set_shader_parameter("hair_colors", PeopleBalance.HAIR.map(func(c): return Vector3(c.srgb_to_linear().r, c.srgb_to_linear().g, c.srgb_to_linear().b)))
	mat.set_shader_parameter("skin_colors", PeopleBalance.SKIN.map(func(c): return Vector3(c.srgb_to_linear().r, c.srgb_to_linear().g, c.srgb_to_linear().b)))
	mat.set_shader_parameter("clothes_colors", PeopleBalance.CLOTHES.map(func(c): return Vector3(c.srgb_to_linear().r, c.srgb_to_linear().g, c.srgb_to_linear().b)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Lejos_" + key
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	_mm[key] = mmi
	return mmi
