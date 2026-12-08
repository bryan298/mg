extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 11b en el juego, con input de verdad: el medallón de su pestaña abre el menú y se pone la choza del
## pescador en la costa (tierra adentro no se puede: "lejos del agua"), con su zona dorada y los
## peces sobre el agua; se termina, el pescador va a un lugar de la orilla, pesca con la caña (la
## línea hasta la boya), saca el pez con un tirón y lo deja en la pila de la choza; el lugar
## descansa; el panel dice los lugares de pesca y lo que hay en la pila; no se pierde comida; una
## obra encima del muelle lo corre a otro lugar, y al guardar y cargar vuelve en el mismo.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_pesca.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/pesca/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var spot := Vector3.INF
var pile := -1
var fisher = null
var food0 := 0
var made0 := 0
var shot_fishing := false
var shot_reel := false
var pier_at0 := -1
var pier_at1 := -1
const SLOT := "prueba_pesca"   ## va a user://salmar/sondas/ (SaveStore lo decide solo con -s)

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

## Un lugar en la costa para la choza, lo más cerca del campamento.
func _coast_spot() -> Vector3:
	m.build_tool.tipo = "pescador"
	for ring in range(10, 160, 4):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## Toda la comida: en las pilas, en las manos, comida y podrida.
func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.stocks.eaten_total() + m.stocks.spoiled_total() + m.sites.stored_food() + hands

