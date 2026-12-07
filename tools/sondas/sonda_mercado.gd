extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El mercado, parte a, en el juego (paso 10·4; docs/referencias/fase10/logistica_3_mercado.jpg): el
## puesto se levanta (los postes, el armazón, el toldo con la escalera: panel 2); terminado está vacío;
## su mercader, con el delantal, va a las pilas y vuelve con el canasto, el atado a la espalda y el
## balde (panel 3) y lo va llenando: a medias, lleno (panel 1); con todo lleno atiende detrás del
## mostrador (panel 3). Mira lo que se DIBUJA (los niveles del modelo, lo que lleva en la mano, el
## delantal, la escalera de la obra) y que no se pierda ni se cree comida.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_mercado.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/mercado/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var stall := -1
var merchant = null
var seen := {}            ## lo que se vio llevar al mercader: "comida", "leña", "agua" → cuántos
var drawn := {}           ## lo que se vio DIBUJADO en su mano o su espalda, por cosa
var shots := {}
var food0 := -1           ## toda la comida al empezar a llenarlo (la cuenta)
var made0 := 0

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
func _market():
	return load("res://src/work/market.gd")
func _levels() -> Dictionary:
	var e: Dictionary = m.sites_view._nodes.get(stall, {})
	return e.get("niveles", {})
func _shown(k: String) -> int:
	var n := 0
	for node in _levels().get(k, []):
		if node and node.visible: n += 1
	return n
## Lo que se ve de cada cosa es lo que guarda (Market.level), cada una con sus tres partes en el modelo.
func _levels_match() -> String:
	var s = m.sites.get_site(stall)
	var have: Dictionary = _market().have(s)
	var caps: Dictionary = _market().caps(s)
	var bad := ""
	for k in ["comida", "lena", "agua"]:
		var key: String = "leña" if k == "lena" else k
		var want: int = _market().level(int(have[key]), int(caps[key]))
		if (_levels().get(k, []) as Array).size() != 3 or _shown(k) != want: bad += "%s: se ven %d, guarda %d de %d (nivel %d); " % [k, _shown(k), int(have[key]), int(caps[key]), want]
	return bad
## La escalera y las tablas de la obra (salmar_obras.py "Andamio"): a la vista solo mientras se levanta.
func _scaffold_shown() -> int:
	var e: Dictionary = m.sites_view._nodes.get(stall, {})
	var n := 0
	for node in e.get("andamio", []):
		if node.is_visible_in_tree(): n += 1
	return n
## Toda la comida: en las pilas, en las despensas y el puesto, en las manos, comida y podrida.
func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.sites.stored_food() + m.stocks.eaten_total() + m.stocks.spoiled_total() + hands
## El delantal se DIBUJA: sus dos partes (cadera y pecho), a la vista (no solo la marca).
func _apron_shown(body: Dictionary) -> bool:
	var parts: Array = body.get("delantal", [])
	return parts.size() == 2 and parts.all(func(mi): return mi.is_visible_in_tree())
## ¿No hay nadie a menos de `r` m de `p`? (para que la foto no salga tapada)
func _alone(p, r: float) -> bool:
	for q in m.people.all():
		if q.id != p.id and not q.hidden() and _flat(q.position, p.position) < r: return false
	return true
## El cuerpo del mercader en la capa de cerca (lo que se dibuja), o {}.
func _body() -> Dictionary:
	return m.people_view._near.get(merchant.id, {})

