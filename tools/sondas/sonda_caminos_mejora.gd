extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Mejorar los caminos en el juego (13c; docs/referencias/fase13/caminos_1_tipos.jpg y
## caminos_2_interfaz.jpg, paneles 2 y 3). Primero las fotos de cerca de lo que se ve: tres caminos
## parejos de tierra, grava y empedrado con sus puntas sin salida, un cruce mezclado (el empedrado
## dobla la esquina con su cordón y la tierra y la grava llegan a él), un camino a medio mejorar con
## las pilas de piedra al costado, lo mismo en invierno y de lejos; el costo de dibujar el empedrado
## (tiempo de la GPU con la pantalla llena de empedrado contra la misma vista de tierra). Después, con
## clics de verdad: la ficha de un camino de tierra (los tres medallones, "Mejorar a grava" con la
## piedra que pide), el botón, los peones que traen la piedra de la pila y echan la grava hasta
## terminar, la ficha que lo dice, y cancelar otra mejora a medias (la piedra vuelve a la pila).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_caminos_mejora.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/caminos_mejora/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var said: Array = []
var trio: Array = []          ## los tres caminos parejos [tierra, grava, empedrado]
var trio_c := Vector3.ZERO    ## su centro
var trio_dir := Vector3.ZERO
var cross_c := Vector3.ZERO   ## el cruce mezclado
var half_road := -1           ## el que queda a medio mejorar
var live_road := -1           ## el que se mejora jugando
var stone0 := 0
var gpu := {}
var _samples: Array = []
var _pending: Array = []
var _head_due := -1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String, ui := false) -> void:
	for c in m.get_children():
		if c is CanvasLayer and c != m.road_card: c.visible = ui
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children():
		if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _after(ms: int, f: Callable) -> void:
	_pending.append([ms, f])
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _focus_on(pos: Vector3, zoom: float, yaw := INF) -> void:
	if yaw != INF: m.camera_rig.yaw = yaw
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _screen(pos: Vector3) -> Vector2:
	return root.get_viewport().get_camera_3d().unproject_position(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z))
