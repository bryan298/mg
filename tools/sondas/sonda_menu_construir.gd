extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El menú de construir por categorías (8-dic, pedido del usuario; docs/referencias/menu_construir/menu_construir_1.jpg).
## Con la barra de construir abajo al centro (sin el mazo), recorre las siete pestañas tocando sus medallones (cada una con sus tarjetas y la hoja
## adentro de la pantalla de 1600 × 900), señala una tarjeta (la nota con lo que hace y lo que pide), y elige un
## edificio desde su tarjeta (se prende la herramienta y el menú se cierra). Con fotos de la vivienda, de la comida con
## la nota y de los materiales.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh menu_construir
var OUT: String = _fotos() + "/salmar_sondas/reinicio/menu_construir/"
var fase := 0
var t0 := 0
var m = null
var fails := 0
var cats: Array = []
var ci := 0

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
func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)

func _inside(c: Control) -> bool:
	var r: Rect2 = c.get_global_rect()
	var v: Rect2 = Rect2(Vector2.ZERO, root.get_viewport().get_visible_rect().size)
	return v.encloses(r)

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "toolbar" in m or m.people_sim == null or not m.people_sim.running: return false
			root.get_node("/root/Clock").hour = 9.0
			m.atmosphere.apply_hour(9.0)
			var bm = load("res://src/ui/build_menu.gd")
			cats = bm.CATEGORIES.map(func(c): return String(c[0]))
			_next()
		1:
			if _wait(500): return false
			_check("la barra de construir, siempre a la vista abajo al centro, con la hoja cerrada", m.toolbar._bar.visible and _inside(m.toolbar._bar) and not m.toolbar._menu.visible
				and absf(m.toolbar._bar.get_global_rect().get_center().x - root.get_viewport().get_visible_rect().size.x * 0.5) < 4.0)
			_shot("menu_00_barra.png")
			_next()

		2:   # cada pestaña, tocando su medallón
			if ci >= cats.size():
				_next()
				return false
			var key: String = cats[ci]
			_click(m.toolbar._cat_btns[key].get_global_rect().get_center())
			t0 = Reloj.ms()
			fase = 21
		21:
			if _wait(400): return false
			var key: String = cats[ci]
			var grid = m.toolbar._cat_grids[key]
			var want: int = load("res://src/ui/build_menu.gd").buildings_of(key).size()
			_check("%s: su medallón la abre, con sus %d tarjetas, adentro de la pantalla" % [key, want], m.toolbar._cat_open == key and grid.visible and grid.get_child_count() == want and _inside(m.toolbar._menu), "%s" % m.toolbar._menu.get_global_rect())
			if key == "vivienda": _check("el medallón abre la hoja arriba de la barra", m.toolbar._menu.get_global_rect().end.y <= m.toolbar._bar.get_global_rect().position.y + 1.0)
			if key == "materiales": _shot("menu_01_materiales.png")
			ci += 1
			fase = 2
		3:   # señalar una tarjeta: la nota
			m.toolbar.show_category("comida")
			_next()
		4:
			if _wait(400): return false
			var card = m.toolbar._menu.find_child("Construir_panaderia", true, false)
			_move(card.get_global_rect().get_center())
			_next()
		5:
			if _wait(500): return false
			# Sin un mouse de verdad sobre la ventana, Godot puede volver a mirar el cursor del sistema (afuera) y sacar el
			# "encima": lo que se mira es que al entrar a la tarjeta se armó SU nota; para la foto, se muestra
			var card = m.toolbar._menu.find_child("Construir_panaderia", true, false)
			_check("al señalar la panadería, la nota dice lo que hace", m.toolbar._tip_card == card and m.toolbar._tip_text.text.contains("pan"), m.toolbar._tip_text.text)
			m.toolbar._show_tip("panaderia", card)
			_check("y entra en la pantalla, al costado de la tarjeta", _inside(m.toolbar._tip))
			_shot("menu_02_comida_nota.png")
			for d in m.sites.deposits.list:   # sin hierro en ninguna veta: la mina, con el candado
				if String(d.tipo) == "hierro": d.queda = 0
			m.toolbar.show_category("materiales")
			_next()
		6:
			if _wait(400): return false
			var mine = m.toolbar._menu.find_child("Construir_mina_hierro", true, false)
			_check("la mina sin hierro: oscura, con el candado y sin poder elegirse", mine.disabled and mine.find_child("Candado", true, false).visible)
			_move(mine.get_global_rect().get_center())
			_next()
		7:
			if _wait(500): return false
			var mine = m.toolbar._menu.find_child("Construir_mina_hierro", true, false)
			_check("y la nota dice por qué", m.toolbar._tip_card == mine and m.toolbar._tip_warn.visible and m.toolbar._tip_warn.text.contains("agotaron"), m.toolbar._tip_warn.text)
			m.toolbar._show_tip("mina_hierro", mine)
			_shot("menu_03_candado.png")
			m.toolbar.show_category("defensa")
			_next()
		8:
			if _wait(400): return false
			_move(m.toolbar._menu.find_child("Construir_arqueria", true, false).get_global_rect().get_center())
			_next()
		9:
			if _wait(500): return false
			m.toolbar._show_tip("arqueria", m.toolbar._menu.find_child("Construir_arqueria", true, false))   # el aviso (el mouse ya se probó)
			_check("la arquería sin aserradero: la nota avisa de los tablones, sin candado", m.toolbar._tip_warn.visible and m.toolbar._tip_warn.text.contains("tablones") and not m.toolbar._menu.find_child("Construir_arqueria", true, false).disabled, m.toolbar._tip_warn.text)
			m.toolbar.show_category("comida")
			_next()
		10:
			if _wait(400): return false
			_click(m.toolbar._menu.find_child("Construir_panaderia", true, false).get_global_rect().get_center())
			t0 = Reloj.ms()
			fase = 12
		12:
			if _wait(400): return false
			_check("la tarjeta prende la herramienta y cierra la hoja; la barra queda", m.build_tool.active and m.build_tool.tipo == "panaderia" and not m.toolbar._menu.visible and m.toolbar._bar.visible)
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