func _process(_d: float) -> bool:
	if Reloj.ms() > 480000: print("TIMEOUT"); quit(); return false
	if fase >= 6 and fase < 9: _watch()
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 8.5
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.5)
			var n_spots: int = m.harvest.nodes.filter(func(n): return n.tipo == "pesca").size()
			_check("la isla tiene lugares de pesca", n_spots > 50, "%d" % n_spots)
			# Tierra adentro: un lugar donde una choza común sí se puede poner, pero la del pescador no
			var inland := Vector3.INF
			for r in range(14, 80, 3):
				for k in 16:
					var q: Vector3 = t.spawn + Vector3(cos(k * 0.39), 0, sin(k * 0.39)) * float(r)
					m.build_tool.tipo = "choza"
					if m.build_tool.check(q) != "": continue
					m.build_tool.tipo = "pescador"
					if m.build_tool.check(q) != "":
						inland = q
						break
				if inland != Vector3.INF: break
			m.build_tool.tipo = "pescador"
			_check("tierra adentro no se puede: va en la costa", inland != Vector3.INF and "lejos del agua" in m.build_tool.check(inland), m.build_tool.check(inland) if inland != Vector3.INF else "sin lugar de prueba")
			spot = _coast_spot()
			_check("hay costa para la choza del pescador", spot != Vector3.INF)
			if spot == Vector3.INF:
				quit()
				return false
			m.camera_rig.yaw = 0.7
			_focus_on(spot, 40.0)
			_next()
		1:
			if _wait(1200): return false
			_click(m.toolbar.cat_button_of("pescador").get_global_rect().get_center())   # el medallón de su pestaña en la barra de construir (8-dic)
			_next()
		2:
			if _wait(500): return false
			var entry = m.toolbar._menu.find_child("Construir_pescador", true, false)
			_check("el menú tiene la choza del pescador", entry != null)
			if entry == null:
				quit()
				return false
			_click(entry.get_global_rect().get_center())
			_next()
		3:
			if _wait(400): return false
			_move(_screen(spot))
			_next()
		4:
			if _wait(1000): return false
			_check("el menú la prende y se ve su zona", m.build_tool.active and m.build_tool.tipo == "pescador" and m.build_tool._zone.visible)
			_shot("pesca_01_ubicar_con_zona.png")
			_click(_screen(spot))
			_next()
		5:
			if _wait(600): return false
			for s in m.sites.sites:
				if s.tipo == "pescador": hut = s.id
			_check("el clic pone la choza del pescador", hut >= 0)
			if hut < 0:
				quit()
				return false
			var s = m.sites.get_site(hut)
			var info: Dictionary = m.sites.BUILDINGS["pescador"]
			s.llego = info.pide.duplicate()
			s.trabajo = float(info.trabajo)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			m.sites.set_cupo(hut, 1)
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == hut and m.stocks.piles[i].tipo == "pescado_fresco": pile = i
			_check("la choza terminada tiene su pila de pescado", pile >= 0)
			food0 = _food()
			made0 = int(m.stocks.produced_food())
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(1.0)
			_focus_on(m.sites.get_site(hut).pos, 26.0)
			_next()
		6:
			# El pescador en la orilla, con la caña (lo sigue _watch hasta las dos fotos)
			if not (shot_fishing and shot_reel): return false
			_next()
		7:
			if m.stocks.piles[pile].n < 1:
				if clock.hour > 17.0:
					_check("dejó un pescado en la pila antes de la tarde", false)
					fase = 9
				return false
			_check("el pescado quedó en la pila de la choza", int(m.stocks.piles[pile].n) >= 1, str(m.stocks.piles[pile].n))
			_check("y el lugar de pesca descansa", not m.harvest.rested.is_empty(), str(m.harvest.rested.size()))
			var pier = m.sites_view.pier_of(hut)
			_check("la choza tiene su muelle en la orilla", pier != null and pier.is_inside_tree())
			# De costado: la choza, el muelle y el agua en la misma foto (de un lado la tapa el bosque,
			# del otro el agua queda detrás de la cámara)
			var hp: Vector3 = m.sites.get_site(hut).pos
			var to_water: Vector3 = (pier.global_position - hp) if pier else Vector3(0, 0, 1)
			m.camera_rig.yaw = atan2(to_water.x, to_water.z) - PI * 0.5
			_focus_on(hp.lerp(pier.global_position, 0.55) if pier else hp, 22.0)
			_next()
		8:
			if _wait(1000): return false
			_shot("pesca_04_choza_muelle_pila.png")
			m.site_card.select(hut)
			_next()
		9:
			if _wait(900): return false
			var c = m.site_card
			_check("el panel dice los lugares de pesca de su zona", "lugares de pesca" in c._zone_text.text or "lugar de pesca" in c._zone_text.text, c._zone_text.text)
			_check("y lo que hay en su pila", "pescado" in c._pile_text.text, c._pile_text.text)
			_shot("pesca_05_panel.png")
			c.close()
			var made := int(m.stocks.produced_food()) - made0
			_check("no se pierde comida", _food() == food0 + made, "%d contra %d + %d pescados" % [_food(), food0, made])
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			# Una obra encima del muelle: el muelle se corre a otro lugar de pesca sin tapar
			pier_at0 = int(m.sites_view._piers[hut].spot) if m.sites_view._piers.has(hut) else -1
			if pier_at0 < 0:
				_check("la choza tiene su muelle antes de taparlo", false)
				fase = 13
				return false
			m.sites.place("lenera", m.harvest.nodes[pier_at0].pos)
			_next()
		10:
			if _wait(300): return false
			var e: Dictionary = m.sites_view._piers.get(hut, {})
			pier_at1 = int(e.get("spot", -1))
			_check("una obra encima del muelle lo corre a otro lugar", pier_at1 >= 0 and pier_at1 != pier_at0 and not m.harvest.covered.has(pier_at1) and m.harvest.covered.has(pier_at0),
				"%d → %d" % [pier_at0, pier_at1])
			# Guardar y cargar (en la carpeta de las sondas): la choza vuelve con su muelle
			var r = m.partidas.save_to(SLOT)
			_check("guarda", r.ok, r.get("error", ""))
			m.partidas.load_from(SLOT)
			_next()
		11:
			if current_scene == m or current_scene == null or not "nav" in current_scene or current_scene.nav == null or current_scene.nav.tiles == 0: return false
			m = current_scene
			_next()
		12:
			if _wait(800): return false
			var pier = m.sites_view.pier_of(hut)
			_check("al cargar la partida, la choza tiene su muelle", pier != null and pier.is_inside_tree())
			_check("en el mismo lugar que antes de guardar", int(m.sites_view._piers.get(hut, {}).get("spot", -1)) == pier_at1,
				"%d contra %d" % [int(m.sites_view._piers.get(hut, {}).get("spot", -1)), pier_at1])
			_next()
		13:
			print("PESCA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Mientras pesca: la foto de cerca con la caña y la línea, y la del tirón.
func _watch() -> void:
	for p in m.people.all():
		if p.job != hut or p.hidden() or p.walking: continue
		var st: Dictionary = p.current_step()
		if st.get("k", "") != "trabajar" or st.get("anim", "") != "pescar": continue
		if fisher == null:
			fisher = p
			_check("el pescador va a un lugar de pesca de su zona", m.harvest.nodes[m.harvest.reserved_by(p.id)].tipo == "pesca" if m.harvest.reserved_by(p.id) >= 0 else true)
		if p != fisher: continue
		_focus_on(p.position, 7.0)
		var need: float = float(st.get("s", 20.0))
		if not shot_fishing and p.step_t > 3.0:
			shot_fishing = true
			var line = m.people_view._near.get(p.id, {}).get("linea")
			_check("se ve la línea de pescar", line != null and line.visible)
			_shot("pesca_02_pescando.png")
		if shot_fishing and not shot_reel and p.step_t > need - 0.55:   # el tirón dura 0,6 s (con la máquina cargada, un cuadro puede saltar 0,3)
			shot_reel = true
			_shot("pesca_03_sacando.png")

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
