extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La carbonera en el juego (7-dic; referencia docs/referencias/carbonera/carbonera_1.jpg; Charcoal): terminada junto
## al campamento, con un carbonero y leña a mano. Apila la leña (se ve el cono), la tapa y la prende (se ve el
## montículo tapado, humeando), arde con su propio reloj, la abre y rastrilla el carbón a su pila (se ve abierta).
## La leña cuadra: doce atados dan seis bolsas. Fotos: apilando, tapada con humo, abierta, y el armazón.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_carbonera.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/carbonera/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var kiln_id := -1
var frame_id := -1
var worker = null
var wood0 := 0
var saw := {}
var shot_stack := false
var shot_lit := false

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
func _now() -> float: return float(clock.day) * 24.0 + clock.hour
func _site(): return m.sites.get_site(kiln_id)
func _phase() -> String:
	var s = _site()
	if s.has("arde_hasta"): return "ardiendo" if _now() < float(s.arde_hasta) else "hecha"
	return "lista" if int(s.get("carga", 0)) >= 12 else "cargando"
## La etapa que se ve: el nodo Etapa_* visible del modelo
func _stage_shown() -> String:
	var e: Dictionary = m.sites_view._nodes.get(kiln_id, {})
	var b = e.get("building")
	if b == null: return "?"
	var out := ""
	for k in ["vacia", "cono", "tapada", "abierta"]:
		var n = b.find_child("Etapa_" + k, true, false)
		if n and n.visible: out += k
	return out
func _smoking() -> bool:
	var e: Dictionary = m.sites_view._nodes.get(kiln_id, {})
	return e.has("smoke") and e.smoke.emitting
func _coal_own() -> int:
	for p in m.stocks.piles: if int(p.get("obra", -1)) == kiln_id and String(p.tipo) == "carbon": return int(p.n)
	return 0
func _look() -> void:
	var s = _site()
	m.camera_rig.yaw = float(s.yaw) + 0.5
	m.camera_rig.focus(s.pos, 13.0)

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
			kiln_id = _place("carbonera", 24)
			_check("hay lugar para la carbonera", kiln_id >= 0)
			if kiln_id < 0: quit(); return false
			var s = _site()
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = float(m.sites.work_of(s))
			s.estado = "lista"
			m.sites.set_cupo(kiln_id, 1)
			s["auto"] = false
			m.sites.changed.emit(kiln_id)
			frame_id = _place("carbonera", 44)   # el armazón: otra, a medio hacer
			if frame_id >= 0:
				var f = m.sites.get_site(frame_id)
				f.llego = m.sites.pide_of(f).duplicate()
				f.trabajo = float(m.sites.work_of(f)) * 0.25
				m.sites.set_cupo(frame_id, 0)
				m.sites.changed.emit(frame_id)
			m.build_tool.tipo = keep
			var own: Array = m.stocks.piles.filter(func(p): return int(p.get("obra", -1)) == kiln_id)
			_check("con su pila de carbón", own.map(func(p): return String(p.tipo)).has("carbon"), str(own.map(func(p): return String(p.tipo))))
			_loose_pile("leña", 20, s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(4.5, 0.0, 3.5))   # 12 para el montículo y la reserva de las casas
			wood0 = 20
			if frame_id >= 0:
				var f = m.sites.get_site(frame_id)
				m.camera_rig.yaw = float(f.yaw) + 0.5
				m.camera_rig.focus(f.pos, 12.0)
			t0 = Reloj.ms()
			fase = 20
		1:
			if worker == null:
				for p in m.people.all(): if p.job == kiln_id: worker = p
			var ph := _phase()
			saw[ph] = true
			if not shot_stack and int(_site().get("carga", 0)) >= 4 and worker != null and String(worker.current_step().get("k", "")) == "carbonera":
				shot_stack = true
				clock.running = false
				_check("apilando, se ve el cono", _stage_shown() == "cono", _stage_shown())
				_look()
				t0 = Reloj.ms()
				fase = 10
				return false
			if ph == "ardiendo" and not shot_lit:
				shot_lit = true
				clock.running = false
				_check("tapada, se ve el montículo y humea", _stage_shown() == "tapada" and _smoking(), "%s, humo %s" % [_stage_shown(), str(_smoking())])
				_look()
				t0 = Reloj.ms()
				fase = 11
				return false
			if _coal_own() < 6 and _wait(240000): return false
			clock.running = false
			_check("tiene carbonero", worker != null)
			_check("pasó por apilar, prender, arder y abrir", saw.has("cargando") and saw.has("lista") and saw.has("ardiendo") and saw.has("hecha"), str(saw.keys()))
			_check("da seis bolsas de carbón", _coal_own() == 6, "%d" % _coal_own())
			_check("con doce atados de leña", int(m.stocks.used.get("leña", 0)) >= 12, "%d" % int(m.stocks.used.get("leña", 0)))
			var hands := 0
			for p in m.people.all(): if p.carry == "leña": hands += p.carry_n
			var wood_now := 0
			for p in m.stocks.piles: if String(p.tipo) == "leña": wood_now += int(p.n)
			_check("la leña cuadra", wood_now + hands + int(_site().get("carga", 0)) + 12 >= wood0 - 2 and _coal_own() * 2 == 12, "pilas %d, manos %d, montículo %d" % [wood_now, hands, int(_site().get("carga", 0))])
			_check("abierta, se ve el carbón rastrillado", _stage_shown() == "abierta" and not _smoking(), "%s, humo %s" % [_stage_shown(), str(_smoking())])
			clock.hour = 10.0
			m.atmosphere.apply_hour(10.0)
			var s = _site()
			m.camera_rig.yaw = float(s.yaw) - 0.7
			m.camera_rig.focus(s.pos, 12.0)
			_next()
		2:
			if _wait(900): return false
			_shot("carbonera_03_abierta.png")
			print("CARBONERA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
		20:   # la foto del armazón; después arranca el reloj
			if _wait(900): return false
			if frame_id >= 0: _shot("carbonera_04_armazon.png")
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(5.0)
			t0 = Reloj.ms()
			fase = 1
		10:   # apilando
			if _wait(900): return false
			_shot("carbonera_01_apilando.png")
			clock.running = true
			fase = 1
		11:   # tapada y humeando; después, que termine de arder ya (la prueba no espera las 12 horas)
			if _wait(1500): return false
			_shot("carbonera_02_tapada.png")
			_site()["arde_hasta"] = _now() + 0.3
			clock.running = true
			fase = 1
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
