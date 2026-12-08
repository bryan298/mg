extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El resto del 9.2 en el juego, con input de verdad: V pone una choza (la primera casa); el
## pasto de adentro desaparece; un clic sobre la obra abre su panel y el botón de prioridad la
## sube; los peones le llevan los troncos y la levantan; se mudan cuatro y de noche duermen ahí
## (no en las carpas); de los demás, nadie cansado queda levantado (se duerme por cansancio, no por la hora: 7-dic). Y una obra cancelada devuelve lo que ya le habían llevado.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_choza.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/choza/"
var fase := 0
var _trace := {}
var _trace_last := {}
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var spot := Vector3.INF
var hut := -1
var other := -1
var wood_before := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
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
func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func Plan_desc(p) -> String:
	return "camina" if p.walking else String(p.current_step().get("que", p.current_step().get("k", "?")))
func _give_wood(n: int) -> void:   # lo ya cosechado (como si se hubiera talado antes)
	m.stocks.deposit("madera", n)
	m.stocks.harvested("madera", n)

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			_give_wood(7)
			for k in 60:   # un lugar para la choza al lado del campamento
				var a := k * 0.7
				var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * (18.0 + k * 0.3)
				m.build_tool.tipo = "choza"
				if m.build_tool.check(q) == "":
					spot = q
					break
			_check("hay lugar para la choza", spot != Vector3.INF)
			m.camera_rig.yaw = 0.8
			_focus_on(spot, 24.0)
			_next()
		1:
			if _wait(1200): return false
			_click(m.toolbar.cat_button_of("choza").get_global_rect().get_center())   # el medallón de su pestaña en la barra de construir (8-dic)
			_next()
		2:
			if _wait(400): return false
			_check("el medallón de la vivienda abre el menú de construir", m.toolbar._menu.visible)
			_shot("choza_00_menu.png")
			var entry = m.toolbar._menu.find_child("Construir_choza", true, false)
			_click(entry.get_global_rect().get_center())
			_next()
		3:
			if _wait(400): return false
			_check("la entrada del menú prende la choza", m.build_tool.active and m.build_tool.tipo == "choza" and not m.toolbar._menu.visible)
			_move(_screen(spot))
			fase = 31   # el fantasma, y después el clic que pone la obra (fase 4)
			t0 = Reloj.ms()
		31:
			if _wait(700): return false
			_shot("choza_01_fantasma.png")
			_click(_screen(spot))
			fase = 4
			t0 = Reloj.ms()
		4:
			if _wait(600): return false
			hut = m.sites.sites[0].id if m.sites.sites.size() == 1 else -1
			_check("el clic pone la choza", hut >= 0 and m.sites.sites[0].tipo == "choza")
			var s = m.sites.get_site(hut)
			_check("adentro no queda pasto", m.grass.grass_in(Vector2(s.pos.x, s.pos.z), 2.6) == 0)
			_click(_screen(s.pos))   # un clic sobre la obra: su panel
			_next()
		5:
			if _wait(500): return false
			_check("el clic abre el panel de la obra", m.site_card.selected == hut and m.site_card._panel.visible, m.site_card._mats.text)
			m.site_card._prio.button_pressed = true   # el botón de prioridad
			_shot("choza_02_panel.png")
			_check("la prioridad sube", int(m.sites.get_site(hut).prioridad) == 1)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		6:
			var s = m.sites.get_site(hut)
			if not has_meta("armazon") and m.sites.progress(hut) > 0.45 and s.estado != "lista":
				set_meta("armazon", true)
				clock.set_speed(1.0)
				_focus_on(s.pos, 14.0)
				t0 = Reloj.ms()
			if has_meta("armazon") and not has_meta("armazon_foto") and not _wait(900):
				set_meta("armazon_foto", true)
				_shot("choza_025_armazon.png")
				clock.set_speed(5.0)
			if s.estado != "lista" and clock.hour < 19.0: return false
			clock.set_speed(1.0)
			_check("la choza se terminó", s.estado == "lista", "a las %.1f" % clock.hour)
			var neighbors = m.people.all().filter(func(p): return p.home == hut)
			_check("se mudan cuatro", neighbors.size() == 4, ", ".join(neighbors.map(func(p): return p.name)))
			_focus_on(s.pos, 16.0)
			_next()
		7:
			if _wait(1500): return false
			if (not m.nav._dirty.is_empty() or not m.nav._baking.is_empty()) and _wait(12000): return false   # que la malla ya tenga la casa
			if not has_meta("malla_ms"): set_meta("malla_ms", Reloj.ms())
			if Reloj.ms() - int(get_meta("malla_ms")) < 1000: return false   # y que el mapa la haya tomado (se sincroniza en el cuadro siguiente)
			_shot("choza_03_terminada.png")
			# La casa terminada se rodea: un camino de un costado al otro no pasa por adentro
			var hs = m.sites.get_site(hut)
			var bh := Basis(Vector3.UP, float(hs.yaw))
			var a: Vector3 = hs.pos + bh * Vector3(-5.5, 0, 0)
			var b: Vector3 = hs.pos + bh * Vector3(5.5, 0, 0)
			var path: PackedVector3Array = m.nav.find_path(Vector3(a.x, t.ground_height(a.x, a.z), a.z), Vector3(b.x, t.ground_height(b.x, b.z), b.z))
			var inside := 0
			for k in range(1, path.size()):   # cada tramo, de a 20 cm
				var seg: Vector3 = path[k] - path[k - 1]
				for j in int(seg.length() / 0.2) + 1:
					var q: Vector3 = bh.inverse() * (path[k - 1] + seg * (j * 0.2 / maxf(seg.length(), 0.001)) - hs.pos)
					if absf(q.x) < 2.6 and absf(q.z) < 2.1: inside += 1
			_check("el camino rodea la casa", path.size() > 1 and inside == 0, "%d puntos, %d adentro" % [path.size(), inside])
			clock.hour = 20.5
			m.atmosphere.apply_hour(20.5)
			clock.set_speed(5.0)
			_next()
		8:
			for q in m.people.all():   # el rastro de cada uno desde las 20:30 (para la falla de las carpas)
				var w := "%s" % String(q.current_step().get("que", ""))
				if String(_trace_last.get(q.id, "")) != w:
					_trace_last[q.id] = w
					_trace[q.id] = _trace.get(q.id, []) + ["%.2f %s (comida %d agua %d descanso %d)" % [clock.hour, w, int(q.needs.get("saciedad", 0)), int(q.needs.get("hidratacion", 0)), int(q.needs.get("descanso", 0))]]
			if clock.hour < 23.5 and clock.hour > 6.0: return false
			var s = m.sites.get_site(hut)
			var door: Vector3 = s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 2.4 + 0.7)
			var awake = m.people.all().filter(func(p): return p.home == hut and not p.hidden())
			# Alguien se levantó a comer, o se estaba calentando en su carpa desde antes de mudarse (el reloj
			# salta de las 14 a las 20:30 y el rato de calentarse sigue): que llegue a la choza, hasta las 4
			var away = m.people.all().filter(func(p): return p.home == hut and p.hidden() and Vector2(p.position.x - door.x, p.position.z - door.z).length() >= 2.0)
			if (not awake.is_empty() or not away.is_empty()) and (clock.hour >= 23.5 or clock.hour < 4.0): return false
			clock.set_speed(1.0)
			var inside = m.people.all().filter(func(p): return p.home == hut and p.hidden() and Vector2(p.position.x - door.x, p.position.z - door.z).length() < 2.0)
			var detail := []
			for p in m.people.all().filter(func(p): return p.home == hut):
				detail.append("%s %s a %.1f m de la puerta%s" % [p.name.get_slice(" ", 0), Plan_desc(p), Vector2(p.position.x - door.x, p.position.z - door.z).length(), " (adentro)" if p.hidden() else ""])
			_check("de noche duermen en la choza", inside.size() == 4, "%d de 4 · %s" % [inside.size(), "; ".join(detail)])
			# Los demás: la noche es solo visual (7-dic), se duerme por cansancio. Levantado puede estar el que no está
			# cansado (descanso por encima de SLEEP_AT; el noctámbulo, del 80 %); cansado y levantado, no
			var sleep_at: float = float(load("res://src/people/people_balance.gd").SLEEP_AT)
			var tired_up = m.people.all().filter(func(p): return p.home != hut and not p.hidden() and String(p.current_step().get("k", "")) != "dormir" and float(p.needs.get("descanso", 100.0)) < sleep_at * (0.8 if "noctambulo" in p.traits else 1.0))
			var up: Array = []
			for p in tired_up:
				up.append("%s %s · %s · rasgos %s (comida %d, agua %d, descanso %d)" % [p.name.get_slice(" ", 0), Plan_desc(p), String(p.current_step().get("que", "")), str(p.traits), int(p.needs.get("saciedad", 0)), int(p.needs.get("hidratacion", 0)), int(p.needs.get("descanso", 0))])
			for p in tired_up: print("RASTRO %s: %s" % [p.name, " → ".join(_trace.get(p.id, []))])
			_check("de los demás, nadie cansado levantado", tired_up.is_empty(), "%.1f h · %s" % [clock.hour, "; ".join(up)])
			_focus_on(s.pos, 18.0)
			_next()
		9:
			if _wait(1200): return false
			_shot("choza_04_de_noche.png")
			# Cancelar: otra obra con un tronco entregado
			clock.hour = 9.0
			m.atmosphere.apply_hour(9.0)
			wood_before = m.stocks.amount("madera")
			other = m.sites.place("deposito", t.spawn + Vector3(-25, 0, -25), 0.0)
			m.sites.reserve_haul(other, "madera", 999)
			m.stocks.take(m.stocks.pile_of("madera", t.spawn), 999)
			m.sites.deliver(other, "madera", 1, 999)
			m.site_card.select(other)
			m.site_card._cancel.emit_signal("pressed")
			_next()
		10:
			if _wait(400): return false
			_check("cancelar devuelve el tronco a la pila", m.sites.get_site(other).is_empty() and m.stocks.amount("madera") == wood_before, "%d → %d" % [wood_before, m.stocks.amount("madera")])
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			print("CHOZA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
