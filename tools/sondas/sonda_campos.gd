extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los campos dibujados (siembra, parte 3: docs/referencias/fase11/siembra_2_campos.jpg,
## siembra_3_cultivos.jpg y siembra_5_clima.jpg): una granja y doce campos, cada uno en un estado
## (trazado, a medio arar, sembrando, los cuatro cultivos en sus etapas, a medio cosechar, barbecho,
## seco, tardío y lo que mató el invierno), de cerca uno por uno, y después todo bajo la nieve con el
## trigo de invierno asomando. Los campos son de cuatro puntos (docs/SIEMBRA.md, sección 8): un
## rectángulo, un trapecio, un romboide y uno torcido, girados, para ver el borde recortado.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_campos.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/campos/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var farm := -1
var made: Array = []   # [nombre, id]
var shot_i := 0
var snow := -1.0

## Las figuras de los campos (las esquinas alrededor del centro, en metros, el frente primero).
const SHAPES := [
	[Vector2(-10, -10), Vector2(10, -10), Vector2(10, 10), Vector2(-10, 10)],
	[Vector2(-13, -9), Vector2(13, -9), Vector2(7, 9), Vector2(-7, 9)],
	[Vector2(-13, -8), Vector2(7, -8), Vector2(13, 8), Vector2(-7, 8)],
	[Vector2(-10, -11), Vector2(12, -7), Vector2(9, 11), Vector2(-12, 8)],
]
const CASES := ["trazado", "medio_arado", "sembrando", "trigo_joven", "habas_flor", "trigo_cosechando", "nabo_maduro", "lino_flor", "barbecho", "seco", "tardio", "muerto"]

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

func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = center + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _cells(f: Dictionary) -> int:
	return int(load("res://src/work/farming.gd").cell_count(f))

## Un lugar para la figura `k` (girada `ang`) cerca de `near`: sus cuatro esquinas, o [] si no hay.
func _quad_spot(near: Vector3, k: int, ang: float, scale: float = 1.0) -> Array:
	var ground := func(p: Vector3) -> String:
		if t.is_water(p.x, p.z) or t.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
		if t.slope_deg(p.x, p.z) > 10.0: return "mucha pendiente"
		return ""
	var blockers: Array = [[t.spawn, 16.0, "el campamento"]]
	for s in m.sites.sites: blockers.append([s.pos, float(m.sites.BUILDINGS[s.tipo].radio) + 1.5, "una obra"])
	for i in m.harvest.nodes.size():   # árboles, rocas y matas, como la herramienta de trazar
		if not m.harvest.gone.has(i) and Vector2(m.harvest.nodes[i].pos.x - near.x, m.harvest.nodes[i].pos.z - near.z).length() < 180.0:
			blockers.append([m.harvest.nodes[i].pos, float(m.harvest.nodes[i].get("r", 0.5)) + 0.5, "lo que se cosecha"])
	var b := Basis(Vector3.UP, ang)
	for ring in range(14, 140, 3):
		for j in 32:
			var q := near + Vector3(cos(j * TAU / 32.0), 0, sin(j * TAU / 32.0)) * float(ring)
			var pts: Array = (SHAPES[k] as Array).map(func(v): return q + b * Vector3(v.x, 0.0, v.y) * scale)
			if m.fields.check_quad(pts, ground, blockers) == "": return pts
	return []

## Lo que cuesta rehacer un campo en cada franja: [peor y promedio arando de a 4 celdas, al cambiar la
## mata, peor cosechando, matas en pie, matas en total].
func _measure(id: int) -> Array:
	var bf: Dictionary = m.fields.get_field(id)
	var n := _cells(bf)
	var worst := 0.0
	var total := 0.0
	for step in 8:
		bf.work = float(step * 4) / float(n)
		var t1 := Time.get_ticks_usec()
		m.fields_view.refresh()
		var ms := float(Time.get_ticks_usec() - t1) / 1000.0
		worst = maxf(worst, ms)
		total += ms
	bf.stage = "creciendo"; bf.crop = "trigo"; bf.work = 0.0; bf.grown = 5.0
	var t2 := Time.get_ticks_usec()
	m.fields_view.refresh()
	var grown_ms := float(Time.get_ticks_usec() - t2) / 1000.0
	bf.stage = "maduro"; bf.ripe_at = float(root.get_node("/root/Clock").day)
	m.fields_view.refresh()
	var reap_worst := 0.0
	for step in 6:   # cosechar de a franjas: solo el suelo (las matas achican lo que muestran)
		bf.work = float((step + 1) * 4) / float(n)
		var t3 := Time.get_ticks_usec()
		m.fields_view.refresh()
		reap_worst = maxf(reap_worst, float(Time.get_ticks_usec() - t3) / 1000.0)
	var mm: MultiMesh = m.fields_view._nodes[id].crops.multimesh
	return [worst, total / 8.0, grown_ms, reap_worst, mm.visible_instance_count, mm.instance_count]

func _field_spot(near: Vector3, w: int, h: int) -> Vector3:
	var ground := func(p: Vector3) -> String:
		if t.is_water(p.x, p.z) or t.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
		if t.slope_deg(p.x, p.z) > 10.0: return "mucha pendiente"
		return ""
	var blockers: Array = [[t.spawn, 16.0, "el campamento"]]
	for s in m.sites.sites: blockers.append([s.pos, float(m.sites.BUILDINGS[s.tipo].radio) + 1.5, "una obra"])
	for ring in range(14, 140, 3):
		for k in 32:
			var q := near + Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * float(ring)
			if m.fields.check(q, 0.0, w, h, ground, blockers) == "": return q
	return Vector3.INF

## Pone el campo `f` en el estado del caso (a mano, como lo dejaría la simulación).
func _setup(name: String, f: Dictionary, now: float) -> void:
	match name:
		"medio_arado": f.work = 0.5
		"sembrando":
			f.stage = "arado"
			f.work = 0.45
		"trigo_joven":
			f.crop = "trigo"; f.stage = "creciendo"; f.grown = 1.6
		"habas_flor":
			f.crop = "habas"; f.stage = "creciendo"; f.grown = 5.0
		"trigo_cosechando":
			f.crop = "trigo"; f.stage = "maduro"; f.ripe_at = now; f.work = 0.5
		"nabo_maduro":
			f.crop = "nabo"; f.stage = "maduro"; f.ripe_at = now
		"lino_flor":
			f.crop = "lino"; f.stage = "creciendo"; f.grown = 5.0
		"barbecho":
			f.plan = ["barbecho", "nabo", "habas"]; f.history = ["nabo"]
		"seco":
			f.crop = "trigo"; f.stage = "creciendo"; f.grown = 6.0; f.health = 0.3
		"tardio":
			f.crop = "trigo"; f.stage = "maduro"; f.ripe_at = now - 5.0
		"muerto":
			f.history = ["habas"]; f.rest = true

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	if snow >= 0.0:   # la nieve, a mano: el clima la recalcula cada cuadro
		m.weather.state.snow = snow
		m.weather.publish()
	match fase:
		0:
			m = current_scene
			if m == null or not "fields_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			var q := _spot("granja", t.spawn, 30, 120)
			_check("hay lugar para una granja", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "granja"
			farm = m.build_tool.place_at(q)
			var s = m.sites.get_site(farm)
			s.llego = m.sites.BUILDINGS["granja"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["granja"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(farm)
			var now: float = float(clock.day) + clock.hour / 24.0
			for name in CASES:
				var k: int = made.size()
				var pts := _quad_spot(q, k % SHAPES.size(), 0.35 * k)
				if pts.is_empty(): break
				var id: int = m.fields.add_quad(pts.map(func(p): return Vector3(p.x, t.ground_height(p.x, p.z), p.z)))
				var f: Dictionary = m.fields.get_field(id)
				_setup(name, f, now)
				made.append([name, id])
				if name == "muerto": m.fields.lost.emit(id, "habas")
			_check("los doce campos tienen lugar", made.size() == CASES.size(), "%d" % made.size())
			m.fields_view.refresh()
			_focus_on(q, 70.0)
			_next()
		1:
			if _wait(3000): return false
			_shot("campos_00_todos.png")
			# El pasto se saca de lo arado y queda en lo trazado
			var plowed: Dictionary = m.fields.get_field(made[1][1])   # a medio arar: en lo arado no queda pasto; en lo que falta, sí
			var cells_n := _cells(plowed)
			var done_cells := int(round(float(plowed.work) * cells_n))
			var on_plowed := 0
			var on_meadow := 0
			var sh: Dictionary = load("res://src/work/farming.gd").shape(plowed)
			for n in cells_n:
				if (sh.partial as Dictionary).has(sh.cells[n]): continue   # la que corta el borde: el círculo sale al pasto de afuera
				var c: Vector3 = m.fields.strip_spot(plowed, n - done_cells)
				var g: int = m.grass.grass_in(Vector2(c.x, c.z), 1.8)
				if n < done_cells: on_plowed += g
				else: on_meadow += g
			_check("el pasto se sacó de lo arado y quedó en lo que falta arar", on_plowed == 0 and on_meadow > 0, "matas en lo arado %d · en lo que falta %d" % [on_plowed, on_meadow])
			var nodes := 0
			for c in m.fields_view.get_children(): nodes += 1
			_check("cada campo tiene su dibujo", nodes == made.size(), "%d" % nodes)
			var crops := 0
			for c in m.fields_view.find_children("Matas_*", "MultiMeshInstance3D", true, false):
				crops += (c as MultiMeshInstance3D).multimesh.instance_count
			_check("hay matas en los campos sembrados", crops > 1000, "%d" % crops)
			print("FPS con los doce campos: %d" % Engine.get_frames_per_second())
			shot_i = 0
			_next()
		2:
			if shot_i >= made.size():
				fase = 4
				return false
			var f: Dictionary = m.fields.get_field(made[shot_i][1])
			m.camera_rig.yaw = 0.35
			_focus_on(Vector3(f.pos), 24.0)
			t0 = Reloj.ms()
			fase = 3
		3:
			if _wait(1600): return false
			_shot("campos_%02d_%s.png" % [shot_i + 1, made[shot_i][0]])
			shot_i += 1
			fase = 2
		4:
			# Lo del revisor: no se construye encima de un campo, y al quitarlo vuelve el pasto
			var pf: Dictionary = m.fields.get_field(made[1][1])
			var done_cells := int(round(float(pf.work) * _cells(pf)))
			m.build_tool.tipo = "choza"
			var why: String = m.build_tool.check(Vector3(pf.pos))
			_check("no se construye encima de un campo", "campo" in why, why)
			m.fields.remove(made[1][1])
			m.fields_view.refresh()
			var back := 0
			for n in done_cells:
				var c: Vector3 = m.fields.strip_spot(pf, n - done_cells)
				back += m.grass.grass_in(Vector2(c.x, c.z), 1.8)
			_check("quitado el campo, el pasto vuelve a lo que estaba arado", back > 0, "%d matas" % back)
			# Lo que cuesta rehacer un campo grande en cada franja (la sospecha del revisor): uno de 10 × 10
			# que se ara de a 4 celdas
			var big_at := _field_spot(Vector3(m.fields.get_field(made[0][1]).pos), 10, 10)
			if big_at != Vector3.INF:
				var bid: int = m.fields.add(big_at, 0.0, 10, 10)
				var r: Array = _measure(bid)
				print("REHACER un campo de 10 × 10: arando, peor %.1f ms (promedio %.1f) · al cambiar la mata (2.400) %.1f ms · cosechando una franja, peor %.1f ms (%d de %d en pie)" % r)
				_check("arar y cosechar de a franjas cuesta poco", float(r[0]) < 25.0 and float(r[3]) < 25.0, "%.1f / %.1f ms" % [r[0], r[3]])
				_check("lo cosechado deja de verse", int(r[4]) > 0 and int(r[4]) < int(r[5]) and absf(float(r[4]) / int(r[5]) - 0.76) < 0.05, "%d de %d" % [r[4], r[5]])
				m.fields.remove(bid)
			# Y uno torcido del mismo tamaño, con sus celdas cortadas por el borde (el revisor)
			var big_quad := _quad_spot(Vector3(m.fields.get_field(made[0][1]).pos), 3, 0.5, 1.85)
			if not big_quad.is_empty():
				var qid: int = m.fields.add_quad(big_quad.map(func(p): return Vector3(p.x, t.ground_height(p.x, p.z), p.z)))
				var qf: Dictionary = m.fields.get_field(qid)
				var r2: Array = _measure(qid)
				print("REHACER un campo torcido de %d celdas (%d cortadas por el borde): arando, peor %.1f ms (promedio %.1f) · al cambiar la mata %.1f ms · cosechando una franja, peor %.1f ms" % ([_cells(qf), (load("res://src/work/farming.gd").shape(qf).partial as Dictionary).size()] + r2.slice(0, 4)))
				_check("el torcido también cuesta poco", float(r2[0]) < 25.0 and float(r2[3]) < 25.0, "%.1f / %.1f ms" % [r2[0], r2[3]])
				m.fields.remove(qid)
			# El invierno: todo bajo la nieve y el trigo de invierno asomando
			var f: Dictionary = m.fields.get_field(made[3][1])
			f.grown = 2.4
			snow = 0.75
			m.fields_view.refresh()
			_focus_on(Vector3(f.pos), 22.0)
			_next()
		5:
			if _wait(2500): return false
			_shot("campos_20_trigo_bajo_la_nieve.png")
			print("SONDA_CAMPOS ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
