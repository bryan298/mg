extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 9.3 en el juego, con input de verdad: el medallón de su pestaña abre el menú y se pone la cabaña del
## leñador (con su zona dibujada en el suelo al ubicarla) y la choza de la recolectora; se
## levantan; el automático reparte los puestos (primero la comida, dos peones libres); un clic
## sobre la cabaña abre su panel con las caritas de los que trabajan, "−" deja uno solo y
## "automático" lo vuelve a llenar; el leñador tala en su zona (sin marcar nada) y deja los
## troncos en la pila de la cabaña; la recolectora junta bayas y las deja en la suya.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_puestos.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/puestos/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var lodge := -1
var hut := -1
var lodge_spot := Vector3.INF
var hut_spot := Vector3.INF
var trees_before := 0
var wood_pile := -1
var berry_pile := -1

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

## Un lugar libre para `tipo` con al menos `need` cosas de `what` en su zona, lo más cerca del campamento.
func _spot_for(tipo: String, what: String, need: int) -> Vector3:
	var h = m.harvest
	var zona: float = m.sites.BUILDINGS[tipo].zona
	var best := Vector3.INF
	var best_d := INF
	m.build_tool.tipo = tipo
	for ring in range(10, 70, 3):
		for k in 24:
			var a := k * TAU / 24.0
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) != "": continue
			if h.left_in(q, zona * 0.8, what, clock.day) < need: continue
			var d := q.distance_to(t.spawn)
			if d < best_d:
				best_d = d
				best = q
		if best != Vector3.INF: return best
	return best

