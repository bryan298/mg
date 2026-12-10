extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Guardar → cargar → queda igual, en el juego de verdad:
##   1. arma la isla, pone un día, una hora, un clima y una cámara que se reconozcan;
##   2. guarda (SaveFlow.save_to) y prueba F5;
##   3. carga (recarga la escena por el único camino de carga) y compara cada valor y la foto;
##   4. daña la partida a propósito y comprueba que se carga el respaldo, con aviso.
## Todo va a user://salmar/sondas/ (SaveStore lo decide solo con -s): la carpeta de las
## partidas del jugador no se toca, y la sonda lo comprueba.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var PROBE_DIR: String = load("res://src/core/save_store.gd").base_dir()   # con SALMAR_SONDAS, la de esa sesión
const GAME_DIR := "user://salmar/partidas"
const SLOT := "prueba_sonda"
var fase := 0
var t0 := 0
var m = null
var expected := {}
var game_files_before := []
var notices: Array = []
var fails := 0
var shot_a: Image = null

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> Image:
	RenderingServer.force_draw(true, 0.0)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OUT + n)
	print("FOTO ", n)
	return img
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _files(dir: String) -> Array:
	return Array(DirAccess.get_files_at(dir)) if DirAccess.dir_exists_absolute(dir) else []
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0

