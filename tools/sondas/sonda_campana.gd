extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La campana en el juego (paso 12c-3; docs/ALDEANOS.md 5.21; docs/referencias/fase12/amenazas_3_lobos.jpg,
## panel ALARM). El poste de la campana junto al campamento (foto). El jugador la toca desde su ficha: el
## más cerca corre a la soga y la toca, la campana se balancea (foto) y todos se meten en la casa más cerca
## (foto: la plaza vacía); el cazador sale. "Ya pasó": vuelven a lo suyo. Se guarda sonando.
## Desde el 8-dic no hay carpas (docs/ALDEANOS.md 5.57): sin ninguna casa el refugio de la campana es la manta, a la
## vista. Pero la campana se desbloquea con la casa comunal, que pide 2 chozas con gente (docs/AYUNTAMIENTO.md, nivel
## 1): en una partida, al ponerla, siempre hay casas. Por eso la sonda levanta dos chozas terminadas antes de ponerla
## (las sondas corren con todo desbloqueado, Sites.unlock_all). El caso sin casas (si después se demuelen), a la
## manta, lo prueba test_campana.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_campana.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/campana/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var bell := -1
var ringer = null
var swung := 0.0
var huts: Array = []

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
func _view(p: Vector3, zoom: float, turn := 0.5) -> void:
	m.camera_rig.yaw = turn
	m.camera_rig.focus(Vector3(p.x, t.ground_height(p.x, p.z), p.z), zoom)
func _outside() -> Array:
	return m.people.all().filter(func(p): return not p.hidden() and not p.in_cradle)
func _bell_node():
	var n = m.sites_view.find_child("Campana", true, false)
	return n
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Una choza terminada cerca del campamento, lejos de las otras (como en sonda_carpa); -1 si no hay lugar.
func _hut(taken: Array) -> int:
	m.build_tool.tipo = "choza"
	for ring in range(16, 90, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			var far := true
			for o in taken:
				if _flat(o, q) < 9.0: far = false
			if not far or m.build_tool.check(q) != "": continue
			taken.append(q)
			var id: int = m.build_tool.place_at(q)
			var s = m.sites.get_site(id)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(id)
			return id
	return -1

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			# Las dos chozas que pide la casa comunal, que es la que desbloquea la campana (ver arriba)
			var taken: Array = []
			huts.append(_hut(taken))
			huts.append(_hut(taken))
			_check("dos chozas terminadas", huts.size() == 2 and huts.min() >= 0, str(huts))
			m.build_tool.tipo = "campana"
			var q := Vector3.INF
			for r in range(10, 40, 2):
				for k in 12:
					var cand: Vector3 = t.spawn + Vector3(cos(k * TAU / 12.0 + 0.5), 0, sin(k * TAU / 12.0 + 0.5)) * float(r)
					if m.build_tool.check(cand) == "" and m.harvest.ids_in(cand, 3.0, "arbol", 1).is_empty():
						q = cand
						break
				if q != Vector3.INF: break
			_check("hay lugar para la campana", q != Vector3.INF)
			if q == Vector3.INF: quit(1); return false
			m.build_tool.set_active(true, "campana")
			m.build_tool.yaw = atan2(t.spawn.x - q.x, t.spawn.z - q.z)
			bell = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			var s = m.sites.get_site(bell)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(bell)
			_view(q, 9.0)
			_next()
		1:
			if _wait(2500): return false
			_shot("campana_01_poste.png")
			_check("se dibuja la campana", _bell_node() != null)
			m.site_card.select(bell)
			_next()
		2:   # el jugador la toca desde la ficha
			if _wait(800): return false
			var btn = m.site_card.find_child("TocarCampana", true, false)
			_check("la ficha tiene el botón", btn != null and btn.visible)
			if btn: btn.emit_signal("pressed")
			_check("suena", m.sites.ringing(bell))
			_next()
		3:   # el más cerca va a la soga
			for p in m.people.all():
				if String(p.current_step().get("k", "")) == "tocar_campana": ringer = p
			if ringer != null and not ringer.walking and String(ringer.current_step().get("k", "")) == "tocar_campana":
				_check("alguien la toca", true, ringer.name)
				_view(m.sites.get_site(bell).pos, 7.0, 0.9)
				t0 = Reloj.ms()
				fase = 4
				return false
			if _wait(40000): return false
			_check("alguien la toca", false)
			quit(1)
		4:
			var n = _bell_node()
			if n: swung = maxf(swung, absf(n.rotation.x))
			if _wait(1500): return false
			_shot("campana_02_suena.png")
			_check("la campana se balancea", swung > 0.2, "%.2f rad" % swung)
			_next()
		5:   # todos adentro (los bebés en brazos: van con la madre)
			if _outside().size() <= 1:   # el que toca, a lo sumo
				_check("todos adentro", true, "%d afuera" % _outside().size())
				t0 = Reloj.ms()
				fase = 6
				return false
			if _wait(60000): return false
			_check("todos adentro", false, str(_outside().map(func(p): return "%s: %s" % [p.name, str(p.current_step().get("que", ""))])))
			quit(1)
		6:   # un rato después, también el que tocó está adentro y nadie volvió a salir
			if _wait(22000): return false   # toca 14 s de juego y camina a la casa
			_check("se quedan adentro mientras suena", _outside().size() == 0, str(_outside().map(func(p): return "%s: %s" % [p.name, str(p.current_step().get("que", ""))])))
			_check("el que tocó, también", ringer == null or ringer.hidden(), str(ringer.current_step()) if ringer else "")
			var drawn: int = m.people.all().filter(func(p): return m.people_view._near.has(p.id) and (m.people_view._near[p.id].node as Node3D).visible).size()
			_check("y no se los dibuja en la puerta", drawn == 0, "%d dibujados" % drawn)
			_view(t.spawn, 22.0)
			t0 = Reloj.ms()
			fase = 60
			return false
		60:
			if _wait(800): return false
			_shot("campana_03_plaza_vacia.png")
			# Se guarda sonando
			var r = m.partidas.save_to("prueba_campana")
			_check("se guarda", r.ok)
			var snap: Dictionary = m.sites.save_state()
			var ok := false
			for o in snap.obras:
				if int(o.id) == bell: ok = o.get("suena", false) == true
			_check("sonando", ok)
			# Ya pasó
			var btn = m.site_card.find_child("TocarCampana", true, false)
			if btn: btn.emit_signal("pressed")
			_check("deja de sonar", not m.sites.ringing(bell))
			t0 = Reloj.ms()
			fase = 7
		7:   # vuelven a lo suyo
			if _outside().size() >= 5:
				_check("vuelven a lo suyo", true, "%d afuera" % _outside().size())
				print("SONDA_CAMPANA ", "OK" if fails == 0 else "%d FALLAS" % fails)
				quit(0 if fails == 0 else 1)
				return false
			if _wait(40000): return false
			_check("vuelven a lo suyo", false, "%d afuera" % _outside().size())
			quit(1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
