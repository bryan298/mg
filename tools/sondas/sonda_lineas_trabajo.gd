extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las líneas a los que trabajan (6-dic, pedido del usuario: como Manor Lords). Con una obra elegida, una línea
## blanca va desde la obra hasta la cabeza de cada uno de los que trabajan ahí; solo se ven, para encontrarlos.
## Pone una cabaña del leñador terminada junto al campamento con dos puestos, espera que se llenen, la elige en
## su ficha y mira: tantas líneas como trabajadores, que sigan al que camina, y que al cerrar la ficha se vayan.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_lineas_trabajo.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/lineas_trabajo/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var lodge := -1
var first_to := Vector3.INF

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

func _workers() -> Array:
	return m.people.all().filter(func(p): return int(p.job) == lodge)

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = 8   # verano: de día y sin frío
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			m.build_tool.tipo = "lenador"
			var at := Vector3.INF
			for ring in range(14, 90, 3):
				for k in 24:
					var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
					if at == Vector3.INF and m.build_tool.check(q) == "": at = q
			_check("hay lugar para la cabaña junto al campamento", at != Vector3.INF)
			if at == Vector3.INF:
				quit()
				return false
			lodge = int(m.build_tool.place_at(at))
			var s = m.sites.get_site(lodge)
			var info: Dictionary = m.sites.BUILDINGS[s.tipo]
			s.llego = info.pide.duplicate()
			s.trabajo = float(info.trabajo)
			s.estado = "lista"
			m.sites.changed.emit(lodge)
			m.sites.set_cupo(lodge, 2)
			clock.running = true
			_next()
		1:   # que se llenen los dos puestos
			if _workers().size() < 2 and _wait(60000): return false
			_check("la cabaña tiene sus dos leñadores", _workers().size() == 2, "%d" % _workers().size())
			var s = m.sites.get_site(lodge)
			m.camera_rig.yaw = 0.6
			m.camera_rig.focus(Vector3(s.pos.x, t.ground_height(s.pos.x, s.pos.z), s.pos.z), 42.0)
			_next()
		2:
			if _wait(800): return false
			_check("sin la obra elegida, no hay líneas", m.site_card.worker_lines_count() == 0)
			m.site_card.select(lodge)
			_next()
		3:
			if _wait(600): return false
			var n: int = m.site_card.worker_lines_count()
			_check("con la obra elegida, una línea por trabajador", n == _workers().size(), "%d líneas, %d trabajadores" % [n, _workers().size()])
			var segs: Array = m.site_card.worker_segments(m.sites.get_site(lodge), _workers(), func(x, z): return t.ground_height(x, z), float(clock.day))
			if not segs.is_empty(): first_to = segs[0][1]
			_shot("lineas_01_elegida.png")
			_next()
		4:   # la gente camina: la línea la sigue
			if _wait(5000): return false
			var segs: Array = m.site_card.worker_segments(m.sites.get_site(lodge), _workers(), func(x, z): return t.ground_height(x, z), float(clock.day))
			var moved: float = (segs[0][1] as Vector3).distance_to(first_to) if not segs.is_empty() and first_to != Vector3.INF else 0.0
			_check("la línea sigue al que camina", moved > 0.5, "se corrió %.1f m" % moved)
			_shot("lineas_02_siguen.png")
			m.site_card.close()
			_next()
		5:
			if _wait(400): return false
			_check("al cerrar la ficha, las líneas se van", m.site_card.worker_lines_count() == 0)
			_shot("lineas_03_cerrada.png")
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
