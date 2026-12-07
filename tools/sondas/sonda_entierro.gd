extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El entierro en el juego (paso 11.5·4c; docs/referencias/fase11/vida_7_cementerio.jpg, paneles 4 a 6;
## decidido con el usuario el 4-dic: como Farthest Frontier, un peón libre carga al muerto). Muere
## alguien: un peón va, se lo carga al hombro (en el suelo ya no se ve), lo lleva al cementerio, lo deja
## atravesado a los pies, cava con la pala (la fosa abierta) y lo entierra (la tumba fresca, el aviso).
## Un forastero va a la fosa común. Interrumpido con el cuerpo al hombro, lo deja donde está.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_entierro.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/entierro/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var cem := -1
var pit := -1
var dead := -1
var stranger := -1
var carrier = null
var notices: Array = []
var second := -1
var shot_back := false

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _cem():
	return load("res://src/work/cemetery.gd")
func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
## Quién lleva (o va a buscar) a `who`: la persona, o null.
func _carrier_of(who: int):
	var id: int = m.people_sim.burials.carrier_of(who)
	return m.people.get_person(id) if id >= 0 else null
func _step_k(p) -> String:
	return String(p.current_step().get("k", "")) if p and not p.walking else ""
func _grave_looks(id: int) -> Array:
	var r = m.cemetery_view.root_of(id)
	var looks: Array = []
	if r == null: return looks
	for c in r.get_children():
		if String(c.scene_file_path).get_file().get_basename() != "tumba": continue
		for part in ["Fosa", "Fresca", "Asentada"]:
			var n = c.find_child(part, true, false)
			if n and n.visible: looks.append(part)
	looks.sort()
	return looks
func _trace_spot(cols: int, rows: int, r0: int, r1: int) -> Dictionary:
	var sz: Vector2 = _cem().size_of(cols, rows)
	for ring in range(r0, r1, 3):
		for k in 20:
			var a: Vector3 = t.spawn + Vector3(cos(k * TAU / 20.0 + 0.3), 0, sin(k * TAU / 20.0 + 0.3)) * float(ring)
			var tr: Dictionary = m.build_tool.trace_from(a, a + Vector3(sz.x, 0, sz.y), m.build_tool.yaw)
			if m.build_tool.check_trace(tr) == "": return tr
	return {}

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "cemetery_view" in m or m.cemetery_view == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 8.5
			m.weather.force_now("despejado")
			root.get_node("/root/Events").notify.connect(func(text, _k): notices.append(String(text)))
			m.build_tool.set_active(true, "cementerio")
			m.build_tool.yaw = 0.3   # girado: lo que el revisor del 4b pidió ejercitar
			var tr := _trace_spot(3, 1, 14, 70)
			_check("hay lugar para el cementerio", not tr.is_empty())
			if tr.is_empty():
				quit(1)
				return false
			m.build_tool.trace = tr
			cem = m.build_tool.place_trace()
			m.build_tool.set_active(false)
			_finish(cem)
			m.build_tool.set_active(true, "fosa")
			for ring in range(16, 70, 3):
				for k in 16:
					var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 16.0 + 1.1), 0, sin(k * TAU / 16.0 + 1.1)) * float(ring)
					if pit < 0 and m.build_tool.check(q) == "": pit = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			_check("hay lugar para la fosa común", pit >= 0)
			_finish(pit)
			# Muere un adulto del campamento
			var who = null
			for p in m.people.all():
				if p.age(float(clock.day)) >= 18.0:
					who = p
					break
			dead = who.id
			m.people_sim.die(who, "una fiebre")
			_check("el cuerpo queda en el suelo", m.bodies_view.body_of(dead) != null)
			clock.set_speed(3.0)
			_next()
		1:   # un peón va a buscarlo
			carrier = _carrier_of(dead)
			if carrier == null:
				if _wait(60000): return false
				_check("un peón va a buscar el cuerpo", false)
				quit(1)
				return false
			_check("un peón va a buscar el cuerpo", true, carrier.name)
			_next()
		2:   # se lo carga al hombro
			if carrier == null or m.people.get_person(carrier.id) == null:
				_check("el que lo llevaba sigue", false)
				quit(1)
				return false
			_focus_on(carrier.position, 6.0)
			if carrier.carry != "cuerpo":
				if _wait(90000): return false
				_check("se lo carga al hombro", false, _step_k(carrier))
				quit(1)
				return false
			_check("se lo carga al hombro", true)
			_check("al hombro, en el suelo ya no se ve", m.bodies_view.body_of(dead) == null)
			_next()
		3:
			_focus_on(carrier.position, 5.0)
			if _wait(2500): return false
			var face: Vector3 = m.people_sim.heading(carrier.id)
			if face.length() > 0.01: m.camera_rig.yaw = atan2(face.x, face.z) + 1.4   # de costado: se ve el cuerpo a lo largo
			_focus_on(carrier.position, 4.0)
			_shot("entierro_01_al_hombro.png")
			if face.length() > 0.01: m.camera_rig.yaw = atan2(face.x, face.z) + PI   # de atrás: que no atraviese la cabeza
			_focus_on(carrier.position, 3.5)
			_next()
		4:   # al cementerio: lo deja a los pies y cava
			if not shot_back:
				if _wait(300): return false
				_shot("entierro_01b_de_atras.png")
				shot_back = true
			if carrier.walking or _step_k(carrier) != "enterrar" or carrier.step_t < 6.0:
				_focus_on(carrier.position, 7.0)
				if _wait(120000): return false
				_check("llega al cementerio y cava", false, _step_k(carrier))
				quit(1)
				return false
			var s = m.sites.get_site(cem)
			m.camera_rig.yaw = float(s.yaw) + 0.9
			_focus_on(carrier.position, 5.0)
			_check("cava la fosa: abierta mientras tanto", _grave_looks(cem) == ["Fosa"], str(_grave_looks(cem)))
			_check("el cuerpo espera a los pies de la tumba", m.bodies_view.body_of(dead) != null and carrier.carry == "")
			_next()
		5:
			if _wait(800): return false
			_shot("entierro_02_cava.png")
			_next()
		6:   # enterrado
			var rec: Dictionary = m.deaths.get_dead(dead)
			if int(rec.get("tumba", -1)) < 0:
				if _wait(60000): return false
				_check("lo entierra", false)
				quit(1)
				return false
			_check("lo entierra en el primer lugar", int(rec.tumba) == 0 and int(rec.get("obra", -1)) == cem)
			_check("la tumba fresca", _grave_looks(cem) == ["Fresca"], str(_grave_looks(cem)))
			_check("el cuerpo ya no se ve", m.bodies_view.body_of(dead) == null)
			_check("el aviso", notices.any(func(n): return n.begins_with("Enterraron a ") and n.contains(String(rec.nombre))), str(notices.slice(-3)))
			var panel: String = m.site_card.burial_text(m.sites.get_site(cem), m.deaths)
			_check("el panel del cementerio, con su lápida", panel.begins_with("1 de 3 tumbas ocupadas.") and panel.contains("· %s · " % String(rec.nombre)), panel.replace("\n", " / "))
			var gp: Vector3 = _cem().plot_world(m.sites.get_site(cem), 0)   # el mouse sobre la tumba: el cartel con la lápida
			var ev := InputEventMouseMotion.new()
			ev.position = root.get_viewport().get_camera_3d().unproject_position(Vector3(gp.x, t.ground_height(gp.x, gp.z), gp.z))
			Input.parse_input_event(ev)
			_next()
		7:
			if _wait(1200): return false
			var epitaph: String = m.deaths.epitaph(m.deaths.get_dead(dead))
			_check("con el mouse encima, el cartel de la tumba", m.grave_tip.is_showing() and m.grave_tip._label.text == epitaph, m.grave_tip._label.text)
			_shot("entierro_03_enterrado.png")
			# Un forastero (los saqueadores todavía no llegan: se lo anota a mano): va a la fosa común
			var stranger_p = load("res://src/people/person.gd").new()
			stranger_p.id = 900001
			stranger_p.name = "Forastero"
			stranger_p.born = float(clock.day) - 30.0 * 28.0
			var at: Vector3 = m.sites.get_site(pit).pos + Vector3(6, 0, 6)
			var rec: Dictionary = m.deaths.add(stranger_p, "una herida", float(clock.day), at, 0.0)
			rec["enemigo"] = true
			m.deaths.changed.emit()
			stranger = stranger_p.id
			notices.clear()
			_next()
		8:
			var rec: Dictionary = m.deaths.get_dead(stranger)
			var c = _carrier_of(stranger)
			if c: _focus_on(c.position, 7.0)
			if int(rec.get("tumba", -1)) == -1:
				if _wait(120000): return false
				_check("el forastero va a la fosa común", false)
				quit(1)
				return false
			_check("el forastero va a la fosa común", int(rec.tumba) == m.deaths.PIT and int(m.sites.get_site(pit).get("cuerpos", 0)) == 1, "tumba %d" % int(rec.tumba))
			_check("al cementerio no", m.sites.get_site(cem).tumbas.size() == 1)
			_check("sin aviso de entierro (no es de la aldea)", not notices.any(func(n): return n.begins_with("Enterraron")))
			var f = m.sites.get_site(pit)
			m.camera_rig.yaw = float(f.yaw) + 0.5
			_focus_on(f.pos, 7.0)
			_next()
		9:
			if _wait(1500): return false
			_shot("entierro_04_fosa_comun.png")
			# Interrumpido con el cuerpo al hombro: lo deja donde está
			for p in m.people.all():
				if p.age(float(clock.day)) >= 18.0 and m.people_sim.burials.dead_of(p.id) < 0:
					second = p.id
					m.people_sim.die(p, "vejez")
					break
			_next()
		10:
			var c = _carrier_of(second)
			if c == null or c.carry != "cuerpo":
				if c: _focus_on(c.position, 7.0)
				if _wait(120000): return false
				_check("el segundo, al hombro", false)
				quit(1)
				return false
			m.people_sim.interrupt(c)
			var rec: Dictionary = m.deaths.get_dead(second)
			_check("interrumpido: lo deja en el suelo, donde está", m.bodies_view.body_of(second) != null and Vector2(rec.pos.x - c.position.x, rec.pos.z - c.position.z).length() < 4.0)
			_check("y nadie lo lleva", m.people_sim.burials.carrier_of(second) == -1 and c.carry == "")
			_check("ni una fosa empezada", m.sites.get_site(cem).tumbas.size() == 1)
			_next()
		11:   # otro lo vuelve a buscar y cava: se carga la partida a mitad (quién lleva a quién no se guarda)
			var c = _carrier_of(second)
			if c: _focus_on(c.position, 7.0)
			if c == null or _step_k(c) != "enterrar" or c.step_t < 4.0:
				if _wait(150000): return false
				_check("el segundo vuelve a ser llevado y le cavan la tumba", false)
				quit(1)
				return false
			carrier = c
			m.people_sim.burials.clear()   # como al cargar: Burials vacío, el plan y la fosa abierta sí se guardan
			m.people_sim.restore_burials()
			_check("cargada a mitad de la fosa: el que cavaba sigue", m.people_sim.burials.carrier_of(second) == c.id and _step_k(c) == "enterrar")
			_check("y nadie más lo va a buscar", m.people.all().filter(func(q): return q.id != c.id and q.plan.any(func(x): return int(x.get("muerto", -1)) == second)).is_empty())
			m.people_sim.interrupt(c)
			_check("interrumpido cavando: la fosa empezada se tapa", m.sites.get_site(cem).tumbas.size() == 1, str(m.sites.get_site(cem).tumbas))
			_check("y el cuerpo queda a los pies, en el suelo", m.bodies_view.body_of(second) != null and int(m.deaths.get_dead(second).tumba) == -1)
			# Se guarda
			var back = load("res://src/people/deaths.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(m.deaths.save_state())))
			_check("se guarda", int(back.get_dead(dead).tumba) == 0 and int(back.get_dead(stranger).tumba) == m.deaths.PIT and bool(back.get_dead(stranger).enemigo))
			clock.set_speed(1.0)
			print("SONDA_ENTIERRO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
