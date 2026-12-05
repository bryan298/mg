class_name WildlifeView
extends Node3D
## El dibujo de la fauna (paso 12a): cada animal con su modelo (tools/blender/salmar_fauna.py) donde
## está y para donde mira, inclinado con la pendiente, y la animación de lo que hace: pastar, quieto,
## alerta (la cabeza alta), caminar y correr al paso que va (las patas no patinan). Lejos de la cámara
## no se dibuja ni se anima. Solo lee: lo que hacen lo decide WildlifeRun.

const MODELS := {"ciervo": "res://assets/animals/ciervo.glb", "cierva": "res://assets/animals/cierva.glb", "lobo": "res://assets/animals/lobo.glb", "jabali": "res://assets/animals/jabali.glb"}
const DEN := "res://assets/buildings/salmar/guarida_lobo.glb"   ## la guarida (12c; salmar_caza.py), la boca a +Z
const WALLOW := "res://assets/buildings/salmar/revolcadero.glb"  ## el revolcadero del jabalí (12c-2; salmar_caza.py): el barro, la tierra hozada y la cama de ramas

## m/s a los que "caminar" y "correr" no patinan (salmar_fauna.py: zancada / ciclo de cada animación)
## (salmar_fauna.py: zancada / ciclo; medidos al cerrar el modelado, 5-dic)
const STRIDE := {"ciervo": {"caminar": 1.0, "correr": 5.0}, "cierva": {"caminar": 1.0, "correr": 5.0}, "lobo": {"caminar": 1.1, "trotar": 2.4, "correr": 5.5, "acechar": 0.5}, "jabali": {"caminar": 0.8, "correr": 4.0}}
const WALK_START: float = 0.25   ## m/s: desde acá camina (y deja debajo de WALK_STOP: sin parpadeos)
const WALK_STOP: float = 0.1
const RUN_FROM: float = 2.4      ## m/s: desde acá corre (y vuelve a caminar debajo de RUN_STOP)
const RUN_STOP: float = 1.8
const SHOW_M: float = 240.0      ## más lejos de la cámara, no se dibuja
const BLEND := {"correr": 0.25, "caminar": 0.3, "alerta": 0.35}
const BLEND_IDLE: float = 0.6
const ONE_SHOT := ["morir", "atacar", "aullar"]
const TABLE_H: float = 0.8       ## el cazado en la mesa de la cabaña (12b): a la altura del tablero (salmar_caza.py: "Mesa")

const TILT: float = 0.8          ## cuánto sigue la pendiente (1: toda)

var wildlife: Wildlife = null
var run: WildlifeRun = null
var terrain: TerrainData = null
var camera: Camera3D = null
var _bodies := {}                ## id → {node, anim, modelo, paso: "" | "caminar" | "correr"}
var _dead := {}                  ## los cazados (12b): id → {node, anim, modelo, cargado}
var _dens := {}                  ## las guaridas (12c): lugar → nodo
var _bite := {}                  ## lobo → s que le quedan a la animación de la mordida
var people_view: PeopleView = null   ## el hombro del que lo lleva
var shown: int = 0               ## cuántos se dibujan ahora (para las sondas)

func setup(p_wild: Wildlife, p_run: WildlifeRun, t: TerrainData) -> void:
	wildlife = p_wild
	run = p_run
	terrain = t

func _process(delta: float) -> void:
	if wildlife == null: return
	var cam := camera.global_position if camera else Vector3.INF
	shown = 0
	_draw_dens()
	for k in _bite.keys():
		_bite[k] = float(_bite[k]) - delta
		if float(_bite[k]) <= 0.0: _bite.erase(k)
	for id in wildlife.animals:
		var a: Dictionary = wildlife.animals[id]
		var b: Dictionary = _bodies.get(id, {})
		if b.is_empty():
			b = _make(a)
			_bodies[id] = b
		var node: Node3D = b.node
		var far := cam != Vector3.INF and Vector2(cam.x - a.pos.x, cam.z - a.pos.z).length() > SHOW_M
		node.visible = not far
		if far: continue
		shown += 1
		node.transform = Transform3D(_basis(a.pos, float(a.yaw)), a.pos)
		_animate(int(id), b, delta)
	for id in _bodies.keys():
		if not wildlife.animals.has(id):
			(_bodies[id].node as Node).queue_free()
			_bodies.erase(id)
	_draw_dead(cam, delta)

