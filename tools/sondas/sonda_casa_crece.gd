extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La casa que crece en el juego (docs/ALDEANOS.md 5.23; referencia docs/referencias/fase14/talleres_y_casa.jpg,
## fila THE HOUSE THAT GROWS): una choza terminada con su familia; la ropa de lino en una pila (la van a
## buscar y se la ponen), leña en la casa y comida variada; cuando tiene lo que pide, el aviso; un clic
## abre su ficha (lo que le falta, el costo, el botón); "Mejorar"; los peones traen tablones, tejas y
## piedra y la levantan con la familia adentro; la choza pasa a casa (6 camas, el modelo nuevo). Fotos de
## antes, durante y después, y de la casa de piedra.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_casa_crece.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/casa_crece/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var said: Array = []
var house := -1
var _pending: Array = []
var _head_due := -1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String, ui := false) -> void:
	for c in m.get_children(): if c is CanvasLayer and c != m.site_card: c.visible = ui
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _after(ms: int, f: Callable) -> void:
	_pending.append([ms, f])
func _said(text: String) -> bool:
	return said.any(func(s): return text in String(s))
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _click_at(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	Input.parse_input_event(mv)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _press(b: Button) -> void:
	_click_at(b.get_global_rect().get_center())
## Una pila suelta al lado del campamento (las de los talleres viven en ellos).
func _pile(kind: String, n: int, k: int) -> void:
	var c: Vector3 = t.spawn + Vector3(-14.0, 0.0, -6.0 + k * 2.5)
	c.y = t.ground_height(c.x, c.z)
	var i: int = m.stocks.add_pile(kind, Transform3D(Basis(), c), c + Vector3(1.2, 0, 0))
	m.camp_view.add_pile(i, kind, Transform3D(Basis(), c))
	m.stocks.deposit_at(i, kind, n)
	m.stocks.harvested(kind, n)
func _residents() -> Array:
	return m.people.all().filter(func(p): return p.home == house)

func _process(_d: float) -> bool:
	if Reloj.ms() > 480000: print("TIMEOUT"); quit(); return false
	if not _pending.is_empty():
		if _head_due < 0: _head_due = Reloj.ms() + int(_pending[0][0])
		if Reloj.ms() < _head_due: return false
		_head_due = -1
		var f: Callable = _pending.pop_front()[1]
		f.call()
		t0 = Reloj.ms()
		return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			root.get_node("/root/Events").notify.connect(func(text: String, _kind: String): said.append(text))
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			m.build_tool.tipo = "choza"
			for ring in range(18, 90, 3):
				for j in 24:
					var a := float(j) * TAU / 24.0
					var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
					if house < 0 and m.build_tool.check(q) == "": house = m.build_tool.place_at(q)
				if house >= 0: break
			_check("hay lugar para la choza", house >= 0)
			if house < 0:
				quit()
				return false
			var s = m.sites.get_site(house)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = float(m.sites.work_of(s))
			s.estado = "lista"
			m.sites.changed.emit(house)
			m.sites.store_firewood(house, 8)   # leña adentro: ningún día sin fuego
			_pile("ropa", 6, 0)
			_check("la familia se mudó", _residents().size() >= 2, "%d" % _residents().size())
			m.camera_rig.yaw = float(s.yaw) + 0.6
			m.camera_rig.focus(s.pos, 15.0)
			_next()
		1:
			if _wait(1500): return false
			_shot("01_choza.png")
			clock.running = true
			clock.set_speed(5.0)
			_next()
		2:
			# Se visten con la ropa de lino, comen de lo que hay (galleta, pescado, queso, manzanas) y la casa queda lista para crecer
			if not _said("puede crecer") and _wait(200000): return false
			var adults: Array = _residents().filter(func(p): return p.age(float(clock.day)) >= 16.0)
			var now_d: float = float(clock.day) + clock.hour / 24.0
			_check("los adultos tienen ropa (la de lino o el abrigo de piel con que llegaron)", adults.all(func(p): return p.tunic_until > now_d or p.coat_until > now_d), "%d adultos, %d con túnica" % [adults.size(), adults.filter(func(p): return p.tunic_until > now_d).size()])
			_check("la casa avisa que puede crecer", _said("puede crecer"))
			clock.running = false
			_after(300, func(): m.site_card.select(house))
			_after(800, func():
				var sc = m.site_card
				_check("la ficha dice que puede ser casa", sc._grow.visible and sc._grow_title.text == "PARA SER CASA" and not sc._grow_btn.disabled, sc._grow_title.text + " · " + sc._grow_lines.text)
				_shot("02_ficha_puede.png", true)
				_press(sc._grow_btn))
			_after(800, func():
				var s = m.sites.get_site(house)
				_check("al apretar empieza la mejora", s.has("mejora") and int(s.mejora.nivel) == 2)
				_check("con la familia adentro (sigue siendo casa)", m.sites.is_home(s))
				_shot("03_ficha_mejorando.png", true)
				var k := 1
				for e in [["tablones", 8], ["tejas", 10]]:
					_pile(e[0], e[1], k)
					k += 1
				m.stocks.deposit("piedra", 6)
				m.stocks.harvested("piedra", 6)
				m.site_card.close()
				clock.running = true
				clock.set_speed(5.0))
			_next()
		3:
			if not _pending.is_empty(): return false
			var s = m.sites.get_site(house)
			if s.has("mejora") and not gpu_shot and m.sites.progress(house) > 0.0:
				gpu_shot = true
				_shot("04_mejorandose.png")
			if s.has("mejora") and _wait(240000): return false
			clock.running = false
			_check("la mejora terminó: es una casa", m.sites.level_of(s) == 2 and not s.has("mejora"))
			_check("con 6 camas", m.sites.beds_of(s) == 6)
			_check("y lo avisa", _said("terminó su mejora"))
			_check("el modelo es el de la casa", String(m.sites_view._nodes[house].get("modelo", "")) == "casa", String(m.sites_view._nodes[house].get("modelo", "")))
			_check("el material quedó en la casa (la cuenta)", int(s.llego.get("tejas", 0)) >= 8)
			_next()
		4:
			if _wait(1500): return false
			_shot("05_casa.png")
			var s = m.sites.get_site(house)
			s["nivel"] = 3   # la de piedra, para mirarla (sus requisitos los cubren las pruebas)
			m.sites.changed.emit(house)
			_next()
		5:
			if _wait(1500): return false
			_shot("06_casa_piedra.png")
			print("RESULTADO: %d fallas" % fails)
			quit(1 if fails > 0 else 0)
	return false

var gpu_shot := false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
