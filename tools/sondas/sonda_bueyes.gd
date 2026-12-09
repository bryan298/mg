extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los bueyes en el juego (paso 10·3; docs/referencias/fase10/logistica_1_bueyes.jpg). Parte a
## (paneles 1 y 2): al empezar, los dos del naufragio atados a la estaca al lado del campamento, con la
## soga, pastan y miran; se termina un corral (el aviso con el buey); caminan solos hasta él y entran por
## la tranquera; de noche se echan; y se guarda. Parte b (panel 3): con una choza en obra y troncos en
## la pila, el boyero va al corral, le pone el yugo, lo lleva a la pila, carga la rastra, la arrastra a la
## obra (él adelante con la soga, el buey atrás), descarga y lo devuelve; los peones no llevan esos
## troncos a mano.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_bueyes.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/bueyes/"
var fase := 0
var _boy_trace: Array = []
var _boy_last := ""
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var pen := -1
var crossed := 0        ## veces que un buey entró al corral por la cerca y no por la tranquera
var was_in := {}        ## buey → si estaba adentro del corral en el cuadro anterior
var started := false
var hut := -1
var boy = null           ## el boyero
var ox_id := -1
var hand_haul := 0       ## cuadros en que un peón llevó troncos a la choza a mano
var fast := 0.0          ## lo más rápido que caminó el boyero con el buey
var shots := {}
var gone_out := false    ## el buey salió del corral
var sledge_in := 0       ## cuadros en que la rastra quedó adentro de la cerca al enganchar
var logs_before := 0
var towed := 0           ## cuadros en que el buey volvió solo arrastrando la rastra
var warned_n := 0        ## veces que se dijo "no tiene guía" (Events.notify: los avisos iguales se juntan en pantalla)
var warned_last := ""    ## el último aviso de "no tiene guía" que salió desde la parte c
var freed := -1          ## el guía liberado desde su fila
## El paso del buey, cuadro por cuadro (el usuario: "va como lagueado"). Por tramo ("solo": al corral;
## "guia": con su boyero; "vuelve": suelto, arrastrando la rastra): los cuadros, los tirones (se frenó y
## volvió a arrancar en menos de un segundo mientras debía seguir caminando), los cambios de animación,
## la velocidad, cuánto gira el cuerpo por segundo y cuánto camina de costado (el cuerpo contra el rumbo).
var gait := {}
var _gp := {}            ## buey → lo del cuadro anterior
var _boy_was := Vector3.ZERO   ## dónde estaba el boyero el cuadro anterior (si camina, el buey también)
var _csv := {}           ## tramo → las líneas cuadro por cuadro (se guardan en OUT/paso_<tramo>.csv)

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
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _spot(tipo: String, from: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 24:
			var q: Vector3 = from + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _said(part: String) -> String:
	for e in m.notices.shown:
		if part in String(e.text): return String(e.text)
	return ""

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("TIMEOUT"); quit(); return false
	if fase == 2:
		for x in m.oxen.oxen: _gait("solo", int(x.id), m.oxen_run.walking(int(x.id)), _d)
	elif fase >= 6 and fase <= 10 and boy != null and ox_id >= 0:
		_gait("guia", ox_id, m.oxen_run.led(ox_id) and _flat(boy.position, _boy_was) / maxf(_d, 0.0001) > 0.4, _d)
		_boy_was = boy.position
	elif fase == 12:
		_gait("vuelve", ox_id, m.oxen_run.walking(ox_id), _d)
	match fase:
		0:
			m = current_scene
			if m == null or not "oxen_view" in m or m.oxen_view == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 10.0
			m.weather.force_now("despejado")
			var ox = m.oxen
			_check("se salvan dos bueyes del naufragio", ox.oxen.size() == 2, str(ox.oxen.map(func(x): return x.nombre)))
			_check("atados a la estaca", ox.oxen.all(func(x): return int(x.corral) == -1) and ox.stake != Vector3.INF)
			_check("al lado del campamento, afuera de las pilas", _flat(ox.stake, t.spawn) < 25.0 and not t.is_water(ox.stake.x, ox.stake.z), "%.1f m" % _flat(ox.stake, t.spawn))
			m.camera_rig.yaw = 0.7
			_focus_on(ox.stake, 9.0)
			_next()
		1:
			if _wait(2500): return false
			var view = m.oxen_view
			_check("se dibujan los dos", view._bodies.size() == 2)
			var anims: Array = []
			for id in view._bodies:
				var ap = view._bodies[id].anim
				anims.append(ap.current_animation if ap else "")
			_check("quietos: pastan, miran o rumian", anims.all(func(a): return a in ["pastar", "quieto", "rumiar"]), str(anims))
			_check("con la soga a la estaca", view._ropes.size() == 2 and view._ropes.values().all(func(r): return r.visible))
			_shot("bueyes_01_estaca.png")
			# Un corral terminado a unos metros
			var q := _spot("corral", t.spawn, 22, 70)
			_check("hay lugar para el corral", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "corral"
			pen = m.build_tool.place_at(q)
			var s = m.sites.get_site(pen)
			s.llego = m.sites.BUILDINGS["corral"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["corral"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(pen)
			var said := _said("se van a vivir")
			_check("el aviso: se van a vivir al corral", said == "Los bueyes Lucero y Barroso se van a vivir al corral.", said)
			_check("con el buey", m.notices.icon_for(said, "info").get_file() == "icon_ox_resource.png")
			clock.set_speed(3.0)
			_next()
		2:
			# Caminan solos hasta el corral (la cámara los sigue), cuando la malla ya tiene la cerca
			var o0 = m.oxen.oxen[0]
			_focus_on(o0.pos, 12.0)
			# Cada buey entra al corral (el rectángulo de la cerca) por la tranquera: el punto donde pasa de
			# afuera a adentro tiene que estar en el frente, dentro del hueco (el revisor: el camino pedido
			# antes de hornear la cerca la cruzaba)
			var sp = m.sites.get_site(pen)
			var info: Dictionary = m.sites.BUILDINGS["corral"]
			var Bi := Basis(Vector3.UP, float(sp.yaw)).inverse()
			for x in m.oxen.oxen:
				var loc: Vector3 = Bi * (x.pos - sp.pos)
				var inside_now: bool = absf(loc.x) < float(info.ancho) * 0.5 - 0.1 and absf(loc.z) < float(info.fondo) * 0.5 - 0.1
				if inside_now and not bool(was_in.get(x.id, true)):
					var by_gate: bool = absf(loc.x) < float(info.abierto) * 0.5 + 0.2 and loc.z > float(info.fondo) * 0.5 - 0.8
					print("  ENTRA %s por (%.1f, %.1f) del corral" % [x.nombre, loc.x, loc.z])
					if not by_gate: crossed += 1
				was_in[x.id] = inside_now
			var moving: bool = m.oxen.oxen.any(func(x): return m.oxen_run.walking(int(x.id)))
			if not started:
				if moving:
					started = true
					_check("caminan, con la cerca ya en la malla", m.nav.idle())
				elif not _wait(20000):
					_check("caminan", false)
					quit()
				return false
			if moving:
				if _wait(90000): return false
				_check("llegan al corral", false)
				quit()
				return false
			_check("entran por la tranquera, no por la cerca", crossed == 0 and was_in.size() == 2, "%d por la cerca" % crossed)
			var gs := _gait_report("solo")
			_check("al corral, sin tirones", int(gs.get("tirones", 1)) == 0, str(gs))
			_check("al corral, sin patinar ni caminar de costado", float(gs.get("patina", 1.0)) < 0.08 and float(gs.get("costado_max", 99.0)) < 20.0 and int(gs.get("cambios", 99)) <= 8, str(gs))
			var s = m.sites.get_site(pen)
			var inside: bool = m.oxen.oxen.all(func(x): return _flat(x.pos, s.pos) < 2.6)
			_check("llegan y quedan adentro del corral", inside, str(m.oxen.oxen.map(func(x): return "%.1f" % _flat(x.pos, s.pos))))
			_check("sin soga ni estaca", not m.oxen_view._stake.visible and m.oxen_view._ropes.values().all(func(r): return not r.visible))
			clock.set_speed(1.0)
			m.camera_rig.yaw = float(s.yaw) + 0.6
			_focus_on(s.pos, 13.0)
			_next()
		3:
			if _wait(2500): return false
			_shot("bueyes_02_corral.png")
			clock.hour = 21.0
			_next()
		4:
			# Se echan de a poco (echarse: las manos, después el anca) y quedan echados
			if not shots.has("echandose") and _wait(int(1700.0 / 2.2)):   # de noche el mundo corre 2,2 veces más rápido (7-dic)
				return false
			if not shots.has("echandose"):
				shots["echandose"] = true
				var mid: Array = m.oxen.oxen.map(func(x): return m.oxen_run.posture(int(x.id)))
				_check("de noche se van echando (de a poco)", mid.all(func(p): return p in ["echandose", "echado"]) and mid.has("echandose"), str(mid))
				_shot("bueyes_03a_echandose.png")
			if _wait(5000): return false
			var anims: Array = []
			for id in m.oxen_view._bodies:
				var ap = m.oxen_view._bodies[id].anim
				anims.append(ap.current_animation if ap else "")
			var posts: Array = m.oxen.oxen.map(func(x): return m.oxen_run.posture(int(x.id)))
			_check("de noche se echan", anims.all(func(a): return a == "echado") and posts.all(func(p): return p == "echado"), "%s %s" % [str(anims), str(posts)])
			_shot("bueyes_03_noche.png")
			var back = load("res://src/work/oxen.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(m.oxen.save_state())))
			_check("se guarda", back.oxen.size() == 2 and back.oxen.all(func(x): return int(x.corral) == pen) and back.stake == m.oxen.stake)
			# Parte b: a la mañana, una choza en obra y troncos en la pila
			clock.hour = 7.5
			var hq := _spot("choza", m.sites.get_site(pen).pos, 18, 60)
			_check("hay lugar para la choza", hq != Vector3.INF)
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(hq)
			m.stocks.deposit("madera", 14)
			m.stocks.harvested("madera", 14)
			m.sites.set_cupo(pen, 1)   # un boyero
			m.people_sim.jobs_dirty = true
			_next()
		5:
			# Espera a que el boyero salga a buscar al buey (la cámara en el corral)
			var sp = m.sites.get_site(pen)
			_focus_on(sp.pos, 13.0)
			_hand_haul()
			for ox in m.oxen.oxen:
				var who: int = m.oxen.guide_of(int(ox.id))
				if who >= 0:
					boy = m.people.get_person(who)
					ox_id = int(ox.id)
			if boy == null:
				if _wait(60000): return false
				_check("un boyero va a buscar al buey", false, "lo que esperan los bueyes: %s" % str(m.people_sim._ox_hold()))
				quit()
				return false
			_check("un boyero va a buscar al buey", boy.job == pen, boy.name)
			clock.set_speed(2.0)
			_next()
		6:
			# Le pone el yugo en la tranquera
			var sp = m.sites.get_site(pen)
			_hand_haul()
			if boy.ox < 0:
				if _wait(60000): return false
				_check("le pone el yugo", false, _doing(boy))
				quit()
				return false
			_check("le pone el yugo", m.oxen_run.led(ox_id))
			clock.set_speed(1.0)
			m.camera_rig.yaw = float(sp.yaw) + 0.5   # de afuera, mirando la tranquera
			_focus_on(_gate(sp), 11.0)
			_next()
		7:
			# La rastra no se tira por la cerca mientras el buey sale
			var sl: Dictionary = m.oxen_view._sledges.get(ox_id, {})
			var sp = m.sites.get_site(pen)
			if not sl.is_empty() and (_in_pen(sp, sl.front) or _in_pen(sp, sl.back)): sledge_in += 1
			if _wait(5000): return false
			_shot("bueyes_04_yugo.png")
			_check("la rastra no cruza la cerca al enganchar", sledge_in == 0, "%d cuadros adentro" % sledge_in)
			clock.set_speed(3.0)
			_next()
		8:
			# Va a la pila, carga y arrastra (el panel 3: él adelante con la soga, el buey, la rastra cargada)
			var ox = m.oxen.get_ox(ox_id)
			_focus_on(ox.pos, 11.0)
			fast = maxf(fast, boy.speed)
			if not _in_pen(m.sites.get_site(pen), ox.pos): gone_out = true
			_hand_haul()
			var loaded: bool = boy.carry == "madera" and boy.carry_n >= 6 and boy.ox >= 0
			# Ya cargado y en camino derecho: el boyero adelante, en la dirección del buey (no en la vuelta en U de la pila)
			var ahead := false
			if loaded and m.oxen_run.walking(ox_id):
				var hd: Vector3 = m.oxen_run.heading(ox_id)
				var to_boy := Vector3(boy.position.x - ox.pos.x, 0.0, boy.position.z - ox.pos.z)
				ahead = to_boy.length() > 2.0 and hd.dot(to_boy.normalized()) > 0.9
			if not ahead:
				if _wait(150000): return false
				_check("carga la rastra y arrastra", false, _doing(boy))
				quit()
				return false
			var sl: Dictionary = m.oxen_view._sledges.get(ox_id, {})
			_check("carga la rastra", true, "%d troncos" % boy.carry_n)
			_check("los troncos van en la rastra", not sl.is_empty() and sl.cargas.madera != null and (sl.cargas.madera as Node3D).visible and not (sl.cargas.piedra as Node3D).visible)
			_check("con la soga y los tiros", m.oxen_view._lead.has(ox_id) and (m.oxen_view._lead[ox_id] as Node3D).visible and m.oxen_view._traces[ox_id].all(func(r): return r.visible))
			var behind: float = _flat(boy.position, ox.pos)
			_check("el buey va detrás del boyero", behind > 1.6 and behind < 3.6, "%.1f m" % behind)
			var sl2: Dictionary = m.oxen_view._sledges.get(ox_id, {})
			var hd2: Vector3 = m.oxen_run.heading(ox_id)
			var back_dir := (Vector3(ox.pos.x, 0, ox.pos.z) - Vector3(sl2.front.x, 0, sl2.front.z))
			var yaw_fwd := Vector3(sin(float(m.oxen_view._bodies[ox_id].yaw)), 0, cos(float(m.oxen_view._bodies[ox_id].yaw)))
			_check("y la rastra detrás del buey", yaw_fwd.dot(back_dir.normalized()) > 0.7, "rumbo·rastra %.2f, cuerpo·rastra %.2f, %.1f m" % [hd2.dot(back_dir.normalized()), yaw_fwd.dot(back_dir.normalized()), back_dir.length()])
			clock.set_speed(1.0)
			m.camera_rig.yaw = atan2(hd2.x, hd2.z) + 1.9   # de costado, como el panel 3
			_focus_on(ox.pos, 13.0)
			_next()
		9:
			# La tira del arrastre: 8 cuadros de costado (como el panel 3), la cámara siguiéndolo
			if _wait(1500 if not shots.has("tira") else 400): return false
			if not shots.has("tira"):
				_shot("bueyes_05_arrastra.png")
				shots["tira"] = 0
				t0 = Reloj.ms()
				return false
			_focus_on(m.oxen.get_ox(ox_id).pos, 10.0)   # la cámara lo sigue: se ve el paso y la rastra
			_shot("arrastre_%02d.png" % int(shots.tira))
			shots.tira = int(shots.tira) + 1
			t0 = Reloj.ms()
			if int(shots.tira) < 8: return false
			clock.set_speed(3.0)
			_next()
		10:
			# Descarga en la choza y lo devuelve
			var ox = m.oxen.get_ox(ox_id)
			_focus_on(ox.pos, 12.0)
			fast = maxf(fast, boy.speed)
			_hand_haul()
			var got := int(m.sites.get_site(hut).llego.get("madera", 0))
			if not shots.has("descarga") and got >= 6:
				shots["descarga"] = true
				_check("le llegaron los troncos a la choza", got >= 6, "%d" % got)
				_check("los peones no los llevaron a mano", hand_haul == 0, "%d cuadros" % hand_haul)
				_check("con el buey, a su paso", fast <= _lead_speed() + 0.01, "%.2f m/s" % fast)
				_check("el buey salió del corral", gone_out)
				var sl: Dictionary = m.oxen_view._sledges.get(ox_id, {})
				_check("la rastra quedó vacía", not (sl.cargas.madera as Node3D).visible)
				_shot("bueyes_06_descarga.png")
			if boy.ox >= 0 or m.oxen.holding(boy.id) >= 0 or m.oxen_run.led(ox_id) or m.oxen_run.walking(ox_id) or not m.oxen_run._walks.is_empty():   # suelto del todo y quieto (el revisor: un cuadro antes, OxenRun todavía no lo mandaba a su lugar)
				if _wait(200000): return false
				_check("lo devuelve al corral", false, _doing(boy))
				quit()
				return false
			var sp = m.sites.get_site(pen)
			_check("lo devuelve al corral y entra solo", _in_pen(sp, ox.pos), "%.1f m del corral" % _flat(ox.pos, sp.pos))
			var gg := _gait_report("guia")
			_check("con el guía, sin tirones", int(gg.get("tirones", 1)) == 0, str(gg))
			_check("con el guía, sin parpadear ni patinar", int(gg.get("cambios", 99)) <= 20 and float(gg.get("patina", 1.0)) < 0.08 and float(gg.get("costado_max", 99.0)) < 20.0, str(gg))
			# Otra choza: esta vez al boyero lo interrumpen a mitad del arrastre (el revisor)
			clock.hour = 7.5   # a la mañana
			set_meta("boy_d730", _flat(boy.position, m.sites.get_site(pen).pos))
			boy.needs["descanso"] = 95.0   # el salto del reloj es la mañana siguiente: como si hubiera dormido (si no, cansado se iba a dormir de día, bien hecho, y la prueba no veía el arrastre)
			var hq := _spot("choza", sp.pos, 18, 60)
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(hq)
			logs_before = m.stocks.amount("madera")
			_next()
		11:
			var bw := String(boy.current_step().get("que", ""))
			if bw != _boy_last:
				_boy_last = bw
				_boy_trace.append("%.2f %s (comida %d agua %d descanso %d)" % [clock.hour, bw, int(boy.needs.get("saciedad", 0)), int(boy.needs.get("hidratacion", 0)), int(boy.needs.get("descanso", 0))])
			var ox = m.oxen.get_ox(ox_id)
			_focus_on(ox.pos, 14.0)
			var sp = m.sites.get_site(pen)
			# Cargado y ya lejos de la tranquera
			if not (boy.ox >= 0 and boy.carry == "madera" and _flat(ox.pos, _gate(sp)) > 12.0):
				if _wait(200000): return false
				print("RASTRO del boyero: " + " → ".join(_boy_trace))
				var pen_s = m.sites.get_site(pen)
				var dr: Dictionary = load("res://src/work/oxen.gd").drag_for(pen_s, m.sites, m.stocks, m.people_sim.now_hours())
				var logs: PackedStringArray = []
				for i in m.stocks.piles.size():
					if m.stocks.piles[i].tipo == "madera" and int(m.stocks.piles[i].n) > 0: logs.append("pila %d: %d (libres %d) a %d m de la choza" % [i, int(m.stocks.piles[i].n), m.stocks.free_of(i), roundi((m.stocks.piles[i].uso as Vector3).distance_to(m.sites.get_site(hut).pos))])
				print("DIAGNÓSTICO: arrastre %s · choza obra %d falta %d troncos · troncos: %s" % [str(dr), hut, m.sites.missing(hut, "madera"), ", ".join(logs)])
				var bh = m.sites.get_site(int(boy.home)) if int(boy.home) >= 0 else {}
				print("DIAGNÓSTICO: el boyero vive en %s · a %d m del corral · familia %d · a las 7.30 estaba a %d m del corral" % ["la obra %d (%s)" % [int(boy.home), String(bh.get("tipo", "?"))] if not bh.is_empty() else "la carpa", roundi(_flat(bh.pos, pen_s.pos)) if not bh.is_empty() else -1, int(boy.family), roundi(float(get_meta("boy_d730", -1.0)))])
				_check("sale otra vez", false, _doing(boy))
				quit()
				return false
			m.people_sim.interrupt(boy)
			_check("interrumpido, suelta al buey", boy.ox < 0 and m.oxen.holding(boy.id) < 0)
			_check("y los troncos vuelven a la pila", m.stocks.amount("madera") == logs_before, "%d de %d" % [m.stocks.amount("madera"), logs_before])
			m.oxen.claim(ox_id, 999)   # que nadie lo vuelva a sacar mientras vuelve (para mirar solo la vuelta)
			_next()
		12:
			var ox = m.oxen.get_ox(ox_id)
			_focus_on(ox.pos, 14.0)
			var sl: Dictionary = m.oxen_view._sledges.get(ox_id, {})
			if m.oxen_run.walking(ox_id) or not m.oxen_run._walks.is_empty():
				if (m.oxen_view._traces.get(ox_id, []) as Array).any(func(r): return r.visible): towed += 1
				if _wait(200000): return false
				_check("vuelve solo al corral", false)
				quit()
				return false
			var sp = m.sites.get_site(pen)
			_check("vuelve solo al corral", _in_pen(sp, ox.pos))
			_check("arrastrando la rastra", towed > 30, "%d cuadros" % towed)
			var gv := _gait_report("vuelve")
			_check("vuelve sin tirones ni patinar", int(gv.get("tirones", 1)) == 0 and float(gv.get("patina", 1.0)) < 0.08, str(gv))
			var near: float = _flat(sl.front, _gate(sp))
			_check("la rastra queda junto al corral, afuera", near < 8.0 and not _in_pen(sp, sl.front) and not _in_pen(sp, sl.back), "%.1f m de la tranquera" % near)
			_check("vacía", not (sl.cargas.madera as Node3D).visible)
			m.oxen.give_back(999)
			m.camera_rig.yaw = float(sp.yaw) + 0.5   # de frente a la tranquera, con las dos rastras
			_focus_on(_gate(sp), 12.0)
			_next()
		13:
			if _wait(1500): return false
			_shot("bueyes_07_vuelve_solo.png")
			# Parte c: sin boyeros y con una choza esperando troncos, el aviso y el panel
			# Con un solo boyero (parte b) el otro buey ya estaba sin guía mientras una choza esperaba troncos: el
			# repaso de cada hora (main.gd, _check_oxen) avisó entonces, bien, y el aviso queda recordado hasta que
			# los dos tengan guía. Cuándo cae esa hora depende de cuánto tardó la vuelta: la parte c arranca sin ese
			# recuerdo, y cuenta solo los avisos que salen desde acá.
			root.get_node("/root/Events").notify.connect(func(t: String, _k: String):
				if "no tiene guía" in t:
					warned_n += 1
					warned_last = t)
			m._ox_warned.erase(pen)
			warned_n = 0
			warned_last = ""
			m.sites.set_cupo(pen, 0)
			m.people_sim.jobs_dirty = true
			for q in m.people.all():   # sin puesto, sueltan al buey ya (antes dormían a esta hora; desde el 7-dic trabajan de noche)
				if int(q.job) == pen: m.people_sim.interrupt(q)
			# Troncos de sobra en la pila (mientras el buey volvía, los peones llevaron algunos a mano a la otra
			# choza: el aviso pide 6 libres, y cuántos quedaban dependía de cuánto tardó en volver)
			m.stocks.deposit("madera", 12)
			m.stocks.harvested("madera", 12)
			var sp = m.sites.get_site(pen)
			var hq := _spot("choza", sp.pos, 18, 70)
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(hq)
			_next()
		14:
			if _wait(300): return false   # enseguida: en 1,5 s un peón a veces llevaba un tronco a mano y con 5 faltantes ya no hay arrastre (DRAG_MIN: sin aviso, bien)
			m._check_oxen()
			var said := warned_last   # el que salió recién, no uno viejo que quedó en pantalla
			_check("el aviso del buey sin guía", said.begins_with("El buey ") and said.contains("la choza espera troncos"), said)
			_check("con el buey y el signo", m.notices.icon_for(said, "warning").get_file() == "icon_ox_resource.png" and m.notices.badge_for(said).get_file() == "icon_warning_resource.png")
			m._check_oxen()
			_check("una sola vez", warned_n == 1 and m._ox_warned.has(pen), "%d avisos" % warned_n)
			m.site_card.select(pen)
			clock.set_speed(1.0)
			_next()
		15:
			if _wait(1500): return false
			var texts := _ox_texts()
			_check("el panel: un buey por fila", texts.size() == 2, str(texts))
			_check("los dos sin guía", texts.all(func(t): return "Sin guía" in t), str(texts))
			var btns := _ox_buttons()
			_check("con el botón para asignarle uno", btns.size() == 2 and btns.all(func(b): return b.text == "Asignar guía" and not b.disabled))
			_shot("bueyes_08_sin_guia.png")
			btns[0].pressed.emit()
			_check("asignar sube el cupo", int(m.sites.get_site(pen).cupo) == 1)
			_next()
		16:
			var texts := _ox_texts()
			if texts.is_empty() or "Sin guía" in texts[0]:
				if _wait(20000): return false
				_check("el primero tiene guía", false, str(texts))
				quit()
				return false
			_check("el primero tiene guía", not "Sin guía" in texts[0] and "Sin guía" in texts[1], str(texts))
			_check("y su botón libera", _ox_buttons()[0].text == "Liberar guía")
			_next()
		17:
			if _wait(1000): return false
			_shot("bueyes_09_con_guia.png")
			m._check_oxen()
			_check("con uno todavía sin guía, no vuelve a avisar", warned_n == 1 and m._ox_warned.has(pen), "%d avisos" % warned_n)
			var btns := _ox_buttons()
			_check("el segundo se puede asignar", not btns[1].disabled)
			btns[1].pressed.emit()
			_next()
		18:
			var texts := _ox_texts()
			if texts.size() < 2 or texts.any(func(t): return "Sin guía" in t):
				if _wait(20000): return false
				_check("los dos con guía", false, str(texts))
				quit()
				return false
			m._check_oxen()
			_check("con los dos con guía, se olvida el aviso", not m._ox_warned.has(pen))
			var g2 = m.people.get_person(int(m.oxen.guides_in(pen, m.people.all().filter(func(p): return p.job == pen).map(func(p): return p.id))[1]))
			freed = g2.id
			var g1_before: Array = m.oxen.guides_in(pen, m.people.all().filter(func(p): return p.job == pen).map(func(p): return p.id))
			_ox_buttons()[1].pressed.emit()   # "Liberar guía" en la fila del segundo
			_check("libera al guía de esa fila", g2.job == -1 and int(m.sites.get_site(pen).cupo) == 1, g2.name)
			var still = m.people.get_person(int(g1_before[0]))
			_check("y el otro sigue", still != null and still.job == pen, still.name if still else "")
			# Otra choza esperando, con el segundo sin guía: vuelve a avisar
			m.stocks.deposit("madera", 12)
			m.stocks.harvested("madera", 12)
			var hq := _spot("choza", m.sites.get_site(pen).pos, 18, 80)
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(hq)
			_next()
		19:
			if _wait(1500): return false
			m._check_oxen()
			_check("pasa otra vez: vuelve a avisar", warned_n == 2, "%d avisos" % warned_n)
			print("SONDA_BUEYES ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

## Un cuadro del paso del buey `id` en el tramo `tag`. `should_walk`: si en este cuadro tendría que estar
## caminando (el guía camina lejos de él, o le queda camino).
func _gait(tag: String, id: int, should_walk: bool, d: float) -> void:
	if d <= 0.0 or not m.oxen_view._bodies.has(id): return
	var ox = m.oxen.get_ox(id)
	var b: Dictionary = m.oxen_view._bodies[id]
	var ap = b.anim
	var anim: String = ap.assigned_animation if ap else ""
	var g: Dictionary = gait.get(tag, {})
	if g.is_empty():
		g = {"cuadros": 0, "andando": 0, "tirones": 0, "cambios": 0, "vmax": 0.0, "giro_max": 0.0, "costado_max": 0.0, "costado_sum": 0.0, "acel_max": 0.0, "parado_t": -1.0, "anims": {}, "patina_sum": 0.0, "patina_n": 0}
		gait[tag] = g
	var pr: Dictionary = _gp.get(id, {})
	var lines: PackedStringArray = _csv.get(tag, PackedStringArray(["id,t,d,x,z,yaw,anim,vel_anim,debe,gx,gz"]))
	var gx: Vector3 = boy.position if boy != null else Vector3.ZERO
	lines.append("%d,%.3f,%.4f,%.3f,%.3f,%.3f,%s,%.2f,%d,%.3f,%.3f" % [id, Reloj.ms() / 1000.0, d, ox.pos.x, ox.pos.z, float(b.yaw), anim, ap.get_playing_speed() if ap else 0.0, 1 if should_walk else 0, gx.x, gx.z])
	_csv[tag] = lines
	_gp[id] = {"pos": ox.pos, "yaw": float(b.yaw), "anim": anim, "anim_v": (ap.get_playing_speed() * float(m.oxen_view.WALK_V)) if ap else 0.0, "v": 0.0, "d": d, "tag": tag, "moved": bool(pr.get("moved", false)) and pr.get("tag", "") == tag}
	if pr.is_empty() or pr.tag != tag: return
	d = float(pr.d)   # lo que se movió entre los dos llamados lo hizo el juego en el cuadro anterior, con su delta
	g.cuadros += 1
	g.anims[anim] = true
	if anim != pr.anim: g.cambios += 1
	var step := Vector3(ox.pos.x - pr.pos.x, 0.0, ox.pos.z - pr.pos.z)
	var v := step.length() / d
	_gp[id].v = v
	g.acel_max = maxf(float(g.acel_max), absf(v - float(pr.v)) / d)
	var turn := absf(wrapf(float(b.yaw) - float(pr.yaw), -PI, PI)) / d
	g.giro_max = maxf(float(g.giro_max), turn)
	var moving := v > 0.12 or turn > 0.3   # girando en el lugar (la vuelta en U detrás del boyero) también camina
	_gp[id].was_moving = moving
	if moving:
		g.andando += 1
		g.vmax = maxf(float(g.vmax), v)
		_gp[id].moved = true
		var fwd := Vector3(sin(float(b.yaw)), 0.0, cos(float(b.yaw)))
		var side := rad_to_deg(acos(clampf(fwd.dot(step.normalized()), -1.0, 1.0))) if v > 0.12 else 0.0   # girando en el lugar no avanza: no hay costado
		g.costado_max = maxf(float(g.costado_max), side)
		g.costado_sum = float(g.costado_sum) + side
		if pr.anim == "caminar" and turn < 0.3:   # los cascos contra el suelo: la caminata a la velocidad del cuerpo
			g.patina_sum = float(g.patina_sum) + absf(v - float(pr.get("anim_v", 0.0)))
			g.patina_n = int(g.patina_n) + 1
		if float(g.parado_t) >= 0.0 and float(g.parado_t) < 1.0: g.tirones += 1   # se había frenado un momento y volvió a arrancar
		g.parado_t = -1.0
	elif should_walk and (float(g.parado_t) >= 0.0 or bool(pr.get("was_moving", false))):   # se frenó caminando, con el guía andando
		g.parado_t = (0.0 if float(g.parado_t) < 0.0 else float(g.parado_t)) + d
	else:
		g.parado_t = -1.0

func _gait_report(tag: String) -> Dictionary:
	var g: Dictionary = gait.get(tag, {})
	if g.is_empty(): return {}
	var out := {"cuadros": g.cuadros, "andando": g.andando, "tirones": g.tirones, "cambios": g.cambios, "anims": g.anims.keys(),
		"vmax": snappedf(g.vmax, 0.01), "acel_max": snappedf(g.acel_max, 0.1), "giro_max": snappedf(rad_to_deg(g.giro_max), 1.0),
		"costado_max": snappedf(g.costado_max, 1.0), "costado_medio": snappedf(float(g.costado_sum) / maxf(float(g.andando), 1.0), 0.1),
		"patina": snappedf(float(g.patina_sum) / maxf(float(g.patina_n), 1.0), 0.01)}
	print("PASO %s %s" % [tag, str(out)])
	var f := FileAccess.open(OUT + "paso_%s.csv" % tag, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_csv.get(tag, PackedStringArray())))
		f.close()
	return out

## Lo que dice cada fila de buey del panel del corral (el nombre y qué hace).
func _ox_texts() -> Array:
	var out: Array = []
	for row in m.site_card._oxen_box.get_children():
		if row.is_queued_for_deletion(): continue
		for l in row.find_children("*", "Label", true, false):
			if (l as Label).text.contains(" · "): out.append((l as Label).text)
	return out

func _ox_buttons() -> Array:
	var out: Array = []
	for row in m.site_card._oxen_box.get_children():
		if row.is_queued_for_deletion(): continue
		out += row.find_children("*", "Button", true, false)
	return out

## Los peones que llevan troncos a la choza a mano (no debería haber: son del buey).
func _hand_haul() -> void:
	for p in m.people.all():
		if p.ox < 0 and m.oxen.holding(p.id) < 0 and p.carry == "madera" and p.step < p.plan.size() and String(p.plan[p.step].get("que", "")).contains("choza"): hand_haul += 1

func _doing(p) -> String:
	return String(p.plan[p.step].get("que", "")) if p.step < p.plan.size() else "sin plan"
func _gate(sp) -> Vector3:
	return load("res://src/work/oxen.gd").gate_points(sp)[0]
func _in_pen(sp, p: Vector3) -> bool:
	return load("res://src/work/oxen.gd").inside_pen(sp, p)
func _lead_speed() -> float:
	return load("res://src/work/oxen_run.gd").LEAD_SPEED

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
