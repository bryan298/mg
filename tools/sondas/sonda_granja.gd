extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El arte de la granja en el juego (siembra, parte 3, docs/referencias/fase11/siembra_1_granja.jpg):
## la granja terminada con sus cinco pilas a distintas alturas (los nabos a medias, las habas
## llenas, dos parvas de gavillas, el grano y el lino), la de al lado a medio hacer (el armazón),
## el fantasma del menú (J) y el panel de la granja.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_granja.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/granja/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var farm := -1
var frame := -1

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
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			var q := _spot("granja", t.spawn, 30, 110)
			_check("hay lugar para una granja", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			farm = _place("granja", q, 1.0)
			# Las pilas a distintas alturas, como el panel 4 de la referencia
			var fill := {"nabo": 0.5, "habas": 1.0, "gavilla": 0.5, "grano": 0.3, "lino": 1.0}
			var seen := {}
			for i in m.stocks.piles.size():
				var p: Dictionary = m.stocks.piles[i]
				if int(p.get("obra", -1)) == farm:
					p.n = maxi(1, int(round(float(p.lleno) * float(fill.get(p.tipo, 0.5)))))
					m.stocks.changed.emit(i)
					seen[p.tipo] = p.n
			_check("la granja tiene sus cinco pilas", seen.size() == 5, str(seen))
			var models := 0
			for c in m.camp_view.get_children():
				for kind in ["nabo", "habas", "gavilla", "grano", "lino"]:
					if String(c.name).begins_with("Pila_%s_" % kind): models += 1
			_check("y las cinco se dibujan con su modelo", models == 5, "%d" % models)
			var fq := _spot("granja", q, 12, 50)
			if fq != Vector3.INF: frame = _place("granja", fq, 0.3)
			_check("y otra a medio hacer al lado", frame >= 0)
			var s = m.sites.get_site(farm)
			m.camera_rig.yaw = float(s.yaw)
			_focus_on(s.pos, 18.0)
			_next()
		1:
			if _wait(2500): return false
			_shot("granja_01_terminada.png")
			_focus_on(m.sites.get_site(farm).pos, 10.0)
			_next()
		2:
			if _wait(2000): return false
			_shot("granja_02_cerca.png")
			m.camera_rig.yaw = float(m.sites.get_site(farm).yaw) + PI * 0.75   # de atrás: el pajar y el barril
			_focus_on(m.sites.get_site(farm).pos, 12.0)
			_next()
		3:
			if _wait(2000): return false
			_shot("granja_03_atras.png")
			if frame >= 0:
				var fs = m.sites.get_site(frame)
				m.camera_rig.yaw = float(fs.yaw)
				_focus_on(fs.pos, 14.0)
			_next()
		4:
			if _wait(2500): return false
			if frame >= 0: _shot("granja_04_a_medio_hacer.png")
			# El menú: la granja con su tecla y el fantasma
			m.build_tool.set_active(true, "granja")
			var good := _spot("granja", m.sites.get_site(farm).pos, 14, 80)
			m.build_tool.ghost_pos = good
			_focus_on(good, 22.0)
			_next()
		5:
			if _wait(2000): return false
			_check("el fantasma de la granja sale verde en un lugar libre", m.build_tool.valid, m.build_tool.why_not)
			_shot("granja_05_fantasma.png")
			m.build_tool.set_active(false)
			m.site_card.select(farm)
			_focus_on(m.sites.get_site(farm).pos, 18.0)
			_next()
		6:
			if _wait(1500): return false
			_check("el panel de la granja se abre", m.site_card._panel.visible)
			_shot("granja_06_panel.png")
			print("SONDA_GRANJA ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
