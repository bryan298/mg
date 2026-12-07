extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los que llegan por mar en el juego (paso 11.5·2; docs/referencias/fase11/vida_6_familias.jpg):
## con tres chozas terminadas hay camas libres; a las 9 de un día de verano se ve el bote (aviso con
## el ícono del bote); al día siguiente sale de mar adentro y llega a la playa más cerca del
## campamento; baja la familia y camina hasta la aldea; el bote queda varado; no llega otra en la
## misma estación; y se guarda.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_llegadas.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/llegadas/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var run = null
var before := 0
var family: Array = []
var start_d := 0.0
var sail_shot := false
var sail_seen := 0
var announce_day := 0
var mid_sail = {}
var walk_at_landing := 0

## Recién bajados (corre después de ArrivalsRun._on_landed): ¿todos con la caminata marcada?
func _on_landed() -> void:
	walk_at_landing = 0
	for p in m.people.all():
		if p.family >= 0 and p.current_step().get("llegada", false): walk_at_landing += 1
	# A ×1 y del lado del mar, mirando a la tierra: la foto de la familia bajando
	clock.set_speed(1.0)
	var l: Dictionary = run.landing()
	m.camera_rig.yaw = atan2(l.sea.x - l.beach.x, l.sea.z - l.beach.z)
	m.camera_rig.focus(l.beach, 13.0)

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

