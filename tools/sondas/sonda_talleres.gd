extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los talleres en el juego (docs/ALDEANOS.md 5.23): los nueve terminados alrededor del campamento, con
## su pila; seis con un trabajador (molino y panadería, telar y sastrería, aserradero y cantera), las
## pilas de lo que piden cargadas como si hubiera habido cosecha; el reloj a ×5 hasta que cada uno dé lo
## suyo. Fotos de cerca de cada edificio, con su trabajador y su pila.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_talleres.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/talleres/"
const TIPOS := ["molino", "panaderia", "tejedor", "sastre", "zapatero", "aserradero", "horno_tejas", "cantera", "barrero"]
## Con ocho náufragos no alcanza para los nueve a la vez: dos grupos (`grupo=2` en la línea de comandos: el
## barrero, el horno de tejas y la zapatería, que en el primero quedan sin gente).
var CON_GENTE := ["molino", "panaderia", "tejedor", "sastre", "aserradero", "cantera"]
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var ids := {}            ## tipo → obra
## Lo que da cada uno: se mide con lo producido y no con su pila, porque lo de un taller lo gasta el
## siguiente (la tela, la sastrería) y la gente se lleva lo que usa (las túnicas, para ponérselas).
const DA := {"molino": "harina", "panaderia": "pan", "tejedor": "tela", "sastre": "ropa", "aserradero": "tablones", "cantera": "piedra", "barrero": "arcilla", "horno_tejas": "tejas", "zapatero": "zapatos"}
var base := {}           ## lo producido de cada cosa al empezar
var shot_i := 0

func _initialize() -> void:
	if "grupo=2" in OS.get_cmdline_user_args(): CON_GENTE = ["barrero", "horno_tejas", "zapatero"]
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
func _own(id: int) -> int:
	for i in m.stocks.piles.size(): if int(m.stocks.piles[i].get("obra", -1)) == id: return i
	return -1

func _made(tipo: String) -> int:
	return int(m.stocks.produced.get(DA[tipo], 0)) - int(base.get(tipo, 0))

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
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
			var k := 0
			for tipo in TIPOS:
				m.build_tool.tipo = tipo
				var placed := -1
				for ring in range(26, 120, 4):
					for j in 24:
						var a := (float(j) + float(k) * 2.7) * TAU / 24.0
						var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
						if placed < 0 and m.build_tool.check(q) == "": placed = m.build_tool.place_at(q)
					if placed >= 0: break
				k += 1
				_check("hay lugar para %s" % tipo, placed >= 0)
				if placed < 0: continue
				var s = m.sites.get_site(placed)
				s.llego = m.sites.pide_of(s).duplicate()
				s.trabajo = float(m.sites.work_of(s))
				s.estado = "lista"
				m.sites.set_cupo(placed, 1 if tipo in CON_GENTE else 0)
				s["auto"] = false
				m.sites.changed.emit(placed)
				ids[tipo] = placed
			m.build_tool.tipo = keep
			for tipo in ids: _check("%s con su pila" % tipo, _own(int(ids[tipo])) >= 0)
			# Lo que piden, como si hubiera habido cosecha (los campos y la caza vienen después en el año)
			var kk := 0
			for e in [["grano", 12], ["lino", 8], ["piel", 4], ["madera", 6], ["leña", 12]]:   # la leña, para el horno de la panadería
				var pile: int = m.stocks.pile_for(e[0])
				if pile < 0:   # el grano y el lino viven en la granja, la piel en la cabaña del cazador: una pila suelta al lado del campamento
					var c: Vector3 = t.spawn + Vector3(14.0, 0.0, -6.0 + kk * 2.5)
					c.y = t.ground_height(c.x, c.z)
					pile = m.stocks.add_pile(e[0], Transform3D(Basis(), c), c + Vector3(-1.2, 0, 0))
					m.camp_view.add_pile(pile, e[0], Transform3D(Basis(), c))
					kk += 1
				m.stocks.deposit_at(pile, e[0], e[1])
				m.stocks.harvested(e[0], e[1])
			_check("las pilas de lo que piden, cargadas", m.stocks.amount("grano") == 12 and m.stocks.amount("lino") == 8 and m.stocks.amount("piel") == 4, "grano %d lino %d piel %d" % [m.stocks.amount("grano"), m.stocks.amount("lino"), m.stocks.amount("piel")])
			for tipo in DA: base[tipo] = int(m.stocks.produced.get(DA[tipo], 0))
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:
			# Hasta que cada uno con gente dé lo suyo (la panadería y la sastrería, después del molino y el telar)
			var all_done := true
			for tipo in CON_GENTE:
				if ids.has(tipo) and _made(tipo) <= 0: all_done = false
			if not all_done and _wait(240000):
				if Reloj.ms() - shot_i > 20000:   # cada 20 s, qué hace cada uno (shot_i sirve de reloj hasta las fotos)
					shot_i = Reloj.ms()
					for tipo in CON_GENTE:
						for p in m.people.all():
							if ids.has(tipo) and p.job == int(ids[tipo]): print("  %s %.1f h · %s: %s" % [tipo, clock.hour, p.name.get_slice(" ", 0), p.plan[p.step].que if p.step < p.plan.size() else "pensando"])
				return false
			shot_i = 0
			clock.running = false
			for tipo in CON_GENTE:
				if not ids.has(tipo): continue
				var n := int(m.stocks.piles[_own(int(ids[tipo]))].n)
				_check("%s dio lo suyo" % tipo, _made(tipo) > 0, "%d hechos, %d en su pila" % [_made(tipo), n])
				var who: Array = m.people.all().filter(func(p): return p.job == int(ids[tipo]))
				_check("%s tiene trabajador" % tipo, not who.is_empty())
			_check("el pan se come: es comida", m.stocks.is_food("pan"))
			_next()
		2:
			if shot_i >= TIPOS.size():
				fase = 4
				return false
			var tipo: String = TIPOS[shot_i]
			if not ids.has(tipo):
				shot_i += 1
				return false
			var s = m.sites.get_site(int(ids[tipo]))
			m.camera_rig.yaw = float(s.yaw) + 0.6   # de frente y un poco de costado, como la referencia
			m.camera_rig.focus(s.pos, 16.0)
			_next()
		3:
			if _wait(1800): return false
			_shot("%02d_%s.png" % [shot_i + 1, TIPOS[shot_i]])
			shot_i += 1
			fase = 2
		4:
			print("RESULTADO: %d fallas" % fails)
			quit(1 if fails > 0 else 0)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
