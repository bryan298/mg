extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 11d en el juego, con input de verdad: el medallón de su pestaña abre el menú y se pone la salina en la
## orilla del mar (tierra adentro no se puede: "lejos del mar"), girada sola con la compuerta hacia
## el agua; se termina; en un día de verano el sol seca los estanques (se ven con la costra), el
## salinero rastrilla con su rastrillo y lleva los sacos a la pila; el panel dice lo que hay y lo que
## da; con lluvia no da, la sal se disuelve y el panel lo dice; y la sal cuadra.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_sal.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/sal/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var site := -1
var spot := Vector3.INF
var pile := -1
var worker = null
var shot_rake := false
var rain_salt := 0.0
var moved := false
var last_log := 0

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
## De costado, con el mar a un lado: la cámara mira a lo largo de la orilla.
func _side_view(pos: Vector3, zoom: float) -> void:
	var s = m.sites.get_site(site)
	var back: Vector3 = Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, -1)   # hacia el mar
	m.camera_rig.yaw = atan2(back.x, back.z) - PI * 0.35
	_focus_on(pos, zoom)

func _coast_spot() -> Vector3:
	m.build_tool.tipo = "salina"
	for ring in range(10, 320, 3):   # en la semilla 1234 la costa cerca del campamento es empinada: la primera orilla plana está a ~270 m
		for k in 40:
			var a := k * TAU / 40.0
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## La sal: en las pilas, en las manos y la que se mojó en la pila a la intemperie (lo que se rastrilló; 10-dic).
func _salt_now() -> int:
	var hands := 0
	for p in m.people.all():
		if p.carry == "sal": hands += p.carry_n
	return m.stocks.amount("sal") + hands + int(m.stocks.spoiled_items.get("sal", 0))