## Los cazados (12b): tendidos donde cayeron, de costado; al hombro del cazador, colgando (la animación
## "cargado"), cruzados sobre los hombros como en el panel BRINGING IT HOME; y en la mesa de la cabaña.
func _draw_dead(cam: Vector3, delta: float) -> void:
	for id in wildlife.carcasses:
		var c: Dictionary = wildlife.carcasses[id]
		var b: Dictionary = _dead.get(id, {})
		if b.is_empty():
			b = _make(c)
			b.cargado = null
			_dead[id] = b
		var node: Node3D = b.node
		var carried := int(c.por) >= 0
		if carried and people_view:
			var sh := people_view.shoulder_xf(int(c.por))
			if sh.origin == Vector3.INF: carried = false
			else:
				node.visible = true
				# Cruzado sobre los hombros: el cuerpo de costado a costado, la cabeza a su izquierda
				node.global_transform = Transform3D(sh.basis * Basis(Vector3.UP, PI * 0.5), sh.origin)   # "cargado": la panza que apoya está en el origen, el lomo a lo largo de +Z
		if not carried:
			var far := cam != Vector3.INF and Vector2(cam.x - c.pos.x, cam.z - c.pos.z).length() > SHOW_M
			node.visible = not far
			if far: continue
			var y: float = terrain.ground_height(c.pos.x, c.pos.z) + (TABLE_H if int(c.get("mesa", -1)) >= 0 else 0.0)
			node.transform = Transform3D(Basis(Vector3.UP, float(c.yaw)), Vector3(c.pos.x, y, c.pos.z))
		var ap: AnimationPlayer = b.anim
		var want := "cargado" if carried else "muerto"
		if b.cargado != carried:
			b.cargado = carried
			_lie(b, want)
		if ap: ap.advance(delta)
	for id in _dead.keys():
		if not wildlife.carcasses.has(id):
			(_dead[id].node as Node).queue_free()
			_dead.erase(id)

## El cuerpo en su pose (muerto o cargado); si el modelo no la trae, el de pie volcado de costado.
func _lie(b: Dictionary, want: String) -> void:
	var ap: AnimationPlayer = b.anim
	var node: Node3D = b.node
	var inner: Node3D = node.get_child(0) if node.get_child_count() > 0 else null
	if ap and ap.has_animation(want):
		ap.play(want, 0.0)
		ap.seek(0.0, true)
		if inner: inner.transform = Transform3D()
	elif inner:   # sin la pose: de costado
		if ap and ap.has_animation("quieto"): ap.play("quieto")
		inner.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.25, 0.0))



## Mirando a `yaw` (+Z adelante), inclinado con la pendiente de adelante hacia atrás y un poco de costado.
func _basis(pos: Vector3, yaw: float) -> Basis:
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(fwd.z, 0.0, -fwd.x)
	var hf := terrain.ground_height(pos.x + fwd.x * 0.7, pos.z + fwd.z * 0.7)
	var hb := terrain.ground_height(pos.x - fwd.x * 0.7, pos.z - fwd.z * 0.7)
	var hs := terrain.ground_height(pos.x + side.x * 0.3, pos.z + side.z * 0.3) - terrain.ground_height(pos.x - side.x * 0.3, pos.z - side.z * 0.3)
	var pitch := atan2(hf - hb, 1.4) * TILT
	var roll := atan2(hs, 0.6) * TILT * 0.5
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll)

func _animate(id: int, b: Dictionary, delta: float) -> void:
	var ap: AnimationPlayer = b.anim
	if ap == null: return
	var v := run.speed(id) if run else 0.0
	var st := run.state(id) if run else "quieto"
	var gait := gait_for(v, String(b.paso))
	if String(b.modelo) == "lobo" and gait != "":   # el lobo (12c): al acecho, bajo; volviendo, al trote
		if st == "acecha": gait = "acechar"
		elif gait == "correr" and v < 3.6: gait = "trotar"
	b.paso = gait
	var want := gait if gait != "" else idle_for(st)
	if _bite.has(id): want = "atacar"
	if not ap.has_animation(want): want = _fallback(ap, want)
	if want != "" and ap.assigned_animation != want:
		ap.play(want, float(BLEND.get(want, BLEND_IDLE)))
	var stride: Dictionary = STRIDE.get(b.modelo, {})
	ap.speed_scale = clampf(v / float(stride.get(want, 1.0)), 0.4, 1.6) if want in ["caminar", "correr"] else 1.0
	ap.advance(delta)