func _click_at(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	Input.parse_input_event(mv)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _click(pos: Vector3) -> void:
	_click_at(_screen(pos))
func _press(b: Button) -> void:
	_click_at(b.get_global_rect().get_center())
func _said(text: String) -> bool:
	return said.any(func(s): return text in String(s))

## Un camino de `a` a `b` (pasando por `mid`, si hay), con las puntas pegadas como las pegaría el mouse.
func _ok(pts: Array) -> bool:
	var tool = m.road_tool
	var sa: Dictionary = tool.snap_at(pts[0])
	var sb: Dictionary = tool.snap_at(pts[-1])
	var ctrl: Array = [sa.pos] + pts.slice(1, pts.size() - 1) + [sb.pos]
	return tool.check(m.roads.curve(ctrl), [sa if String(sa.tipo) != "" else {}, sb if String(sb.tipo) != "" else {}]) == ""
func _add(pts: Array) -> int:
	var tool = m.road_tool
	var sa: Dictionary = tool.snap_at(pts[0])
	var sb: Dictionary = tool.snap_at(pts[-1])
	var ctrl: Array = [sa.pos] + pts.slice(1, pts.size() - 1) + [sb.pos]
	return int(tool.place(ctrl, [sa if String(sa.tipo) != "" else {}, sb if String(sb.tipo) != "" else {}]))
## Lo deja hecho hasta `level` de una vez (lo que verían los peones al terminarlo).
func _make(id: int, level: int) -> void:
	var r: Dictionary = m.roads.get_road(id)
	for tr in r.tramos:
		tr.nivel = level
		tr.meta = level
		tr.piedra = 0
		tr.mejora = false
	m.roads.changed.emit(id)

## Un lugar llano y libre para tres caminos parejos de 34 m a 7 m uno del otro (y el cruce, aparte).
func _find_trio() -> bool:
	for ring in range(30, 150, 6):
		for k in 24:
			var c: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
			for turn in 6:
				var d := Vector3(cos(turn * PI / 6.0), 0, sin(turn * PI / 6.0))
				var side := d.cross(Vector3.UP)
				var good := true
				for i in [-1, 0, 1]:
					var off: Vector3 = side * 7.0 * float(i)
					if not _ok([c - d * 17.0 + off, c + d * 17.0 + off]): good = false; break
				if not good: continue
				var hmin := INF
				var hmax := -INF
				for i in 9:   # bastante llano para que se lea parejo
					var q: Vector3 = c + d * (float(i) - 4.0) * 4.0
					hmin = minf(hmin, t.ground_height(q.x, q.z))
					hmax = maxf(hmax, t.ground_height(q.x, q.z))
				if hmax - hmin > 2.5: continue
				trio_c = c
				trio_dir = d
				return true
	return false

func _process(_d: float) -> bool:
	if Reloj.ms() > 480000: print("TIMEOUT"); quit(); return false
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
			if m == null or not "road_card" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			root.get_node("/root/Events").notify.connect(func(text: String, _kind: String): said.append(text))
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			_check("hay lugar llano para tres caminos parejos", _find_trio())
			if trio_dir == Vector3.ZERO:
				quit()
				return false
			var side := trio_dir.cross(Vector3.UP)
			for i in 3:
				var off: Vector3 = side * 7.0 * float(i - 1)
				var id := _add([trio_c - trio_dir * 17.0 + off, trio_c + trio_dir * 17.0 + off])
				_make(id, i)
				trio.append(id)
			_check("tres caminos, uno por nivel", trio.size() == 3 and trio.all(func(x): return int(x) > 0))
			m.roads_view.refresh(true)
			_focus_on(trio_c, 26.0, atan2(trio_dir.x, trio_dir.z) + 0.9)
			_next()
		1:
			if _wait(2500): return false
			_shot("01_tres_niveles.png")
			_focus_on(trio_c + trio_dir * 15.0, 12.0, atan2(trio_dir.x, trio_dir.z) + 0.6)
			_next()
		2:
			if _wait(2000): return false
			_shot("02_puntas_de_cerca.png")
			_focus_on(trio_c + trio_dir.cross(Vector3.UP) * 7.0, 10.0, atan2(trio_dir.x, trio_dir.z) + 1.2)
			_next()
		3:
			if _wait(2000): return false
			_shot("03_empedrado_de_cerca.png")
			_focus_on(trio_c, 11.0, atan2(trio_dir.x, trio_dir.z) + 1.2)
			_next()
		4:
			if _wait(2000): return false
			_shot("04_grava_de_cerca.png")
			# El cruce mezclado: un camino que sale del medio del empedrado (lo parte) y llega de tierra; otro de grava del otro lado
			var side := trio_dir.cross(Vector3.UP)
			var cob: Dictionary = m.roads.get_road(int(trio[2]))
			var mid: Vector3 = m.roads.point_at(cob.puntos, m.roads.length_of(cob.puntos) * 0.5)
			cross_c = mid
			var dirt_branch := _add([mid, mid + side * 14.0 + trio_dir * 3.0])
			_check("un camino que sale del medio del empedrado (de tierra)", dirt_branch > 0)
			if dirt_branch > 0: _make(dirt_branch, 0)
			m.roads_view.refresh(true)
			var info: Dictionary = m.roads_view.ends_of(m.roads.roads, m.roads.nodes)
			var joins: Array = info.uniones
			_check("la esquina del cruce va con el nivel más alto (empedrado), sin la tierra", joins.any(func(j): return int(j.nivel) == 2 and (j.puntas as Array).size() == 2), str(joins.map(func(j): return [j.nivel, (j.puntas as Array).size()])))
			_focus_on(cross_c + side * 3.0, 14.0, atan2(side.x, side.z) + 0.8)
			_next()
		5:
			if _wait(2500): return false
			_shot("05_cruce_mezclado.png")
			# A medio mejorar: el de tierra pasa a grava; un tramo ya de grava, otro con su piedra, otro con una
			half_road = int(trio[0])
			var lvl: int = m.road_card.upgrade(half_road)
			_check("la ficha pide la mejora a grava", lvl == 1)
			var r: Dictionary = m.roads.get_road(half_road)
			r.tramos[1].piedra = 2
			m.roads.work(half_road, 1, 900, {})
			r.tramos[2].piedra = 2
			r.tramos[3].piedra = 1
			m.roads.changed.emit(half_road)
			m.roads_view.refresh(true)
			_check("un tramo de grava en el medio del de tierra", int(r.tramos[1].nivel) == 1 and int(r.tramos[0].nivel) == 0)
			var piles := 0
			for c in m.roads_view._nodes[half_road].root.get_children(): if String(c.name).begins_with("Piedras_"): piles += (c as MultiMeshInstance3D).multimesh.instance_count
			_check("las pilas de piedra al costado (3 piedras) y las de la orilla de la grava", piles >= 3, str(piles))
			_focus_on(m.roads.point_at(r.puntos, float(r.tramos[2].a)), 13.0, atan2(trio_dir.x, trio_dir.z) + 1.0)
			_next()
		6:
			if _wait(2500): return false
			_shot("06_a_medio_mejorar.png")
			var heap: Vector3 = m.roads.heap_at(m.roads.get_road(half_road), 2)
			_focus_on(heap, 10.0, atan2(trio_dir.x, trio_dir.z) + 2.2)
			_after(2200, func():
				_shot("06b_pila_de_cerca.png")
				_focus_on(trio_c, 70.0, atan2(trio_dir.x, trio_dir.z) + 0.9))
			_next()
		7:
			if _wait(2500): return false
			_shot("07_de_lejos.png")
			# Invierno: la nieve pisada sobre los tres
			gpu["dia"] = clock.day
			clock.day = 3 * 7 + 3
			m.weather.force_now("despejado")
			m.weather.state.snow = 0.75
			m.weather.publish()
			_focus_on(trio_c, 24.0, atan2(trio_dir.x, trio_dir.z) + 0.9)
			_next()
		8:
			if _wait(2000): return false
			_shot("08_invierno.png")
			clock.day = int(gpu.dia)
			m.weather.force_now("despejado")
			m.weather.state.snow = 0.0
			m.weather.publish()
			m.atmosphere.apply_hour(10.0)
			# El costo del empedrado: la misma vista llena de camino, primero de tierra y después empedrada
			m.graphics.quality = "baja"
			RenderingServer.viewport_set_measure_render_time(root.get_viewport().get_viewport_rid(), true)
			Engine.max_fps = 0   # sin tope y sin esperar la pantalla: los cuadros por segundo dicen lo que cuesta dibujar
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			_make(int(trio[2]), 0)
			m.roads_view.refresh(true)
			_focus_on(trio_c + trio_dir.cross(Vector3.UP) * 7.0, 10.0, atan2(trio_dir.x, trio_dir.z) + 1.57)
			_next()
		9:
			if _wait(2500): return false
			if not _sample(): return false
			gpu["tierra"] = _avg()
			_make(int(trio[2]), 2)
			m.roads_view.refresh(true)
			_next()
		10:
			if _wait(2500): return false
			if not _sample(): return false
			gpu["empedrado"] = _avg()
			_shot("09_pantalla_llena_de_empedrado.png")
			var a: Array = gpu.tierra
			var b: Array = gpu.empedrado
			print("DIBUJO tierra: GPU %.2f ms, %.0f cuadros/s · empedrado: GPU %.2f ms, %.0f cuadros/s" % [a[0], a[1], b[0], b[1]])
			if float(a[0]) > 0.0: _check("el empedrado no cuesta caro de dibujar (menos de 1,5 ms de GPU más en calidad baja)", float(b[0]) - float(a[0]) < 1.5, "%.2f → %.2f ms" % [a[0], b[0]])
			else: _check("el empedrado no cuesta caro de dibujar (pierde menos del 15 % de los cuadros por segundo)", float(b[1]) > float(a[1]) * 0.85, "%.0f → %.0f" % [a[1], b[1]])
			Engine.max_fps = 120
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			m.graphics.quality = "alta"
			# Jugando: la ficha de un camino de tierra nuevo, el botón, los peones que traen la piedra
			var side := trio_dir.cross(Vector3.UP)
			var c2: Vector3 = trio_c - side * 20.0
			for k in 12:
				var q := c2 - side * float(k) * 3.0
				if _ok([q - trio_dir * 15.0, q + trio_dir * 15.0]):
					live_road = _add([q - trio_dir * 15.0, q + trio_dir * 15.0])
					break
			_check("un camino de tierra para mejorar jugando", live_road > 0)
			if live_road < 0:
				quit()
				return false
			_make(live_road, 0)
			var pile: int = m.stocks.pile_for("piedra")
			_check("hay una pila de piedra", pile >= 0)
			m.stocks.deposit("piedra", 30)
			stone0 = int(m.stocks.amount("piedra"))
			_focus_on(m.roads.point_at(m.roads.get_road(live_road).puntos, 15.0), 22.0)
			var road_mid: Vector3 = m.roads.point_at(m.roads.get_road(live_road).puntos, 15.0)
			_after(1500, func(): _click(road_mid))
			_after(700, func():
				var rc = m.road_card
				_check("un clic abre la ficha", rc._panel.visible and rc.selected == live_road)
				_check("dice cuánto acelera", "+25 %" in rc._speed.text, rc._speed.text)
				_check("ofrece mejorar a grava", rc._up_box.visible and rc._up_title.text == "Mejorar a grava", rc._up_title.text)
				var cost: Dictionary = rc.upgrade_cost(m.roads.get_road(live_road), 1)
				_check("con la piedra que pide (2 cada 10 m: 6)", int(cost.piedra) == 6, str(cost))
				_shot("10_ficha_tierra.png", true)
				_press(rc._up_btn))
			_after(700, func():
				var rc = m.road_card
				_check("al apretar, se mejora a grava", rc._prog_box.visible and rc._prog_title.text == "Mejorando a grava", rc._prog_title.text)
				_check("y lo avisa", _said("Se va a mejorar a grava"))
				_check("el botón de mejorar se va mientras tanto", not rc._up_box.visible)
				_check("y aparece la prioridad, apagada", rc._prio_row.visible and not rc._prio.button_pressed)
				_shot("11_ficha_mejorando.png", true)
				_press(rc._prio))
			_after(500, func():
				_check("la prioridad se prende desde la ficha", int(m.roads.get_road(live_road).get("prioridad", 0)) == 1)
				clock.running = true
				clock.set_speed(5.0))
			_next()
		11:
			# Los peones traen la piedra y echan la grava (hasta 4 minutos)
			var r: Dictionary = m.roads.get_road(live_road)
			var up: Dictionary = m.roads.upgrade_of(r)
			if Reloj.ms() - t0 > 3000 and not gpu.has("foto_obra"):
				for p in m.people.all():
					var st: Dictionary = p.current_step()
					if String(st.get("k", "")) in ["piedra_camino", "apisonar"] and int(st.get("camino", -1)) == live_road:
						gpu["foto_obra"] = true
						m.camera_rig.focus(p.position, 12.0)
						_after(1200, func(): _shot("12_peon_mejorando.png"))
						return false
			if up.is_empty():
				_check("los peones trajeron la piedra y echaron la grava", m.roads.title_of(r) == "Camino de grava", m.roads.title_of(r))
				_check("la pila tiene 6 piedras menos", int(m.stocks.amount("piedra")) <= stone0 - 6, "%d → %d" % [stone0, int(m.stocks.amount("piedra"))])
				_check("avisó que terminó", _said("Camino terminado"))
				clock.running = false
				_next()
				return false
			if _wait(240000): return false
			_check("la mejora termina en 4 minutos", false, str(up))
			quit()
		12:
			if _wait(800): return false
			var rc = m.road_card
			if not rc._panel.visible or rc.selected != live_road: rc.select(live_road)
			_after(500, func():
				_check("la ficha: de grava, +40 %", rc._name.text == "Camino de grava" and "+40 %" in rc._speed.text, rc._name.text + " · " + rc._speed.text)
				_check("terminado, la prioridad no se ofrece", not rc._prio_row.visible)
				_check("y ofrece el empedrado", rc._up_title.text == "Mejorar a empedrado", rc._up_title.text)
				_focus_on(m.roads.point_at(m.roads.get_road(live_road).puntos, 15.0), 14.0)
				_shot("13_ficha_grava.png", true))
			_after(800, func():
				# Cancelar una mejora a medias: la piedra que esperaba vuelve a la pila
				var rc2 = m.road_card
				rc2.upgrade(live_road)
				clock.running = false
				gpu["antes"] = _stone_seen()   # pilas y manos: con la prioridad, un peón puede sacar una de la pila mientras tanto
				var got: int = m.stocks.take_n(m.stocks.pile_for("piedra"), 901, 3)   # tres que ya le habían llevado
				var took: int = m.roads.deliver_stone(live_road, 0, 901, got)
				print("la sonda entregó %d de %d (lo que ya traían otros no lo toma)" % [took, got])
				if took < got: m.stocks.deposit("piedra", got - took))   # lo que el tramo no tomó vuelve (como lo devuelve un peón)
			_after(500, func(): _press(m.road_card._cancel_btn))   # el botón aparece recién al cuadro siguiente
			_after(500, func():
				var rc3 = m.road_card
				_check("cancelar pide confirmar", "Seguro" in rc3._cancel_btn.text, rc3._cancel_btn.text)
				_press(rc3._cancel_btn))
			_after(500, func():
				var r: Dictionary = m.roads.get_road(live_road)
				_check("cancelada: no queda mejora", m.roads.upgrade_of(r).is_empty())
				_check("la piedra volvió a la pila", int(r.tramos[0].piedra) == 0 and _stone_seen() == int(gpu.antes) and _said("Mejora cancelada"), "%d contra %d (pilas y manos)" % [_stone_seen(), int(gpu.antes)])
				_check("y la ficha vuelve a ofrecer el empedrado", m.road_card._up_box.visible))
			_next()
		13:
			if not _pending.is_empty(): return false
			print("RESULTADO: %d fallas" % fails)
			quit(1 if fails > 0 else 0)
	return false

## Junta 90 cuadros de verdad (el tiempo de la GPU y el del cuadro): true cuando ya están.
func _sample() -> bool:
	_samples.append([RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport().get_viewport_rid()), Time.get_ticks_usec()])
	return _samples.size() >= 90

## [GPU ms promedio, cuadros por segundo] de lo juntado, y vacía la lista.
func _avg() -> Array:
	var g := 0.0
	for s in _samples: g += float(s[0])
	var secs := float(int(_samples[-1][1]) - int(_samples[0][1])) / 1000000.0
	var out := [g / _samples.size(), float(_samples.size() - 1) / maxf(secs, 0.0001)]
	_samples.clear()
	return out

## La piedra de las pilas más la que lleva la gente en la mano.
func _stone_seen() -> int:
	var n: int = int(m.stocks.amount("piedra"))
	for p in m.people.all(): if p.carry == "piedra": n += int(p.carry_n)
	return n

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