func _process(_d: float) -> bool:
	if Reloj.ms() > 540000: print("TIMEOUT"); quit(); return false
	if fase >= 6 and fase < 8: _watch()
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 7 + 4   # verano
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			# Tierra adentro (donde una choza común sí va) no se puede
			var inland := Vector3.INF
			for r in range(14, 80, 3):
				for k in 16:
					var q: Vector3 = t.spawn + Vector3(cos(k * 0.39), 0, sin(k * 0.39)) * float(r)
					m.build_tool.tipo = "choza"
					if m.build_tool.check(q) != "": continue
					m.build_tool.tipo = "salina"
					if m.build_tool.check(q) != "":
						inland = q
						break
				if inland != Vector3.INF: break
			m.build_tool.tipo = "salina"
			_check("tierra adentro no se puede: va en la orilla del mar", inland != Vector3.INF and "mar" in m.build_tool.check(inland), m.build_tool.check(inland) if inland != Vector3.INF else "sin lugar de prueba")
			spot = _coast_spot()
			_check("hay orilla de mar para la salina", spot != Vector3.INF)
			if spot == Vector3.INF:
				quit()
				return false
			m.camera_rig.yaw = 0.7
			_focus_on(spot, 40.0)
			_next()
		1:
			if _wait(1200): return false
			_click(m.toolbar.cat_button_of("salina").get_global_rect().get_center())   # el medallón de su pestaña en la barra de construir (8-dic)
			_next()
		2:
			if _wait(500): return false
			var entry = m.toolbar._menu.find_child("Construir_salina", true, false)
			_check("el menú tiene la salina", entry != null)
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
			_check("el menú la prende", m.build_tool.active and m.build_tool.tipo == "salina")
			_shot("sal_01_ubicar.png")
			_click(_screen(spot))
			_next()
		5:
			if _wait(600): return false
			for s in m.sites.sites:
				if s.tipo == "salina": site = s.id
			_check("el clic pone la salina", site >= 0)
			if site < 0:
				quit()
				return false
			var s = m.sites.get_site(site)
			var sea: Vector3 = _sea_dir(s.pos)
			var back: Vector3 = Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, -1)
			_check("girada sola: la compuerta mira al mar", sea != Vector3.ZERO and back.dot(sea) > 0.6, "%.2f" % back.dot(sea))
			var info: Dictionary = m.sites.BUILDINGS["salina"]
			s.llego = info.pide.duplicate()
			s.trabajo = float(info.trabajo)
			s.estado = "lista"
			m.sites.changed.emit(site)
			m.sites.set_cupo(site, 1)
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == site and m.stocks.piles[i].tipo == "sal": pile = i
			_check("la salina terminada tiene su pila de sal", pile >= 0)
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(5.0)
			_side_view(s.pos, 22.0)
			_next()
		6:
			# El salinero: en todas las semillas medidas el mar queda a 230–270 m del campamento (que va
			# tierra adentro, junto al agua dulce), y caminar eso es medio día de juego. La sonda lo deja
			# en la salina para ver la mecánica; vivir y comer cerca del trabajo es del paso 10.
			if not moved:
				for p in m.people.all():
					if p.job == site:
						var at: Vector3 = m.sites.rake_spot(m.sites.get_site(site), 1) + Vector3(0, 0, 0)
						p.position = Vector3(at.x, t.ground_height(at.x, at.z), at.z)
						p.plan = []
						p.step = 0
						p.walking = false
						for k in p.needs: p.needs[k] = 100.0   # comido, tomado y descansado: si no, se va a medio día de camino a tomar agua
						moved = true
						print("SALINERO: %s, puesto en la salina (a %d m del campamento)" % [p.name, roundi(Vector2(at.x - t.spawn.x, at.z - t.spawn.z).length())])
				return false
			# El día de sol: se secan los estanques y el salinero rastrilla (lo sigue _watch)
			if Reloj.ms() - last_log > 3000:
				last_log = Reloj.ms()
				for p in m.people.all():
					if p.job == site:
						print("  %05.2f h · %s · %s · estanques %.1f · %s" % [clock.hour, p.name, p.current_step().get("que", "?"), m.sites.salt_in(m.sites.get_site(site)), str(p.why.slice(0, 3))])
			if not shot_rake:
				if clock.hour > 17.0:
					_check("el salinero rastrilla antes de la tarde", false)
					m.site_card.select(site)
					fase = 8
				return false
			_next()
		7:
			if m.stocks.piles[pile].n < 2:
				if clock.hour > 18.0:
					_check("lleva la sal a la pila antes del anochecer", false, "%d" % m.stocks.piles[pile].n)
					m.site_card.select(site)
					fase = 8
				return false
			clock.set_speed(0.0)
			_check("los sacos quedan en la pila de la salina", int(m.stocks.piles[pile].n) >= 2, "%d" % m.stocks.piles[pile].n)
			var e: Dictionary = m.sites_view._nodes[site]
			var crust := 0
			for pond in e.get("ponds", []):
				if pond.has("Sal") and (pond.Sal as Node3D).visible: crust += 1
			print("ESTANQUES: %.2f sacos sin rastrillar · %d con costra" % [m.sites.salt_in(m.sites.get_site(site)), crust])
			_check("la sal cuadra (rastrillada = en la pila + en la mano)", _salt_now() == int(m.stocks.produced.get("sal", 0)), "%d contra %d" % [_salt_now(), int(m.stocks.produced.get("sal", 0))])
			m.site_card.select(site)
			_next()
		8:
			if _wait(900): return false
			var c = m.site_card
			_check("el panel dice los estanques y lo que dan", "estanques" in c._zone_text.text and ("por día" in c._zone_text.text or "casi no da" in c._zone_text.text), c._zone_text.text)
			_check("y la pila", "sal" in c._pile_text.text, c._pile_text.text)
			_shot("sal_04_panel.png")
			c.close()
			_side_view(m.sites.get_site(site).pos, 16.0)
			_next()
		9:
			if _wait(900): return false
			_shot("sal_05_estanques.png")
			# La lluvia: no da y disuelve
			m.sites.get_site(site)["sal"] = 6.0
			rain_salt = 6.0
			m.weather.force_now("lluvia")
			clock.set_speed(5.0)
			t0 = Reloj.ms()
			_next()
		10:
			if _wait(9000): return false
			clock.set_speed(0.0)
			var now_salt: float = m.sites.salt_in(m.sites.get_site(site))
			_check("con lluvia la sal se disuelve", now_salt < rain_salt - 0.5, "%.2f → %.2f" % [rain_salt, now_salt])
			m.site_card.select(site)
			_next()
		11:
			if _wait(900): return false
			_check("y el panel dice que ahora no da", "no da sal" in m.site_card._zone_text.text, m.site_card._zone_text.text)
			_shot("sal_06_lluvia.png")
			m.site_card.close()
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			# El invierno (panel 4 de la referencia): los estanques congelados, gris azulado, no nevados
			clock.day = 3 * 7 + 3
			clock.hour = 9.0
			m.weather.force_now("nevada")
			m.weather.state.snow = 0.8   # como si hubiera nevado toda la noche
			m.weather.state.frost = 0.8
			m.weather.publish()
			m.sites.get_site(site)["sal"] = 0.0
			_side_view(m.sites.get_site(site).pos, 14.0)
			clock.set_speed(1.0)
			_next()
		12:
			if _wait(2500): return false
			clock.set_speed(0.0)
			var e: Dictionary = m.sites_view._nodes[site]
			var iced := 0
			var faces := 0
			for pond in e.get("ponds", []):
				for k in pond:
					faces += 1
					if float((pond[k] as GeometryInstance3D).get_instance_shader_parameter("ice")) > 0.5: iced += 1
			_check("los estanques se congelan en vez de nevarse", faces > 0 and iced == faces, "%d de %d" % [iced, faces])
			_shot("sal_07_invierno.png")
			print("SAL: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Hacia dónde está el mar (como ShorePlanner.sea_dir, sin usar el tipo: regla 8).
func _sea_dir(pos: Vector3) -> Vector3:
	for ring in [4.3, 5.8, 7.3, 9.3]:
		var sum := Vector3.ZERO
		for k in 16:
			var a := TAU * k / 16.0
			var d := Vector3(cos(a), 0.0, sin(a))
			var q: Vector3 = pos + d * float(ring)
			if t.is_water(q.x, q.z) and not t.is_lake(q.x, q.z): sum += d
		if sum.length() > 0.01: return sum.normalized()
	return Vector3.ZERO

## Mientras rastrilla: la foto de cerca con el rastrillo.
func _watch() -> void:
	for p in m.people.all():
		if p.job != site or p.hidden() or p.walking: continue
		var st: Dictionary = p.current_step()
		if st.get("k", "") != "rastrillar": continue
		if worker == null: worker = p
		if p != worker: continue
		var back: Vector3 = Basis(Vector3.UP, float(m.sites.get_site(site).yaw)) * Vector3(0, 0, -1)   # hacia el mar
		m.camera_rig.yaw = atan2(-back.x, -back.z) + 0.5   # desde tierra, detrás de la salinera, un poco de costado
		_focus_on(p.position + back * 1.0, 7.0)
		if not shot_rake and p.step_t > 3.0:
			shot_rake = true
			var e: Dictionary = m.sites_view._nodes[site]
			var crust := 0
			for pond in e.get("ponds", []):
				if pond.has("Sal") and (pond.Sal as Node3D).visible: crust += 1
			_check("los estanques se ven con la costra de sal", crust >= 1, "%d de %d" % [crust, e.get("ponds", []).size()])
			var body = m.people_view._near.get(p.id, {})
			var rake = body.get("rastrillo")
			var hold = body.get("tool_hold")
			var pro = hold.current() if hold else null   # el de Gemini (ToolGrips): el mango va por su +Y
			var down: bool = (pro != null and pro.visible and pro.global_position.y > (pro.global_transform * Vector3(0, 1.0, 0)).y + 0.3) \
				or (rake != null and rake.visible and rake.global_position.y > (rake.global_transform * Vector3(0, 0, 1.5)).y + 0.3)
			_check("rastrilla con el rastrillo, que baja hasta el estanque", down)
			_shot("sal_02_rastrillando.png")

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
