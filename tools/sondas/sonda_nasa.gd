extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las nasas de anguilas en el juego (10-dic, la tercera de las fuentes nuevas: docs/FUENTES_COMIDA.md; Traps). En
## otoño, en el lago más cerca del campamento, se pone una choza del pescador y una nasa en la orilla. La nasa ya tiene
## anguilas adentro (el tiempo de la sonda no espera que piquen: eso lo cuentan test_nasas.gd y medir_nasas.gd) y le
## queda una revisión antes de romperse. El pescador la revisa (las anguilas a la pila de la nasa), se rompe, trae lino
## de una pila cerca y la remienda. Ni la comida ni el lino se pierden ni se crean; la ficha lo dice. El modelo es de
## muestra (la estaca) hasta el lote 12 de Gemini.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_nasa.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/nasa/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var nasa := -1
var fisher = null
var food0 := 0
var made0 := 0
var lino0 := 0
var shot_check := false
var shot_fix := false
var traps = null
const LINO := 2

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	traps = load("res://src/work/traps.gd")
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
func _spot(tipo: String, center: Vector3, r0: float, r1: float, step: float) -> Vector3:
	m.build_tool.tipo = tipo
	var r := r0
	while r <= r1:
		for k in 32:
			var q: Vector3 = center + Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * r
			if m.build_tool.check(q) == "": return q
		r += step
	return Vector3.INF
func _place(tipo: String, q: Vector3) -> int:
	m.build_tool.tipo = tipo
	var id: int = m.build_tool.place_at(q)
	if id < 0: return -1
	var s = m.sites.get_site(id)
	s.llego = m.sites.BUILDINGS[tipo].pide.duplicate()
	s.trabajo = float(m.sites.BUILDINGS[tipo].trabajo)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

## Una pila suelta en el suelo, con `n`.
func _pile(kind: String, at: Vector3, n: int) -> int:
	var y: float = t.ground_height(at.x, at.z)
	var xf := Transform3D(Basis(), Vector3(at.x, y, at.z))
	var i: int = m.stocks.add_pile(kind, xf, Vector3(at.x, y, at.z + 1.7))
	m.stocks.piles[i].n = n
	m.stocks.piles[i].inicial = n
	m.camp_view.add_pile(i, kind, xf)
	m.stocks.changed.emit(i)
	return i

func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.sites.stored_food() + m.stocks.eaten_total() + m.stocks.spoiled_total() + hands

func _eels() -> int:
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == nasa and String(m.stocks.piles[i].tipo) == "anguila": return int(m.stocks.piles[i].n)
	return 0