func _spot(tipo: String, taken: Array) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(16, 90, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			var far := true
			for o in taken:
				if _flat(o, q) < 9.0: far = false
			if far and m.build_tool.check(q) == "": return q
	return Vector3.INF

func _said(part: String) -> String:
	for e in m.notices.shown:
		if part in String(e.text): return String(e.text)
	return ""

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "arrivals_run" in m or m.arrivals_run == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			run = m.arrivals_run
			m.weather.force_now("despejado")
			# Tres chozas terminadas: 12 camas para 8 náufragos
			var taken: Array = []
			for i in 3:
				var q := _spot("choza", taken)
				if q == Vector3.INF: break
				taken.append(q)
				m.build_tool.tipo = "choza"
				var id: int = m.build_tool.place_at(q)
				var s = m.sites.get_site(id)
				s.llego = m.sites.BUILDINGS["choza"].pide.duplicate()
				s.trabajo = float(m.sites.BUILDINGS["choza"].trabajo)
				s.estado = "lista"
				m.sites.changed.emit(id)
			_check("tres chozas terminadas", taken.size() == 3)
			_check("hay camas libres", run.free_beds() >= 2, "%d libres" % run.free_beds())
			_check("y comida guardada", run.food_days(2) >= 5.0, "%.1f días" % run.food_days(2))
			# Primer día del verano, un poco antes de las 9
			clock.day = 8
			clock.hour = 8.95
			before = m.people.count()
			var ms := Time.get_ticks_msec()
			var l: Dictionary = run.landing()
			print("la playa se buscó en %d ms" % (Time.get_ticks_msec() - ms))
			_check("hay una playa con mar cerca del campamento", not l.is_empty(), str(l))
			if l.is_empty():
				quit()
				return false
			_check("baja, no un acantilado", t.get_height(l.beach.x, l.beach.z) <= t.sea_level + 1.2, "%.2f m sobre el mar" % (t.get_height(l.beach.x, l.beach.z) - t.sea_level))
			_check("de donde sale el bote es mar abierto", t.is_water(l.sea.x, l.sea.z) and t.water_level_at(l.sea.x, l.sea.z) <= t.sea_level + 0.05)
			_check("y se llega caminando desde el campamento", run._reachable(l.beach))
			_next()
		1:
			# A las 9 se mira (la señal de verdad); con chance: si ese día no tocó, el siguiente
			var day := 8
			while run.arrivals.pending.is_empty() and day < 60:
				clock.day = day
				clock.hour_changed.emit(9)
				day += 1
			announce_day = clock.day
			print("se anunció el día %d" % announce_day)
			var said := _said("Se ve un bote")
			_check("se anuncia la familia", not run.arrivals.pending.is_empty() and said.begins_with("Se ve un bote a lo lejos: mañana llega una familia de"), said)
			_check("con el ícono del bote", m.notices.icon_for(said, "info").get_file() == "icon_boat_resource.png")
			_check("de 2 a 4, lo que entra en las camas", int(run.arrivals.pending.get("size", 0)) >= 2 and int(run.arrivals.pending.get("size", 0)) <= mini(4, run.free_beds()), str(run.arrivals.pending))
			_check("viene mañana", int(run.arrivals.pending.get("day", 0)) == announce_day + 1)
			var keep: Dictionary = run.arrivals.pending
			run.arrivals.pending = {}
			clock.hour_changed.emit(9)   # otra en la misma estación: no
			_check("una sola por estación", run.arrivals.pending.is_empty())
			run.arrivals.pending = keep
			run.boats_view.landed.connect(_on_landed)   # después del de ArrivalsRun: ve a la familia recién bajada
			# Al día siguiente, un poco antes de que salga el bote; ×3 para no esperar tanto
			clock.day = announce_day + 1
			clock.hour = 8.6
			clock.set_speed(3.0)
			var l: Dictionary = run.landing()
			m.camera_rig.yaw = atan2(l.sea.x - l.beach.x, l.sea.z - l.beach.z) + PI
			m.camera_rig.focus((l.beach + l.sea) * 0.5, 38.0)
			_next()
		2:
			# Sale de mar adentro y navega hasta la playa (la foto, a los 2,5 s de verlo navegar)
			if run.boats_view.sailing():
				if sail_seen == 0: sail_seen = Reloj.ms()
				if not sail_shot and Reloj.ms() - sail_seen > 2500:
					_shot("llegadas_01_navega.png")
					sail_shot = true
					mid_sail = JSON.parse_string(JSON.stringify(run.arrivals.save_state()))   # guardar con el bote navegando
				return false
			if sail_seen == 0:   # todavía no salió
				if _wait(30000): return false
				_check("el bote sale", false)
				quit()
				return false
			_check("el bote navegó desde mar adentro", sail_shot, "%.1f s" % ((Reloj.ms() - sail_seen) / 1000.0))
			_next()
		3:
			if _wait(1200): return false
			var l: Dictionary = run.landing()
			family = []
			for p in m.people.all():
				if p.family >= 0: family.append(p)
			var said := _said("Llegó un bote")
			_check("llegó: el aviso con los nombres", said.begins_with("Llegó un bote con ") and said.ends_with("Caminan hasta la aldea."), said)
			_check("con el ícono del bote", m.notices.icon_for(said, "info").get_file() == "icon_boat_resource.png")
			_check("baja la familia", m.people.count() == before + family.size() and family.size() >= 2, "%d → %d" % [before, m.people.count()])
			var near := true
			for p in family:
				if _flat(p.position, l.beach) > 12.0: near = false
			_check("en la arena, al lado del bote", near)
			_check("al bajar, todos van a caminar hasta la aldea", walk_at_landing == family.size() and family.size() > 0, "%d de %d" % [walk_at_landing, family.size()])
			var walking := 0
			for p in family:
				if p.current_step().get("llegada", false): walking += 1
			_check("y siguen caminando aunque les toque puesto o casa", walking == family.size(), "%d de %d" % [walking, family.size()])
			_check("el bote queda varado", run.arrivals.boats.size() == 1 and run.arrivals.pending.is_empty())
			# Guardado con el bote navegando: al cargar vuelve a salir (lo que viene sigue anotado, sin bote en la arena);
			# ya llegado: nada pendiente y el bote varado. No se pierde ni llega dos veces.
			var a1 = load("res://src/people/arrivals.gd").new()
			a1.load_state(mid_sail)
			_check("guardado navegando: al cargar, la familia todavía viene", not a1.pending.is_empty() and a1.boats.is_empty(), str(a1.pending))
			var a2 = load("res://src/people/arrivals.gd").new()
			a2.load_state(JSON.parse_string(JSON.stringify(run.arrivals.save_state())))
			_check("guardado ya llegado: nada pendiente, el bote en la arena", a2.pending.is_empty() and a2.boats.size() == 1)
			start_d = 0.0
			for p in family: start_d += _flat(p.position, m.people_sim.camp)
			start_d /= maxf(family.size(), 1)
			_shot("llegadas_02_bajan.png")
			clock.set_speed(3.0)
			_next()
		4:
			_next()
		5:
			# Caminando hacia la aldea
			if _wait(3000): return false
			var d := 0.0
			for p in family: d += _flat(p.position, m.people_sim.camp)
			d /= maxf(family.size(), 1)
			_check("se acercan a la aldea", d < start_d - 4.0, "%.0f m → %.0f m" % [start_d, d])
			var mid: Vector3 = Vector3.ZERO
			for p in family: mid += p.position
			clock.set_speed(1.0)
			var l: Dictionary = run.landing()
			m.camera_rig.yaw = atan2(l.sea.x - l.beach.x, l.sea.z - l.beach.z)   # de atrás: caminan hacia la aldea
			m.camera_rig.focus(mid / maxf(family.size(), 1), 18.0)
			_next()
		6:
			if _wait(1500): return false
			_shot("llegadas_03_caminan.png")
			# Se guarda: el bote en la arena y la familia
			var back = load("res://src/people/arrivals.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(run.arrivals.save_state())))
			_check("se guarda el bote", back.boats.size() == 1 and back.last_season == int(floor((announce_day - 1) / 7.0)))
			var pg = load("res://src/people/people.gd").new()
			pg.load_state(JSON.parse_string(JSON.stringify(m.people.save_state())))
			var fams := 0
			for p in pg.all():
				if p.family >= 0: fams += 1
			_check("y la familia", fams == family.size())
			clock.set_speed(1.0)
			print("SONDA_LLEGADAS ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
