extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los caminos en el juego (13a; docs/referencias/fase13/caminos_1_tipos.jpg y caminos_2_interfaz.jpg),
## con teclas y clics de verdad (Input.parse_input_event): la R prende la herramienta; tres puntos y
## el último sobre la puerta de una choza lo trazan (el aro de pegado, el fantasma verde y el largo);
## uno que pasa por un árbol lo deja marcado para talar; uno sobre el campamento sale rojo y dice por
## qué; uno que empieza en el medio de otro lo parte (el cruce); con la herramienta de construir
## prendida la R gira la obra; los peones talan y apisonan, el pasto se va y no quedan tocones en el
## camino; la ficha con un clic; quitar desmarca lo que marcó; guardar y cargar los deja iguales.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_caminos.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/caminos/"
const SLOT := "prueba_caminos"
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

## El camino a la puerta de la choza: de 30 m, saliendo de frente y doblando un poco.
func _route_to_door() -> Array:
	var s = m.sites.get_site(hut)
	var out := Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 1)
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var d := out.rotated(Vector3.UP, turn)
		var mid := door + d * 14.0 + d.cross(Vector3.UP) * 3.0
		var a := door + d * 30.0
		if _ok([a, mid, door]): return [a, mid]
	return []

## Uno de 24 m que pasa justo por un árbol en pie, cerca de `near`, por terreno que se puede.
func _route_through_tree(near: Vector3, skip: Array) -> Array:
	var h = m.harvest
	var best: Array = []
	var bd := INF
	for i in h.nodes.size():
		if h.gone.has(i) or h.marked.has(i) or h.nodes[i].tipo != "arbol" or i in skip: continue
		var p: Vector3 = h.nodes[i].pos
		var d := Vector2(p.x - near.x, p.z - near.z).length()
		if d < 25.0 or d > 110.0 or d > bd: continue
		var crowd := 0   # un árbol suelto en el pasto: la cámara no queda adentro del bosque
		for j in h.nodes.size():
			if j != i and h.nodes[j].tipo == "arbol" and not h.gone.has(j) and Vector2(h.nodes[j].pos.x - p.x, h.nodes[j].pos.z - p.z).length() < 9.0: crowd += 1
		if crowd > 1: continue
		for k in 8:
			var dir := Vector3(cos(k * PI / 8.0), 0, sin(k * PI / 8.0))
			var a := p - dir * 12.0
			var b := p + dir * 12.0
			if _ok([a, b]):
				bd = d
				best = [a, b, i]
				break
	return best

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	if not _pending.is_empty():
		if _head_due < 0: _head_due = Reloj.ms() + int(_pending[0][0])
		if Reloj.ms() < _head_due: return false
		_head_due = -1
		var f: Callable = _pending.pop_front()[1]
		f.call()
		t0 = Reloj.ms()   # la espera de la fase que sigue cuenta desde acá (si no, corría a la par: el revisor)
		return false
	match fase:
		0:
			m = current_scene
			if m == null or not "road_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			root.get_node("/root/Events").notify.connect(func(text: String, _kind: String): said.append(text))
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
			door = m.sites.sides_of(s)[0]   # adelante: la puerta, o el borde del patio en la casa con patio (10-dic); ahí se pega el camino
			route = _route_to_door()
			_check("hay por dónde llegar a la puerta", not route.is_empty())
			tree_route = _route_through_tree(t.spawn, [])
			_check("hay un árbol con lugar para pasarle por encima", not tree_route.is_empty())
			if route.is_empty() or tree_route.is_empty():
				quit()
				return false
			_focus_on(Vector3(route[1]), 42.0)
			_next()
		1:
			if _wait(1500): return false
			_key(KEY_R)
			_after(300, func():
				_check("la R prende la herramienta de caminos", m.road_tool.active)
				_check("la ayuda dice dónde empezar", "empieza el camino" in m.road_tool._hint.text, m.road_tool._hint.text)
				_click(Vector3(route[0]))
				_click(Vector3(route[1]))
				_move(door + (Vector3(route[1]) - door).normalized() * 1.2))   # el mouse cerca de la puerta: se pega
			_next()
		2:
			if _wait(1200): return false
			var tool = m.road_tool
			_check("dos puntos marcados", tool.pts.size() == 2, str(tool.pts.size()))
			_check("el mouse se pega a la puerta (el aro)", String(tool.aim_snap.get("tipo", "")) == "puerta" and tool._ring.visible, str(tool.aim_snap.get("tipo", "")))
			_check("el fantasma verde", tool.valid and tool._ghost.visible, tool.why_not)
			_check("y dice el largo", tool._size.visible and tool._size.text.ends_with(" m"), tool._size.text)
			_shot("caminos_01_trazando.png")
			_click(door + (Vector3(route[1]) - door).normalized() * 1.2)   # terminar en la puerta lo traza solo
			_next()
		3:
			if _wait(800): return false
			_check("terminar en la puerta lo trazó", m.roads.roads.size() == 1, str(m.roads.roads.size()))
			if m.roads.roads.is_empty():
				quit()
				return false
			var r: Dictionary = m.roads.roads[0]
			first_road = int(r.id)
			var end: Vector3 = r.puntos[-1]
			_check("la punta quedó en la puerta", Vector2(end.x - door.x, end.z - door.z).length() < 0.1, str(end))
			_check("todo planeado", r.tramos.all(func(x): return int(x.nivel) == -1))
			_check("la herramienta sigue prendida para el siguiente", m.road_tool.active and m.road_tool.pts.is_empty())
			m.roads_view.refresh(true)
			_check("se ven las estacas del plan", m.roads_view.stats.estacas > 0, str(m.roads_view.stats))
			# El que pasa por un árbol, con doble clic
			_focus_on(Vector3(tree_route[0]).lerp(Vector3(tree_route[1]), 0.5), 34.0)
			_next()
		4:
			if _wait(1200): return false
			_click(Vector3(tree_route[0]))
			_move(Vector3(tree_route[1]))
			_next()
		5:
			if _wait(900): return false
			_check("pasar por un árbol no lo impide", m.road_tool.valid, m.road_tool.why_not)
			_shot("caminos_02_por_el_arbol.png")
			_click(Vector3(tree_route[1]))
			_click(Vector3(tree_route[1]), MOUSE_BUTTON_LEFT, true)   # doble clic: lo traza
			_next()
		6:
			if _wait(900): return false
			_check("el doble clic lo trazó", m.roads.roads.size() == 2, str(m.roads.roads.size()))
			var tid := int(tree_route[2])
			_check("el árbol quedó marcado para talar", m.harvest.marked.has(tid))
			var r2: Dictionary = m.roads.roads[-1]
			_check("y su tramo espera la tala", r2.tramos.any(func(x): return tid in x.tapan))
			_check("el aviso lo dice", _said("para talar"))
			# Sobre el campamento: rojo y dice por qué
			var tent: Vector3 = m.road_tool.blocked[0][0]
			var dir: Vector3 = (tent - t.spawn).normalized() if Vector2(tent.x - t.spawn.x, tent.z - t.spawn.z).length() > 1.0 else Vector3.RIGHT
			_focus_on(tent, 34.0)
			_after(800, func():   # que la cámara llegue antes del clic (con cuatro sondas a la vez, el clic caía donde estaba)
				_click(tent - dir * 14.0)
				_move(tent + dir * 6.0))
			_next()
		7:
			if _wait(900): return false
			_check("sobre el campamento sale rojo", not m.road_tool.valid and "pisa" in m.road_tool.why_not, m.road_tool.why_not)
			_check("y la ayuda dice por qué", "NO:" in m.road_tool._hint.text, m.road_tool._hint.text)
			_shot("caminos_03_no_se_puede.png")
			var n: int = m.roads.roads.size()
			_click(m.road_tool.aim, MOUSE_BUTTON_LEFT, true)
			_check("con doble clic no lo traza", m.roads.roads.size() == n)
			_click(m.road_tool.aim, MOUSE_BUTTON_RIGHT)
			_after(300, func(): _check("el clic derecho borra el punto", m.road_tool.pts.is_empty() and m.road_tool.active, str(m.road_tool.pts.size())))
			# El cruce: del medio del primero, hacia un costado
			var r: Dictionary = m.roads.get_road(first_road)
			var mid_s: float = m.roads.length_of(r.puntos) * 0.5
			var at: Vector3 = m.roads.point_at(r.puntos, mid_s)
			var side: Vector3 = m.roads.side_at(r.puntos, r.puntos.size() / 2)
			for sgn in [1.0, -1.0]:
				var far: Vector3 = at + side * 18.0 * sgn
				if _ok([far, at]):
					junction = [at, far]
					break
			_check("hay lugar para un cruce", not junction.is_empty())
			if junction.is_empty():
				quit()
				return false
			_focus_on(at, 38.0)
			_next()
		8:
			if _wait(900): return false
			_click(Vector3(junction[0]))
			_after(300, func():
				_check("el primer punto se pega al medio del camino", String(m.road_tool.start.get("tipo", "")) == "medio", str(m.road_tool.start.get("tipo", "")))
				_click(Vector3(junction[1]), MOUSE_BUTTON_LEFT)
				_click(Vector3(junction[1]), MOUSE_BUTTON_LEFT, true))
			_next()
		9:
			if _wait(900): return false
			_check("el cruce partió el primero: cuatro caminos", m.roads.roads.size() == 4, str(m.roads.roads.size()))
			var cross := -1
			for nid in m.roads.nodes:
				var deg := 0
				for r in m.roads.roads:
					if int(r.a) == int(nid) or int(r.b) == int(nid): deg += 1
				if deg == 3: cross = int(nid)
			_check("con un cruce de tres", cross >= 0)
			_shot("caminos_04_cruce_planeado.png")
			_key(KEY_ESCAPE)
			_after(300, func():
				_check("Esc apaga la herramienta", not m.road_tool.active)
				m.build_tool.set_active(true, "choza")   # con construir prendida, la R gira la obra
				var yaw0: float = m.build_tool.yaw
				_key(KEY_R)
				_after(300, func():
					_check("con construir prendida la R no abre caminos", not m.road_tool.active and m.build_tool.active)
					_check("y gira la obra", absf(m.build_tool.yaw - yaw0) > 0.01, "%.2f → %.2f" % [yaw0, m.build_tool.yaw])
					_key(KEY_ESCAPE)))
			_next()
		10:
			if _wait(200): return false
			# El que se quita: pasa por otro árbol, se traza y se quita desde su ficha
			spare = _route_through_tree(t.spawn, [int(tree_route[2])])
			_check("hay otro árbol para el que se quita", not spare.is_empty())
			if spare.is_empty():
				quit()
				return false
			m.road_tool.set_active(true)
			m.road_tool.mark(spare[0])
			m.road_tool.aim = spare[1]
			m.road_tool.aim_snap = {}
			m.road_tool.confirm()
			m.road_tool.set_active(false)
			_check("lo marcó para talar", m.harvest.marked.has(int(spare[2])))
			var sp := Vector3(spare[0]).lerp(Vector3(spare[1]), 0.3)
			_focus_on(sp, 30.0)
			_next()
		11:
			if _wait(1000): return false
			_click(Vector3(spare[0]).lerp(Vector3(spare[1]), 0.3))
			_next()
		12:
			if _wait(300): return false
			_check("un clic sobre el camino abre su ficha", m.road_card._panel.visible and m.road_card.selected >= 0)
			_check("planeado", m.road_card._name.text == "Camino planeado", m.road_card._name.text)
			_check("dice que espera la tala", "talen" in m.road_card._status.text or "tala" in m.road_card._status.text, m.road_card._status.text)
			_shot("caminos_05_ficha_planeado.png")
			var q: Button = m.road_card._remove_btn
			q.pressed.emit()
			_check("Quitar pide confirmar", "Seguro" in q.text and m.roads.roads.size() == 5)
			q.pressed.emit()
			_check("y lo quita", m.roads.roads.size() == 4 and not m.road_card._panel.visible, str(m.roads.roads.size()))
			_check("lo que marcó él se desmarca", not m.harvest.marked.has(int(spare[2])))
			# A trabajar: los peones talan el árbol y apisonan
			clock.running = true
			clock.set_speed(5.0)
			_next()
		13:
			var done: bool = not m.roads.has_work(m.harvest.gone) and m.roads.roads.all(func(r): return r.tramos.all(func(x): return int(x.nivel) >= 0))
			if not done and _wait(240000): return false
			clock.set_speed(1.0)
			clock.running = false
			clock.hour = 10.0
			m.atmosphere.apply_hour(10.0)
			_check("los peones apisonaron todo", done, str(m.roads.roads.map(func(r): return r.tramos.map(func(x): return int(x.nivel)))))
			_check("y talaron el árbol del camino", m.harvest.gone.has(int(tree_route[2])))
			_check("cuentan los tramos apisonados", int(m.people_sim.stats.get("tamped", 0)) > 0, str(m.people_sim.stats.get("tamped", 0)))
			m.roads_view.refresh(true)
			_check("sin estacas", m.roads_view.stats.estacas == 0)
			var mid: Vector3 = m.roads.point_at(m.roads.get_road(first_road).puntos, 5.0)
			_check("se ve pintado en el terreno", m.roads_view.stats.pintados >= 8 and m.roads_view.mask.value_at(mid.x, mid.z).r > 0.9, str(m.roads_view.stats))
			_check("sin pasto encima", m.grass.grass_in(Vector2(mid.x, mid.z), 0.9) == 0, str(m.grass.grass_in(Vector2(mid.x, mid.z), 0.9)))
			_check("y lo sacado se cuenta", m.roads_view.stats.pasto > 0, str(m.roads_view.stats.pasto))
			var tp: Vector3 = m.harvest.nodes[int(tree_route[2])].pos
			var stumps := 0
			for mmi in m.felling._rubble_mm.get("tocon", []):
				var mm: MultiMesh = mmi.multimesh
				for i in mm.instance_count:
					var o: Vector3 = mm.get_instance_transform(i).origin
					if Vector2(o.x - tp.x, o.z - tp.z).length() < 0.5: stumps += 1
			_check("no queda el tocón en el medio del camino", stumps == 0, str(stumps))
			_check("el aviso de terminado", _said("Camino terminado"))
			_focus_on(Vector3(junction[0]), 30.0)
			_next()
		14:
			if _wait(1500): return false
			_shot("caminos_06_hechos.png")
			_focus_on(Vector3(junction[0]), 14.0)   # de cerca: cómo se funden las orillas en el cruce
			_after(1500, func():
				_shot("caminos_06b_cruce_cerca.png")
				_focus_on(m.harvest.nodes[int(tree_route[2])].pos, 30.0))
			_next()
		15:
			if _wait(1500): return false
			_shot("caminos_07_sin_tocon.png")
			var on_branch := Vector3(junction[1]).lerp(Vector3(junction[0]), 0.5)
			_focus_on(on_branch, 30.0)   # de vuelta al cruce: el clic tiene que caer en la pantalla
			_after(1500, func(): _click(on_branch))
			_after(400, func():
				_check("la ficha de uno hecho", m.road_card._panel.visible and m.road_card._name.text == "Camino de tierra", m.road_card._name.text)
				_check("terminado, y dice cuánto acelera", m.road_card._status.text.begins_with("Terminado") and "25 %" in m.road_card._status.text, m.road_card._status.text)
				_shot("caminos_08_ficha_hecho.png")
				m.road_card.close()
				_walk_the_road())   # 13b: alguien va de una punta a la otra, por el camino
			_after(900, func():
				var w = m.people_sim._walk_of(walker)
				_check("va por el camino (la navegación de verdad hasta la entrada y desde la salida)", int(m.people_sim.stats.get("por_camino", 0)) > walk_por0, str(m.people_sim.stats.get("por_camino", 0)))
				var fast := 0
				if w: for f in w.factors: if f > 1.01: fast += 1
				_check("y el recorrido va más rápido sobre la tierra", fast > 3, "%d pedazos rápidos" % fast))
			_after(2500, func():
				var near: Dictionary = m.roads.nearest_on(m.roads.get_road(walk_road).puntos, walker.position)
				_shot("caminos_08b_por_el_camino.png")
				_check("camina sobre el camino", float(near.d) < 1.5, "a %.1f m del medio" % float(near.d))
				clock.running = false
				clock.hour = 10.0
				m.weather.force_now("nevada")   # como si hubiera nevado toda la noche
				m.weather.state.snow = 0.8
				m.weather.publish()
				_focus_on(Vector3(junction[0]), 30.0))
			_next()
		16:
			if _wait(2500): return false
			_shot("caminos_09_nieve.png")
			m.weather.force_now("despejado")
			m.weather.state.snow = 0.0
			m.weather.publish()
			# Guardar y cargar
			before = {"caminos": m.roads.roads.map(func(r): return [int(r.id), int(r.a), int(r.b), r.puntos.size(), r.tramos.map(func(x): return int(x.nivel))]), "cruces": m.roads.nodes.size()}
			var res = m.partidas.save_to(SLOT)
			_check("guarda", res.ok, str(res.get("error", "")))
			m.partidas.load_from(SLOT)
			_next()
		17:
			if current_scene == m or not _ready_world(): return false
			m = current_scene
			t = root.get_node("/root/Game").terrain
			_next()
		18:
			if _wait(2500): return false
			var after := {"caminos": m.roads.roads.map(func(r): return [int(r.id), int(r.a), int(r.b), r.puntos.size(), r.tramos.map(func(x): return int(x.nivel))]), "cruces": m.roads.nodes.size()}
			_check("cargados iguales", str(after) == str(before), "%s\n   antes %s" % [str(after), str(before)])
			m.roads_view.refresh(true)
			var mid: Vector3 = m.roads.point_at(m.roads.get_road(first_road).puntos, 5.0)
			_check("y se ven", m.roads_view.stats.pintados >= 8 and m.roads_view.mask.value_at(mid.x, mid.z).r > 0.9, str(m.roads_view.stats))
			_check("sin pasto encima después de cargar", m.grass.grass_in(Vector2(mid.x, mid.z), 0.9) == 0)
			_focus_on(mid, 30.0)
			_next()
		19:
			if _wait(1500): return false
			_shot("caminos_10_cargado.png")
			print("SONDA_CAMINOS fallas=%d" % fails)
			quit()
	return false

