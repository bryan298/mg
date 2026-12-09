extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 11a en el juego, con input de verdad: en invierno, el medallón de su pestaña abre el menú y se pone la
## leñera; una choza con cuatro vecinos y casi sin leña se queda sin ella (el aviso de arriba, el
## medallón del copo sobre la choza, su panel en rojo y sin humo); el hachero tala un árbol de su
## zona, lo parte ahí mismo (con astillas) y lleva tres atados a la pila de la leñera (paso 11); los
## de la choza la van a buscar de a dos y la guardan: vuelve el humo, se va el copo y el panel dice
## cuánto le alcanza; la barra de arriba, para cuántos días de invierno; el panel de la leñera, su
## zona y su meta (− y +). Y nada se pierde: troncos y leña cierran con lo que había.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_lena.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/lena/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var yard := -1
var hut := -1
var yard_spot := Vector3.INF
var yard_pile := -1
var wood0 := 0
var wood_made0 := 0
var homes0 := 0.0
var ran_out := false
var ran_out_at := -1
var saw_cold_badge := false
var split_photo := false
var chips := 0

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

## Un lugar libre para `tipo`, lo más cerca del campamento.
func _spot_for(tipo: String, from_r: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from_r, 70, 3):
		for k in 24:
			var a := k * TAU / 24.0 + 0.3
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## Un lugar libre para `tipo` cerca de `center`.
func _spot_near(tipo: String, center: Vector3, from_r: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from_r, 60, 2):
		for k in 24:
			var q: Vector3 = center + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return _spot_for(tipo, 20)

## Un lugar libre para la leñera con árboles en su zona (paso 11: tala ahí), lo más cerca del campamento.
func _spot_with_trees(tipo: String, need: int) -> Vector3:
	m.build_tool.tipo = tipo
	var zona: float = float(m.sites.BUILDINGS[tipo].get("zona", 0.0))
	for ring in range(12, 160, 3):
		for k in 24:
			var a := k * TAU / 24.0 + 0.3
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "" and m.harvest.left_in(q, zona * 0.8, "arbol", clock.day) >= need: return q
	return Vector3.INF

## Una obra terminada al momento (como si la hubieran levantado).
func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	var info: Dictionary = m.sites.BUILDINGS[s.tipo]
	s.llego = info.pide.duplicate()
	s.trabajo = float(info.trabajo)
	s.estado = "lista"
	m.sites.changed.emit(id)

## Toda la leña que hay: en las pilas, en las manos, guardada en las casas y quemada.
func _firewood_total() -> float:
	var hands := 0
	for p in m.people.all():
		if p.carry == "leña": hands += p.carry_n
	var homes := 0.0
	for s in m.sites.sites: homes += float(s.get("lena", 0.0))
	return float(m.stocks.amount("leña") + hands) + homes + m.sites.burned