## Al paso que va (puro): "correr", "caminar" o "" (quieto). Con margen para no parpadear entre dos.
static func gait_for(v: float, was: String) -> String:
	if v > (RUN_STOP if was == "correr" else RUN_FROM): return "correr"
	if v > (WALK_STOP if was != "" else WALK_START): return "caminar"
	return ""

## Quieto, según lo que hace (puro).
static func idle_for(state: String) -> String:
	match state:
		"pasta": return "pastar"
		"alerta": return "alerta"
		"echado": return "echado"
		"acecha", "ataca": return "grunir"   # el lobo parado frente a su presa: el lomo erizado
		"hoza": return "hozar"               # el jabalí (12c-2): con el hocico en la tierra
		"grune", "carga": return "grunir"    # plantado, la crin erizada (cargando y frenado: igual)
	return "quieto"

## La mordida (WildlifeRun.bit): la animación de atacar, una vez.
func on_bite(wolf: int, _person: int, _dmg: float) -> void:
	_bite[wolf] = 0.6

## Las guaridas de lobos (12c), una vez por lugar: la cueva de rocas con la boca hacia el campamento; y los
## revolcaderos de jabalí (12c-2).
func _draw_dens() -> void:
	if not _dens.is_empty() or wildlife.places.is_empty(): return
	for pl in wildlife.places:
		if not String(pl.especie) in ["lobo", "jabali"]: continue
		var path := DEN if String(pl.especie) == "lobo" else WALLOW
		var n: Node3D = (load(path) as PackedScene).instantiate() if ResourceLoader.exists(path) else Node3D.new()
		add_child(n)
		var c: Vector3 = pl.centro
		n.transform = Transform3D(Basis(Vector3.UP, float(pl.get("giro", 0.0))), Vector3(c.x, terrain.ground_height(c.x, c.z), c.z))
		_dens[int(pl.i)] = n

func _fallback(ap: AnimationPlayer, want: String) -> String:
	for a in {"pastar": ["comer", "quieto"], "alerta": ["quieto"], "correr": ["caminar"], "trotar": ["correr", "caminar"], "acechar": ["caminar"],
			"echado": ["quieto"], "grunir": ["quieto"], "atacar": ["grunir", "quieto"], "hozar": ["pastar", "quieto"]}.get(want, []):
		if ap.has_animation(a): return a
	return ap.assigned_animation if ap.assigned_animation != "" else (ap.get_animation_list()[0] if not ap.get_animation_list().is_empty() else "")

func _make(a: Dictionary) -> Dictionary:
	var modelo := "ciervo" if bool(a.macho) else "cierva"
	if String(a.especie) != "ciervo": modelo = String(a.especie)
	var path: String = MODELS.get(modelo, "")
	var model: Node3D = (load(path) as PackedScene).instantiate() if path != "" and ResourceLoader.exists(path) else _placeholder()
	var n := Node3D.new()
	n.add_child(model)
	add_child(n)
	var aps: Array = n.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if not aps.is_empty() else null
	if ap:
		for k in ap.get_animation_list(): ap.get_animation(k).loop_mode = Animation.LOOP_NONE if k in ONE_SHOT else Animation.LOOP_LINEAR
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var t0 := float(int(a.id) * 37 % 100) / 100.0   # cada uno en otro punto de su animación
		if ap.has_animation("quieto"):
			ap.play("quieto")
			ap.seek(t0 * ap.get_animation("quieto").length, true)
	return {"node": n, "anim": ap, "modelo": modelo, "paso": ""}

## Mientras no está el modelo: una caja del tamaño de un ciervo (que se note que falta).
func _placeholder() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.9, 1.4)
	mi.mesh = box
	mi.position.y = 0.95
	n.add_child(mi)
	return n
