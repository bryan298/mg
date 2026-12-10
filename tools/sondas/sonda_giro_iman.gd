extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El giro libre y el imán a los caminos al poner una obra (6-dic, como Manor Lords), con eventos de
## verdad (Input.parse_input_event): con la herramienta prendida la rueda gira la choza de a 5° y la
## cámara no hace zoom; con el clic apretado y arrastrando se gira a 37° y al soltar queda puesta y
## guardada con ese giro; cerca
## de un camino el fantasma se gira solo con la puerta hacia él y se corre a 1,5 m del borde; con Ctrl
## no se imanta; el clic la pone así. Además (pulido del 6-dic): estando imantada, arrastrar la despega
## y la gira (y a 2° de un múltiplo de 45° se engancha en él, con "Giro N°" en el aviso); el clic derecho
## a mitad del arrastre lo cancela (vuelve imantada, con su giro, y soltar no pone nada); R lleva al
## ángulo recto siguiente (37° → 90° → 180°); con Alt el mismo arrastre no se engancha.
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
var hook_expect := 0.0         ## el múltiplo de 45° donde tiene que engancharse el arrastre
var drag_dx := 0.0
var z_iman := 0.0              ## el zoom antes de la rueda, imantada
var yaw_iman := 0.0            ## el giro del imán y el del jugador antes de la rueda y la R
var free_iman := 0.0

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
func _raw_btn(at: Vector2, button: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _hint() -> String:
	return String(m.build_tool._hint.text)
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
			var s: Dictionary = m.build_tool.road_snap(probe, float(m.sites.BUILDINGS["choza"].radio), [r.puntos], m.build_tool.SNAP_ROAD, m.build_tool.DOOR_GAP, m.sites.BUILDINGS["choza"].has("puerta"))   # con patio (10-dic), como el juego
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
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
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
			_check("el aviso dice el giro (Giro 37°)", _hint().contains("Giro 37°"), _hint())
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
			snap = bt.road_snap(q2, float(m.sites.BUILDINGS["choza"].radio), [road_path], bt.SNAP_ROAD, bt.DOOR_GAP, m.sites.BUILDINGS["choza"].has("puerta"))
			_check("cerca del camino se imanta", bt.snapped_road, "giro %.1f°" % _angle_deg(bt.yaw))
			_check("girada con la puerta al camino", absf(angle_difference(float(bt.yaw), float(snap.yaw))) < 0.01, "%.1f° (pedido %.1f°)" % [_angle_deg(bt.yaw), _angle_deg(float(snap.yaw))])
			var gp: Vector3 = bt._ghost.global_position
			_check("el fantasma, corrido al lugar del imán", Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length() < 0.3, "%.2f m" % Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length())
			_shot("3_iman_fantasma.png")
			# Imantada, el clic apretado y arrastrar: la despega y la gira. Se arrastra hasta 2° pasado un
			# múltiplo de 45° (unos 30° desde el giro del imán): ahí se engancha.
			var target := roundf((float(snap.yaw) + deg_to_rad(30.0)) / (PI * 0.25)) * PI * 0.25
			hook_expect = fposmod(target, TAU)
			drag_dx = angle_difference(float(snap.yaw), target + deg_to_rad(2.0)) / bt.DRAG_RAD_PX
			var at := _screen(q2)
			_raw_btn(at, MOUSE_BUTTON_LEFT, true)
			_raw_move(at + Vector2(drag_dx, 0.0))
			_next()
		9:
			if _wait(600): return false
			var bt = m.build_tool
			_check("imantada, arrastrar la despega del camino", not bt.snapped_road)
			_check("y la gira: a 2° de %d° se engancha" % roundi(_angle_deg(hook_expect)), absf(angle_difference(float(bt.yaw), hook_expect)) < 0.0001, "%.2f° (arrastre %.0f px)" % [_angle_deg(bt.yaw), drag_dx])
			var gp: Vector3 = bt._ghost.global_position
			_check("la obra se queda donde se apretó (el lugar del imán)", Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length() < 0.3, "%.2f m" % Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length())
			_check("el aviso dice el giro enganchado", _hint().contains("Giro %d°" % (roundi(_angle_deg(hook_expect)) % 360)), _hint())
			_check("y cómo cancelar", _hint().contains("clic derecho cancela"), _hint())
			_shot("6_arrastre_imantada_engancha_45.png")
			n_sites = m.sites.sites.size()
			_raw_btn(_screen(q2) + Vector2(drag_dx, 0.0), MOUSE_BUTTON_RIGHT, true)   # a mitad del arrastre, el derecho
			_next()
		10:
			if _wait(500): return false
			var bt = m.build_tool
			_check("el clic derecho cancela el arrastre", bt._press_at == Vector3.INF and not bt._dragging)
			_check("y la herramienta sigue prendida", bt.active and bt._ghost.visible)
			_check("vuelve imantada, con la puerta al camino", bt.snapped_road and absf(angle_difference(float(bt.yaw), float(snap.yaw))) < 0.01, "%.1f° (pedido %.1f°)" % [_angle_deg(bt.yaw), _angle_deg(float(snap.yaw))])
			var gp: Vector3 = bt._ghost.global_position
			_check("en el lugar del imán", Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length() < 0.3, "%.2f m" % Vector2(gp.x - snap.pos.x, gp.z - snap.pos.z).length())
			_shot("7_cancelado_vuelve_al_iman.png")
			_raw_btn(_screen(q2) + Vector2(drag_dx, 0.0), MOUSE_BUTTON_RIGHT, false)
			_raw_btn(_screen(q2) + Vector2(drag_dx, 0.0), MOUSE_BUTTON_LEFT, false)   # soltar el izquierdo después: no pone nada
			_next()
		11:
			if _wait(500): return false
			_check("soltar el clic después de cancelar no pone la obra", m.sites.sites.size() == n_sites, str(m.sites.sites.size()))
			_check("ni apaga la herramienta", m.build_tool.active)
			_key(KEY_CTRL, true)
			_move(q2)
			_next()
		12:
			if _wait(500): return false
			var bt = m.build_tool
			_check("con Ctrl no se imanta (vuelve el giro del jugador)", not bt.snapped_road and absf(_angle_deg(bt.yaw) - 37.0) < 0.01, "%.1f°" % _angle_deg(bt.yaw))
			_shot("4_ctrl_sin_iman.png")
			_key(KEY_R, true)   # R: al ángulo recto que sigue (37° → 90°)
			_key(KEY_R, false)
			_next()
		13:
			if _wait(400): return false
			var bt = m.build_tool
			_check("R lleva al ángulo recto siguiente: 37° → 90°", absf(_angle_deg(bt.yaw) - 90.0) < 0.01, "%.2f°" % _angle_deg(bt.yaw))
			_check("y el aviso dice Giro 90°", _hint().contains("Giro 90°"), _hint())
			_shot("8_r_90.png")
			_key(KEY_R, true)
			_key(KEY_R, false)
			_next()
		14:
			if _wait(400): return false
			_check("otra R: 90° → 180°", absf(_angle_deg(m.build_tool.yaw) - 180.0) < 0.01, "%.2f°" % _angle_deg(m.build_tool.yaw))
			_key(KEY_CTRL, false)
			_key(KEY_ALT, true)   # con Alt, el arrastre no se engancha a 45°
			_move(q2)
			_next()
		15:
			if _wait(500): return false
			_check("con Alt sigue imantada (Alt no suelta el imán)", m.build_tool.snapped_road)
			var at := _screen(q2)
			_raw_btn(at, MOUSE_BUTTON_LEFT, true)
			_raw_move(at + Vector2(drag_dx, 0.0))   # el mismo arrastre: a 2° del múltiplo de 45°
			_next()
		16:
			if _wait(600): return false
			var bt = m.build_tool
			_check("con Alt no se engancha: queda a 2° de %d°" % roundi(_angle_deg(hook_expect)), absf(angle_difference(float(bt.yaw), hook_expect + deg_to_rad(2.0))) < 0.001, "%.2f°" % _angle_deg(bt.yaw))
			_shot("9_alt_sin_enganche.png")
			_raw_btn(_screen(q2) + Vector2(drag_dx, 0.0), MOUSE_BUTTON_RIGHT, true)   # cancelar (no la pone)
			_raw_btn(_screen(q2) + Vector2(drag_dx, 0.0), MOUSE_BUTTON_RIGHT, false)
			_raw_btn(_screen(q2) + Vector2(drag_dx, 0.0), MOUSE_BUTTON_LEFT, false)
			_key(KEY_ALT, false)
			_move(q2)
			_next()
		17:
			if _wait(500): return false
			var bt = m.build_tool
			_check("al soltar Ctrl, imantada otra vez", bt.snapped_road)
			# Pegada al camino, el aviso lo dice y la rueda es zoom, no giro; la R tampoco gira (el revisor del 6-dic)
			_check("el aviso: pegada al camino y Ctrl la suelta", _hint().contains("Pegada al camino · Ctrl la suelta"), _hint())
			z_iman = float(m.camera_rig.target_zoom)
			yaw_iman = float(bt.yaw)
			free_iman = float(bt._free_yaw)
			_button(q2, MOUSE_BUTTON_WHEEL_UP)
			_key(KEY_R, true)
			_key(KEY_R, false)
			_next()
		18:
			if _wait(500): return false
			var bt = m.build_tool
			_check("imantada, la rueda hace zoom", absf(float(m.camera_rig.target_zoom) - z_iman) > 0.001, "%.2f → %.2f" % [z_iman, m.camera_rig.target_zoom])
			_check("y ni la rueda ni la R la giran", absf(angle_difference(float(bt.yaw), yaw_iman)) < 0.0001 and absf(angle_difference(float(bt._free_yaw), free_iman)) < 0.0001, "%.2f° / libre %.2f°" % [_angle_deg(bt.yaw), _angle_deg(bt._free_yaw)])
			_button(q2, MOUSE_BUTTON_WHEEL_DOWN)   # el zoom, como estaba
			_next()
		19:
			if _wait(1200): return false
			_check("sigue imantada", m.build_tool.snapped_road)
			n_sites = m.sites.sites.size()
			_button(q2, MOUSE_BUTTON_LEFT)
			_next()
		20:
			if _wait(600): return false
			_check("el clic la puso", m.sites.sites.size() == n_sites + 1, str(m.sites.sites.size()))
			if m.sites.sites.size() > n_sites:
				var s = m.sites.sites[-1]
				# la choza con patio (10-dic): la cerca (su radio) a YARD_GAP del borde; sin patio, la puerta a DOOR_GAP
				var yard: bool = m.sites.BUILDINGS["choza"].has("puerta")
				var at: Vector3 = s.pos if yard else m.sites.door_of(s)
				var gap: float = float(m.roads.nearest_on(road_path, at).d) - m.roads.HALF - (float(m.sites.BUILDINGS["choza"].radio) if yard else 0.0)
				var want: float = m.build_tool.YARD_GAP if yard else m.build_tool.DOOR_GAP
				_check("su puerta (o la cerca del patio) queda donde la deja el imán", absf(gap - want) < 0.1, "%.2f m (%.2f)" % [gap, want])
				var facing := Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 1)
				var to_road: Vector3 = (m.roads.nearest_on(road_path, s.pos).pos as Vector3) - (s.pos as Vector3)
				to_road.y = 0.0
				_check("y mira al camino", facing.dot(to_road.normalized()) > 0.99, "%.3f" % facing.dot(to_road.normalized()))
				_built(int(s.id))
				_focus_on(m.sites.door_of(s), 22.0)
			_next()
		21:
			if _wait(1500): return false
			_shot("5_choza_mirando_al_camino.png")
			print("RESULTADO: %s · %d fallas" % ["BIEN" if fails == 0 else "MAL", fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
