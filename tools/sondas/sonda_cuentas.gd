extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La ventana de cuentas (8-dic, pedido del usuario; referencia docs/referencias/cuentas/cuentas_1.jpg; ALDEANOS 5.56).
## Primero el enganche de verdad: el libro tiene la foto de partida y, al cambiar de día, anota el que terminó con la
## gente de la isla. Después le suma tres estaciones de muestra (para ver la curva, las bandas, la tabla y las causas) y
## abre el libro con su botón: la página de la gente (la curva y los cuatro números), la de producción (la tabla con sus
## flechitas), la de las muertes (las causas con su barra), la vara de las estaciones y la ✕. Con fotos de cada página.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh cuentas
var OUT: String = _fotos() + "/salmar_sondas/reinicio/cuentas/"
var fase := 0
var t0 := 0
var m = null
var clock = null
var fails := 0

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
func _click(c: Control) -> void:
	var at: Vector2 = c.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)

## Un día de muestra (para ver la ventana con tres estaciones de datos).
func _sample(d: int, gente: int) -> Dictionary:
	var r := {"d": d, "gente": gente, "ninos": int(gente * 0.25), "adultos": gente - int(gente * 0.25) - 1, "ancianos": 1, "nac": 1 if d % 5 == 0 else 0,
		"lleg": 4 if d == 9 else 0, "fueron": 2 if d == 17 else 0, "muertes": {}, "hecho": {"madera": 6 + d % 3, "leña": 5, "pan": 3 if d > 8 else 0, "pescado_fresco": 4},
		"usado": {"madera": 4}, "comido": {"pan": 2 if d > 8 else 0, "pescado_fresco": 3, "galleta": 5}, "podrido": {"pescado_fresco": 1} if d % 4 == 0 else {},
		"quemado": {"leña": 3.5 if d > 14 else 1.0}, "hay": {"madera": 20 + d, "leña": 30 - d, "pan": d * 2 if d > 8 else 0, "pescado_fresco": 6, "galleta": max(120 - d * 5, 0)}}
	if d == 12: r.muertes = {"hambre": 1}
	if d == 16: r.muertes = {"frío": 2}
	if d == 18: r.muertes = {"las mordidas de los lobos": 1, "vejez": 1}
	return r

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "ledger" in m or m.people_sim == null or not m.people_sim.running: return false
			clock = root.get_node("/root/Clock")
			if _wait(800): return false
			_check("el libro tiene la foto de partida al estar el mundo listo", m.ledger.started())
			clock.day_changed.emit(2)   # cambió el día: anota el 1
			_check("al cambiar de día anota el que terminó, con la gente de la isla", m.ledger.days.size() == 1 and int(m.ledger.days[0].d) == 1 and int(m.ledger.days[0].gente) == m.people.count(), str(m.ledger.days))
			_check("los del naufragio no cuentan como llegados", int(m.ledger.days[0].lleg) == 0 and int(m.ledger.days[0].nac) == 0)
			var g: int = m.people.count()
			for d in range(2, 21):   # tres estaciones de muestra
				g += (1 if d % 5 == 0 else 0) + (4 if d == 9 else 0) - (2 if d == 17 else 0) - (1 if d == 12 else 0) - (2 if d == 16 else 0) - (2 if d == 18 else 0)
				m.ledger.days.append(_sample(d, g))
			_click(m.toolbar._ledger_btn)
			_next()
		1:
			if _wait(700): return false
			_check("el botón del libro abre la ventana, en la gente", m.ledger_window.open and m.ledger_window.page == "gente")
			var tally = m.ledger_window._left.find_child("Numeros", true, false)
			_check("la curva y los cuatro números de la estación", m.ledger_window._left.find_child("Curva", true, false) != null and tally != null and tally.get_child_count() == 4)
			_check("en la estación de ahora (el otoño del año 1)", m.ledger_window.season == 2, str(m.ledger_window.season))
			_shot("cuentas_01_gente.png")
			_click(m.ledger_window._marks["produccion"])
			_next()
		2:
			if _wait(600): return false
			var tables: Array = m.ledger_window._left.find_children("Tabla", "GridContainer", true, false)
			_check("producción: la tabla con una fila por cosa", m.ledger_window.page == "produccion" and not tables.is_empty())
			_shot("cuentas_02_produccion.png")
			_click(m.ledger_window._tabs.get_child(1))   # el verano
			_next()
		3:
			if _wait(600): return false
			_check("la vara: el verano", m.ledger_window.season == 1)
			_click(m.ledger_window._marks["muertes"])
			_next()
		4:
			if _wait(600): return false
			var t: Dictionary = m.ledger.totals()
			_check("las muertes de toda la partida, por causa", m.ledger_window.page == "muertes" and int(t.muertes.get("frío", 0)) == 2 and int(t.muertes.get("hambre", 0)) == 1, str(t.muertes))
			_check("el ícono de cada causa", load("res://src/ui/ledger_window.gd").cause_icon_name("las mordidas de los lobos") == "sword" and load("res://src/ui/ledger_window.gd").cause_icon_name("frío") == "cold")
			_shot("cuentas_03_muertes.png")
			_click(m.ledger_window._root.find_child("Cerrar", true, false))
			_next()
		5:
			if _wait(500): return false
			_check("la ✕ la cierra", not m.ledger_window.open)
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
