extends SceneTree
## El mercado, parte a, en el juego (paso 10·4; docs/referencias/fase10/logistica_3_mercado.jpg): el
## puesto se levanta (los postes, el armazón, el toldo: panel 2); terminado está vacío; su mercader va
## a las pilas y vuelve con el canasto y con la leña a la espalda (panel 3) y lo va llenando: a medias,
## lleno (panel 1); con todo lleno atiende detrás del mostrador (panel 3).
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
var seen := {}            ## lo que se vio llevar al mercader: "comida", "leña", "agua"
var shots := {}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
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

func _spot(tipo: String, from: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 2):
		for k in 24:
			var q: Vector3 = from + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 480000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "sites_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 8.0
			m.weather.force_now("despejado")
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
			clock.set_speed(3.0)
			_next()
		5:
			# Su mercader va y viene: lo que lleva en la mano (el canasto, el atado, el balde)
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
			_focus_on(merchant.position, 9.0)
			var for_stall: bool = merchant.step < merchant.plan.size() and String(merchant.plan[merchant.step].get("que", "")).ends_with("al puesto")   # lo que lleva AL PUESTO (no lo que come ni la leña de su casa: el revisor)
			if merchant.carry != "" and merchant.walking and for_stall:
				var k: String = "leña" if merchant.carry == "leña" else ("agua" if merchant.carry == "agua" else "comida")
				if not seen.has(k): seen[k] = merchant.carry_n
				if k in ["comida", "leña"] and _flat(merchant.position, s.pos) < 7.0 and not shots.has(k):
					shots[k] = true
					clock.set_speed(1.0)
					var h: Vector3 = m.people_sim.heading(merchant.id)
					if h.length() > 0.1: m.camera_rig.yaw = atan2(h.x, h.z) + 1.9
					_focus_on(merchant.position, 7.0)
					_shot("mercado_05_lleva_%s.png" % ("canasto" if k == "comida" else "lena"))
					clock.set_speed(3.0)
			var h2 = _market().have(s)
			if int(h2.comida) >= 12 and int(h2["leña"]) >= 4 and int(h2.agua) >= 4:
				_check("lo llena desde las pilas", true, str(h2))
				_check("con el canasto, el atado y el balde", seen.has("comida") and seen.has("leña") and seen.has("agua"), str(seen))
				_check("el canasto de seis", int(seen.get("comida", 0)) == 6, str(seen.get("comida", 0)))
				clock.set_speed(1.0)
				m.camera_rig.yaw = float(s.yaw) + 0.55
				_focus_on(s.pos, 7.5)
				_next()
				return false
			if _wait(240000): return false
			_check("lo llena desde las pilas", false, str(h2))
			quit()
		6:
			if _wait(1500): return false
			_check("a medias se ve", _shown("comida") >= 1 and _shown("lena") >= 1 and _shown("agua") >= 1, "comida %d, leña %d, agua %d" % [_shown("comida"), _shown("lena"), _shown("agua")])
			_shot("mercado_06_a_medias.png")
			# Lleno del todo (lo que falta, de golpe): todo a la vista y el mercader atiende
			var s = m.sites.get_site(stall)
			m.sites.store_food(stall, "queso", 24)
			m.sites.store_firewood(stall, 12)
			m.sites.store_water(stall, 12)
			m.people_sim.interrupt(merchant)
			_next()
		7:
			if _wait(800): return false
			if not shots.has("lleno_visto"):
				shots["lleno_visto"] = true
				_check("lleno, todo a la vista", _shown("comida") == 3 and _shown("lena") == 3 and _shown("agua") == 3)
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
			print("SONDA_MERCADO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
