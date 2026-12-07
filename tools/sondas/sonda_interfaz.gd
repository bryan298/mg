extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El pase de arte del 8.2 (docs/referencias/fase8/clima_8.2.jpg): fotos de la interfaz para comparar
## con la referencia, siempre en el mismo estado: la barra de arriba (día 4 de primavera, 07:30,
## lluvia, con troncos, leña, sal y comida), tres avisos, el panel de una casa con su leña, su
## despensa y su agua, y la carta de un aldeano con frío.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_interfaz.gd -- semilla=1234 [nombre=antes]
var OUT := _fotos() + "/salmar_sondas/reinicio/interfaz/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var tag := "foto"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nombre="): tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + tag + "_" + n)
	print("FOTO ", OUT + tag + "_" + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
## Ningún aviso a la vista toca la carta abierta (8.2: con la barra nueva le tapaban el título y la cruz).
func _notices_clear_of(card: Control, what: String) -> void:
	var top := card.get_global_rect().position.y
	var low := 0.0
	var hidden := 0
	for e in m.notices.shown:
		var n: Control = e.node
		if n.visible: low = maxf(low, n.get_global_rect().end.y)
		else: hidden += 1
	_check("los avisos no tapan %s" % what, low < top, "el último aviso llega a %.0f, la carta empieza en %.0f · %d esperan escondidos" % [low, top, hidden])
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 4
			clock.hour = 7.5
			m.weather.force_now("lluvia")
			m.atmosphere.apply_hour(7.5)
			# Lo que hay, como en la referencia
			for i in m.stocks.piles.size():
				var k: String = m.stocks.piles[i].tipo
				if k == "madera": m.stocks.piles[i].n = 12
				elif k == "piedra": m.stocks.piles[i].n = 3
			# Una choza terminada junto al campamento, con su leña, su despensa y su agua
			m.build_tool.tipo = "choza"
			var spot := Vector3.INF
			for r in range(14, 80, 2):
				for k in 24:
					var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(r)
					if m.build_tool.check(q) == "":
						spot = q
						break
				if spot != Vector3.INF: break
			hut = m.build_tool.place_at(spot)
			var s = m.sites.get_site(hut)
			var info: Dictionary = m.sites.BUILDINGS["choza"]
			s.llego = info.pide.duplicate()
			s.trabajo = float(info.trabajo)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			s["lena"] = 5.0
			s["despensa"] = {"galleta": 4, "queso": 4}
			s["agua"] = 5
			var ev = root.get_node("/root/Events")
			# (el "Se mudan a la choza" y el "Se terminó la choza" los dice el juego al terminarla)
			ev.say("Se terminó la leña en la choza: adentro hace frío.", "warning")
			ev.say("Nadie trabaja en la cabaña del leñador: faltan peones.", "warning")
			_focus_on(s.pos, 24.0)
			_next()
		1:
			if _wait(2500): return false
			_check("la barra de arriba está", m.top_bar != null)
			_shot("01_barra_y_avisos.png")
			m.site_card.select(hut)
			_next()
		2:
			if _wait(2500): return false   # los retratos se dibujan de a uno
			_notices_clear_of(m.site_card._panel, "la carta de la casa")
			_shot("02_casa.png")
			m.site_card.close()
			var who = null
			for p in m.people.all():
				if p.home == hut:
					who = p
					break
			if who:
				who.needs["calor"] = 22.0   # con frío: la barra del calor en azul
				m.villager_card.select(who.id)
			_next()
		3:
			if _wait(2500): return false
			_notices_clear_of(m.villager_card._panel, "la carta del aldeano")
			_shot("03_carta.png")
			m.villager_card.close()
			_next()
		4:
			if _wait(300): return false
			var back := 0
			for e in m.notices.shown: back += 1 if (e.node as Control).visible else 0
			_check("al cerrar la carta vuelven los que esperaban", back == m.notices.shown.size(), "%d de %d" % [back, m.notices.shown.size()])
			print("INTERFAZ: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false
