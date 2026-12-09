extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los pasos 10a y 10b en el juego: la despensa y el agua de la casa. Se pone una choza junto al
## campamento y se termina; se mudan cuatro; uno de la casa llena la despensa de las pilas (de a
## varias raciones) y otro trae agua en el balde; con hambre comen y con sed toman en casa; el panel
## de la casa lo muestra; y la comida cuadra (lo de la despensa cuenta).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_despensa.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/despensa/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var start_food := 0
var made0 := 0
var ate_home := {}     ## quién comió de la despensa
var filled := 0        ## raciones que llegaron a la despensa
var day0 := 0
var drank_home := {}   ## quién tomó agua en casa (10b)
var shot_bucket := false
var pending_shot := false
var bucket_who = null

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

## Toda la comida: en las pilas, en las despensas, en las manos, comida y podrida.
func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.sites.stored_food() + m.stocks.eaten_total() + m.stocks.spoiled_total() + hands

func _process(_d: float) -> bool:
	if Reloj.ms() > 540000: print("TIMEOUT"); quit(); return false
	if fase == 2: _watch()
	if pending_shot and bucket_who:   # la foto del balde, de cerca, cuando la cámara ya llegó
		_focus_on(bucket_who.position, 6.0)
		if Reloj.ms() - t0 > 700:
			pending_shot = false
			_shot("despensa_02_balde.png")
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 7.5
			m.weather.force_now("despejado")
			m.build_tool.tipo = "choza"
			var spot := Vector3.INF
			for r in range(14, 80, 2):
				for k in 24:
					var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(r)
					if m.build_tool.check(q) == "":
						spot = q
						break
				if spot != Vector3.INF: break
			_check("hay lugar para la choza", spot != Vector3.INF)
			if spot == Vector3.INF:
				quit()
				return false
			hut = m.build_tool.place_at(spot)
			var s = m.sites.get_site(hut)
			var info: Dictionary = m.sites.BUILDINGS["choza"]
			s.llego = info.pide.duplicate()
			s.trabajo = float(info.trabajo)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			var residents: Array = m.people.all().filter(func(p): return p.home == hut)
			_check("se mudan a la choza", residents.size() >= 2, "%d" % residents.size())
			_check("la despensa arranca vacía", m.sites.pantry_total(m.sites.get_site(hut)) == 0)
			start_food = _food()
			made0 = int(m.stocks.produced_food())
			day0 = clock.day
			_focus_on(s.pos, 26.0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:
			if _wait(500): return false
			_next()
		2:
			# Un día: se llena la despensa y comen de ahí (lo sigue _watch)
			if clock.hour < 19.0 and clock.day == day0: return false
			clock.set_speed(0.0)
			var stored: int = m.sites.pantry_total(m.sites.get_site(hut))
			print("DESPENSA: %d guardadas ahora · %d llegaron en el día · comieron en casa: %s" % [stored, int(m.people_sim.stats.get("pantry", 0)), str(ate_home.keys())])
			_check("uno de la casa la llenó de las pilas", int(m.people_sim.stats.get("pantry", 0)) >= 4, "%d raciones" % int(m.people_sim.stats.get("pantry", 0)))
			_check("con hambre, comen de la despensa", not ate_home.is_empty(), str(ate_home.keys()))
			print("AGUA: %d en casa ahora · %d tragos llegaron en el día · tomaron en casa: %s" % [m.sites.water_of(m.sites.get_site(hut)), int(m.people_sim.stats.get("water", 0)), str(drank_home.keys())])
			_check("uno de la casa trajo agua en el balde (10b)", int(m.people_sim.stats.get("water", 0)) >= 4, "%d tragos" % int(m.people_sim.stats.get("water", 0)))
			_check("con sed, toman en casa", not drank_home.is_empty(), str(drank_home.keys()))
			_check("se vio el balde en la mano", shot_bucket)
			var made := int(m.stocks.produced_food()) - made0
			_check("nada se crea ni se pierde (la despensa cuenta)", _food() == start_food + made, "%d contra %d + %d" % [_food(), start_food, made])
			m.site_card.select(hut)   # en pausa: el panel se refresca igual (RealTime) y pide los retratos
			_next()
		3:
			if _wait(900): return false
			var c = m.site_card
			# Los retratos se dibujan de a uno (los modelos se cargan la primera vez): hasta 4 s
			var all_ready := true
			for p in m.people.all():
				if p.home == hut and c.portraits.get_for(p) == null: all_ready = false
			if not all_ready and _wait(4000): return false
			_check("el panel de la casa muestra la despensa", c._pantry_n.text.ends_with("/ 12") and c._pantry_text.text != "", c._pantry_n.text + " · " + c._pantry_text.text)
			_check("y el agua", c._water_n.text.ends_with("/ 6"), c._water_n.text)
			# Los retratos de los que viven (a la tarde salían oscuros: ¿la luz o que no estaban listos?)
			var faces := []
			for p in m.people.all():
				if p.home != hut: continue
				var tex = c.portraits.get_for(p)
				if tex == null: faces.append("%s: sin retrato" % p.name)
				else:
					var img: Image = tex.get_image()
					var sum := 0.0
					var n := 0
					for y in range(0, img.get_height(), 4):
						for x in range(0, img.get_width(), 4):
							var col := img.get_pixel(x, y)
							if col.a > 0.5:
								sum += col.get_luminance()
								n += 1
					faces.append("%s: %.2f" % [p.name, sum / maxf(n, 1)])
			print("RETRATOS ", faces)
			_check("en pausa, el panel de la casa muestra las caras de los que viven", not faces.is_empty() and faces.all(func(f): return not "sin retrato" in f and not f.ends_with(": 0.00")), str(faces))
			_shot("despensa_01_panel.png")
			c.close()
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			print("DESPENSA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

func _watch() -> void:
	for p in m.people.all():
		if p.home != hut: continue
		var cs: Dictionary = p.current_step()
		if cs.get("k", "") == "beber" and cs.has("casa") and not drank_home.has(p.name): drank_home[p.name] = true
		if not shot_bucket and p.carry == "agua" and p.walking:
			_focus_on(p.position, 6.0)
			shot_bucket = p.position.distance_to(m.camera_rig.position) < 999.0
			if shot_bucket:
				t0 = Reloj.ms()
				pending_shot = true
				bucket_who = p
		if p.current_step().get("k", "") == "despensa" and not ate_home.has(p.name):
			ate_home[p.name] = true
			if ate_home.size() == 1:
				_focus_on(p.position, 8.0)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
