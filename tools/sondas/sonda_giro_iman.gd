extends SceneTree
## El giro libre y el imán a los caminos al poner una obra (6-dic, como Manor Lords), con eventos de
## verdad (Input.parse_input_event): con la herramienta prendida la rueda gira la choza de a 5° y la
## cámara no hace zoom; con el clic apretado y arrastrando se gira a 37° y al soltar queda puesta y
## guardada con ese giro; cerca
## de un camino el fantasma se gira solo con la puerta hacia él y se corre a 1,5 m del borde; con Ctrl
## no se imanta; el clic la pone así.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_giro_iman.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/giro_iman/"
var fase := 0
var t0 := 0
var m = null
var t = null
var fails := 0
var q1 := Vector3.INF          ## dónde va la choza girada
var n_sites := 0
var z0 := 0.0
var road_id := -1
var road_path: PackedVector3Array
var q2 := Vector3.INF          ## el mouse cerca del camino
var snap := {}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _screen(pos: Vector3) -> Vector2:
	return root.get_viewport().get_camera_3d().unproject_position(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z))
func _move(pos: Vector3) -> void:
	var at := _screen(pos)
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _button(pos: Vector3, button: int) -> void:
	var at := _screen(pos)
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _raw_button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _raw_move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
func _angle_deg(a: float) -> float:
	return rad_to_deg(fposmod(a, TAU))
func _built(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s))
	s.estado = "lista"
	m.sites.changed.emit(id)