static func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			if not _ready_world(): return false
			m = current_scene
			root.get_node("/root/Events").notify.connect(func(text, kind): notices.append("%s: %s" % [kind, text]))
			game_files_before = _files(GAME_DIR)
			var clock = root.get_node("/root/Clock")
			var t = root.get_node("/root/Game").terrain
			clock.day = 23
			clock.hour = 15.25
			clock.set_speed(0.0)   # en pausa: así nada se mueve entre guardar y comparar
			m.weather.force_now("nevada")
			var s = m.weather.state
			s.snow = 0.63
			s.wetness = 0.41
			s.mist = 0.22
			m.weather.publish()
			m.camera_rig.yaw = 1.1
			m.camera_rig.focus(t.landmarks["faro"], 80.0)
			_next()
		1:
			if _wait(2000): return false
			shot_a = _shot("guardado_01_antes.png")
			var clock = root.get_node("/root/Clock")
			var s = m.weather.state
			# El 8.1: unas raciones comidas, alguien con hambre, comidas recordadas y una en la mano
			m.stocks.piles[2].n -= 7
			m.stocks.eaten["queso"] = 7
			var p0 = m.people.all()[0]
			p0.needs["saciedad"] = 33.25
			p0.meals.assign(["queso", "pescado"])
			# El 9.1: tres cosas marcadas y una ya talada (que no se tiene que ver al cargar)
			var hv = m.harvest
			var trees: Array = []
			for i in hv.nodes.size():
				if hv.nodes[i].tipo == "arbol": trees.append(i)
				if trees.size() == 3: break
			hv.mark(trees, true)
			hv.take(trees[0], 0, clock.day)
			# El 9.2: un depósito terminado (con sus pilas) y una obra a medio juntar
			var sv = m.sites
			var sp: Vector3 = root.get_node("/root/Game").terrain.spawn
			var done_id: int = sv.place("deposito", sp + Vector3(30, 0, 30), 0.5)
			for who in 4:
				sv.reserve_haul(done_id, "madera", 100 + who)
				sv.deliver(done_id, "madera", 1, 100 + who)
			sv.reserve_build(done_id, 200)
			sv.work(done_id, 999.0, 200)
			var half_id: int = sv.place("deposito", sp + Vector3(-30, 0, 30), 0.0)
			sv.reserve_haul(half_id, "madera", 300)
			sv.deliver(half_id, "madera", 1, 300)
			for p in m.stocks.piles:
				if int(p.get("obra", -1)) == done_id and p.tipo == "madera": p.n = 3
			# El 11a: una choza terminada con su leña, lo quemado y lo partido
			var hut_id: int = sv.place("choza", sp + Vector3(-30, 0, -30), 0.0)
			var hs = sv.get_site(hut_id)
			hs.llego = {"madera": 6}
			hs.trabajo = 90.0
			hs.estado = "lista"
			hs["lena"] = 5.5
			hs["despensa"] = {"queso": 3, "galleta": 2}   # la despensa (10a)
			sv.burned = 2.25
			m.stocks.converted("madera", 3, "leña", 9)
			sv.changed.emit(hut_id)
			# El 11b: un lugar de pesca descansando
			var fish_id := -1
			for i in hv.nodes.size():
				if hv.nodes[i].tipo == "pesca":
					fish_id = i
					break
			hv.rested[fish_id] = 123.5
			# El 10·2: alguien empuja una carretilla del depósito terminado, a mitad de su plan
			var plan_gd = load("res://src/people/plan.gd")
			var pusher = m.people.all()[1]
			pusher.barrow = done_id
			pusher.plan = [plan_gd.wait(600.0, "espera con la carretilla"), plan_gd.barrow(done_id, "dejar", sp, "la deja")]
			pusher.step = 0
			sv.barrows.take(sv.get_site(done_id), pusher.id)
			# El 11.5·3: una pareja con un hijo (la pareja, los padres y el número de familia)
			var mom = m.people.all()[3]
			var dad = m.people.all()[4]
			var son = m.people.all()[2]
			mom.partner = dad.id
			dad.partner = mom.id
			for q in [mom, dad, son]: q.family = 5
			son.parents = [mom.id, dad.id]
			# El 11.5·4: uno que murió, con el cuerpo donde quedó
			var gone = m.people.all().back()
			var gone_id: int = gone.id
			m.people_sim.die(gone, "hambre")
			var gone_at: Vector3 = m.deaths.get_dead(gone_id).pos   # donde quedó el cuerpo (puede correrse de una pila: el revisor)
			# El 10·3: los bueyes, uno corrido de su lugar, y el otro con el yugo puesto (6b)
			m.oxen.oxen[1].pos += Vector3(3, 0, 1)
			var guide = m.people.all()[3]
			m.oxen.take(int(m.oxen.oxen[0].id), guide.id)
			guide.ox = int(m.oxen.oxen[0].id)
			# El 11.5·2: una familia que viene por mar y un bote varado
			m.arrivals.last_season = 1
			m.arrivals.pending = {"day": clock.day + 1, "size": 3, "seed": 77}
			m.arrivals.boats = [{"pos": sp + Vector3(5, 0, 5), "yaw": 0.4}]
			expected = {"seed": root.get_node("/root/Game").seed, "day": clock.day, "hour": clock.hour, "speed": clock.speed,
				"forced": s.forced, "snow": s.snow, "wetness": s.wetness, "mist": s.mist,
				"cam": Vector2(m.camera_rig.position.x, m.camera_rig.position.z), "yaw": m.camera_rig.yaw, "zoom": m.camera_rig.target_zoom,
				"people": m.people.all().map(func(p): return [p.id, p.name, p.position, p.step, p.plan.size(), p.trait_text()]),
				"piles": m.stocks.piles.map(func(x): return x.n), "eaten": m.stocks.eaten.duplicate(),
				"needs": m.people.all().map(func(p): return [p.needs.duplicate(), p.meals.duplicate(), p.carry]),
				"marcadas": m.harvest.marked.keys(), "cosechadas": m.harvest.gone.keys(),
				"obras": m.sites.sites.map(func(s): return [s.id, s.estado, s.llego.duplicate()]),
				"pilas_obra": m.stocks.piles.filter(func(p): return int(p.get("obra", -1)) >= 0).map(func(p): return [p.tipo, p.obra, p.n]),
				"lena": [hut_id, 5.5], "despensa": {"queso": 3, "galleta": 2}, "quemado": 2.25, "usado": m.stocks.used.duplicate(), "pesca": [fish_id, 123.5],
				"carretilla": [pusher.id, done_id], "viene": m.arrivals.pending.duplicate(), "botes": 1,
				"familia": [mom.id, dad.id, son.id],
				"bueyes": m.oxen.oxen.map(func(o): return [o.id, o.nombre, o.corral]), "estaca": m.oxen.stake, "buey_pos": m.oxen.oxen[1].pos, "boyero": [m.people.all()[3].id, int(m.oxen.oxen[0].id)], "muerto": [gone_id, gone_at]}
			m.output.add(hut_id, "madera", 34, clock.day - 7)   # lo producido (10-dic, SiteOutput): la estación anterior y esta
			m.output.add(hut_id, "madera", 51, clock.day)
			expected["produccion"] = m.output.of(hut_id, clock.day)
			var r = m.partidas.save_to(SLOT)
			_check("guarda", r.ok, r.error)
			_check("en la carpeta de las sondas", FileAccess.file_exists(PROBE_DIR.path_join(SLOT + ".json")))
			# F5: la partida rápida
			if FileAccess.file_exists(PROBE_DIR.path_join("rapido.json")): DirAccess.remove_absolute(PROBE_DIR.path_join("rapido.json"))
			var ev := InputEventKey.new()
			ev.keycode = KEY_F5
			ev.pressed = true
			Input.parse_input_event(ev)
			_next()
		2:
			if _wait(500): return false
			_check("F5 guarda la partida rápida", FileAccess.file_exists(PROBE_DIR.path_join("rapido.json")))
			var txt := FileAccess.get_file_as_string(PROBE_DIR.path_join(SLOT + ".json"))
			print("PARTIDA %d bytes · secciones: %s" % [txt.length(), str(JSON.parse_string(txt).secciones.keys())])
			m.partidas.load_from(SLOT)
			_next()
		3:
			# La escena se recarga: esperar la nueva con el mundo listo
			if current_scene == m or not _ready_world(): return false
			m = current_scene
			_next()
		4:
			if _wait(2000): return false
			var shot_b := _shot("guardado_02_despues.png")
			var clock = root.get_node("/root/Clock")
			var s = m.weather.state
			_check("misma semilla", root.get_node("/root/Game").seed == expected.seed)
			_check("mismo día", clock.day == expected.day, "%d" % clock.day)
			_check("misma hora", absf(clock.hour - expected.hour) < 0.001, "%.3f" % clock.hour)
			_check("sigue en pausa", clock.speed == expected.speed)
			_check("mismo clima forzado", s.forced == expected.forced, s.forced)
			_check("misma nieve en el suelo", absf(s.snow - expected.snow) < 0.001, "%.3f" % s.snow)
			_check("igual de mojado", absf(s.wetness - expected.wetness) < 0.001, "%.3f" % s.wetness)
			_check("misma niebla", absf(s.mist - expected.mist) < 0.001, "%.3f" % s.mist)
			_check("cámara en el mismo lugar", Vector2(m.camera_rig.position.x, m.camera_rig.position.z).distance_to(expected.cam) < 0.05)
			_check("mismo giro y zoom", absf(m.camera_rig.yaw - expected.yaw) < 0.001 and absf(m.camera_rig.target_zoom - expected.zoom) < 0.01)
			var now_people: Array = m.people.all().map(func(p): return [p.id, p.name, p.position, p.step, p.plan.size(), p.trait_text()])
			_check("la misma gente", now_people.size() == expected.people.size() and now_people.map(func(x): return [x[0], x[1], x[5]]) == expected.people.map(func(x): return [x[0], x[1], x[5]]), "%d personas" % now_people.size())
			var worst := 0.0
			for i in mini(now_people.size(), expected.people.size()):
				worst = maxf(worst, (now_people[i][2] as Vector3).distance_to(expected.people[i][2]))
			_check("cada uno donde estaba", worst < 0.02, "%.3f m" % worst)
			_check("cada uno en el mismo paso de su plan", now_people.map(func(x): return [x[3], x[4]]) == expected.people.map(func(x): return [x[3], x[4]]))
			_check("las mismas pilas y lo comido", m.stocks.piles.map(func(x): return x.n) == expected.piles and m.stocks.eaten == expected.eaten, str(m.stocks.piles.map(func(x): return x.n)))
			_check("las mismas necesidades, comidas y lo que lleva", m.people.all().map(func(p): return [p.needs, p.meals, p.carry]) == expected.needs)
			var gone_ok := true
			for i in expected.cosechadas:
				if m.vegetation.is_shown(m.harvest.nodes[i].kind, m.harvest.nodes[i].idx): gone_ok = false
			_check("lo marcado y lo talado vuelven igual", m.harvest.marked.keys() == expected.marcadas and m.harvest.gone.keys() == expected.cosechadas, "%d marcadas, %d taladas" % [m.harvest.marked.size(), m.harvest.gone.size()])
			_check("lo talado no se ve al cargar", gone_ok and not expected.cosechadas.is_empty())
			_check("las obras vuelven igual", m.sites.sites.map(func(s): return [s.id, s.estado, s.llego]) == expected.obras, str(m.sites.sites.map(func(s): return [s.id, s.estado])))
			_check("y con su despensa (10a)", m.sites.get_site(expected.lena[0]).get("despensa", {}) == expected.despensa, str(m.sites.get_site(expected.lena[0]).get("despensa", "nada")))
			_check("la choza vuelve con su leña", absf(float(m.sites.get_site(expected.lena[0]).get("lena", -1.0)) - float(expected.lena[1])) < 0.01, str(m.sites.get_site(expected.lena[0]).get("lena", "nada")))
			_check("y lo quemado y lo partido (la conservación de la leña)", absf(m.sites.burned - expected.quemado) < 0.01 and m.stocks.used == expected.usado, "%.2f · %s" % [m.sites.burned, str(m.stocks.used)])
			_check("el lugar de pesca vuelve descansando", absf(float(m.harvest.rested.get(expected.pesca[0], -1.0)) - float(expected.pesca[1])) < 0.02, str(m.harvest.rested.get(expected.pesca[0], "nada")))
			var bp = m.people.get_person(int(expected.carretilla[0]))
			_check("la carretilla en la mano vuelve con su dueño (10·2)", bp != null and int(bp.barrow) == int(expected.carretilla[1]) and m.sites.barrows.holding(bp.id) == int(expected.carretilla[1]), "%d" % (bp.barrow if bp else -9))
			var fm = m.people.get_person(int(expected.familia[0]))
			var fd = m.people.get_person(int(expected.familia[1]))
			var fs = m.people.get_person(int(expected.familia[2]))
			_check("la pareja, los padres y la familia (11.5·3)", fm != null and fd != null and fs != null and fm.partner == fd.id and fd.partner == fm.id and fs.parents == [fm.id, fd.id] and fs.family == 5 and fm.family == 5)
			_check("los bueyes y su estaca (10·3)", m.oxen.oxen.map(func(o): return [o.id, o.nombre, o.corral]) == expected.bueyes and m.oxen.stake.distance_to(expected.estaca) < 0.01, str(m.oxen.oxen.map(func(o): return o.nombre)))
			# El corrido sigue donde estaba, o camina de vuelta desde ahí (si su lugar se perdiera, arrancaría de la estaca)
			var ox1 = m.oxen.oxen[1]
			var walk: Dictionary = m.oxen_run._walks.get(int(ox1.id), {})
			var from: Vector3 = walk.pts[0] if not walk.is_empty() else ox1.pos
			_check("el buey corrido, desde donde quedó (10·3)", _flat_d(from, expected.buey_pos) < 1.0, "%.2f m" % _flat_d(from, expected.buey_pos))
			var g = m.people.get_person(int(expected.boyero[0]))
			_check("el boyero con su buey (10·3b)", g != null and g.ox == int(expected.boyero[1]), str(g.ox) if g else "no está")
			m.people_sim.step(0.0)   # el primer paso de la gente vuelve a anotar quién lleva a cada buey
			var rec: Dictionary = m.deaths.get_dead(int(expected.muerto[0]))
			_check("el muerto y su cuerpo (11.5·4)", not rec.is_empty() and Vector3(rec.pos).distance_to(expected.muerto[1]) < 0.01 and m.bodies_view.body_of(int(expected.muerto[0])) != null, String(rec.get("nombre", "no está")))
			_check("y Oxen lo sabe (10·3b)", g != null and m.oxen.led_by(g.id) == int(expected.boyero[1]), str(m.oxen.led_by(g.id)) if g else "")
			_check("lo que viene por mar y el bote varado (11.5·2)", m.arrivals.pending == expected.viene and m.arrivals.boats.size() == expected.botes and m.arrivals.last_season == 1, str(m.arrivals.pending))
			_check("lo que produjo cada puesto, esta estación y la anterior (10-dic)", m.output.of(int(expected.lena[0]), clock.day) == expected.produccion and int(expected.produccion.antes.get("madera", 0)) == 34, str(m.output.of(int(expected.lena[0]), clock.day)))
			_check("y el depósito, con sus pilas y lo que tenían", m.stocks.piles.filter(func(p): return int(p.get("obra", -1)) >= 0).map(func(p): return [p.tipo, p.obra, p.n]) == expected.pilas_obra, str(expected.pilas_obra))
			var met: Dictionary = shot_a.compute_image_metrics(shot_b, true)
			print("FOTO antes vs después: diferencia media %.2f / 255 (rms %.2f)" % [met.mean, met.root_mean_squared])
			_check("la foto es la misma (salvo copos)", met.mean < 6.0, "%.2f" % met.mean)
			_check("sin avisos de mundo distinto", notices.filter(func(n): return n.begins_with("warning")).is_empty(), str(notices))
			# El respaldo: se guarda otra vez (la anterior pasa a .bak) y se daña la principal
			m.partidas.save_to(SLOT)
			var f := FileAccess.open(PROBE_DIR.path_join(SLOT + ".json"), FileAccess.WRITE)
			f.store_string('{"formato": "salmar-partida", "vers')
			f.close()
			notices.clear()
			m.partidas.load_from(SLOT)
			_next()
		5:
			if current_scene == m or not _ready_world(): return false
			m = current_scene
			_next()
		6:
			if _wait(800): return false
			_check("con la partida dañada, carga el respaldo", root.get_node("/root/Clock").day == expected.day)
			_check("y avisa", notices.any(func(n): return "guardada antes" in n), str(notices))
			_check("la carpeta del jugador no se tocó", _files(GAME_DIR) == game_files_before, str(_files(GAME_DIR)))
			for suffix in [".json", ".json.bak", ".json.tmp"]:
				if FileAccess.file_exists(PROBE_DIR.path_join(SLOT + suffix)): DirAccess.remove_absolute(PROBE_DIR.path_join(SLOT + suffix))
			print("GUARDADO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			root.get_node("/root/Clock").set_speed(1.0)
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