func _process(_d: float) -> bool:
	if Reloj.ms() > 480000: print("TIMEOUT"); quit(); return false
	if fase >= 6 and fase < 11: _watch()
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 3 * 7 + 3   # invierno
			clock.hour = 8.5
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.5)
			m.stocks.deposit("madera", 6)   # lo que ya se había talado (queda para las obras: la leñera tala en su zona)
			m.stocks.harvested("madera", 6)
			yard_spot = _spot_with_trees("lenera", 6)
			_check("hay lugar para la leñera", yard_spot != Vector3.INF)
			if yard_spot == Vector3.INF:
				quit()
				return false
			m.camera_rig.yaw = 0.7
			_focus_on(yard_spot, 40.0)
			_next()
		1:
			if _wait(1200): return false
			_click(m.toolbar.cat_button_of("lenera").get_global_rect().get_center())   # el medallón de su pestaña en la barra de construir (8-dic)
			_next()
		2:
			if _wait(500): return false
			var entry = m.toolbar._menu.find_child("Construir_lenera", true, false)
			_check("el menú de construir tiene la leñera", entry != null)
			_shot("lena_01_menu.png")
			if entry == null:
				quit()
				return false
			_click(entry.get_global_rect().get_center())
			_next()
		3:
			if _wait(400): return false
			_move(_screen(yard_spot))
			_next()
		4:
			if _wait(900): return false
			_check("el menú prende la leñera", m.build_tool.active and m.build_tool.tipo == "lenera")
			_shot("lena_02_ubicar.png")
			_click(_screen(yard_spot))
			_next()
		5:
			if _wait(600): return false
			for s in m.sites.sites:
				if s.tipo == "lenera": yard = s.id
			_check("el clic pone la leñera", yard >= 0)
			if yard < 0:
				quit()
				return false
			_finish(yard)
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == yard and m.stocks.piles[i].tipo == "leña": yard_pile = i
			_check("la leñera terminada tiene su pila de leña", yard_pile >= 0)
			m.sites.set_cupo(yard, 1)
			# Una choza con cuatro vecinos y una brasa de leña: se termina enseguida
			var q := _spot_near("choza", yard_spot, 8)   # al lado de la leñera (paso 11: la leñera tala junto al bosque; con la choza en el campamento, ir y volver por leña son 4 horas)
			hut = m.sites.place("choza", Vector3(q.x, t.ground_height(q.x, q.z), q.z), 0.0)
			_finish(hut)
			m.sites.get_site(hut)["lena"] = 0.08
			# Se mudan solos los cuatro que entran (main, al terminarse la choza): no se agrega a nadie
			var residents: Array = m.people.all().filter(func(p): return p.home == hut)
			_check("se mudan cuatro, uno por cama", residents.size() == 4, str(residents.map(func(p): return p.name.get_slice(" ", 0))))
			wood0 = m.stocks.amount("madera")
			wood_made0 = int(m.stocks.produced.get("madera", 0))
			homes0 = _firewood_total()
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(1.0)
			_focus_on(m.sites.get_site(hut).pos, 22.0)
			_next()
		6:
			# Se termina la leña de la choza: el aviso arriba, el copo encima, sin humo
			if not ran_out: return false
			if ran_out_at < 0: ran_out_at = Reloj.ms()
			if not saw_cold_badge and Reloj.ms() - ran_out_at < 60000: return false   # hasta 60 s desde que esta fase ve la leña terminada (fase 12 de Gemini: el `not _wait` viejo esperaba sin tope)
			_check("con frío aparece el copo sobre la choza sin leña", saw_cold_badge, "aire %.1f°" % m.people_sim.air_c)
			var said: bool = m.notices.shown.any(func(e): return "leña" in String(e.text))
			_check("el aviso de arriba dice que se terminó la leña", said)
			_check("sin leña la chimenea no humea", not m.sites_view._nodes[hut].smoke.emitting)
			_check("ni se ve el fuego por la ventana", not m.sites_view._nodes[hut].luz.visible)
			_focus_on(m.sites.get_site(hut).pos + Vector3(0, 0, -2.0), 22.0)   # que entre el medallón de arriba
			_next()
		7:
			if _wait(1200): return false   # la escarcha sube en un segundo
			_check("y el techo se escarcha", float(m.sites_view._nodes[hut].get("cold", 0.0)) > 0.9, "%.2f" % float(m.sites_view._nodes[hut].get("cold", 0.0)))
			_shot("lena_03_choza_sin_lena.png")
			m.site_card.select(hut)
			_next()
		8:
			if _wait(600): return false
			var c = m.site_card
			_check("el panel de la choza dice que no tiene leña", c._wood_n.text == "0 / 8" and c._lasts.text == "sin leña", "%s · %s" % [c._wood_n.text, c._lasts.text])
			_check("con las caras de los cuatro que viven ahí", c._beds.get_child_count() == 4 and c._home.visible, str(c._beds.get_child_count()))
			_check("y la llama apagada", c._warm_icon.modulate.a < 0.9)
			_shot("lena_04_panel_sin_lena.png")
			m.site_card.close()
			_next()
		9:
			# El hachero tala en su zona, parte el tronco ahí mismo y lleva la leña a su pila (paso 11)
			if not split_photo: return false
			if int(m.stocks.piles[yard_pile].n) < 3: return false
			_check("un árbol, tres atados en la pila de la leñera", int(m.stocks.piles[yard_pile].n) >= 3, "%d a las %.1f h" % [int(m.stocks.piles[yard_pile].n), clock.hour])
			_check("los troncos de las pilas no se tocan: son para las obras", m.stocks.amount("madera") >= wood0, "en las pilas %d (había %d)" % [m.stocks.amount("madera"), wood0])
			var pv: Dictionary = m.camp_view._piles[yard_pile]
			var shown: int = pv.capas.filter(func(l): return l.visible).size()
			_check("la pila muestra capas enteras, no aplastada", pv.capas.size() == 7 and shown >= 1 and shown < 7, "%d de %d capas" % [shown, pv.capas.size()])
			_check("saltaron astillas al partir", chips > 0, "%d golpes" % chips)
			# Solo para esta foto: la choza queda delante de la pila desde cualquier lado que no
			# tape la leñera o el pozo, así que se la esconde un momento (y vuelve en la fase siguiente)
			(m.sites_view._nodes[hut].root as Node3D).visible = false
			_focus_on(m.stocks.piles[yard_pile].centro, 12.0)
			_next()
		10:
			if _wait(1000): return false
			_shot("lena_06_pila_de_lena.png")
			(m.sites_view._nodes[hut].root as Node3D).visible = true
			_focus_on(m.sites.get_site(hut).pos, 20.0)
			_next()
		11:
			# Los de la choza la van a buscar y la guardan
			if m.sites.firewood_of(m.sites.get_site(hut)) <= 0.0:
				if clock.hour > 17.0:
					var who: PackedStringArray = []
					var hp: Vector3 = m.sites.get_site(hut).pos
					for p in m.people.all():
						if p.home == hut: who.append("%s: %s %s" % [p.name.get_slice(" ", 0), "camina" if p.walking else String(p.current_step().get("que", "?")), str(p.why.slice(0, 3))])
					_check("guardaron leña antes de la tarde", false, "pila de la leñera a %d m de la choza · %s" % [int(Vector2(m.stocks.piles[yard_pile].centro.x - hp.x, m.stocks.piles[yard_pile].centro.z - hp.z).length()), " · ".join(who)])
					fase = 18
				return false
			_next()
		12:
			if _wait(2500): return false
			var s = m.sites.get_site(hut)
			_check("la choza tiene leña", m.sites.firewood_of(s) > 0.0, "%.2f" % m.sites.firewood_of(s))
			_check("vuelve el humo", m.sites_view._nodes[hut].smoke.emitting)
			_check("se va el copo", not hut in m.sites_view.cold_shown)
			var total: float = m.sites.firewood_total(m.stocks)
			_check("la barra de arriba cuenta la leña de las pilas y de las casas", m.top_bar._firewood.text == str(int(floor(total))), "%s / %.1f" % [m.top_bar._firewood.text, total])
			_check("y para cuántos días de invierno alcanza", m.top_bar._firewood_days.text.ends_with("días") or m.top_bar._firewood_days.text == "de sobra", m.top_bar._firewood_days.text)
			m.site_card.select(hut)
			_next()
		13:
			if _wait(700): return false
			var c = m.site_card
			_check("el panel dice cuánto le alcanza", c._wood_n.text != "0 / 8" and "alcanza" in c._lasts.text, "%s · %s" % [c._wood_n.text, c._lasts.text])
			_check("y la llama prendida", c._warm_icon.modulate.a > 0.99)
			_check("se ve el fuego por la ventana", m.sites_view._nodes[hut].luz.visible)
			_shot("lena_07_choza_con_lena.png")
			m.site_card.close()
			_next()
		14:
			# De cerca, el que lleva leña a su casa (panel 3): el atado al hombro
			var carrier = null
			for p in m.people.all():
				if p.home == hut and p.carry == "leña" and p.walking and not p.hidden(): carrier = p
			if carrier == null:
				if _wait(90000): return false
				_check("alguien lleva leña a la choza (para verlo de cerca)", false)
				_next()
				return false
			if not has_meta("lleva"):
				set_meta("lleva", carrier.id)
				t0 = Reloj.ms()
			_focus_on(carrier.position, 6.0)
			if _wait(700): return false
			_check("lleva leña al hombro (%d)" % carrier.carry_n, carrier.carry_n >= 1)
			_shot("lena_09_lleva_lena.png")
			_next()
		15:
			# El panel de la leñera: su hachero, su zona, su meta y su pila
			m.site_card.select(yard)
			_focus_on(m.sites.get_site(yard).pos, 16.0)
			_next()
		16:
			if _wait(900): return false
			var c = m.site_card
			_check("el panel de la leñera dice su zona", c._zone_text.text.begins_with("En su zona") or c._zone_text.text.begins_with("No queda"), c._zone_text.text)
			_check("y su meta", c._goal_row.visible and ("Leña:" in c._zone_text.text or "llegó a la meta" in c._zone_text.text), c._zone_text.text)   # la fila, siempre (fase 12 de Gemini: el `or` la salteaba)
			_check("y su pila", "atados de leña" in c._pile_text.text, c._pile_text.text)
			_check("con mover la zona (tala en su zona)", c._move_btn.get_parent().visible)
			_check("con su hachero", c._slots.get_child_count() == 2, str(c._slots.get_child_count()))
			_shot("lena_10_panel_lenera.png")
			var g0 := int(c._goal_n.text)
			(c._goal_row.find_child("MetaMas", true, false) as Button).pressed.emit()
			c._refresh()
			_check("+ sube la meta y la fija", int(c._goal_n.text) == g0 + 5 and c._goal_auto.visible, "%d → %s" % [g0, c._goal_n.text])
			c._goal_auto.pressed.emit()
			c._refresh()
			_check("y Sugerida la vuelve a las casas", int(c._goal_n.text) == g0 and not c._goal_auto.visible, c._goal_n.text)
			c.close()
			# El atardecer: la ventana encendida y la luz del fuego sobre la nieve (panel 4)
			if m.sites.firewood_of(m.sites.get_site(hut)) <= 0.0:   # con fuego seguro (sin leña el chequeo de la luz pasaba solo: fase 12 de Gemini), de una pila: la cuenta de los atados cierra
				var pile: int = m.stocks.pile_of("leña", m.sites.get_site(hut).pos)
				if pile >= 0 and m.stocks.free_of(pile) >= 2:   # sin tocar lo que otro ya reservó
					var put: int = m.sites.store_fuel(hut, "leña", 2)
					m.stocks.piles[pile].n = int(m.stocks.piles[pile].n) - put   # sale de la pila lo que entró a la casa
					m.stocks.changed.emit(pile)
			clock.hour = 20.4   # oscurece a las 20 (Clock.DUSK)
			m.atmosphere.apply_hour(20.4)
			m.camera_rig.yaw = 0.7   # como en las otras fotos de la choza: la ventana, a la derecha
			_focus_on(m.sites.get_site(hut).pos, 16.0)
			_next()
		17:
			if _wait(1500): return false
			var lit: bool = m.sites.firewood_of(m.sites.get_site(hut)) > 0.0
			_check("de noche la luz del fuego sale por la ventana", lit and m.sites_view._nodes[hut].light.visible, "leña %s · noche %.2f" % [str(lit), m.atmosphere.night_amount])
			_shot("lena_08_choza_de_noche.png")
			_next()
		18:
			var hands := 0
			for p in m.people.all():
				if p.carry == "madera": hands += p.carry_n
			var wood_made := int(m.stocks.produced.get("madera", 0)) - wood_made0
			var wood_ok: bool = m.stocks.amount("madera") + hands + int(m.stocks.used.get("madera", 0)) == wood0 + wood_made
			_check("ningún tronco se pierde", wood_ok, "pilas %d + manos %d + partidos %d = %d + %d talados" % [m.stocks.amount("madera"), hands, int(m.stocks.used.get("madera", 0)), wood0, wood_made])
			var made := float(int(m.stocks.produced.get("leña", 0)))
			_check("ningún atado se pierde", absf(_firewood_total() - homes0 - made) < 0.01, "%.2f contra %.2f + %d" % [_firewood_total(), homes0, int(made)])
			var st: Dictionary = m.people_sim.stats
			print("PARTIDOS %d · GUARDADOS %d · QUEMADO %.2f" % [int(st.get("split", 0)), int(st.get("stocked", 0)), m.sites.burned])
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0)
			print("LENA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

func _wood_in_hands() -> int:
	var n := 0
	for p in m.people.all():
		if p.carry == "madera": n += p.carry_n
	return n

## Mientras corre: si se terminó la leña, si se ve el copo, y la foto del hachero partiendo.
func _watch() -> void:
	if hut >= 0 and m.sites.firewood_of(m.sites.get_site(hut)) <= 0.0: ran_out = true
	if hut in m.sites_view.cold_shown: saw_cold_badge = true
	if split_photo or fase < 9: return
	for p in m.people.all():
		if p.job != yard or p.hidden(): continue
		var st: Dictionary = p.current_step()
		if st.get("k", "") != "partir": continue
		if not has_meta("hachero"):
			set_meta("hachero", p.id)
			m.people_view.hit.connect(func(_p): chips += 1)
			_focus_on(p.position, 8.0)
		if p.step_t > 6.0:
			split_photo = true
			_shot("lena_05_partiendo.png")

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