func _spot(tipo: String, from: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 2):
		for k in 24:
			var q: Vector3 = from + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "sites_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"   # todos en la capa de cerca: se mira lo que llevan
			# La obra, a medio levantar (panel 2): con 30 %, 60 % y 90 % del trabajo
			var q := _spot("puesto", t.spawn, 12, 50)
			_check("hay lugar para el puesto", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "puesto"
			stall = m.build_tool.place_at(q)
			var s = m.sites.get_site(stall)
			s.llego = m.sites.BUILDINGS["puesto"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["puesto"].trabajo) * 0.3
			m.sites.changed.emit(stall)
			m.camera_rig.yaw = float(s.yaw) + 0.55
			_focus_on(s.pos, 7.5)
			_next()
		1, 2, 3:
			if _wait(1500): return false
			_shot("mercado_0%d_obra.png" % fase)
			if fase == 3: _check("la escalera de la obra, mientras se levanta el toldo (panel 2, paso 3)", _scaffold_shown() > 0)
			var s = m.sites.get_site(stall)
			s.trabajo = float(m.sites.BUILDINGS["puesto"].trabajo) * [0.6, 0.9, 1.0][fase - 1]
			if fase == 3:
				s.estado = "lista"
			m.sites.changed.emit(stall)
			_next()
		4:
			if _wait(1500): return false
			var s = m.sites.get_site(stall)
			_check("terminado, vacío", _market().have(s) == {"comida": 0, "leña": 0, "agua": 0} and _shown("comida") == 0 and _shown("lena") == 0 and _shown("agua") == 0, str(_market().have(s)))
			_check("terminado, sin la escalera", _scaffold_shown() == 0, "%d partes a la vista" % _scaffold_shown())
			_shot("mercado_04_vacio.png")
			# Al empezar no hay leña partida: una leñera terminada (con su pila) y la leña que habría juntado
			var lq := _spot("lenera", t.spawn, 14, 60)
			if lq == Vector3.INF:
				_check("hay lugar para la leñera", false)
				quit()
				return false
			m.build_tool.tipo = "lenera"
			var ln: int = m.build_tool.place_at(lq)
			var ls = m.sites.get_site(ln)
			ls.llego = m.sites.BUILDINGS["lenera"].pide.duplicate()
			ls.trabajo = float(m.sites.BUILDINGS["lenera"].trabajo)
			ls.estado = "lista"
			m.sites.set_cupo(ln, 0)   # sin hacheros: que no se lleve la gente
			m.sites.changed.emit(ln)
			_check("hay leña en las pilas", m.stocks.deposit("leña", 16))
			m.stocks.harvested("leña", 16)
			m.sites.set_cupo(stall, 1)
			m.people_sim.jobs_dirty = true
			food0 = _food()
			made0 = int(m.stocks.produced_food())
			clock.set_speed(3.0)
			_next()
		5:
			# Su mercader va y viene: lo que lleva (el canasto, el atado, el balde), lo que se dibuja y la foto
			var s = m.sites.get_site(stall)
			if merchant == null:
				for p in m.people.all():
					if p.job == stall: merchant = p
				if merchant == null:
					if _wait(20000): return false
					_check("tiene su mercader", false)
					quit()
					return false
				_check("tiene su mercader", true, merchant.name)
			var for_stall: bool = merchant.step < merchant.plan.size() and String(merchant.plan[merchant.step].get("que", "")).ends_with("al puesto")   # lo que lleva AL PUESTO (no lo que come ni la leña de su casa: el revisor)
			var body := _body()
			if merchant.carry != "" and merchant.walking and for_stall:
				if not shots.has("delantal") and not body.is_empty():
					shots["delantal"] = true
					_check("el mercader lleva el delantal", _apron_shown(body), String(body.get("key", "")))
				var k: String = "leña" if merchant.carry == "leña" else ("agua" if merchant.carry == "agua" else "comida")
				if not seen.has(k): seen[k] = merchant.carry_n
				if not body.is_empty(): drawn[k] = String(body.get("carry", ""))
				var d := _flat(merchant.position, s.pos)
				# Con la cámara a su derecha (el canasto y el balde van en la mano derecha), apenas de adelante:
				# ni el puesto (adelante) ni el gentío de las pilas (atrás) quedan entre los dos. La foto de
				# antes salía con la cámara metida en el toldo. El atado, desde atrás a la derecha.
				if not seen_d.has(k): seen_d[k] = []
				(seen_d[k] as Array).append(snappedf(d, 0.1))
				if d > 2.0 and d < 7.0 and _alone(merchant, 2.5) and not shots.has(k):   # llegando al puesto, sin nadie al lado (si no, salía tapado por el gentío de las pilas)
					shots[k] = true
					clock.set_speed(1.0)
					var away := Vector3(merchant.position.x - s.pos.x, 0.0, merchant.position.z - s.pos.z).normalized()
					var h: Vector3 = m.people_sim.heading(merchant.id)
					if h.length() < 0.1: h = -away
					var right := Vector3(-h.z, 0.0, h.x).normalized()   # el derecho del modelo es −x: con el rumbo h, (−h.z, 0, h.x)
					var dir := (away * 0.6 + right) if k == "leña" else (right - away * 0.25)
					m.camera_rig.yaw = atan2(dir.x, dir.z)
					_focus_on(merchant.position, 6.5)
					_next_shot = {"k": k, "at": Reloj.ms() + 400}
			if not _next_shot.is_empty() and Reloj.ms() >= int(_next_shot.at):
				_focus_on(merchant.position, 6.5)
				_shot("mercado_05_lleva_%s.png" % {"comida": "canasto", "leña": "lena", "agua": "balde"}[_next_shot.k])
				_next_shot = {}
				clock.set_speed(3.0)
			var h2 = _market().have(s)
			if int(h2.comida) >= 12 and int(h2["leña"]) >= 4 and int(h2.agua) >= 4 and _next_shot.is_empty():
				_check("lo llena desde las pilas", true, str(h2))
				_check("con el canasto, el atado y el balde", seen.has("comida") and seen.has("leña") and seen.has("agua"), str(seen))
				_check("el canasto de seis", int(seen.get("comida", 0)) == 6, str(seen.get("comida", 0)))
				_check("se dibuja el canasto en la mano (no el saco al hombro)", String(drawn.get("comida", "")).begins_with("canasto:"), String(drawn.get("comida", "")))
				_check("se dibuja el atado a la espalda", String(drawn.get("leña", "")).contains("atado_espalda"), String(drawn.get("leña", "")))
				_check("se dibuja el balde", String(drawn.get("agua", "")).contains("balde"), String(drawn.get("agua", "")))
				_check("las tres fotos de lo que lleva", shots.has("comida") and shots.has("leña") and shots.has("agua"), str(seen_d.keys().map(func(x): return "%s: %s…%s m" % [x, (seen_d[x] as Array).min(), (seen_d[x] as Array).max()])))
				var made := int(m.stocks.produced_food()) - made0
				_check("no se pierde ni se crea comida (el puesto cuenta)", _food() == food0 + made, "%d contra %d + %d" % [_food(), food0, made])
				clock.set_speed(1.0)
				m.camera_rig.yaw = float(s.yaw) + 0.55
				_focus_on(s.pos, 7.5)
				_next()
				return false
			if _wait(300000): return false
			_check("lo llena desde las pilas", false, str(h2) + " · visto " + str(seen))
			quit()
		6:
			if _wait(1500): return false
			var bad := _levels_match()
			var s = m.sites.get_site(stall)
			_check("a medias: cada cosa se ve como lo que guarda", bad == "" and _shown("comida") >= 2, bad + str(_market().have(s)))
			_shot("mercado_06_a_medias.png")
			# Lleno del todo (lo que falta, de golpe): todo a la vista y el mercader atiende
			m.sites.store_food(stall, "queso", 24)
			m.sites.store_firewood(stall, 12)
			m.sites.store_water(stall, 12)
			m.people_sim.interrupt(merchant)
			_next()
		7:
			if _wait(800): return false
			if not shots.has("lleno_visto"):
				shots["lleno_visto"] = true
				var bad := _levels_match()
				_check("lleno, todo a la vista", bad == "" and _shown("comida") == 3 and _shown("lena") == 3 and _shown("agua") == 3, bad)
			var s = m.sites.get_site(stall)
			var at_counter: bool = _flat(merchant.position, _market().counter_spot(s)) < 0.8
			var waiting: bool = merchant.step < merchant.plan.size() and String(merchant.plan[merchant.step].get("que", "")).begins_with("atiende el puesto")
			if not (at_counter and waiting):
				if _wait(90000): return false   # antes puede ir a comer o a tomar agua: está bien
				_check("con el puesto lleno, atiende detrás del mostrador", false, "%.1f m · %s" % [_flat(merchant.position, _market().counter_spot(s)), String(merchant.plan[merchant.step].get("que", "")) if merchant.step < merchant.plan.size() else ""])
				quit()
				return false
			_check("con el puesto lleno, atiende detrás del mostrador", true)
			m.camera_rig.yaw = float(s.yaw) + 0.35
			_focus_on(s.pos, 6.5)
			_next()
		8:
			if _wait(1500): return false
			_shot("mercado_07_lleno.png")
			m.camera_rig.yaw = float(m.sites.get_site(stall).yaw) - 0.25
			_focus_on(m.sites.get_site(stall).pos, 4.2)
			_next()
		9:
			if _wait(1200): return false
			_shot("mercado_08_atiende.png")   # de cerca: el mercader detrás del mostrador (panel 3)
			# El delantal del varón (el de la aldeana viene en su modelo): un peón toma el puesto
			if merchant.sex == "m":
				man = merchant
			else:
				for p in m.people.all():
					if p.sex == "m" and p.job < 0 and p.stage(float(clock.day)) == "adulto" and not p.hidden(): man = p
			if man == null:
				_check("hay un varón para probar el delantal", false)
				print("SONDA_MERCADO ", "OK" if fails == 0 else "%d FALLAS" % fails)
				quit()
				return false
			merchant.job = -1
			m.people_sim.interrupt(merchant)
			man.job = stall
			m.people_sim.interrupt(man)
			_next()
		10:
			man.job = stall   # que el reparto de puestos no lo cambie mientras se mira
			var body: Dictionary = m.people_view._near.get(man.id, {})
			var s = m.sites.get_site(stall)
			var there: bool = _flat(man.position, _market().counter_spot(s)) < 0.8 and not man.walking
			if not there:
				if _wait(90000): return false
			_check("el mercader varón lleva el delantal", _apron_shown(body) and String(body.get("key", "")).begins_with("m_"), String(body.get("key", "")))
			m.camera_rig.yaw = float(s.yaw) + 0.3
			_focus_on(s.pos, 4.2)
			_next()
		11:
			if _wait(1200): return false
			_shot("mercado_09_delantal.png")
			print("SONDA_MERCADO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

var _next_shot := {}
var seen_d := {}          ## a qué distancia del puesto se lo vio llevar cada cosa (si falta una foto, se sabe por qué)
var man = null            ## el varón que prueba el delantal

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
