extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La enfermedad en el juego (paso 12f; docs/ALDEANOS.md 5.21; docs/referencias/fase12/salud_4_curandero.jpg,
## paneles SICK y TREATING, e interfaz_5, ALERTS). La choza de la curandera y su curandera. Una aldeana se
## enferma de disentería (el aviso nombra la causa y lo que la evita): camina más lenta con la cara verdosa
## (foto), va a la mesa de la curandera, que la atiende con una hierba (foto) y se le pasa antes; después
## hace cama (en su casa, adentro; sin casa, en su manta, a la vista: 8-dic). Otro se resfría: la carta dice qué tiene, por qué y cuánto le falta.
## Se guarda enfermo. Al cumplirse, se le pasa (el aviso lo dice).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_enfermedad.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/enfermedad/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var healer = null
var ana = null
var beto = null
var until0 := 0.0
var said: Array = []
var seen := {}
var shot_k := 0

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
func _now() -> float: return float(clock.day) + clock.hour / 24.0
func _view(p: Vector3, zoom: float, turn := 0.4) -> void:
	var s = m.sites.get_site(hut)
	m.camera_rig.yaw = float(s.yaw) + turn
	m.camera_rig.focus(Vector3(p.x, t.ground_height(p.x, p.z), p.z), zoom)
func _put(p, at: Vector3, plan: Array) -> void:
	m.people_sim.interrupt(p)
	p.position = Vector3(at.x, t.ground_height(at.x, at.z), at.z)
	p.plan = plan
	p.step = 0
func _card(p) -> String:
	return load("res://src/ui/villager_card.gd").health_words(p, _now())
func _heard(part: String) -> bool:
	return said.any(func(x): return part in x)

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if ana != null: seen[String(ana.current_step().get("k", ""))] = true
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			root.get_node("/root/Events").notify.connect(func(text, _k): said.append(text))
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			m.build_tool.tipo = "curandera"
			var q := Vector3.INF
			for r in range(16, 60, 3):
				for k in 16:
					var cand: Vector3 = t.spawn + Vector3(cos(k * TAU / 16.0 + 0.3), 0, sin(k * TAU / 16.0 + 0.3)) * float(r)
					if m.build_tool.check(cand) == "" and m.harvest.ids_in(cand, 6.0, "arbol", 1).is_empty():
						q = cand
						break
				if q != Vector3.INF: break
			_check("hay lugar para la choza", q != Vector3.INF)
			if q == Vector3.INF: quit(1); return false
			m.build_tool.set_active(true, "curandera")
			m.build_tool.yaw = atan2(t.spawn.x - q.x, t.spawn.z - q.z)
			hut = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			var s = m.sites.get_site(hut)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			m.sites.set_cupo(hut, 1)
			m.stocks.deposit_at(m.stocks.drop_pile("hierbas", s.pos), "hierbas", 3)
			m.people_sim.jobs_dirty = true
			_next()
		1:
			if _wait(1500): return false
			for p in m.people.all():
				if p.job == hut: healer = p
			if healer == null:
				if _wait(30000): return false
				_check("tiene su curandera", false)
				quit(1)
				return false
			_check("tiene su curandera", true, healer.name)
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0 and p != healer)
			ana = adults[0]
			beto = adults[1]
			var s = m.sites.get_site(hut)
			_put(ana, s.pos + (t.spawn - s.pos).normalized() * 22.0, [load("res://src/people/plan.gd").wait(1.0, "espera")])
			m.people_sim.fall_sick(ana, "disenteria", "tomó agua del lago")
			until0 = ana.sick_until
			_check("el aviso nombra la causa y la defensa", _heard("se enfermó de disentería: tomó agua del lago. Un pozo"), str(said.slice(-2)))
			_check("la carta lo dice", "con disentería (tomó agua del lago)" in _card(ana), _card(ana))
			_next()
		2:   # camina enferma, más lenta
			if ana.walking:
				_check("camina más lenta", ana.speed < ana.walk_speed(clock.day) * 0.85, "%.2f contra %.2f" % [ana.speed, ana.walk_speed(clock.day)])
				_next()
				return false
			if _wait(20000): return false
			_check("camina enferma", false, str(ana.current_step()))
			quit(1)
		3:   # sentada a la mesa de la curandera: la cara verdosa, de cerca y desde varios lados
			if String(ana.current_step().get("k", "")) == "curarse" and not ana.walking:
				var body: Dictionary = m.people_view._near.get(ana.id, {})
				_check("la cara verdosa (el material de enfermo)", int(body.get("code", 0)) >= 512, str(body.get("code", -1)))
				_check("fue a la mesa", true)
				clock.set_speed(0.2)
				shot_k = 0
				_next()
				return false
			if _wait(60000): return false
			_check("va a la mesa de la curandera", false, str(ana.current_step()))
			quit(1)
		4:
			if shot_k >= 4:
				clock.set_speed(1.0)
				t0 = Reloj.ms()
				fase = 40
				return false
			if Reloj.ms() - t0 < 50:
				_view(ana.position + Vector3.UP * 0.6, 3.6, shot_k * PI * 0.5)
				return false
			if _wait(1300): return false
			_shot("enfermedad_01_cara_%d.png" % shot_k)
			shot_k += 1
			t0 = Reloj.ms()
		40:   # ella la atiende
			if String(healer.current_step().get("k", "")) == "curar" and not healer.walking and healer.step_t > 1.0:
				clock.set_speed(0.2)
				_view(ana.position, 7.0, 0.9)
				t0 = Reloj.ms()
				fase = 41
				return false
			if _wait(150000): return false
			_check("la curandera la atiende", false, "%s · ana: %s" % [str(healer.current_step()), str(ana.current_step())])
			quit(1)
		41:
			if _wait(1300): return false
			_shot("enfermedad_02_la_atiende.png")
			clock.set_speed(1.0)
			t0 = Reloj.ms()
			fase = 5
		5:
			if ana.treated_until > _now():
				_check("la atendió, con una hierba", ana.treated_herbs)
				_check("se le pasa antes", ana.sick_until < until0 - 0.5, "%.2f → %.2f" % [until0, ana.sick_until])
				_check("el aviso: la curandera la atiende", _heard(" atiende a " + ana.name.get_slice(" ", 0)), str(said.slice(-2)))
				clock.set_speed(3.0)
				t0 = Reloj.ms()
				fase = 6
				return false
			if _wait(30000): return false
			_check("la atendió", false)
			quit(1)
		6:   # después hace cama (sin casa, en su manta)
			if ana.resting() and String(ana.current_step().get("k", "")) == "reposar":   # 8-dic: sin casa, en su manta (se la ve)
				_check("hace cama", true, String(ana.current_step().get("que", "")))
				# El otro se resfría pasando frío afuera
				clock.set_speed(1.0)
				m.people_sim.fall_sick(beto, "resfrio", "pasó frío afuera, sin abrigo")
				_check("el resfrío: la carta", "con resfrío (pasó frío afuera, sin abrigo): le faltan 3 días" in _card(beto), _card(beto))
				var r = m.partidas.save_to("prueba_enfermedad")
				_check("se guarda", r.ok)
				var back = load("res://src/people/person.gd").new()
				back.load_state(JSON.parse_string(JSON.stringify(beto.save_state())))
				_check("enfermo, con su causa", back.sick == "resfrio" and back.sick_cause == beto.sick_cause and absf(back.sick_until - beto.sick_until) < 0.001)
				_next()
				return false
			if _wait(90000): return false
			_check("hace cama", false, str(ana.current_step()))
			quit(1)
		7:   # se le pasa: se cumple su plazo (en vez de esperar el día y medio)
			ana.sick_until = _now() - 0.001
			_next()
		8:
			if ana.sick == "":
				_check("se le pasó", true)
				_check("el aviso: ya está repuesta", _heard(ana.name + " ya está repuest"), str(said.slice(-3)))
				print("SONDA_ENFERMEDAD ", "OK" if fails == 0 else "%d FALLAS" % fails)
				quit(0 if fails == 0 else 1)
				return false
			if _wait(20000): return false
			_check("se le pasó", false, "%s hasta %.2f, hoy %.2f" % [ana.sick, ana.sick_until, _now()])
			quit(1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
