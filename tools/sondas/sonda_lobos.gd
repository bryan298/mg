extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los lobos en el juego (paso 12c; docs/ALDEANOS.md 5.21; docs/referencias/fase12/amenazas_3_lobos.jpg,
## paneles WOLF, WOLF DEN, THE ATTACK y FIGHTING BACK). La guarida lejos, en lo hondo del bosque, con la
## manada echada adelante de la boca (foto). Una aldeana que entra a su territorio sin nada en la mano: la
## acechan (foto), corre a la choza más cerca y la sueltan (foto). Un leñador con el hacha: lo atacan y
## pelea a hachazos, con las barritas de vida (foto). Un caído: tendido con su cuenta regresiva (foto), lo
## levanta el más cerca y lo lleva al hombro a su cama (foto).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_lobos.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/lobos/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var den := -1
var den_pos := Vector3.ZERO
var out_dir := Vector3.ZERO        ## de la guarida hacia el campamento
var hut := -1
var ana = null
var bruno = null
var cira = null
var notices: Array = []
var fought := false
var bar_seen := false
var rescuer = null
var dora = null           ## la desarmada que alcanza la manada (5.24: la rematan o la dejan a punto de morir)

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
## La cámara del lado del campamento (el bosque no tapa), de arriba, mirando a `p`.
func _view(p: Vector3, zoom: float, turn := 0.35) -> void:
	m.camera_rig.yaw = atan2(out_dir.x, out_dir.z) + turn
	m.camera_rig.focus(Vector3(p.x, t.ground_height(p.x, p.z), p.z), zoom)
func _wolves() -> Array:
	return m.wildlife.animals.keys().filter(func(id): return int(m.wildlife.animals[id].lugar) == den)
func _put(p, at: Vector3, plan: Array) -> void:
	m.people_sim.interrupt(p)
	p.position = Vector3(at.x, t.ground_height(at.x, at.z), at.z)
	p.plan = plan
	p.step = 0

func _process(_d: float) -> bool:
	if Reloj.ms() > 720000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if fase >= 6 and bruno != null and bruno.combat_left > 0.0 and m.health_bars.shown > 0: bar_seen = true
	if OS.get_environment("SALMAR_DEBUG") != "" and fase == 12 and rescuer != null and Engine.get_process_frames() % 60 == 0:
		print("DBG12 %.1f %s paso %d/%d walking %s pos %s carry %s cira %d" % [clock.hour, str(rescuer.current_step()), rescuer.step, rescuer.plan.size(), rescuer.walking, str(rescuer.position.snapped(Vector3.ONE)), rescuer.carry, cira.carried_by])
	if OS.get_environment("SALMAR_DEBUG") != "" and fase >= 2 and fase <= 5 and Engine.get_process_frames() % 15 == 0:
		var parts: Array = []
		for id in _wolves():
			var w: Dictionary = m.wildlife.animals[id]
			parts.append("%s %.1fm v%.1f" % [m.wildlife_run.state(id), Vector2(w.pos.x - ana.position.x, w.pos.z - ana.position.z).length(), m.wildlife_run.speed(id)])
		print("DBG %.1f ana %.0f %s den %.1f | %s" % [clock.hour, ana.health, String(ana.current_step().get("que", "")), Vector2(den_pos.x - ana.position.x, den_pos.z - ana.position.z).length(), ", ".join(parts)])
	match fase:
		0:
			m = current_scene
			if m == null or not "wildlife" in m or m.wildlife == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			root.get_node("/root/Events").notify.connect(func(text, _k): notices.append(String(text)))
			var best := INF
			for pl in m.wildlife.places:
				if pl.especie != "lobo": continue
				var d: float = Vector2(pl.centro.x - t.spawn.x, pl.centro.z - t.spawn.z).length()
				if d < best:
					best = d
					den = int(pl.i)
			_check("hay guaridas de lobos", den >= 0)
			if den < 0: quit(1); return false
			den_pos = m.wildlife.places[den].centro
			out_dir = Vector3(t.spawn.x - den_pos.x, 0, t.spawn.z - den_pos.z).normalized()
			_check("lejos del campamento", best > 170.0, "%.0f m" % best)
			var tree_near: bool = not m.harvest.ids_in(den_pos, 8.5, "arbol", 1).is_empty()
			_check("en un claro del bosque (se ve)", not tree_near)
			_check("con su manada", _wolves().size() == 3, "%d" % _wolves().size())
			_view(den_pos + out_dir * 3.0, 26.0)
			_next()
		1:
			if _wait(3000): return false
			_shot("lobos_01_guarida.png")
			var states: Array = _wolves().map(func(id): return m.wildlife_run.state(id))
			_check("de día, echados junto a la guarida", states.all(func(s): return s in ["echado", "quieto", "vuelve"]), str(states))
			# Una choza afuera del territorio, rumbo al campamento: el refugio
			m.build_tool.tipo = "choza"
			var q := Vector3.INF
			for r in range(52, 90, 3):
				for k in 7:
					var cand: Vector3 = den_pos + out_dir.rotated(Vector3.UP, (k - 3) * 0.2) * float(r)
					if m.build_tool.check(cand) == "":
						q = cand
						break
				if q != Vector3.INF: break
			_check("hay lugar para una choza cerca", q != Vector3.INF)
			m.build_tool.set_active(true, "choza")
			hut = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			var s = m.sites.get_site(hut)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)
			ana = adults[0]
			bruno = adults[1]
			cira = adults[2]
			dora = adults[3]
			var nearest_wolf: Vector3 = den_pos
			var nd := INF
			for id in _wolves():
				var wp: Vector3 = m.wildlife.animals[id].pos
				var dd: float = Vector2(wp.x - den_pos.x - out_dir.x * 30.0, wp.z - den_pos.z - out_dir.z * 30.0).length()
				if dd < nd:
					nd = dd
					nearest_wolf = wp
			_put(ana, nearest_wolf + out_dir * 13.0, [load("res://src/people/plan.gd").wait(300.0, "junta leña seca", den_pos)])
			_next()
		2:   # la acechan
			var stalked: Array = _wolves().filter(func(id): return m.wildlife_run.state(id) == "acecha")
			if not stalked.is_empty() or ana.current_step().get("huye", false) == true:
				var w: Dictionary = m.wildlife.animals[_wolves()[0]]
				_view((w.pos + ana.position) * 0.5, 28.0)
				t0 = Reloj.ms()
				fase = 3
				return false
			if _wait(20000): return false
			_check("la acechan", false, str(_wolves().map(func(id): return m.wildlife_run.state(id))))
			quit(1)
			return false
		3:
			if _wait(350): return false
			_shot("lobos_02_acechan.png")
			_check("el aviso", notices.any(func(n): return n.begins_with("¡Lobos!")), str(notices.slice(-2)))
			_check("corre a la choza", ana.current_step().get("huye", false) == true, str(ana.current_step()))
			_next()
		4:
			_view(ana.position, 28.0)
			if _wait(1500): return false
			_shot("lobos_03_huye.png")
			_next()
		5:   # adentro y la sueltan
			if ana.hidden() and not m.wildlife_run.hunted(ana.id):
				_check("se metió en la choza y la soltaron", true, "vida %.0f" % ana.health)
				_check("viva", ana.health > 0.0)
				# El leñador con el hacha, en el territorio
				var wolf_at: Vector3 = m.wildlife.animals[_wolves()[0]].pos   # el árbol más cerca de un lobo (la guarida está en un claro)
				var tree: int = m.harvest.nearest_in(wolf_at, 15.0, "arbol", wolf_at, clock.day)
				var at: Vector3 = wolf_at + out_dir * 10.0
				var plan: Array = [load("res://src/people/plan.gd").work(tree, 600.0, "talar", m.harvest.nodes[tree].pos if tree >= 0 else den_pos, "tala un árbol")]
				if tree >= 0: at = m.harvest.stand_point(tree, at)
				_put(bruno, at, plan)
				_next()
				return false
			if ana.health <= 0.0 or m.people.get_person(ana.id) == null:
				_check("se metió en la choza y la soltaron", false, "murió")
				quit(1)
				return false
			if _wait(60000): return false
			_check("se metió en la choza y la soltaron", false, "%s · vida %.0f · cazada %s" % [str(ana.current_step()), ana.health, m.wildlife_run.hunted(ana.id)])
			quit(1)
			return false
		6:   # pelea
			if String(bruno.current_step().get("k", "")) == "pelear":
				fought = true
				_view(bruno.position, 24.0)
				t0 = Reloj.ms() - 0
				fase = 7
				return false
			if _wait(40000): return false
			_check("con el hacha, pelea", false, str(bruno.current_step()))
			quit(1)
			return false
		7:
			if _wait(1200): return false
			_shot("lobos_04_pelea.png")
			_next()
		8:
			if _wait(25000) and (m.wildlife_run.hunted(bruno.id) or String(bruno.current_step().get("k", "")) == "pelear"): return false
			_check("con el hacha, pelea", fought)
			_check("le pegó", int(m.people_sim.stats.get("golpes", 0)) > 0, "%d golpes" % int(m.people_sim.stats.get("golpes", 0)))
			_check("las barritas de vida a la vista", bar_seen)
			var hurt: Array = _wolves().filter(func(id): return float(m.wildlife.animals[id].get("vida", 50.0)) < 50.0)
			_check("algún lobo herido o muerto", not hurt.is_empty() or _wolves().size() < 3 or m.wildlife.carcasses.size() > 0, "%d heridos, %d vivos" % [hurt.size(), _wolves().size()])
			# El caído y el rescate: Cira, afuera del territorio
			_put(cira, den_pos + out_dir * 60.0, [load("res://src/people/plan.gd").wait(30.0, "espera")])
			cira.health = 16.0
			m.people_sim.fall(cira)
			_view(cira.position, 16.0, 0.9)
			_next()
		9:
			if _wait(1500): return false
			_shot("lobos_05_caido.png")
			_check("tendido", cira.fallen >= 0.0 and cira.current_step().get("k") == "caido")
			_check("con su cuenta regresiva", String(cira.current_step().get("que", "")).contains("le quedan"), String(cira.current_step().get("que", "")))
			_check("el aviso", notices.any(func(n): return n.contains("quedó tendido")), str(notices.slice(-1)))
			clock.set_speed(2.0)
			_next()
		10:   # lo levantan
			if cira.carried_by >= 0 and rescuer == null:
				rescuer = m.people.get_person(cira.carried_by)
			if rescuer != null and rescuer.walking:
				clock.set_speed(1.0)
				_view(rescuer.position, 14.0, 1.3)
				t0 = Reloj.ms()
				fase = 11
				return false
			if _wait(90000): return false
			_check("lo levanta el más cerca", false, "lleva %d · %s" % [cira.carried_by, str(m.people_sim.rescues())])
			quit(1)
			return false
		11:
			if _wait(800): return false
			_shot("lobos_06_rescate.png")
			_check("lo lleva al hombro", cira.carried_by == rescuer.id and rescuer.carry == "herido")
			clock.set_speed(5.0)   # cargado camina despacio y su cama puede quedar lejos
			_next()
		12:
			if cira.fallen < 0.0 and cira.current_step().get("k") == "reposar":
				_check("lo acostó: en su cama, reponiéndose", cira.hidden())
				clock.set_speed(1.0)
				# La desarmada que alcanza la manada (5.24): junto a la guarida, del otro lado de la choza
				# De día (de noche la manada recorre lejos y ella se va a dormir), cerca de un lobo y del lado
				# opuesto a la choza: para llegar a la choza tiene que pasar por la manada
				clock.hour = 10.0
				m.atmosphere.apply_hour(10.0)
				var hs = m.sites.get_site(hut)   # sin la choza de al lado (la de Ana): la casa más cerca queda en el campamento, una carrera larga
				hs.estado = "obra"
				hs.llego = {}
				hs.trabajo = 0.0
				m.sites.changed.emit(hut)
				var near_w: Vector3 = den_pos
				var best := INF
				for id in _wolves():
					var wp: Vector3 = m.wildlife.animals[id].pos
					if wp.distance_to(den_pos) < best:
						best = wp.distance_to(den_pos)
						near_w = wp
				_put(dora, near_w - out_dir * 8.0, [load("res://src/people/plan.gd").wait(300.0, "junta leña seca", den_pos)])
				_view(den_pos, 34.0)
				_next()
				return false
			if _wait(240000): return false
			_check("lo acostó", false, str(cira.current_step()))
			quit(1)
		13:   # la alcanzan: la rematan, o queda tendida a punto de morir
			var gone_p: bool = m.people.get_person(dora.id) == null
			if gone_p or dora.fallen >= 0.0:
				var killed := gone_p and notices.any(func(n): return n.contains("manada de lobos"))
				_check("la manada la alcanzó y la volteó", true, "la remataron" if gone_p else "tendida, vida %.1f" % dora.health)
				if gone_p: _check("si la remata, lo dice", killed, str(notices.slice(-2)))
				else:
					_check("al que sueltan lo dejan a punto de morir", dora.health <= float(load("res://src/work/fight.gd").NEAR_DEATH) + 0.01, "vida %.1f" % dora.health)
					var said: Array = notices.filter(func(n): return n.begins_with(dora.name.get_slice(" ", 0)) and n.contains("le quedan unas"))
					_check("con unas pocas horas para levantarla", not said.is_empty(), str(said))
				print("SONDA_LOBOS_REMATA %s · rematados %d · la manada al caer: %d" % ["muerta" if gone_p else "tendida", int(m.people_sim.stats.get("rematados", 0)), int(m.people_sim.stats.get("manada_al_caer", -1))])
				_check("la manada entera la atacaba (la chance sale de cuántos son)", int(m.people_sim.stats.get("manada_al_caer", 0)) >= 2, "%d" % int(m.people_sim.stats.get("manada_al_caer", -1)))
				_next()
				return false
			if _wait(90000): return false
			_check("la manada la alcanzó y la volteó", false, "%s · vida %.0f · cazada %s" % [str(dora.current_step()), dora.health, m.wildlife_run.hunted(dora.id)])
			quit(1)
		14:
			if _wait(1200): return false
			_shot("lobos_07_la_manada.png")
			print("SONDA_LOBOS ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
