extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Un camino que termina en el COSTADO de una choza (pedido del usuario, 6-dic): el mouse cerca de un
## lado que no es la puerta se pega al medio de ese lado (el aro), el fantasma sale verde y, al
## terminar ahí, el camino llega hasta ese borde. La puerta no cambia (la gente entra por ella).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_caminos_lado.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/caminos_lado/"
const SLOT := "prueba_caminos_lado"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var door := Vector3.INF
var route: Array = []          ## el camino a la puerta: [inicio, medio]
var tree_route: Array = []     ## el que pasa por un árbol: [inicio, fin, id del árbol]
var junction: Array = []       ## el que sale del medio del primero: [inicio en el medio, fin]
var spare: Array = []          ## el que se quita: [inicio, fin, id del árbol]
var first_road := -1
var before := {}
var said: Array = []           ## los avisos (Events no guarda historial: se escucha su señal)
var _pending: Array = []       ## [[cuánto después del anterior (ms), qué revisar]]: el input llega al cuadro siguiente
var _head_due := -1            ## cuándo toca el primero de la fila (-1: todavía no empezó a esperar)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
## Revisa `f` `ms` milisegundos DESPUÉS de lo que estaba encolado antes (lo que manda
## Input.parse_input_event se procesa al cuadro siguiente). Antes contaba desde que se encolaba, y tras
## una espera larga los siguientes corrían todos en fila: el "va por el camino" se miraba un cuadro
## después de mandarlo.
func _after(ms: int, f: Callable) -> void:
	_pending.append([ms, f])
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _screen(pos: Vector3) -> Vector2:
	return root.get_viewport().get_camera_3d().unproject_position(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z))
func _move(pos: Vector3) -> void:
	var at := _screen(pos)
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _click(pos: Vector3, button := MOUSE_BUTTON_LEFT, double := false) -> void:
	var at := _screen(pos)
	_move(pos)
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.double_click = double
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	u.double_click = false
	Input.parse_input_event(u)

func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = center + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## Un camino que se pueda trazar: de `a` a `b` pasando por `c` (si hay), pegado como lo pegaría el mouse.
func _ok(pts: Array) -> bool:
	var tool = m.road_tool
	var sa: Dictionary = tool.snap_at(pts[0])
	var sb: Dictionary = tool.snap_at(pts[-1])
	var ctrl: Array = [sa.pos] + pts.slice(1, pts.size() - 1) + [sb.pos]
	return tool.check(m.roads.curve(ctrl), [sa if String(sa.tipo) != "" else {}, sb if String(sb.tipo) != "" else {}]) == ""

var side := Vector3.INF
var side_k := -1
var route2: Array = []         ## [inicio, medio, donde se suelta el mouse]

## Un camino de 24 m que llega a un costado de la choza (lado 1 o 3), pegado como lo pegaría el mouse.
func _route_to_side() -> Array:
	var s = m.sites.get_site(hut)
	var sides: Array = m.sites.sides_of(s)
	for k in [1, 3, 2]:
		var sd: Vector3 = sides[k]
		var out := Vector3(sd.x - s.pos.x, 0, sd.z - s.pos.z).normalized()
		var at := sd + out * 1.2
		var sn: Dictionary = m.road_tool.snap_at(at)
		if int(sn.get("lado", -1)) != k: continue
		for turn in [0.0, 0.4, -0.4, 0.8, -0.8]:
			var d := out.rotated(Vector3.UP, turn)
			var a := sd + d * 24.0
			var mid := sd + d * 11.0 + d.cross(Vector3.UP) * 2.0
			if _ok([a, mid, at]):
				side = sd
				side_k = k
				return [a, mid, at]
	return []

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	if not _pending.is_empty():
		if _head_due < 0: _head_due = Reloj.ms() + int(_pending[0][0])
		if Reloj.ms() < _head_due: return false
		_head_due = -1
		var f: Callable = _pending.pop_front()[1]
		f.call()
		t0 = Reloj.ms()
		return false
	match fase:
		0:
			m = current_scene
			if m == null or not "road_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			var q := _spot("choza", t.spawn, 28, 110)
			_check("hay lugar para una choza", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(q)
			var s = m.sites.get_site(hut)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = float(m.sites.work_of(s))
			s.estado = "lista"
			m.sites.changed.emit(hut)
			door = m.sites.door_of(s)
			route2 = _route_to_side()
			_check("hay por dónde llegar a un costado", not route2.is_empty())
			if route2.is_empty():
				quit()
				return false
			_focus_on(side.lerp(Vector3(route2[1]), 0.5), 30.0)
			_next()
		1:
			if _wait(1500): return false
			_key(KEY_R)
			_after(300, func():
				_check("la R prende la herramienta de caminos", m.road_tool.active)
				_click(Vector3(route2[0]))
				_click(Vector3(route2[1]))
				_move(Vector3(route2[2])))   # el mouse cerca del costado: se pega
			_next()
		2:
			if _wait(1200): return false
			var tool = m.road_tool
			_check("dos puntos marcados", tool.pts.size() == 2, str(tool.pts.size()))
			_check("el mouse se pega a la choza (el aro)", String(tool.aim_snap.get("tipo", "")) == "puerta" and int(tool.aim_snap.get("obra", -1)) == hut and tool._ring.visible, str(tool.aim_snap))
			_check("al costado, no a la puerta", int(tool.aim_snap.get("lado", -1)) == side_k, str(tool.aim_snap.get("lado", -1)))
			_check("el aro en el medio de ese lado", tool.aim != Vector3.INF and Vector2(tool.aim.x - side.x, tool.aim.z - side.z).length() < 0.05, str(tool.aim))
			_check("el fantasma verde", tool.valid and tool._ghost.visible, tool.why_not)
			_shot("caminos_lado_01_trazando.png")
			_click(Vector3(route2[2]))   # terminar en el costado lo traza solo
			_next()
		3:
			if _wait(800): return false
			_check("terminar en el costado lo trazó", m.roads.roads.size() == 1, str(m.roads.roads.size()))
			if m.roads.roads.is_empty():
				quit()
				return false
			var r: Dictionary = m.roads.roads[0]
			var end: Vector3 = r.puntos[-1]
			_check("la punta quedó en el costado", Vector2(end.x - side.x, end.z - side.z).length() < 0.1, str(end))
			_check("y no en la puerta", Vector2(end.x - door.x, end.z - door.z).length() > 2.0)
			var s = m.sites.get_site(hut)
			# la puerta no cambió; adelante sigue en línea con ella (la casa con patio, 10-dic: enfrente del patio, no en la puerta)
			var front: Vector3 = m.sites.sides_of(s)[0]
			var facing := Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 1)
			var to_front := Vector3(front.x - s.pos.x, 0.0, front.z - s.pos.z).normalized()
			_check("la puerta no cambió (se entra por ella)", m.sites.door_of(s).distance_to(door) < 0.001 and facing.dot(to_front) > 0.999)
			m.road_tool.set_active(false)
			m.roads_view.refresh(true)
			_focus_on(side, 20.0)
			_next()
		4:
			if _wait(1500): return false
			_shot("caminos_lado_02_trazado.png")
			print("SONDA caminos_lado: %s (FALLAS=%d)" % ["BIEN" if fails == 0 else "MAL", fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