func _place_with_menu(tipo: String, spot: Vector3) -> void:
	_click(m.toolbar.cat_button_of(tipo).get_global_rect().get_center())   # el medallón de su pestaña en la barra de construir (8-dic)
	await create_timer(0.4).timeout
	var entry = m.toolbar._menu.find_child("Construir_" + tipo, true, false)
	_click(entry.get_global_rect().get_center())
	await create_timer(0.3).timeout
	_move(_screen(spot))

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("TIMEOUT"); quit(); return false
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
			m.stocks.deposit("madera", 10)   # lo que ya se había talado
			m.stocks.harvested("madera", 10)
			lodge_spot = _spot_for("lenador", "arbol", 8)
			hut_spot = _spot_for("recolectora", "bayas", 3)
			_check("hay lugar para la cabaña con árboles en su zona", lodge_spot != Vector3.INF)
			_check("hay lugar para la recolectora con matas en su zona", hut_spot != Vector3.INF)
			if lodge_spot == Vector3.INF or hut_spot == Vector3.INF:
				quit()
				return false
			m.camera_rig.yaw = 0.7
			_focus_on(lodge_spot, 46.0)
			_next()
		1:
			if _wait(1200): return false
			_place_with_menu("lenador", lodge_spot)
			_next()
		2:
			if _wait(1500): return false
			_check("el menú prende la cabaña del leñador", m.build_tool.active and m.build_tool.tipo == "lenador")
			_check("al ubicarla se ve su zona", m.build_tool._zone.visible)
			_shot("puestos_01_ubicar_con_zona.png")
			_click(_screen(lodge_spot))
			_next()
		3:
			if _wait(600): return false
			for s in m.sites.sites:
				if s.tipo == "lenador": lodge = s.id
			_check("el clic pone la cabaña", lodge >= 0)
			trees_before = m.harvest.left_in(m.sites.get_site(lodge).pos, 24.0, "arbol", clock.day)
			_focus_on(hut_spot, 46.0)
			_next()
		4:
			if _wait(800): return false
			_place_with_menu("recolectora", hut_spot)
			_next()
		5:
			if _wait(1500): return false
			_click(_screen(hut_spot))
			_next()
		6:
			if _wait(600): return false
			for s in m.sites.sites:
				if s.tipo == "recolectora": hut = s.id
			_check("el clic pone la choza de la recolectora", hut >= 0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		7:
			var a = m.sites.get_site(lodge)
			var b = m.sites.get_site(hut)
			if not has_meta("dia0"): set_meta("dia0", clock.day)
			# Dos obras lejos y los troncos de a uno: pueden necesitar otra mañana (la noche pasa
			# entera: saltearla deja a la gente agotada y duerme de día)
			if (a.estado != "lista" or b.estado != "lista") and (clock.day == int(get_meta("dia0")) or clock.hour < 18.0): return false
			_check("se levantaron las dos", a.estado == "lista" and b.estado == "lista", "día %d, a las %.1f" % [clock.day - int(get_meta("dia0")) + 1, clock.hour])
			# Que quede tiempo de verlos trabajar: si terminaron tarde, se espera a la mañana
			# siguiente (rebobinar la hora deja a la gente con dos horas de sueño y duerme hasta la tarde)
			set_meta("esperar_manana", true)
			m.people_sim.jobs_dirty = true
			_next()
		8:
			if has_meta("esperar_manana") and (clock.hour < 8.0 or clock.hour > 11.5): return false   # terminadas de noche: a la mañana
			if has_meta("esperar_manana"): clock.set_speed(1.0)
			remove_meta("esperar_manana")
			if _wait(800): return false
			var people: Array = m.people.all()
			var lw: Array = people.filter(func(p): return p.job == lodge)
			var hw: Array = people.filter(func(p): return p.job == hut)
			var adults: int = people.filter(func(p): return p.stage(float(clock.day)) == "adulto").size()
			print("ADULTOS %d · leñadores %s · recolectores %s" % [adults, str(lw.map(func(p): return p.name)), str(hw.map(func(p): return p.name))])
			_check("la recolectora se llena primero", hw.size() == mini(2, maxi(adults - 2, 0)))
			_check("quedan dos peones libres", adults - lw.size() - hw.size() >= mini(2, adults))
			for i in m.stocks.piles.size():
				var pile: Dictionary = m.stocks.piles[i]
				if int(pile.get("obra", -1)) == lodge: wood_pile = i
				if int(pile.get("obra", -1)) == hut: berry_pile = i
			_check("la cabaña y la choza tienen su pila", wood_pile >= 0 and berry_pile >= 0)
			_focus_on(m.sites.get_site(lodge).pos, 26.0)
			_next()
		9:
			if _wait(900): return false
			_click(_screen(m.sites.get_site(lodge).pos))
			_next()
		10:
			if _wait(700): return false
			_check("el clic abre el panel de la cabaña", m.site_card.selected == lodge and m.site_card._work.visible)
			_check("se ve su zona en el suelo", m.site_card._zone.visible)
			_shot("puestos_02_panel_cabana.png")
			var before: int = m.people.all().filter(func(p): return p.job == lodge).size()
			if before > 0:
				m.site_card._minus.emit_signal("pressed")
				set_meta("before", before)
			_next()
		11:
			if _wait(600): return false
			var s = m.sites.get_site(lodge)
			var now: int = m.people.all().filter(func(p): return p.job == lodge).size()
			if has_meta("before"):
				_check("con − queda uno menos y deja de ser automático", now == int(get_meta("before")) - 1 and not s.auto, "%d → %d" % [int(get_meta("before")), now])
			m.site_card._auto.button_pressed = true
			_next()
		12:
			if _wait(900): return false
			_check("automático lo vuelve a llenar", m.sites.get_site(lodge).auto)
			_shot("puestos_02b_panel_retratos.png")
			# Mover la zona: el botón, el mouse a 30 m hacia el bosque y un clic
			_click(m.site_card._move_btn.get_global_rect().get_center())
			var lp: Vector3 = m.sites.get_site(lodge).pos
			var to_forest := Vector3.ZERO
			for id in m.harvest.ids_in(lp, 24.0, "arbol", clock.day): to_forest += m.harvest.nodes[id].pos - lp
			var aim: Vector3 = lp + (to_forest.normalized() if to_forest.length() > 0.1 else Vector3.RIGHT) * 30.0
			set_meta("aim", aim)
			_focus_on(lp + (aim - lp) * 0.5, 60.0)
			_next()
		13:
			if _wait(700): return false
			_check("el botón prende mover la zona", m.site_card.moving_zone)
			_move(_screen(get_meta("aim")))
			_next()
		14:
			if _wait(700): return false
			_shot("puestos_03_mover_zona.png")
			_click(_screen(get_meta("aim")))
			_next()
		15:
			if _wait(600): return false
			var s = m.sites.get_site(lodge)
			_check("el clic deja la zona ahí", s.has("zona_c") and Vector2(s.zona_c.x - get_meta("aim").x, s.zona_c.z - get_meta("aim").z).length() < 3.0 and not m.site_card.moving_zone)
			m.site_card.move_zone_to(s.pos)   # de vuelta alrededor de la cabaña, para lo que sigue
			_check("y vuelve al edificio", not m.sites.get_site(lodge).has("zona_c"))
			m.site_card.close()
			_click(m.toolbar._jobs_btn.get_global_rect().get_center())   # la ventana de oficios
			_next()
		16:
			if _wait(800): return false
			_check("la bolsa abre la ventana de oficios", m.professions._panel.visible)
			var row = m.professions._rows["lenador"]
			_check("dice cuántos leñadores hay", row.count.text == "2/2", row.count.text)
			_check("y los peones libres", "Peones libres" in m.professions._idle.text, m.professions._idle.text)
			_shot("puestos_04_oficios.png")
			var e := InputEventKey.new()   # P la cierra
			e.keycode = KEY_P
			e.pressed = true
			Input.parse_input_event(e)
			_next()
		17:
			if _wait(400): return false
			_check("P la cierra", not m.professions._panel.visible)
			clock.set_speed(5.0)
			_next()
		18:
			# Medio día de trabajo: troncos en la pila de la cabaña y bayas en la de la choza
			if not has_meta("tala_foto"):
				for p in m.people.all():
					var st: Dictionary = p.current_step()
					if p.job == lodge and not p.walking and st.get("k") == "trabajar" and p.step_t > 3.0:
						set_meta("tala_foto", true)
						clock.set_speed(1.0)
						m.site_card.close()
						_focus_on(p.position, 14.0)
						t0 = Reloj.ms()
						break
			if has_meta("tala_foto") and not has_meta("tala_ok") and not _wait(800):
				set_meta("tala_ok", true)
				_shot("puestos_04b_leñador_talando.png")
				clock.set_speed(5.0)
			if not has_meta("desde"):
				set_meta("desde", clock.hour)
				# Descansados: la sonda mira que cada uno trabaje en su zona, no el cansancio. Con las obras del
				# primer día terminadas a medianoche, los que construyeron hasta tarde dormían la siesta del agotado
				# justo en estas siete horas, y según quién fuera fallaba un oficio u otro (5-dic)
				for p in m.people.all(): p.needs["descanso"] = 100.0
			if int(clock.hour) != int(get_meta("ult_h", -1)):
				set_meta("ult_h", int(clock.hour))
				for p in m.people.all().filter(func(q): return q.job == hut or q.job == lodge):
					var node: int = m.harvest.reserved_by(p.id)
					var dist := -1.0
					if node >= 0: dist = Vector2(p.position.x - m.harvest.nodes[node].pos.x, p.position.z - m.harvest.nodes[node].pos.z).length()
					var pl: Array = p.plan.map(func(x): return x.get("k"))
					# Con el porqué de lo que eligió y, si en su zona no hay qué juntar, el motivo (para
					# entender una corrida en la que la pila quedó vacía)
					var js: Dictionary = m.sites.get_site(p.job)
					var inf: Dictionary = m.sites.BUILDINGS[js.tipo]
					var none: String = m.harvest.why_none(m.sites.zone_center(js), float(inf.zona), String(inf.cosecha), clock.day, m.people_sim.now_hours())
					print("H%.1f %s · %s · %s · mata %d a %.1f m · plan %s paso %d · por qué %s%s" % [clock.hour, p.name.get_slice(" ", 0), "camina" if p.walking else "quieto", str(p.current_step().get("que", "")), node, dist, str(pl), p.step, str(p.why.slice(0, 2)), "" if none == "" else " · sin mata: " + none])
			if clock.hour < minf(float(get_meta("desde")) + 7.0, 17.0): return false
			var wood: int = int(m.stocks.piles[wood_pile].n)
			var berries: int = int(m.stocks.piles[berry_pile].n)
			var trees_now: int = m.harvest.left_in(m.sites.get_site(lodge).pos, 24.0, "arbol", clock.day)
			_check("el leñador taló en su zona", trees_now < trees_before, "%d → %d árboles" % [trees_before, trees_now])
			# En la pila, o en camino a ella (la auditoría del 7-dic: con el pozo y las bayas a 60 m, el leñador pasa la mañana
			# tomando agua y comiendo; comiendo hasta llenarse, sus primeros troncos iban en camino justo a la hora de contar)
			var carrying: int = m.people.all().filter(func(q): return q.job == lodge and q.carry == "madera").size()
			_check("los troncos están en la pila de la cabaña (o van en camino)", wood > 0 or carrying > 0, "%d en la pila, %d leñadores llevándolos" % [wood, carrying])
			for p in m.people.all().filter(func(q): return q.job == hut):
				print("RECOLECTOR %s · %s · paso %s · por qué %s" % [p.name, "camina" if p.walking else "quieto", str(p.current_step().get("que", "")), str(p.why.slice(0, 3))])
			print("MATAS en la zona: %d" % m.harvest.left_in(m.sites.get_site(hut).pos, 30.0, "bayas", clock.day))
			# Lo que llegó a su pila: lo que hay, más lo que ya se comieron (desde el 11c las bayas, que se
			# pudren antes, se comen primero: la pila de la choza se vacía apenas llegan) y lo podrido
			var ate: int = int(m.stocks.eaten.get("bayas", 0))
			var rot: int = int(m.stocks.spoiled.get("bayas", 0))
			_check("la recolectora juntó bayas en su choza", berries + ate + rot > 0, "%d en la pila, %d comidas, %d podridas" % [berries, ate, rot])
			var marked: int = m.harvest.marked.size()
			_check("nadie marcó nada: lo hicieron por su puesto", marked == 0)
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			clock.set_speed(1.0)
			_focus_on(m.sites.get_site(lodge).pos, 22.0)
			_next()
		19:
			if _wait(1500): return false
			_shot("puestos_05_cabana_con_troncos.png")
			_focus_on(m.sites.get_site(hut).pos, 18.0)
			_next()
		20:
			if _wait(1500): return false
			_shot("puestos_06_recolectora.png")
			print("PUESTOS: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
