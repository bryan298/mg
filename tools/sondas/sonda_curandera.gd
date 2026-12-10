extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La curandera en el juego (paso 12d; docs/ALDEANOS.md 5.21; docs/referencias/fase12/salud_4_curandero.jpg,
## paneles HEALER'S HUT, THE HEALER, TREATING y WOUNDED). La choza con su huerta y su curandera: junta hierbas
## (foto); un herido camina a su mesa y se sienta (foto); ella le cura la herida con una hierba (foto) y
## sale con la venda en el antebrazo (foto); a un caído lo llevan a una de sus camas y ella lo cura ahí.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_curandera.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/curandera/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var healer = null
var ana = null
var cira = null
var herbs0 := 0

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
func _view(p: Vector3, zoom: float, turn := 0.4) -> void:
	var s = m.sites.get_site(hut)
	m.camera_rig.yaw = float(s.yaw) + turn   # de frente a la choza (su +Z), un poco de costado
	m.camera_rig.focus(Vector3(p.x, t.ground_height(p.x, p.z), p.z), zoom)
func _herbs() -> int:
	var s = m.sites.get_site(hut)
	var i: int = m.stocks.drop_pile("hierbas", s.pos)
	return int(m.stocks.piles[i].n) if i >= 0 else -1
func _put(p, at: Vector3, plan: Array) -> void:
	m.people_sim.interrupt(p)
	p.position = Vector3(at.x, t.ground_height(at.x, at.z), at.z)
	p.plan = plan
	p.step = 0

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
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
			m.build_tool.set_active(true, "curandera")
			m.build_tool.yaw = atan2(t.spawn.x - q.x, t.spawn.z - q.z)   # la puerta al campamento
			hut = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			var s = m.sites.get_site(hut)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			m.sites.set_cupo(hut, 1)
			m.people_sim.jobs_dirty = true
			_next()
		1:   # su curandera, a la huerta
			if _wait(1500): return false
			for p in m.people.all():
				if p.job == hut: healer = p
			if healer == null:
				if _wait(30000): return false
				_check("tiene su curandera", false)
				quit(1)
				return false
			_check("tiene su curandera", true, healer.name)
			herbs0 = _herbs()
			clock.set_speed(2.0)
			_next()
		2:
			if String(healer.current_step().get("k", "")) == "huerta" and not healer.walking:
				clock.set_speed(1.0)
				_view(healer.position, 14.0)
				t0 = Reloj.ms()
				fase = 3
				return false
			if _wait(60000): return false
			_check("junta hierbas en su huerta", false, str(healer.current_step()))
			quit(1)
			return false
		3:
			if _wait(1200): return false
			_shot("curandera_01_huerta.png")
			clock.set_speed(3.0)
			_next()
		4:
			if _herbs() > herbs0:
				_check("juntó hierbas", true, "%d" % _herbs())
				# Un herido: una mordida en la pierna
				var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0 and p != healer)
				ana = adults[0]
				var s = m.sites.get_site(hut)
				_put(ana, s.pos + (t.spawn - s.pos).normalized() * 25.0, [load("res://src/people/plan.gd").wait(2.0, "espera")])
				ana.health = 45.0
				ana.wounded = true
				clock.set_speed(1.0)
				_next()
				return false
			if _wait(90000): return false
			_check("juntó hierbas", false)
			quit(1)
			return false
		5:   # sentada a la mesa
			if String(ana.current_step().get("k", "")) == "curarse" and not ana.walking:
				_view(ana.position, 10.0, 0.8)
				t0 = Reloj.ms()
				fase = 6
				return false
			if _wait(60000): return false
			_check("va a la mesa de la curandera", false, str(ana.current_step()))
			quit(1)
			return false
		6:
			if _wait(1200): return false
			_shot("curandera_02_espera.png")
			_next()
		7:   # la cura
			if String(healer.current_step().get("k", "")) == "curar" and not healer.walking and healer.step_t > 3.0:
				_view(ana.position, 9.0, 0.8)
				_shot("curandera_03_cura.png")
				_next()
				return false
			if _wait(150000): return false   # puede estar comiendo
			_check("la curandera la cura", false, "%s · en %s, caminando %s, con camino %s, esperando camino %s · paciente en %s" % [str(healer.current_step()), str(healer.position), str(healer.walking), str(m.people_sim._walks.has(healer.id)), str(m.people_sim._waiting.has(healer.id)), str(ana.position)])
			quit(1)
			return false
		8:
			if ana.treated_until > float(clock.day) + clock.hour / 24.0:
				_check("la curó", true)
				_check("con una hierba", ana.treated_herbs)
				t0 = Reloj.ms()
				fase = 9
				return false
			if _wait(30000): return false
			_check("la curó", false)
			quit(1)
			return false
		9:   # con la venda
			var body: Dictionary = m.people_view._near.get(ana.id, {})
			var venda = body.get("venda")
			if ana.walking and venda != null and venda.visible:
				_view(ana.position, 7.0, 1.4)
				t0 = Reloj.ms()
				fase = 10
				return false
			if _wait(30000): return false
			_check("sale con la venda", false, "%s · %s" % [str(ana.current_step()), str(venda != null and venda.visible)])
			quit(1)
			return false
		10:
			if _wait(400): return false
			_shot("curandera_04_venda.png")
			_check("sale con la venda", true)
			# Un caído: lo llevan a una cama de ella
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0 and p != healer and p != ana)
			cira = adults[0]
			var s = m.sites.get_site(hut)
			_put(cira, s.pos + (t.spawn - s.pos).normalized().rotated(Vector3.UP, 1.2) * 30.0, [load("res://src/people/plan.gd").wait(5.0, "espera")])
			cira.health = 16.0
			cira.wounded = true
			for k in ["saciedad", "hidratacion", "descanso"]: healer.needs[k] = 95.0   # lo que se prueba es la cama, no si comer y dormir le ganan a curar (10-dic: con otro azar llegaba con hambre y sueño y se iba a dormir)
			m.people_sim.fall(cira)
			clock.set_speed(2.0)
			_next()
		11:
			if String(cira.current_step().get("k", "")) == "paciente":
				_check("al caído lo llevan a una cama de la curandera", int(cira.current_step().get("obra", -1)) == hut, str(cira.current_step()))
				_check("adentro", cira.hidden())
				t0 = Reloj.ms()
				fase = 12
				return false
			if _wait(120000): return false
			_check("al caído lo llevan a una cama de la curandera", false, str(cira.current_step()))
			quit(1)
		12:   # ella lo cura en la cama
			if cira.treated_until > float(clock.day) + clock.hour / 24.0:
				_check("lo cura en la cama", true, "con hierba" if cira.treated_herbs else "sin hierba")
				clock.set_speed(1.0)
				print("SONDA_CURANDERA ", "OK" if fails == 0 else "%d FALLAS" % fails)
				quit(0 if fails == 0 else 1)
				return false
			if _wait(90000): return false
			_check("lo cura en la cama", false, "%s · %s" % [str(healer.current_step()), str(cira.current_step())])
			quit(1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