var walker = null
var walk_por0 := 0
## 13b: un camino recto de 60 m en campo abierto, ya apisonado, y alguien que va de punta a punta. (Los
## caminos de la sonda son cortos y curvos: en línea recta se llegaba antes, y la ruta honesta iba
## derecho, como tiene que ser.)
var walk_road := -1
func _walk_the_road() -> void:
	var tool = m.road_tool
	var a := Vector3.INF
	var b := Vector3.INF
	for ring in range(30, 120, 6):
		for k in 16:
			var dir := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
			var c: Vector3 = door + dir * float(ring)
			var aa := c - dir.cross(Vector3.UP) * 30.0
			var bb := c + dir.cross(Vector3.UP) * 30.0
			if not _ok([aa, bb]): continue
			if not tool.trees_near(m.roads.curve([aa, bb])).is_empty(): continue   # sin árboles: que quede hecho ya
			a = aa
			b = bb
			break
		if a != Vector3.INF: break
	_check("hay lugar para un camino recto de 60 m", a != Vector3.INF)
	if a == Vector3.INF: return
	tool.set_active(true)
	walk_road = tool.place([a, b], [{}, {}])
	tool.set_active(false)
	var road: Dictionary = m.roads.get_road(walk_road)
	for k in road.tramos.size():
		m.roads.reserve(walk_road, k, 99999)
		m.roads.work(walk_road, k, 99999, m.harvest.gone)
	walker = m.people.all()[0]
	walk_por0 = int(m.people_sim.stats.get("por_camino", 0))
	m.people_sim.interrupt(walker)
	walker.position = road.puntos[0]
	var P = load("res://src/people/plan.gd")
	walker.plan = [P.go_to(road.puntos[road.puntos.size() - 1], "va por el camino"), P.wait(40.0, "espera")]
	walker.step = 0
	clock.running = true   # con el reloj parado la gente no camina
	_focus_on(Vector3(road.puntos[road.puntos.size() / 2]), 34.0)

func _said(text: String) -> bool:
	return said.any(func(x): return text in String(x))

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