func _process(_d: float) -> bool:
	if Reloj.ms() > 480000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 2 * int(clock.DAYS_PER_SEASON) + 2   # otoño
			clock.hour = 8.0
			m.weather.force_now("despejado")
			# El lugar de pesca de lago más cerca del campamento
			var best := -1
			var bd := INF
			for i in m.harvest.nodes.size():
				var n: Dictionary = m.harvest.nodes[i]
				if String(n.get("tipo", "")) != "pesca" or String(n.get("agua", "")) != "lago": continue
				var d: float = Vector2(n.pos.x - t.spawn.x, n.pos.z - t.spawn.z).length()
				if d < bd:
					bd = d
					best = i
			_check("hay un lago", best >= 0, "a %d m del campamento" % int(bd))
			if best < 0:
				quit()
				return false
			var shore: Vector3 = m.harvest.nodes[best].pos
			var q := _spot("nasa", shore, 0.0, 2.5, 0.5)
			if q == Vector3.INF:
				for rr in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]:
					var whys := {}
					for k in 16:
						var qq: Vector3 = shore + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * rr
						m.build_tool._face_sea(qq)
						whys[m.build_tool.check(qq)] = int(whys.get(m.build_tool.check(qq), 0)) + 1
					print("POR QUÉ a %.0f m: " % rr, whys)
			_check("la nasa entra en la orilla del lago", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			nasa = _place("nasa", q)
			var qh := _spot("pescador", shore, 6.0, 18.0, 2.0)
			_check("y la choza del pescador cerca", qh != Vector3.INF)
			if qh == Vector3.INF or nasa < 0:
				quit()
				return false
			hut = _place("pescador", qh)
			_check("la zona de la choza cubre la nasa", m.sites.trap_tended(m.sites.get_site(nasa)))
			var s = m.sites.get_site(nasa)
			s["atrapado"] = 3.0
			s["desde"] = m.people_sim.now_hours()
			s["uso"] = traps.LIFE - 1   # la revisión que viene la rompe
			var back: Vector3 = s.pos - (Vector3(sin(float(s.yaw)), 0.0, cos(float(s.yaw))) * 5.0)
			_pile("lino", back + Vector3(2.0, 0, 0), LINO)
			food0 = _food()
			made0 = int(m.stocks.produced_food())
			lino0 = m.stocks.amount("lino")
			m.people_sim.jobs_dirty = true
			_focus_on(s.pos, 18.0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:
			if _wait(800): return false
			for p in m.people.all():
				if p.job == hut: fisher = p
			_check("el automático le da un pescador", fisher != null)
			if fisher == null:
				quit()
				return false
			print("PESCADOR: %s" % fisher.name)
			_next()
		2:
			var st: Dictionary = fisher.current_step()
			var s = m.sites.get_site(nasa)
			if String(st.get("k", "")) == "nasa" and fisher.step_t > 2.0:
				var act := String(st.get("accion", ""))
				if act == "revisar" and not shot_check:
					shot_check = true
					clock.set_speed(1.0)
					_focus_on(s.pos, 6.0)
					t0 = Reloj.ms()
					set_meta("foto", "nasa_01_revisa.png")
				elif act == "reparar" and not shot_fix:
					shot_fix = true
					clock.set_speed(1.0)
					_focus_on(s.pos, 6.0)
					t0 = Reloj.ms()
					set_meta("foto", "nasa_02_repara.png")
			if has_meta("foto") and not _wait(1500):
				_shot(get_meta("foto"))
				remove_meta("foto")
				clock.set_speed(5.0)
			if shot_fix and not traps.broken(s) and not has_meta("foto") and fisher.carry == "": _next()
			elif Reloj.ms() > 420000:
				_check("revisó y reparó", false, "revisó %s · reparó %s · anguilas %d" % [str(shot_check), str(shot_fix), _eels()])
				fase = 3
		3:
			clock.set_speed(0.0)
			_check("se vio revisarla y repararla", shot_check and shot_fix)
			_check("las anguilas en la pila de la nasa", _eels() >= 3, "%d" % _eels())
			var made := int(m.stocks.produced_food()) - made0
			_check("la comida ni se pierde ni se crea", _food() == food0 + made, "%d contra %d + %d" % [_food(), food0, made])
			var hands_lino := 0
			for p in m.people.all(): if p.carry == "lino": hands_lino += p.carry_n
			_check("el lino tampoco", m.stocks.amount("lino") + hands_lino + int(m.stocks.used.get("lino", 0)) == lino0, "pilas %d + manos %d + gastado %d" % [m.stocks.amount("lino"), hands_lino, int(m.stocks.used.get("lino", 0))])
			_check("reparada", not traps.broken(m.sites.get_site(nasa)))
			m.site_card.select(nasa)
			_focus_on(m.sites.get_site(nasa).pos, 12.0)
			_next()
		4:
			if _wait(1500): return false
			var txt: String = m.site_card._store.text
			print("PANEL: " + txt.replace("\n", " | "))
			_check("la ficha dice lo que pica y cuánto aguanta", txt.contains("Pican unas") and txt.contains("Aguanta 10 revisiones"), txt)
			_shot("nasa_03_ficha.png")
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			print("NASA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
