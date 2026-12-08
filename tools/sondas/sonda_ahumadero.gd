extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El ahumadero en el juego (7-dic; docs/ALDEANOS.md 5.45; referencia docs/referencias/ahumadero/ahumadero_1.jpg):
## terminado junto al campamento, con un ahumador, carne y pescado fresco a mano y leña. Ahuma primero lo que más se
## pudre (el pescado), da carne y pescado ahumados, gasta la leña del fuego, las raciones cuadran (lo fresco que entra
## es lo ahumado que sale) y, sin carne ni pescado, dice por qué espera. Fotos: de frente con su trabajador, de costado,
## y el armazón (la obra a medio hacer, la etapa 2 de la referencia).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_ahumadero.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/ahumadero/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var smoke_id := -1
var frame_id := -1
var worker = null
var first_kind := ""
var base := {}
var food0 := 0
var gran_id := -1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _made(kind: String) -> int:
	return int(m.stocks.produced.get(kind, 0)) - int(base.get(kind, 0))
## Lo que hay de carne y pescado, frescos y ahumados, en total: pilas, manos, lo comido y lo podrido (sin casas, no hay despensas).
## Cuadra contra lo del principio porque cada tanda saca tanto como entra (n_de == n_a).
func _food_total() -> int:
	var n := 0
	for k in ["carne", "pescado_fresco", "carne_ahumada", "pescado_ahumado"]:
		n += int(m.stocks.amount(k)) + int(m.stocks.eaten.get(k, 0)) + int(m.stocks.spoiled.get(k, 0))
		for p in m.people.all():
			if p.carry == k: n += p.carry_n
	return n
func _place(tipo: String, ring0: int) -> int:
	m.build_tool.tipo = tipo
	for ring in range(ring0, 120, 4):
		for j in 24:
			var q: Vector3 = t.spawn + Vector3(cos(j * TAU / 24.0 + 0.3), 0, sin(j * TAU / 24.0 + 0.3)) * float(ring)
			if m.build_tool.check(q) == "": return int(m.build_tool.place_at(q))
	return -1