## Un camino recto de 24 m que se pueda trazar, lejos de la primera choza, con lugar para una choza
## imantada a su lado. Lo deja hecho y devuelve true.
func _road_with_room() -> bool:
	var tool = m.road_tool
	for ring in range(30, 120, 6):
		for k in 12:
			var a := k * TAU / 12.0
			var c: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if Vector2(c.x - q1.x, c.z - q1.z).length() < 26.0: continue
			var dir := Vector3(cos(a + 1.1), 0, sin(a + 1.1))
			var pa := c - dir * 12.0
			var pb := c + dir * 12.0
			var path: PackedVector3Array = m.roads.curve([pa, pb])
			if tool.check(path, [{}, {}]) != "": continue
			var r: Dictionary = m.roads.get_road(int(m.roads.add(path, []).id))
			var side := dir.cross(Vector3.UP).normalized()
			var probe := c + side * 3.4   # a 2,1 m del borde
			var s: Dictionary = m.build_tool.road_snap(probe, float(m.sites.BUILDINGS["choza"].radio), [r.puntos])
			if not s.is_empty():
				m.build_tool.tipo = "choza"
				m.build_tool.yaw = float(s.yaw)
				if m.build_tool.check(s.pos) == "":
					road_id = int(r.id)
					road_path = r.puntos
					q2 = probe
					return true
			m.roads.remove(int(r.id))
	return false

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "road_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			m.build_tool.tipo = "choza"
			m.build_tool.yaw = 0.0
			for ring in range(28, 110, 3):
				for k in 32:
					var a := k * TAU / 32.0
					var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
					if q1 == Vector3.INF and m.build_tool.check(q) == "": q1 = q
			_check("hay lugar para una choza", q1 != Vector3.INF)
			if q1 == Vector3.INF:
				quit()
				return false
			_focus_on(q1, 26.0)
			m.build_tool.set_active(true, "choza")
			_next()
		1:
			if _wait(1500): return false
			z0 = float(m.camera_rig.target_zoom)
			_move(q1)
			for i in 3: _button(q1, MOUSE_BUTTON_WHEEL_UP)
			_next()
		2:
			if _wait(500): return false
			_check("la rueda gira de a 5° (tres: 15°)", absf(_angle_deg(m.build_tool.yaw) - 15.0) < 0.01, "%.2f°" % _angle_deg(m.build_tool.yaw))
			_check("y la cámara no hace zoom", absf(float(m.camera_rig.target_zoom) - z0) < 0.001, "%.2f → %.2f" % [z0, m.camera_rig.target_zoom])
			_button(q1, MOUSE_BUTTON_WHEEL_DOWN)
			_next()
		3:
			if _wait(400): return false
			_check("para atrás, 5° menos", absf(_angle_deg(m.build_tool.yaw) - 10.0) < 0.01, "%.2f°" % _angle_deg(m.build_tool.yaw))
			# 37°, un giro que no es múltiplo de nada: el clic apretado y arrastrar 27° a la derecha (Manor Lords)
			var at := _screen(q1)
			_raw_button(at, true)
			_raw_move(at + Vector2(deg_to_rad(27.0) / m.build_tool.DRAG_RAD_PX, 0.0))
			_next()
		4:
			if _wait(700): return false
			var g: Node3D = m.build_tool._ghost
			_check("arrastrando, el fantasma gira a 37°", g.visible and absf(_angle_deg(g.global_transform.basis.get_euler().y) - 37.0) < 0.1, "%.2f°" % _angle_deg(g.global_transform.basis.get_euler().y))
			_check("y se queda donde se apretó", Vector2(g.global_position.x - q1.x, g.global_position.z - q1.z).length() < 0.3, "%.2f m" % Vector2(g.global_position.x - q1.x, g.global_position.z - q1.z).length())
			_shot("1_fantasma_37.png")
			n_sites = m.sites.sites.size()
			_raw_button(_screen(q1) + Vector2(deg_to_rad(27.0) / m.build_tool.DRAG_RAD_PX, 0.0), false)   # al soltar se pone
			_next()
		5:
			if _wait(600): return false
			_check("el clic la puso", m.sites.sites.size() == n_sites + 1, str(m.sites.sites.size()))
			if m.sites.sites.size() > n_sites:
				var s = m.sites.sites[-1]
				_check("guardada con 37°", absf(_angle_deg(float(s.yaw)) - 37.0) < 0.01, "%.2f°" % _angle_deg(float(s.yaw)))
				_built(int(s.id))
			_next()
		6:
			if _wait(1200): return false
			_shot("2_choza_37.png")
			_check("hay un camino con lugar al lado", _road_with_room())
			if road_id < 0:
				quit()
				return false
			m.roads_view.refresh(true)
			m.build_tool.yaw = deg_to_rad(37.0)
			m.build_tool.set_active(true, "choza")
			_focus_on(q2, 28.0)
			_next()
		7:
			if _wait(1500): return false
			_move(q2)
			_next()
		8:
			if _wait(600): return false
			var bt = m.build_tool
			snap = bt.road_snap(q2, float(m.sites.BUILDINGS["choza"].radio), [road_path])
			_check("cerca del camino se imanta", bt.snapped_road, "giro %.1f°" % _angle_deg(bt.yaw))
			_check("girada con la puerta al camino", absf(angle_difference(float(bt.yaw), float(snap.yaw))) < 0.01, "%.1f° (pedido %.1f°)" % [_angle_deg(bt.yaw), _angle_deg(float(snap.yaw))])
			var gp: Vector3 = bt._ghost.global_position
			_check("el fantasma, corrido al lugar del imán", Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length() < 0.3, "%.2f m" % Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length())
			_shot("3_iman_fantasma.png")
			_key(KEY_CTRL, true)
			_move(q2)
			_next()
		9:
			if _wait(500): return false
			var bt = m.build_tool
			_check("con Ctrl no se imanta (vuelve el giro del jugador)", not bt.snapped_road and absf(_angle_deg(bt.yaw) - 37.0) < 0.01, "%.1f°" % _angle_deg(bt.yaw))
			_shot("4_ctrl_sin_iman.png")
			_key(KEY_CTRL, false)
			_move(q2)
			_next()
		10:
			if _wait(500): return false
			_check("al soltar Ctrl, imantada otra vez", m.build_tool.snapped_road)
			n_sites = m.sites.sites.size()
			_button(q2, MOUSE_BUTTON_LEFT)
			_next()
		11:
			if _wait(600): return false
			_check("el clic la puso", m.sites.sites.size() == n_sites + 1, str(m.sites.sites.size()))
			if m.sites.sites.size() > n_sites:
				var s = m.sites.sites[-1]
				var door: Vector3 = m.sites.door_of(s)
				var gap: float = float(m.roads.nearest_on(road_path, door).d) - m.roads.HALF
				_check("su puerta queda a 1,5 m del borde del camino", absf(gap - 1.5) < 0.1, "%.2f m" % gap)
				var facing := Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 1)
				var to_road: Vector3 = (m.roads.nearest_on(road_path, s.pos).pos as Vector3) - (s.pos as Vector3)
				to_road.y = 0.0
				_check("y mira al camino", facing.dot(to_road.normalized()) > 0.99, "%.3f" % facing.dot(to_road.normalized()))
				_built(int(s.id))
				_focus_on(door, 22.0)
			_next()
		12:
			if _wait(1500): return false
			_shot("5_choza_mirando_al_camino.png")
			print("RESULTADO: %s · %d fallas" % ["BIEN" if fails == 0 else "MAL", fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
