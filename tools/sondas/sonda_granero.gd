extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El arte del 10c en el juego (docs/referencias/fase10/pozo_granero_10c.jpg): el pozo del barrio y
## el granero terminados con sus pilas, los dos a medio hacer, el agua de abajo al poner un pozo
## (fantasma verde donde hay agua dulce, rojo en la costa salobre), un despensero con el saco al hombro o con la
## carretilla (desde 5.35 lo llena su gente, no los peones) y el panel del granero con una fila por comida.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_granero.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/granero/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var granary := -1
var well := -1
var granary_frame := -1
var well_frame := -1
var sack_who = null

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
func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

## Un lugar donde entra `tipo`, entre r0 y r1 m de `center` (y, si `far_from`, a más de `min_d` de él).
func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = center + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _place(tipo: String, at: Vector3, part: float) -> int:
	m.build_tool.tipo = tipo
	var id: int = m.build_tool.place_at(at)
	var s = m.sites.get_site(id)
	var info: Dictionary = m.sites.BUILDINGS[tipo]
	s.llego = info.pide.duplicate()
	s.trabajo = float(info.trabajo) * part
	if part >= 1.0: s.estado = "lista"
	m.sites.changed.emit(id)
	return id

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 9.5
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.5)
			# El granero lejos de las pilas del campamento (si no, nadie le trae nada) y el pozo al lado
			var gq := _spot("granero", t.spawn, 50, 110)
			_check("hay lugar para un granero lejos del campamento", gq != Vector3.INF)
			if gq == Vector3.INF:
				quit()
				return false
			granary = _place("granero", gq, 1.0)
			# Es el granero del barrio: con una choza al lado (lo del campamento solo va a un granero donde se come:
			# Storage.serves_people, la auditoría del 7-dic)
			var hq := _spot("choza", gq, 8, 40)
			if hq != Vector3.INF: _place("choza", hq, 1.0)
			var wq := _spot("pozo", gq, 7, 60)
			_check("hay lugar para un pozo con agua dulce cerca del granero", wq != Vector3.INF)
			if wq != Vector3.INF: well = _place("pozo", wq, 1.0)
			# Comida en las pilas del granero, como en la referencia
			var k := 0
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == granary:
					m.stocks.piles[i].n = [8, 6, 9, 7][k % 4]
					m.stocks.changed.emit(i)
					k += 1
			_check("el granero tiene una pila por comida de despensa", k == m.sites.BUILDINGS.granero.almacena.size(), "%d" % k)
			# Los dos a medio hacer, al lado
			var fq := _spot("granero", gq, 9, 40)
			if fq != Vector3.INF: granary_frame = _place("granero", fq, 0.3)
			var pq := _spot("pozo", wq if wq != Vector3.INF else gq, 6, 40)
			if pq != Vector3.INF: well_frame = _place("pozo", pq, 0.3)
			_check("y los dos a medio hacer", granary_frame >= 0 and well_frame >= 0)
			var s = m.sites.get_site(granary)
			m.camera_rig.yaw = float(s.yaw)   # de frente (la puerta y las pilas), como la referencia
			_focus_on(s.pos, 16.0)
			_next()
		1:
			if _wait(2500): return false
			_shot("granero_01_granero.png")
			if well >= 0:
				_focus_on(m.sites.get_site(well).pos, 9.0)
			_next()
		2:
			if _wait(2000): return false
			if well >= 0:
				_shot("granero_02_pozo.png")
				var w: Array = m.sites.water_points()
				_check("el pozo terminado da agua", w.size() == 1 and _flat(w[0].mira, m.sites.get_site(well).pos) < 0.1)
			if granary_frame >= 0:
				var a = m.sites.get_site(granary_frame).pos
				var b = m.sites.get_site(well_frame).pos if well_frame >= 0 else a
				_focus_on((a + b) * 0.5, 18.0)
			_next()
		3:
			if _wait(2500): return false
			_shot("granero_03_a_medio_hacer.png")
			# Poner un pozo: el agua de abajo pintada; el fantasma verde tierra adentro y rojo en la costa
			m.build_tool.set_active(true, "pozo")
			var soil_view = load("res://src/world/soil_view.gd")
			_check("al elegir el pozo se pinta el agua de abajo", int(soil_view.view) == 3, "capa %d" % int(soil_view.view))
			var good := _spot("pozo", m.sites.get_site(granary).pos, 4, 80)
			m.build_tool.ghost_pos = good
			_focus_on(good, 60.0)
			_next()
		4:
			if _wait(2500): return false
			_check("el fantasma sale verde donde hay agua dulce", m.build_tool.valid, m.build_tool.why_not)
			_shot("granero_04_poner_pozo_bien.png")
			# A la orilla del mar: salobre
			var shore := Vector3.INF
			var from: Vector3 = m.sites.get_site(granary).pos
			for r in range(10, 400, 4):
				for k in 24:
					var q: Vector3 = from + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(r)
					if t.is_water(q.x, q.z): continue
					if float(t.soil_at(q.x, q.z).salt) > 0.5 and float(t.soil_at(q.x, q.z).groundwater) > 0.3:
						shore = q
						break
				if shore != Vector3.INF: break
			m.build_tool.ghost_pos = shore
			_focus_on(shore, 45.0)
			_next()
		5:
			if _wait(2500): return false
			var why: String = m.build_tool.why_not
			_check("en la costa sale rojo y dice por qué", not m.build_tool.valid and "salobre" in why, why)
			_shot("granero_05_poner_pozo_costa.png")
			m.build_tool.set_active(false)
			var soil_view = load("res://src/world/soil_view.gd")
			_check("al salir, el suelo vuelve a como estaba", int(soil_view.view) == 0, "capa %d" % int(soil_view.view))
			# Vaciamos una pila del granero para que los peones vayan a llenarla, y a esperar el saco
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == granary and m.stocks.piles[i].tipo == "queso": m.stocks.piles[i].n = 0
			clock.running = true
			clock.set_speed(5.0)
			_next()
		6:
			if sack_who == null:
				for p in m.people.all():
					if p.walking and p.carry_n >= 6 and p.carry in m.sites.BUILDINGS.granero.almacena and int(p.job) == granary:
						sack_who = p
						break
				if sack_who == null:
					if _wait(120000): return false
					_check("un despensero lleva comida al granero", false, "no salió ninguno en 2 minutos")
					fase = 8
					return false
				clock.set_speed(1.0)   # sigue caminando: la cámara lo acompaña de costado
				t0 = Reloj.ms()
				return false
			var h: Vector3 = sack_who.heading
			if h.length() > 0.1: m.camera_rig.yaw = atan2(h.x, h.z) + PI * 0.5   # de costado: se ve el hombro
			_focus_on(sack_who.position, 7.0)
			if _wait(2500): return false
			clock.set_speed(0.0)
			var body: Dictionary = m.people_view._near.get(sack_who.id, {})
			var sh = body.get("hombro")
			var on_shoulder: bool = (sh != null and sh.visible and sh.mesh != null) or int(sack_who.barrow) == granary
			_check("un despensero lleva comida al granero, al hombro o en la carretilla", on_shoulder, "%s, %d %s · al hombro: %s · de cerca: %s" % [sack_who.name, sack_who.carry_n, sack_who.carry, str(on_shoulder), str(not body.is_empty())])
			_shot("granero_06_saco.png")
			_focus_on(sack_who.position, 3.2)   # bien de cerca, de costado
			t0 = Reloj.ms()
			fase = 61
			return false
		61:
			if _wait(1200): return false
			_shot("granero_06b_saco_cerca.png")
			fase = 7
		7:
			m.site_card.select(granary)
			_focus_on(m.sites.get_site(granary).pos, 16.0)
			_next()
		8:
			if _wait(1500): return false
			if m.site_card._panel.visible:
				var rows: PackedStringArray = []
				var labels: Dictionary = m.site_card._store_n.get("granero", {})
				for k in labels: rows.append("%s %s" % [k, labels[k].text])
				_check("el panel del granero tiene una fila por comida", rows.size() == m.sites.BUILDINGS.granero.almacena.size() and m.site_card._store_total.visible, m.site_card._store_total.text + " · " + ", ".join(rows))
				_shot("granero_07_panel.png")
				# La tanda de almacenes: los dos círculos (hasta dónde va a buscar, y lo que se pudre), de lejos
				var gid := int(m.site_card.selected)
				_focus_on(m.sites.get_site(gid).pos, 170.0)
				_next()
				return false
			print("GRANERO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
		9:
			if _wait(1500): return false
			_check("los dos círculos del granero", m.site_card._zone.visible and m.site_card._reach2.visible)
			_shot("granero_08_circulos.png")
			print("GRANERO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
