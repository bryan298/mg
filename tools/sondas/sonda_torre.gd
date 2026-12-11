extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las mantas al raso y la torre de vigía (8-dic, pedido del usuario; docs/AYUNTAMIENTO.md).
## 1) Sin carpas: cada uno de los del naufragio tiende su manta en un lugar propio (ninguno encima de otro), se lo ve
##    acostado en el campamento y descansa como dormido. Con foto de arriba.
## 2) La torre: con candado sin ayuntamiento; con la casa comunal, una. Un vigía armado sube (se lo dibuja arriba, en
##    el puesto del modelo), un lobo entra en su alcance y le tira; arriba no lo alcanzan. Con fotos.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh torre
var OUT: String = _fotos() + "/salmar_sondas/reinicio/torre/"
var fase := 0
var t0 := 0
var m = null
var t = null
var fails := 0
var guard = null
var tower_id := -1
var wolf := -1
var saw_up := false
var reach_ok := true
var hall_id := -1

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _spot(tipo: String, from: int, to: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _place_done(tipo: String, at: Vector3) -> int:
	m.build_tool.tipo = tipo
	var id := int(m.build_tool.place_at(at))
	if id < 0: return id
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or m.people_sim == null or not m.people_sim.running: return false
			if _wait(800): return false
			t = root.get_node("/root/Game").terrain
			var sim = m.people_sim
			_check("el campamento trae lugares de manta", sim.mantas.size() >= 3 * 12, str(sim.mantas.size()))
			var spots := {}
			for p in m.people.all():   # todos a su manta, acostados (como a la noche)
				var at: Vector3 = sim.tent_of(p)
				spots[Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0))] = true
				p.position = at
				var nap = load("res://src/people/plan.gd").sleep("duerme al raso, sobre su manta")
				nap["raso"] = true
				p.plan = [nap]
				p.step = 0
				p.step_t = 0.0
				p.walking = false
				p.needs["descanso"] = 8.0   # cansados: no se levantan enseguida
			_check("cada uno en su lugar: ninguno encima de otro", spots.size() == m.people.count(), "%d lugares para %d" % [spots.size(), m.people.count()])
			_check("acostados se los ve (no están adentro de nada)", m.people.all().all(func(p): return not p.hidden()))
			_check("y descansan como dormidos", m.people.all().all(func(p): return p.resting()))
			_check("el campamento sabe dónde está su fuego", m.people_sim.camp.distance_to(t.spawn) < 1.0, str(m.people_sim.camp))
			_focus_on(t.spawn, 26.0)
			m.camera_rig.yaw = 0.6
			_next()
		1:
			if _wait(2500): return false
			var lying: int = m.people.all().filter(func(p): return String(p.current_step().get("k", "")) == "dormir").size()
			_check("siguen acostados para la foto", lying >= m.people.count() - 1, "%d de %d" % [lying, m.people.count()])
			var drawn: int = m.camp_view.get_children().filter(func(c): return String(c.name).begins_with("Manta_")).size()
			_check("una manta tendida por cada uno sin casa", drawn == m.people.count(), "%d mantas para %d" % [drawn, m.people.count()])
			_shot("torre_01_mantas.png")
			for p in m.people.all(): m.people_sim.interrupt(p)
			m.sites.unlock_all = false
			m.toolbar.show_category("comida")   # el menú con candados: la tarjeta dice el nivel que pide (panel 10)
			m.toolbar._refresh_locks()
			_next()
		2:
			if _wait(800): return false
			var hunter = m.toolbar._cards["cazador"]
			var badge = hunter.find_child("NivelPedido", true, false)
			_check("la tarjeta bloqueada dice el nivel que pide", hunter.disabled and badge.visible and badge.get_node("Numero").text == "1", "%s · %s" % [str(hunter.disabled), badge.get_node("Numero").text])
			_check("la recolectora no pide nivel", not m.toolbar._cards["recolectora"].find_child("NivelPedido", true, false).visible)
			_shot("torre_00_menu_candados.png")
			m.toolbar.close_menu()
			_check("la torre, con candado sin ayuntamiento", m.sites.build_locked("torre_vigia") != "", m.sites.build_locked("torre_vigia"))
			_check("la casa comunal pide chozas con gente", m.sites.build_locked("ayuntamiento").begins_with("Pide 2 casas con gente"), m.sites.build_locked("ayuntamiento"))
			for k in 2:   # primero las chozas (como Farthest Frontier), y la gente se muda
				var hq := _spot("choza", 18 + k * 6, 70)
				_place_done("choza", hq)
			m.people_sim.rehouse()
			_check("con dos chozas con gente, la casa comunal se puede poner", m.sites.build_locked("ayuntamiento") == "", m.sites.build_locked("ayuntamiento"))
			var hall := _spot("ayuntamiento", 24, 70)
			_check("hay lugar para el ayuntamiento", hall != Vector3.INF)
			m.build_tool.tipo = "ayuntamiento"
			hall_id = int(m.build_tool.place_at(hall))   # la obra a medio hacer: la armazón (panel 7)
			var hs = m.sites.get_site(hall_id)
			hs.llego = m.sites.pide_of(hs).duplicate()
			hs.trabajo = m.sites.work_of(hs) * 0.3
			m.sites.changed.emit(hall_id)
			_focus_on(hs.pos, 18.0)
			m.camera_rig.yaw = 0.5
			_next()
		3:
			if _wait(1200): return false
			var hs = m.sites.get_site(hall_id)
			var node = m.sites_view._nodes[hall_id]
			_check("la obra muestra la armazón", node.frame != null and node.frame.visible, str(m.sites.progress(hall_id)))
			_shot("torre_00b_obra_ayuntamiento.png")
			hs.trabajo = m.sites.work_of(hs)
			hs.estado = "lista"
			m.sites.changed.emit(hall_id)
			_check("con la casa comunal, una torre", m.sites.build_locked("torre_vigia") == "", m.sites.build_locked("torre_vigia"))
			var at := _spot("torre_vigia", 30, 70)
			tower_id = _place_done("torre_vigia", at)
			_check("la torre se pone", tower_id >= 0)
			_check("la segunda espera el nivel 2", m.sites.build_locked("torre_vigia") != "", m.sites.build_locked("torre_vigia"))
			m.sites.unlock_all = true
			var tw = m.sites.get_site(tower_id)
			tw.auto = false
			tw.cupo = 1
			var best = null
			for p in m.people.all():
				if p.age(float(root.get_node("/root/Clock").day)) < 16.0: continue
				if best == null or p.position.distance_to(tw.pos) < best.position.distance_to(tw.pos): best = p
			guard = best
			guard.job = tower_id
			guard.bow_shots = 120
			guard.arrows = 10
			guard.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
			m.people_sim.interrupt(guard)
			_focus_on(tw.pos, 30.0)
			m.camera_rig.yaw = 0.9
			_next()
		4:
			if String(guard.current_step().get("k", "")) == "vigilar" and not guard.walking:
				saw_up = true
				_check("el vigía subió a la torre", true, String(guard.current_step().get("que", "")))
				_next()
				return false
			if _wait(180000):   # con casa, primero llena su despensa (como todo oficio)
				return false
			_check("el vigía subió a la torre", false, "%s · %s" % [str(guard.current_step()), str(guard.why.slice(0, 4))])
			_next()
		5:
			if _wait(1200): return false
			_shot("torre_02_vigia_arriba.png")
			var tw = m.sites.get_site(tower_id)
			var den := -1
			for pl in m.wildlife.places:
				if String(pl.especie) == "lobo": den = int(pl.i)
			if den < 0:
				_check("hay una guarida de lobos en la isla", false)
				_next()
				_next()
				return false
			wolf = m.wildlife._spawn(m.wildlife.place(den))
			var a = m.wildlife.animals[wolf]
			a.pos = Vector3(tw.pos.x + 14.0, t.ground_height(tw.pos.x + 14.0, tw.pos.z + 6.0), tw.pos.z + 6.0)
			m.wildlife.born.emit(wolf)
			_next()
		6:
			if guard.out_of_reach() == false and String(guard.current_step().get("k", "")) == "vigilar" and not guard.walking: reach_ok = false
			if int(m.people_sim.stats.get("flechas_torre", 0)) > 0 and _wait(400) == false:
				_shot("torre_03_tira.png")
				m.people_view.force_tier = "cerca"
				_focus_on(m.sites.get_site(tower_id).pos, 19.0)   # la cámara sigue el suelo: de cerca, la torre entera
				_next()
				return false
			if _wait(30000): return false
			_next()
		7:   # de cerca, arriba: con el arco y el carcaj (la revisión de Gemini, 8-dic)
			if _wait(1500): return false
			_shot("torre_03b_vigia_cerca.png")
			var body: Dictionary = m.people_view._near.get(guard.id, {})
			var up: bool = String(guard.current_step().get("k", "")) == "vigilar" and not guard.walking
			_check("el vigía, arriba y de cerca", up, str(guard.current_step().get("que", "")))
			_check("arriba lleva el arco y el carcaj", body.has("arco") and body.arco.visible and body.carcaj.visible, "cuerpo cerca: %s" % str(not body.is_empty()))
			m.people_view.force_tier = ""
			m.site_card.select(tower_id)   # la ficha de la torre
			_focus_on(m.sites.get_site(tower_id).pos, 18.0)
			_next()
		8:
			if _wait(1200): return false
			var card = m.site_card
			_check("la ficha de la torre con su medallón", card._portrait.texture != null)
			_check("la ficha dice qué hace el vigía", card._zone_text.text.begins_with("El vigía:") or card._zone_text.text.begins_with("Un vigía"), card._zone_text.text)
			_check("la torre no tiene pila", not card._pile_text.visible)
			_shot("torre_03c_ficha_torre.png")
			m.site_card.close()
			_next()
		9:
			_check("le tiró al lobo desde la torre", int(m.people_sim.stats.get("flechas_torre", 0)) > 0, "flechas %d · vigía %s" % [int(m.people_sim.stats.get("flechas_torre", 0)), str(guard.current_step())])
			_check("arriba no lo alcanzan", reach_ok)
			var hurt: bool = not m.wildlife.animals.has(wolf) or float(m.wildlife.animals[wolf].get("vida", 50.0)) < 50.0
			_check("al lobo le pegó (o lo mató)", hurt)
			m.site_card.select(hall_id)   # la ficha del ayuntamiento (panel 9)
			var hs = m.sites.get_site(hall_id)
			_focus_on(hs.pos, 22.0)
			_next()
		10:
			if _wait(1200): return false
			var card = m.site_card
			_check("la ficha dice el nivel por su nombre", card._name.text == "CASA COMUNAL", card._name.text)
			_check("las estrellas, las torres y lo que pide el que sigue", card._town_extra.visible and card._town_stars.level == 1 and card._town_towers.text == "Torres de vigía: 1 de 1" and card._grow_title.text == "PARA SER SALÓN DEL PUEBLO", "%s · %s" % [card._town_towers.text, card._grow_title.text])
			_check("lo que falta, con su ✗ (recién empieza la aldea)", "✗" in card._grow_lines.text and card._grow_btn.disabled, card._grow_lines.text.replace("\n", " | "))
			var next_unlocks: int = (load("res://src/work/town_hall.gd").LEVELS[2].desbloquea as Array).size()   # de los datos: el 10-dic se sumaron el secadero y la nasa
			_check("los retratos de lo que desbloquea", card._town_unlocks.get_child_count() == next_unlocks, "%d de %d" % [card._town_unlocks.get_child_count(), next_unlocks])
			_shot("torre_04_ficha_ayuntamiento.png")
			m.site_card.close()
			var hs = m.sites.get_site(hall_id)
			_focus_on(hs.pos, 20.0)
			m.camera_rig.yaw = 0.5
			_next()
		11:   # cada nivel en el juego (el modelo cambia al subir, como la casa)
			if _wait(900): return false
			var hs = m.sites.get_site(hall_id)
			var lvl := int(hs.get("nivel", 1))
			var node = m.sites_view._nodes[hall_id]
			_check("el ayuntamiento %d se ve con su modelo" % lvl, String(node.get("modelo", "")) == "ayuntamiento_%d" % lvl and node.building != null, String(node.get("modelo", "")))
			_shot("torre_%02d_ayuntamiento_%d.png" % [4 + lvl, lvl])
			if lvl >= 5:
				print("SONDA_TORRE fallas=%d" % fails)
				quit()
				return false
			hs["nivel"] = lvl + 1
			m.sites.changed.emit(hall_id)
			t0 = Reloj.ms()
	return false
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
