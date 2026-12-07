extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El cementerio y la fosa común en el juego (paso 11.5·4b; docs/referencias/fase11/vida_7_cementerio.jpg,
## paneles 1 a 3): se traza arrastrando un rectángulo (se ajusta a la grilla de tumbas); en obra, las
## estacas con la soga y el muro que se levanta tramo a tramo; terminado, el muro con la tranquera; las
## tumbas frescas y asentadas; la fosa común que se llena y se tapa. Y se guarda.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_cementerio.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/cementerio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var cem := -1
var pit := -1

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
func _cem():
	return load("res://src/work/cemetery.gd")
func _count(id: int, piece: String) -> int:
	var r = m.cemetery_view.root_of(id)
	if r == null: return 0
	var n := 0
	for c in r.get_children():
		if String(c.scene_file_path).get_file().get_basename() == piece: n += 1
	return n

## Un lugar para un rectángulo de `w` × `d`: el primero que la herramienta acepta, en anillos.
func _trace_spot(cols: int, rows: int, r0: int, r1: int) -> Dictionary:
	var sz: Vector2 = _cem().size_of(cols, rows)
	for ring in range(r0, r1, 3):
		for k in 20:
			var a: Vector3 = t.spawn + Vector3(cos(k * TAU / 20.0 + 0.3), 0, sin(k * TAU / 20.0 + 0.3)) * float(ring)
			var tr: Dictionary = m.build_tool.trace_from(a, a + Vector3(sz.x, 0, sz.y), m.build_tool.yaw)
			if m.build_tool.check_trace(tr) == "": return tr
	return {}

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false   # cuenta como falla (el revisor)
	match fase:
		0:
			m = current_scene
			if m == null or not "cemetery_view" in m or m.cemetery_view == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.build_tool.set_active(true, "cementerio")
			m.build_tool.yaw = 0.0
			var tr := _trace_spot(6, 2, 18, 80)
			_check("hay lugar para trazarlo", not tr.is_empty())
			if tr.is_empty():
				quit()
				return false
			m.build_tool.trace = tr
			cem = m.build_tool.place_trace()
			m.build_tool.set_active(false)
			var s = m.sites.get_site(cem)
			_check("se traza ajustado a la grilla", cem >= 0 and int(s.columnas) == 6 and int(s.filas) == 2, "%d × %d" % [int(s.columnas), int(s.filas)])
			_check("pide lo de su muro", m.sites.pide_of(s) == _cem().spec(6, 2).pide, str(m.sites.pide_of(s)))
			# La obra: las estacas
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s) * 0.1
			m.sites.changed.emit(cem)
			m.camera_rig.yaw = float(s.yaw) + 0.6
			_focus_on(s.pos, 16.0)
			_next()
		1:
			if _wait(1500): return false
			_check("en obra, primero las estacas", _count(cem, "estaca_cementerio") > 8 and _count(cem, "muro_cementerio") == 0)
			_shot("cementerio_01_estacas.png")
			var s = m.sites.get_site(cem)
			s.trabajo = m.sites.work_of(s) * 0.6
			m.sites.changed.emit(cem)
			_next()
		2:
			if _wait(1500): return false
			var walls := _count(cem, "muro_cementerio")
			_check("el muro a medio levantar", walls > 3 and _count(cem, "tranquera_cementerio") == 0, "%d tramos" % walls)
			_shot("cementerio_02_muro.png")
			var s = m.sites.get_site(cem)
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(cem)
			_next()
		3:
			if _wait(1500): return false
			_check("terminado: el muro entero y la tranquera", _count(cem, "tranquera_cementerio") == 1 and _count(cem, "estaca_cementerio") == 0 and _count(cem, "esquina_cementerio") == 4)
			_check("el panel", m.site_card.burial_text(m.sites.get_site(cem)) == "0 de 12 tumbas ocupadas.")
			_shot("cementerio_03_terminado.png")
			# Dos tumbas: una de hace días (asentada, con la lápida) y una de hoy (fresca, con la cruz)
			var s = m.sites.get_site(cem)
			var who: Array = m.people.all().slice(0, 2)
			var day: float = float(clock.day) + clock.hour / 24.0
			var ids: Array = []
			for p in who: ids.append(p.id)
			for p in who: m.people_sim.die(p, "vejez")
			m.deaths.bury(int(ids[0]), 0, day - 10.0)
			m.deaths.bury(int(ids[1]), 1, day)
			s.tumbas[0] = int(ids[0])
			s.tumbas[1] = int(ids[1])
			m.sites.changed.emit(cem)
			_focus_on(m.sites.get_site(cem).pos, 9.0)
			_next()
		4:
			if _wait(1500): return false
			var r = m.cemetery_view.root_of(cem)
			var looks: Array = []
			for c in r.get_children():
				if String(c.scene_file_path).get_file().get_basename() != "tumba": continue
				for part in ["Fosa", "Fresca", "Asentada"]:
					var n = c.find_child(part, true, false)
					if n and n.visible: looks.append(part)
			looks.sort()
			_check("las tumbas: una asentada y una fresca", looks == ["Asentada", "Fresca"], str(looks))
			_check("los cuerpos enterrados ya no se ven", m.bodies_view.body_of(int(m.sites.get_site(cem).tumbas[0])) == null)
			_shot("cementerio_04_tumbas.png")
			# La fosa común
			m.build_tool.set_active(true, "fosa")
			var placed := -1
			for ring in range(16, 70, 3):
				for k in 16:
					var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 16.0 + 1.1), 0, sin(k * TAU / 16.0 + 1.1)) * float(ring)
					if placed < 0 and m.build_tool.check(q) == "": placed = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			pit = placed
			_check("hay lugar para la fosa", pit >= 0)
			var f = m.sites.get_site(pit)
			f.llego = m.sites.pide_of(f).duplicate()
			f.trabajo = m.sites.work_of(f)
			f.estado = "lista"
			f["cuerpos"] = 10
			m.sites.changed.emit(pit)
			m.camera_rig.yaw = float(f.yaw) + 0.5
			_focus_on(f.pos, 8.0)
			_next()
		5:
			if _wait(1500): return false
			var e: Dictionary = m.sites_view._nodes.get(pit, {})
			var b = e.get("building")
			var shown: Array = []
			for k in 3:
				var n = b.find_child("Lleno_%d" % (k + 1), true, false) if b else null
				if n and n.visible: shown.append(k + 1)
			_check("la fosa a medio llenar", shown == [1, 2], str(shown))
			_check("su panel", m.site_card.burial_text(m.sites.get_site(pit)).contains("10 de"))
			_shot("cementerio_05_fosa.png")
			m.sites.get_site(pit)["cuerpos"] = 24
			m.sites.changed.emit(pit)
			_next()
		6:
			if _wait(1200): return false
			var b = m.sites_view._nodes.get(pit, {}).get("building")
			var cover = b.find_child("Tapada", true, false) if b else null
			_check("llena, se tapa", cover != null and cover.visible)
			_shot("cementerio_06_fosa_tapada.png")
			# Se guarda
			var back = load("res://src/work/sites.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(m.sites.save_state())))
			var c2 = back.get_site(cem)
			_check("se guarda", int(c2.columnas) == 6 and int(c2.filas) == 2 and c2.tumbas.size() == 2 and int(back.get_site(pit).cuerpos) == 24)
			print("SONDA_CEMENTERIO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
