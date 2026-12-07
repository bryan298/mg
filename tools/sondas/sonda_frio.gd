extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 8.2 en el juego: la barra de arriba (fecha, hora, clima con su temperatura, lo que hay,
## la gente y la velocidad, con clics de verdad en pausa y ×1), los avisos a la vista, y el frío de
## verdad: un día de invierno con nevada, la gente que tirita y se le ve el aliento, que va a
## calentarse (los de la choza a la choza, los demás a las carpas) y la carta con la barra del calor.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_frio.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/frio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var warmed_people := {}
var shivered := {}
var t_start_h := 0.0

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
func _screen(pos: Vector3) -> Vector2:
	return root.get_viewport().get_camera_3d().unproject_position(Vector3(pos.x, t.ground_height(pos.x, pos.z) + 0.9, pos.z))
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "top_bar" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			_focus_on(t.spawn, 40.0)
			_next()
		1:
			if _wait(1500): return false
			var tb = m.top_bar
			_check("la barra dice el día y la estación", "primavera" in tb._date.text, tb._date.text)
			_check("y la temperatura", "°" in tb._temp.text, tb._temp.text)
			_check("y las raciones", tb._food.text != "", tb._food.text)
			# Un aviso del juego se ve (antes solo en el panel F8)
			root.get_node("/root/Events").say("Prueba de aviso: se ve a la izquierda.", "info")
			_next()
		2:
			if _wait(500): return false
			_check("el aviso se ve", m.notices.shown.size() >= 1 and m.notices.shown[0].node.visible)
			_shot("frio_01_barra_y_aviso.png")
			_click(m.top_bar._speed_btns[0.0].get_global_rect().get_center())   # pausa
			_next()
		3:
			if _wait(400): return false
			_check("el botón de pausa para el tiempo", clock.speed == 0.0)
			_click(m.top_bar._speed_btns[1.0].get_global_rect().get_center())
			_next()
		4:
			if _wait(400): return false
			_check("×1 lo vuelve a andar", clock.speed == 1.0)
			# El invierno: día de invierno a la mañana, nevando, y una choza terminada para 4
			clock.day = 3 * 7 + 3
			clock.hour = 7.0
			m.weather.force_now("nevada")
			m.atmosphere.apply_hour(7.0)
			var q: Vector3 = Vector3.INF
			for k in 60:
				var a := k * 0.7
				var c: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * (16.0 + k * 0.3)
				m.build_tool.tipo = "choza"
				if m.build_tool.check(c) == "":
					q = c
					break
			hut = m.sites.place("choza", Vector3(q.x, t.ground_height(q.x, q.z), q.z), 0.0)
			var s = m.sites.get_site(hut)
			for k in s.llego: pass
			s.llego = {"madera": 6}
			s.trabajo = 90.0
			s.estado = "lista"
			s["lena"] = 8.0   # con el fuego prendido (11a): sin leña abriga como paredes solas
			m.sites.changed.emit(hut)
			var n := 0
			for p in m.people.all():   # los primeros cuatro se mudan; todos arrancan con poco calor
				if n < 4:
					p.home = hut
					n += 1
				p.needs["calor"] = 45.0
			t_start_h = clock.hour
			clock.set_speed(2.0)
			_focus_on(t.spawn, 22.0)
			_next()
		5:
			for p in m.people.all():
				if p.needs.get("calor", 100.0) < 30.0 and not p.walking and not p.hidden(): shivered[p.id] = true
				var k: String = p.current_step().get("k", "")
				if k == "abrigarse": warmed_people[p.id] = p.home == hut
			if not has_meta("aliento_foto") and m.cold_fx.stats.puffs > 4:
				set_meta("aliento_foto", true)
				var who = null
				for p in m.people.all():
					if not p.hidden(): who = p
				if who: _focus_on(who.position, 12.0)
				t0 = Reloj.ms()
			if has_meta("aliento_foto") and not has_meta("aliento_ok") and not _wait(900):
				set_meta("aliento_ok", true)
				_shot("frio_02_nevada_aliento.png")
				_focus_on(t.spawn, 26.0)
			if clock.hour < t_start_h + 5.0: return false
			print("AIRE %.1f°  · %s" % [m.people_sim.air_c, m.top_bar._temp.text])
			_check("en invierno con nevada hace frío", m.people_sim.air_c < 0.0, "%.1f°" % m.people_sim.air_c)
			_check("la barra lo dice", "frío" in m.top_bar._temp_word.text or "helado" in m.top_bar._temp_word.text, m.top_bar._temp.text + " " + m.top_bar._temp_word.text)
			_check("se ve el aliento", m.cold_fx.stats.puffs > 0, "%d bocanadas" % m.cold_fx.stats.puffs)
			_check("alguien tiritó", not shivered.is_empty(), "%d" % shivered.size())
			_check("fueron a calentarse", warmed_people.size() >= 2, "%d" % warmed_people.size())
			_check("los de la choza, a la choza", warmed_people.values().any(func(v): return v), str(warmed_people))
			var warm_in_hut: Array = m.people.all().filter(func(p): return p.home == hut).map(func(p): return int(p.needs.get("calor", 0.0)))
			var warm_tent: Array = m.people.all().filter(func(p): return p.home != hut).map(func(p): return int(p.needs.get("calor", 0.0)))
			print("CALOR choza %s · carpas %s" % [str(warm_in_hut), str(warm_tent)])
			_check("la choza abriga más que la carpa", _avg(warm_in_hut) > _avg(warm_tent), "%.0f contra %.0f" % [_avg(warm_in_hut), _avg(warm_tent)])
			clock.set_speed(1.0)
			# La carta de alguien con frío
			_next()
		6:
			# La carta de alguien que está afuera (el que está adentro de la carpa no se ve)
			var cold = null
			for p in m.people.all():
				if not p.hidden() and p.current_step().get("k", "") != "abrigarse" and (cold == null or p.needs.get("calor", 100.0) < cold.needs.get("calor", 100.0)): cold = p
			if cold == null: return false
			m.villager_card.select(cold.id)
			_focus_on(cold.position, 14.0)
			_next()
		7:
			if _wait(500): return false
			var bars = m.villager_card._bars
			_check("la carta tiene la barra del calor", bars.has("calor") and m.villager_card._panel.visible, m.villager_card._bars.get("calor", [null, null])[1].text if bars.has("calor") else "")
			_shot("frio_03_carta_calor.png")
			_focus_on(m.sites.get_site(hut).pos, 18.0)
			m.villager_card.close()
			_next()
		8:
			if _wait(1200): return false
			_shot("frio_04_choza_humo.png")
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0)
			print("FRIO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

func _avg(a: Array) -> float:
	if a.is_empty(): return 0.0
	var s := 0.0
	for v in a: s += float(v)
	return s / a.size()

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
