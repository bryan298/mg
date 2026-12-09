extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El jabalí en el juego (paso 12c-2; docs/ALDEANOS.md 5.21; docs/referencias/fase12/amenazas_3_lobos.jpg,
## panel BOAR). El revolcadero en el bosque espeso con la piara hozando (foto). Una aldeana que va derecho
## a su revolcadero: le gruñen (foto) y se aleja sin un rasguño. Un leñador encima de uno: le carga
## (foto), huye y lo suelta afuera de su lugar. La cabaña del cazador con "Cazar jabalíes": lo acecha, le
## tira, el jabalí herido carga contra él (foto) y lo voltea; se lo carga al hombro (foto) y lo carnea:
## 50 de carne y 2 pieles. De noche, la piara echada en el revolcadero (foto).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_jabali.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/jabali/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var den := -1
var den_pos := Vector3.ZERO
var out_dir := Vector3.ZERO        ## del revolcadero hacia el campamento
var ana = null
var bruno = null
var hunter = null
var lodge := -1
var meat0 := 0
var hides0 := 0
var herd0 := 0
var charged_hunter := false
var shot_charge := false
var shot_carry := false
var shot_cross := false
var cross_view_t := -1
var cross_a := Vector3.INF          ## el camino que rodea (6-dic): de acá…
var cross_b := Vector3.INF          ## …a acá, con el revolcadero en el medio
var cross_who = null
var cross_min := INF                ## lo más cerca que pasó del centro
var grunts0 := 0
var rodeos0 := 0
var victim = null                   ## la que cae adentro del revolcadero (el aviso de por qué nadie va)
var notices: Array = []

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
func _view(p: Vector3, zoom: float, turn := 0.35) -> void:
	m.camera_rig.yaw = atan2(out_dir.x, out_dir.z) + turn
	m.camera_rig.focus(Vector3(p.x, t.ground_height(p.x, p.z), p.z), zoom)
func _boars() -> Array:
	return m.wildlife.animals.keys().filter(func(id): return int(m.wildlife.animals[id].lugar) == den)
func _states() -> Array:
	return _boars().map(func(id): return m.wildlife_run.state(id))
func _put(p, at: Vector3, plan: Array) -> void:
	m.people_sim.interrupt(p)
	p.position = Vector3(at.x, t.ground_height(at.x, at.z), at.z)
	p.plan = plan
	p.step = 0
func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func _nearest_boar(to: Vector3) -> int:
	var best := -1
	var bd := INF
	for id in _boars():
		var d := _flat(m.wildlife.animals[id].pos, to)
		if d < bd:
			bd = d
			best = id
	return best

func _process(_d: float) -> bool:
	if Reloj.ms() > 900000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if OS.get_environment("SALMAR_DEBUG") != "" and Engine.get_process_frames() % 30 == 0 and fase >= 7 and hunter != null:
		print("DBG f%d %.1f cazador %s (%s) · %s" % [fase, clock.hour, str(hunter.current_step().get("k", "")), str(hunter.current_step().get("que", "")), ", ".join(_boars().map(func(id): return "%s %.0fm" % [m.wildlife_run.state(id), _flat(m.wildlife.animals[id].pos, hunter.position)]))])
	match fase:
		0:
			m = current_scene
			if m == null or not "wildlife" in m or m.wildlife == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			var best := INF
			for pl in m.wildlife.places:
				if pl.especie != "jabali": continue
				var d: float = _flat(pl.centro, t.spawn)
				if d < best:
					best = d
					den = int(pl.i)
			_check("hay revolcaderos de jabalí", den >= 0)
			if den < 0: quit(1); return false
			den_pos = m.wildlife.places[den].centro
			out_dir = Vector3(t.spawn.x - den_pos.x, 0, t.spawn.z - den_pos.z).normalized()
			_check("ni encima ni en la otra punta", best > 109.0 and best < 301.0, "%.0f m" % best)
			_check("entre los árboles", m.harvest.ids_in(den_pos, 12.0, "arbol", 1).size() >= 4, "%d árboles a menos de 12 m" % m.harvest.ids_in(den_pos, 12.0, "arbol", 1).size())
			_check("con su piara", _boars().size() >= 3, "%d" % _boars().size())
			var k := 0
			for id in _boars():   # que estén en su lugar (cerca del medio, sin azar: la misma foto cada vez)
				var a: Dictionary = m.wildlife.animals[id]
				a.pos = den_pos + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * (2.0 + k)
				k += 1
			_view(den_pos, 16.0)
			_next()
		1:
			if _wait(4000): return false
			_shot("jabali_01_revolcadero.png")
			_check("de día hozan por su lugar", not _states().is_empty() and _states().all(func(s): return s in ["hoza", "camina", "quieto"]), str(_states()))
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)
			ana = adults[0]
			bruno = adults[1]
			# Ana va derecho al revolcadero desde 26 m (como si fuera a juntar algo ahí)
			_put(ana, den_pos + out_dir * 26.0, [load("res://src/people/plan.gd").go_to(den_pos, "va a juntar leña seca")])
			_next()
		2:   # le gruñen
			var g := _boars().filter(func(id): return m.wildlife_run.state(id) == "grune")
			if not g.is_empty() and ana.current_step().get("aleja", false) == true:
				_view(ana.position.lerp(den_pos, 0.5), 11.0, 0.9)
				t0 = Reloj.ms()
				fase = 3
				return false
			if _wait(40000): return false
			_check("le gruñen y se aleja", false, "%s · %s" % [str(_states()), str(ana.current_step())])
			quit(1)
		3:
			if _wait(500): return false
			_shot("jabali_02_grune.png")
			_check("le gruñen y se aleja", true)
			_next()
		4:   # se aleja sin un rasguño y la piara vuelve a hozar
			if _wait(15000): return false
			_check("sin un rasguño", ana.health >= 99.9, "%.0f" % ana.health)
			_check("no cargó", int(m.wildlife_run.stats.cargas) == 0)
			_check("quedó afuera de su lugar", _flat(ana.position, den_pos) > 14.0, "%.0f m" % _flat(ana.position, den_pos))
			# Bruno, a 4 m de uno: le carga
			var b := _nearest_boar(den_pos)
			var bp: Vector3 = m.wildlife.animals[b].pos
			_put(bruno, bp + out_dir * 4.0, [load("res://src/people/plan.gd").wait(600.0, "junta leña seca", bp)])
			_next()
		5:   # la carga
			var c := _boars().filter(func(id): return m.wildlife_run.state(id) == "carga")
			if not c.is_empty():
				_view(bruno.position, 9.0, 0.9)
				t0 = Reloj.ms()
				fase = 6
				return false
			if _wait(20000): return false
			_check("le carga", false, "%s · %s" % [str(_states()), str(bruno.current_step())])
			quit(1)
		6:
			if _wait(700): return false
			_shot("jabali_03_carga.png")
			_check("le carga", true)
			_check("y él huye", bruno.current_step().get("huye", false) == true, str(bruno.current_step()))
			_next()
		7:   # lo suelta afuera de su lugar
			if _wait(25000): return false
			_check("vivo", bruno.health > 0.0, "%.0f" % bruno.health)
			_check("lo soltó", not m.wildlife_run.hunted(bruno.id))
			_check("afuera de su lugar", _flat(bruno.position, den_pos) > 14.0 + 6.0, "%.0f m" % _flat(bruno.position, den_pos))
			print("  colmillazos %d, vida de Bruno %.0f" % [int(m.wildlife_run.stats.colmillazos), bruno.health])
			# La cabaña del cazador, a ~42 m del revolcadero rumbo al campamento, con "Cazar jabalíes"
			m.build_tool.tipo = "cazador"
			var q := Vector3.INF
			for r in range(38, 64, 2):
				for k in 9:
					var cand: Vector3 = den_pos + out_dir.rotated(Vector3.UP, (k - 4) * 0.12) * float(r)
					if m.build_tool.check(cand) == "" and m.harvest.ids_in(cand, 5.5, "arbol", 1).is_empty():
						q = cand
						break
				if q != Vector3.INF: break
			_check("hay lugar para la cabaña", q != Vector3.INF)
			if q == Vector3.INF: quit(1); return false
			m.build_tool.set_active(true, "cazador")
			m.build_tool.yaw = atan2(den_pos.x - q.x, den_pos.z - q.z) + PI
			lodge = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			var s = m.sites.get_site(lodge)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(lodge)
			m.sites.set_cupo(lodge, 1)
			m.sites.set_boar_hunt(lodge, true)
			m.sites.set_zone(lodge, den_pos.lerp(q, 0.3))   # la zona de caza sobre el revolcadero, como haría el jugador
			m.people_sim.jobs_dirty = true
			for id in m.wildlife.animals.keys():   # sin ciervos en su zona: que vaya por el jabalí
				if m.wildlife.animals[id].especie == "ciervo" and _flat(m.wildlife.animals[id].pos, q) < 80.0: m.wildlife.remove(id)
			meat0 = m.stocks.amount("carne")
			hides0 = m.stocks.amount("piel")
			herd0 = _boars().size()
			clock.hour = 7.0   # la caza entera (ir, acecharlo, traerlo cargado y carnearlo) lleva unas 8 horas: sale de mañana
			clock.set_speed(2.0)
			_next()
		8:   # su cazador va por un jabalí
			if OS.get_environment("SALMAR_DEBUG") != "" and Engine.get_process_frames() % 120 == 0:
				var s = m.sites.get_site(lodge)
				var zc: Vector3 = m.sites.zone_center(s)
				var pick: int = load("res://src/work/hunting.gd").pick_prey(zc, 55.0, hunter.position if hunter else zc, m.wildlife, {}, func(id): return m.wildlife_run.state(id), bool(s.get("jabali", false)))
				var lines: Array = []
				for id in _boars(): lines.append("%d: zona %.0fm estado %s peligro %s" % [id, _flat(m.wildlife.animals[id].pos, zc), m.wildlife_run.state(id), str(m.wildlife_run.danger_at(m.wildlife.animals[id].pos, 8.0, ["lobo"]))])
				print("DBG8 jabali=%s elegido %d cuenta %d · %s" % [str(s.get("jabali", false)), pick, m.wildlife.count(den), " | ".join(lines)])
			if hunter == null:
				for p in m.people.all():
					if p.job == lodge: hunter = p
				if hunter != null:   # con su arco y sus flechas (7-dic, Archery): esta sonda mira la caza, no ir a buscarlos
					hunter.bow_shots = 120
					hunter.arrows = 10
			if hunter != null and String(hunter.current_step().get("k", "")) in ["cazar", "ir"] and hunter.plan.slice(hunter.step).any(func(x): return int(x.get("presa", -1)) in _boars()):
				_check("sale a cazar un jabalí", true, hunter.name)
				clock.set_speed(1.0)
				_next()
				return false
			if _wait(90000): return false
			_check("sale a cazar un jabalí", false, str(hunter.current_step()) if hunter else "sin cazador")
			quit(1)
		9:   # le tira; herido, el jabalí carga contra él
			var prey := -1
			for x in hunter.plan.slice(hunter.step):
				if int(x.get("presa", -1)) >= 0: prey = int(x.get("presa", -1))
			for id in _boars():
				if m.wildlife_run.state(id) == "carga" and int(m.wildlife_run._body(id).get("mira", -1)) == hunter.id: charged_hunter = true
			if charged_hunter and not shot_charge:
				shot_charge = true
				_view(hunter.position, 10.0, 0.8)
				_shot("jabali_04_carga_al_cazador.png")
			if _boars().size() < herd0:   # cayó uno
				_check("herido, cargó contra el cazador", charged_hunter)
				_check("lo voltea", true, "%d flechas, vida del cazador %.0f" % [int(m.people_sim.stats.get("flechas", 0)), hunter.health])
				clock.set_speed(2.0)
				_next()
				return false
			if _wait(240000): return false   # sale de unos 180 m (del campamento): con 120 s llegaba, tiraba dos y se acababa (7-dic)
			_check("lo voltea", false, "%s · %s" % [str(hunter.current_step()), str(_states())])
			quit(1)
		10:   # al hombro y a la mesa
			if hunter.carry == "presa_jabali" and hunter.walking and not shot_carry:
				shot_carry = true
				clock.set_speed(1.0)
				_view(hunter.position, 7.0, 1.1)
				_shot("jabali_05_al_hombro.png")
				clock.set_speed(2.0)
			if m.stocks.amount("carne") > meat0:
				_check("lo cargó al hombro", shot_carry)
				var want_meat: int = int(load("res://src/work/hunting.gd").YIELD.jabali.carne)   # la del juego (50 desde el 5-dic)
				_check("%d de carne" % want_meat, m.stocks.amount("carne") - meat0 == want_meat, "%d" % (m.stocks.amount("carne") - meat0))
				_check("y 2 pieles", m.stocks.amount("piel") - hides0 == 2, "%d" % (m.stocks.amount("piel") - hides0))
				_check("el cazador, vivo", hunter.health > 0.0, "%.0f" % hunter.health)
				clock.set_speed(1.0)
				_next()
				return false
			if _wait(240000): return false
			_check("lo trae y lo carnea", false, "%s · carga %s" % [str(hunter.current_step()), hunter.carry])
			quit(1)
		11:   # de noche, echados en el revolcadero
			clock.hour = 22.0
			for id in _boars():
				var a: Dictionary = m.wildlife.animals[id]
				a.pos = den_pos + (a.pos - den_pos).limit_length(8.0)
			_next()
		12:
			if _wait(20000): return false
			_check("de noche, echados en el revolcadero", not _states().is_empty() and _states().all(func(s): return s == "echado"), str(_states()))
			_view(den_pos, 9.0)
			_next()
		13:
			if _wait(1500): return false
			_shot("jabali_06_noche.png")
			# El camino rodea el revolcadero (6-dic; SafeRoute): de un lado al otro, con la malla de verdad
			clock.hour = 10.0
			var sr = load("res://src/nav/safe_route.gd")
			var zone_r: float = 14.0 + float(m.wildlife.SPECIES.jabali.suelta)
			cross_a = Vector3.INF
			for k in 24:
				var dir := Vector3(cos(k * TAU / 24.0), 0.0, sin(k * TAU / 24.0))
				var a2 := den_pos + dir * 34.0
				var b2 := den_pos - dir * 34.0
				a2.y = t.ground_height(a2.x, a2.z)
				b2.y = t.ground_height(b2.x, b2.z)
				if m.wildlife.engage_zones().any(func(z): return z[0] != den_pos and (sr.inside(a2, z) or sr.inside(b2, z))): continue   # las puntas, afuera de las otras zonas
				var raw: PackedVector3Array = m.people_sim._mesh_path(a2, b2)
				if raw.size() < 2 or _flat(raw[raw.size() - 1], b2) > 1.0: continue   # no se llega
				if sr.closest(raw, den_pos) >= zone_r: continue   # derecho ya no entra: no prueba nada
				cross_a = a2
				cross_b = b2
				break
			_check("hay un cruce que pasa por el medio del revolcadero", cross_a != Vector3.INF)
			if cross_a == Vector3.INF:
				fase = 16
				return false
			var walker = m.people.all().filter(func(q): return q.age(float(clock.day)) >= 18.0 and q != hunter and q.fallen < 0.0 and q.health >= 99.0 and not q.wounded and q.sick == "")[0]   # sano: el herido se iba a curar a mitad de camino
			walker.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
			cross_who = walker
			cross_min = INF
			grunts0 = int(m.people_sim.stats.get("alejados", 0))
			rodeos0 = int(m.people_sim.stats.get("rodeos", 0))
			_put(walker, cross_a, [load("res://src/people/plan.gd").go_to(cross_b, "va al otro lado del revolcadero")])
			clock.set_speed(4.0)
			_next()
		14:   # camina: lo más cerca que pasa del centro
			cross_min = minf(cross_min, _flat(cross_who.position, den_pos))
			if _flat(cross_who.position, cross_b) < 1.5 or cross_who.current_step().get("que", "") != "va al otro lado del revolcadero":
				_next()
				return false
			if cross_view_t < 0 and _flat(cross_who.position, cross_a) > 22.0:   # a mitad de camino, la foto con el revolcadero
				cross_view_t = Reloj.ms()
				_view(den_pos.lerp(cross_who.position, 0.5), 26.0, 1.2)
			elif not shot_cross and cross_view_t >= 0 and Reloj.ms() - cross_view_t > 1200:
				shot_cross = true
				_shot("jabali_07_rodea.png")
			if _wait(90000): return false
			_check("llega al otro lado", false, "%s · a %.0f m" % [str(cross_who.current_step()), _flat(cross_who.position, cross_b)])
			fase = 16
		15:
			var zone_r2: float = 14.0 + float(m.wildlife.SPECIES.jabali.suelta)
			_check("llega al otro lado", _flat(cross_who.position, cross_b) < 1.5, "a %.0f m" % _flat(cross_who.position, cross_b))
			_check("rodea el revolcadero", cross_min >= zone_r2 - 0.5, "lo más cerca que pasó: %.1f m (la zona: %.0f)" % [cross_min, zone_r2])
			_check("el jabalí no le gruñó", int(m.people_sim.stats.get("alejados", 0)) == grunts0)
			_check("el rodeo se cuenta", int(m.people_sim.stats.get("rodeos", 0)) > rodeos0)
			clock.set_speed(1.0)
			_next()
		16:   # Cae adentro del revolcadero con el jabalí al lado: el aviso dice por qué nadie va (6-dic, pedido del usuario)
			victim = m.people.all().filter(func(q): return q.age(float(clock.day)) >= 18.0 and q != hunter and q != cross_who and q.fallen < 0.0)[0]
			var nb := _nearest_boar(den_pos)
			var bp2: Vector3 = m.wildlife.animals[nb].pos
			var spot := bp2 + (den_pos - bp2).normalized() * 3.0 if _flat(bp2, den_pos) > 4.0 else den_pos + out_dir * 6.0
			root.get_node("/root/Events").notify.connect(func(text, _k): notices.append(String(text)))
			_put(victim, spot, [load("res://src/people/plan.gd").wait(60.0, "junta leña seca")])
			victim.health = 40.0
			m.people_sim.fall(victim)
			_view(spot, 14.0, 0.9)
			_next()
		17:
			if _wait(2500): return false
			_shot("jabali_08_nadie_va.png")
			var first := String(victim.name).get_slice(" ", 0)
			var said := notices.filter(func(t): return String(t).begins_with("Nadie se acerca a levantar a %s" % first))
			_check("el aviso dice por qué nadie va", said.size() == 1, str(said) if not said.is_empty() else str(notices.slice(maxi(notices.size() - 4, 0))))
			_check("y nadie va con el jabalí ahí", not m.people.all().any(func(q): return q.plan.slice(q.step).any(func(x): return String(x.get("k", "")) == "rescatar")))
			_next()
		18:
			print("SONDA_JABALI ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