func _loose_pile(kind: String, n: int, at: Vector3) -> int:
	at.y = t.ground_height(at.x, at.z)
	var pile: int = m.stocks.add_pile(kind, Transform3D(Basis(), at), at + Vector3(-1.2, 0, 0))
	m.camp_view.add_pile(pile, kind, Transform3D(Basis(), at))
	m.stocks.deposit_at(pile, kind, n)
	m.stocks.harvested(kind, n)
	return pile

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "build_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			var keep: String = m.build_tool.tipo
			smoke_id = _place("ahumadero", 24)
			_check("hay lugar para el ahumadero", smoke_id >= 0)
			if smoke_id < 0: quit(); return false
			var s = m.sites.get_site(smoke_id)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = float(m.sites.work_of(s))
			s.estado = "lista"
			m.sites.set_cupo(smoke_id, 1)
			s["auto"] = false
			m.sites.changed.emit(smoke_id)
			# El armazón: otro, a medio hacer (todo el material y un cuarto del trabajo: la etapa 2)
			frame_id = _place("ahumadero", 40)
			if frame_id >= 0:
				var f = m.sites.get_site(frame_id)
				f.llego = m.sites.pide_of(f).duplicate()
				f.trabajo = float(m.sites.work_of(f)) * 0.25
				m.sites.set_cupo(frame_id, 0)
				m.sites.changed.emit(frame_id)
			m.build_tool.tipo = keep
			var own: Array = m.stocks.piles.filter(func(p): return int(p.get("obra", -1)) == smoke_id)
			_check("con sus dos pilas: carne y pescado ahumados", own.map(func(p): return String(p.tipo)).has("carne_ahumada") and own.map(func(p): return String(p.tipo)).has("pescado_ahumado"), str(own.map(func(p): return String(p.tipo))))
			# Lo que pide, a mano: carne y pescado fresco (como si los hubieran traído el cazador y el pescador) y leña
			var c: Vector3 = s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(6.0, 0.0, 3.0)
			_loose_pile("carne", 8, c)
			_loose_pile("pescado_fresco", 8, c + Vector3(0.0, 0.0, 2.5))
			_loose_pile("leña", 10, c + Vector3(0.0, 0.0, 5.0))
			for k in ["carne_ahumada", "pescado_ahumado", "carne", "pescado_fresco"]: base[k] = int(m.stocks.produced.get(k, 0))
			food0 = _food_total()
			if frame_id >= 0:   # la foto del armazón, antes de que corra el reloj (si no, los peones lo terminan)
				var f = m.sites.get_site(frame_id)
				m.camera_rig.yaw = float(f.yaw) + 0.5
				m.camera_rig.focus(f.pos, 14.0)
			t0 = Reloj.ms()
			fase = 20
		1:
			# El primero que ahuma: el pescado (se pudre antes: dura 2 días, la carne 3)
			if first_kind == "" and _made("pescado_ahumado") + _made("carne_ahumada") > 0:
				first_kind = "pescado_ahumado" if _made("pescado_ahumado") > 0 else "carne_ahumada"
			if worker == null:
				for p in m.people.all(): if p.job == smoke_id: worker = p
			if worker != null and not has_meta("foto_trabajo") and String(worker.current_step().get("k", "")) == "taller":
				set_meta("foto_trabajo", true)
				clock.running = false
				var s = m.sites.get_site(smoke_id)
				m.camera_rig.yaw = float(s.yaw) + 0.5
				m.camera_rig.focus(s.pos, 14.0)
				t0 = Reloj.ms()
				fase = 10
				return false
			if (_made("pescado_ahumado") <= 0 or _made("carne_ahumada") <= 0) and _wait(200000): return false
			clock.running = false
			_check("tiene ahumador", worker != null)
			_check("ahuma primero el pescado (se pudre antes)", first_kind == "pescado_ahumado", first_kind)
			_check("da pescado ahumado", _made("pescado_ahumado") > 0, "%d" % _made("pescado_ahumado"))
			_check("y carne ahumada", _made("carne_ahumada") > 0, "%d" % _made("carne_ahumada"))
			_check("gasta la leña del fuego", int(m.stocks.used.get("leña", 0)) > 0 or int(m.sites.burned) > 0)
			_check("las raciones cuadran (lo fresco que entra es lo ahumado que sale)", _food_total() == food0, "%d contra %d" % [_food_total(), food0])
			_check("lo ahumado es comida", m.stocks.is_food("carne_ahumada") and m.stocks.is_food("pescado_ahumado"))
			_next()
		2:
			# Sin carne ni pescado fresco en ninguna pila: espera y dice por qué
			for i in m.stocks.piles.size():
				if String(m.stocks.piles[i].tipo) in ["carne", "pescado_fresco"]: m.stocks.piles[i].n = 0
			if worker:
				worker.plan = []
				worker.step = 0
			clock.running = true
			_next()
		3:
			# Hasta que vuelva a su puesto (puede estar comiendo o tomando agua): ahí dice por qué espera
			var why: String = ""
			if worker:
				for st in worker.plan: why += String(st.get("que", "")) + " | "
			if not why.contains("espera en su puesto") and _wait(40000): return false
			_check("sin carne ni pescado, espera y dice por qué", why.contains("no hay carne ni pescado fresco en las pilas"), why)
			clock.running = false
			clock.hour = 10.0   # de día, para la foto
			m.atmosphere.apply_hour(10.0)
			_next()
		4:
			var s = m.sites.get_site(smoke_id)
			m.camera_rig.yaw = float(s.yaw) - 0.9
			m.camera_rig.focus(s.pos, 12.0)
			_next()
		5:
			if _wait(900): return false
			_shot("ahumadero_02_costado.png")
			# Lo ahumado en el granero (7-dic): sus dos pilas nuevas, en el costado derecho, cargadas
			var keep: String = m.build_tool.tipo
			gran_id = _place("granero", 64)   # lejos de los ahumaderos (si no, tapan la foto)
			m.build_tool.tipo = keep
			_check("hay lugar para un granero", gran_id >= 0)
			if gran_id < 0:
				print("AHUMADERO: %d fallas" % (fails))
				quit()
				return false
			var g = m.sites.get_site(gran_id)
			g.llego = m.sites.pide_of(g).duplicate()
			g.trabajo = float(m.sites.work_of(g))
			g.estado = "lista"
			m.sites.set_cupo(gran_id, 0)
			m.sites.changed.emit(gran_id)
			var got := []
			for i in m.stocks.piles.size():
				var p: Dictionary = m.stocks.piles[i]
				if int(p.get("obra", -1)) == gran_id and String(p.tipo) in ["carne_ahumada", "pescado_ahumado"]:
					m.stocks.deposit_at(i, String(p.tipo), 14)
					m.stocks.harvested(String(p.tipo), 14)
					got.append(String(p.tipo))
			got.sort()
			_check("el granero guarda lo ahumado, con su pila", got == ["carne_ahumada", "pescado_ahumado"], str(got))
			m.camera_rig.yaw = float(g.yaw) + PI * 0.8   # desde atrás: lo ahumado va en las esquinas de atrás (el revisor: al costado tapaba las carretillas)
			m.camera_rig.focus(g.pos, 11.0)
			_next()
		6:
			if _wait(900): return false
			_shot("ahumadero_04_granero.png")
			print("AHUMADERO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
		20:   # la foto del armazón; después arranca el reloj
			if _wait(900): return false
			if frame_id >= 0:
				_shot("ahumadero_03_armazon.png")
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(5.0)
			t0 = Reloj.ms()
			fase = 1
		10:   # la foto con el ahumador trabajando; después sigue
			if _wait(900): return false
			_shot("ahumadero_01_trabaja.png")
			clock.running = true
			fase = 1
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
