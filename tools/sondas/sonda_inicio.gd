extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La portada y las partidas con nombre (8-dic, pedido del usuario; docs/referencias/inicio/inicio_1.jpg). Guarda una
## partida con nombre y arranca como el juego (src/main/inicio.gd: la portada con esa partida de fondo): el reloj quieto,
## sin la interfaz, Continuar prendido. Nueva partida: el mapa chico de la semilla. Cargar: la fila con su nombre y su
## foto. Continuar: la partida sigue como estaba. Esc: la pausa con el reloj quieto; Guardar con otro nombre: la partida
## nueva en la lista y el reloj otra vez andando. Con fotos de cada pantalla. Las partidas van a la carpeta de las sondas.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh inicio
var OUT: String = _fotos() + "/salmar_sondas/reinicio/inicio/"
var fase := 0
var t0 := 0
var m = null
var game = null
var clock = null
var store = null
var fails := 0
var real0 := -1
const SLOT := "bahia_de_prueba"
const SLOT2 := "segunda_aldea"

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
func _key(k: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = pressed
		Input.parse_input_event(e)

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:   # una partida con nombre, y arrancar como el juego: la portada con ella de fondo
			m = current_scene
			if m == null or not "partidas" in m or m.people_sim == null or not m.people_sim.running: return false
			if _wait(1500): return false
			game = root.get_node("/root/Game")
			clock = root.get_node("/root/Clock")
			store = load("res://src/core/save_store.gd")
			store.remove(SLOT)
			store.remove(SLOT2)
			var r = m.partidas.save_to(SLOT, "Bahía de prueba")
			_check("se guarda una partida con nombre", r.ok, str(r))
			var rd = store.read(SLOT)
			game.show_title = true
			game.pending_load = {"data": rd.data, "slot": SLOT, "from_backup": false, "main_error": ""}
			change_scene_to_file("res://src/main/main.tscn")
			_next()
		1:
			m = current_scene
			if m == null or not "title_screen" in m or m.title_screen == null: return false
			if _wait(3000): return false
			_check("la portada, con la partida de fondo: Continuar prendido", not m.title_screen.buttons["Continuar"].disabled)
			_check("el reloj quieto y sin la interfaz del juego", clock.speed == 0.0 and not m.toolbar.visible and not m.notices.visible)
			_check("sin autoguardado ni F5", not m.partidas.autosave_enabled and m.partidas.locked)
			_shot("inicio_01_portada.png")
			_click(m.title_screen.buttons["Nueva partida"])
			_next()
		2:
			if real0 < 0: real0 = Time.get_ticks_msec()
			if m.title_screen._map.texture == null and Time.get_ticks_msec() - real0 < 15000: return false   # el hilo tarda un segundo de verdad
			if _wait(600): return false
			_check("nueva partida: el mapa de la isla de la semilla", m.title_screen._new_panel.visible and m.title_screen._map.texture != null and m.title_screen._seed.text != "", m.title_screen._seed.text)
			_shot("inicio_02_nueva_partida.png")
			_click(m.title_screen._new_panel.find_child("Volver", true, false))
			_next()
		3:
			if _wait(500): return false
			_click(m.title_screen.buttons["Cargar"])
			_next()
		4:
			if _wait(800): return false
			var row = m.title_screen._saves.find_child("Fila_" + SLOT, true, false)
			_check("cargar: la fila de la partida con su nombre", row != null and m.title_screen._saves.visible)
			if row: _check("con su nombre y su foto", row.find_children("*", "Label", true, false).any(func(l): return l.text == "Bahía de prueba") and row.find_children("*", "TextureRect", true, false)[0].texture != null)
			_shot("inicio_03_cargar.png")
			_click(m.title_screen._saves.find_child("Volver", true, false))
			_next()
		5:
			if _wait(500): return false
			_click(m.title_screen.buttons["Continuar"])
			_next()
		6:
			if _wait(800): return false
			_check("continuar: la portada se va y la partida sigue", m.title_screen == null and m.toolbar.visible and clock.speed > 0.0 and m.partidas.autosave_enabled and not m.partidas.locked and m.atmosphere.hour_override < 0.0)
			_key(KEY_ESCAPE)
			_next()
		7:
			if _wait(600): return false
			_check("Esc con nada abierto: la pausa, con el reloj quieto", m.pause_menu.open and clock.speed == 0.0)
			_shot("inicio_04_pausa.png")
			_click(m.pause_menu.buttons["Guardar"])
			_next()
		8:
			if _wait(600): return false
			var name_box = m.pause_menu._save.find_child("Nombre", true, false)
			name_box.text = "Segunda aldea"
			name_box.text_changed.emit(name_box.text)
			_next()
		9:
			if _wait(400): return false
			_shot("inicio_05_guardar.png")
			_click(m.pause_menu._save.find_child("Hacer", true, false))
			_next()
		10:
			if _wait(1500): return false
			_check("guardar con otro nombre: la partida nueva, la pausa cerrada y el reloj andando", store.exists(SLOT2) and not m.pause_menu.open and clock.speed > 0.0)
			var rows: Array = store.list()
			_check("la lista dice su nombre", rows.any(func(e): return e.slot == SLOT2 and String(e.fila.nombre) == "Segunda aldea"))
			store.remove(SLOT)
			store.remove(SLOT2)
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
