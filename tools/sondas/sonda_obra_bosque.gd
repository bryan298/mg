extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La obra puesta a mano en el bosque (decisión del usuario, 6-dic: como Farthest Frontier; docs/ALDEANOS.md
## 5.24). Primero el hueco de antes: cuántos lugares que BuildTool.check daba por buenos (miraba solo el
## tronco adentro del radio) tenían árboles en la huella de la casa. Después, por el camino del clic
## (place_at con `clear`): una choza en el bosque marca para talar lo que cae en su tierra pisada; la ficha
## dice que espera; los peones libres talan y la casa se levanta recién con el lugar limpio. Al final, otra
## obra en el bosque que se cancela desde la ficha: lo que marcó ella se desmarca. Fotos de antes y después.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_obra_bosque.gd -- semilla=1234
var clicks := 0   ## los reintentos del clic en Cancelar
var other_id := -1   ## la segunda obra, la que se cancela
var OUT := _fotos() + "/salmar_sondas/reinicio/obra_bosque/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var house := -1
var cut: Array = []
var cleared_at_work := -1.0   ## el trabajo de la obra cuando cayó lo último que la tapaba (tiene que ser 0)
var mid_shot := false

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
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _click_at(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	# directo a la ventana (10-dic): Input.parse_input_event pasa por el sistema y, con varias sondas a la vez,
	# la ventana sin foco no recibía el clic en Cancelar
	root.push_input(mv)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	root.push_input(e)
	var u := e.duplicate()
	u.pressed = false
	root.push_input(u)
func _standing(ids: Array) -> int:
	return ids.filter(func(i): return not m.harvest.gone.has(int(i))).size()
func _safe(q: Vector3) -> bool:
	return m.wildlife_run == null or not m.wildlife_run.danger_at(q, 12.0)
## Un lugar de bosque cerca del campamento: la obra entra con `clear` y tiene al menos `need` árboles en su huella.
func _forest_spot(need: int, skip_near: Vector3 = Vector3.INF) -> Vector3:
	for ring in range(20, 110, 3):
		for j in 32:
			var a := float(j) * TAU / 32.0
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if skip_near != Vector3.INF and q.distance_to(skip_near) < 18.0: continue
			if not _safe(q) or m.build_tool.check(q, true) != "": continue
			if m.build_tool.check(q) == "": continue   # bosque cerrado: el chequeo de siempre la rechazaba (un tronco adentro del radio)
			var trees: Array = m.build_tool.clearing_at(q).filter(func(i): return m.harvest.nodes[i].tipo == "arbol")
			if trees.size() >= need: return q
	return Vector3.INF

func _process(_d: float) -> bool:
	if Reloj.ms() > 520000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "build_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			m.build_tool.tipo = "choza"
			# El hueco de antes: los lugares que el chequeo de siempre deja, con árboles en la huella de la casa
			var ok_spots := 0
			var with_trees := 0
			var worst := 0
			for ring in range(20, 110, 3):
				for j in 32:
					var a := float(j) * TAU / 32.0
					var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
					if m.build_tool.check(q) != "": continue
					ok_spots += 1
					var n: int = m.build_tool.clearing_at(q).size()
					if n > 0: with_trees += 1
					worst = maxi(worst, n)
			print("ANTES: de %d lugares que el chequeo de siempre deja, %d tienen árboles o rocas en la huella de la casa (hasta %d)" % [ok_spots, with_trees, worst])
			# Ahora, por el camino del clic
			var q := _forest_spot(4)
			_check("hay un lugar de bosque para la choza", q != Vector3.INF)
			if q == Vector3.INF:
				quit(1)
				return false
			_check("el chequeo de siempre no la dejaba ahí (hay troncos)", m.build_tool.check(q) != "", m.build_tool.check(q))
			var expect: Array = m.build_tool.clearing_at(q)
			house = m.build_tool.place_at(q, true)
			_check("con el clic se pone igual", house >= 0, m.build_tool.why_not)
			if house < 0:
				quit(1)
				return false
			var s = m.sites.get_site(house)
			cut = s.get("talar", [])
			_check("anota lo que tapa su lugar", cut.size() == expect.size() and cut.size() >= 4, "%d de %d" % [cut.size(), expect.size()])
			_check("y lo marca para talar", cut.all(func(i): return m.harvest.marked.has(int(i))))
			var pile: int = m.stocks.pile_for("madera")
			if pile >= 0:
				m.stocks.deposit_at(pile, "madera", 8)
				m.stocks.harvested("madera", 8)
			m.camera_rig.yaw = float(s.yaw) + 0.6
			m.camera_rig.focus(s.pos, 30.0)   # desde arriba: más cerca, la cámara queda bajo las copas
			m.site_card.select(house)
			_next()
		1:
			if _wait(1500): return false
			var sc = m.site_card
			_check("la ficha dice que espera que talen", "espera que talen" in String(sc._state.text), String(sc._state.text))
			_shot("01_marcada.png", true)
			m.site_card.close()
			clock.running = true
			clock.set_speed(5.0)
			_next()
		2:
			var s = m.sites.get_site(house)
			if cleared_at_work < 0.0 and _standing(cut) == 0: cleared_at_work = float(s.get("trabajo", 0.0))
			if not mid_shot and _standing(cut) < cut.size() and _standing(cut) > 0:
				mid_shot = true
				_shot("02_talando.png")
			if String(s.estado) != "lista" and _wait(300000): return false
			clock.running = false
			_check("talaron todo lo que la tapaba", _standing(cut) == 0, "%d en pie de %d" % [_standing(cut), cut.size()])
			_check("no la levantaron entre los árboles (trabajo 0 hasta el último)", cleared_at_work == 0.0, "trabajo %.1f" % cleared_at_work)
			_check("la casa se levantó", String(s.estado) == "lista", String(s.estado))
			_next()
		3:
			if _wait(1500): return false
			_shot("03_casa_en_el_claro.png")
			# Otra obra en el bosque, que se cancela desde la ficha: lo que marcó ella se desmarca
			var q := _forest_spot(3, m.sites.get_site(house).pos)
			_check("hay otro lugar de bosque", q != Vector3.INF)
			if q == Vector3.INF:
				fase = 5
				return false
			var other: int = m.build_tool.place_at(q, true)
			_check("la otra obra puesta", other >= 0)
			var mine: Array = m.sites.get_site(other).get("marcados", [])
			_check("marcó lo suyo", not mine.is_empty() and mine.all(func(i): return m.harvest.marked.has(int(i))), "%d" % mine.size())
			cut = mine
			other_id = other
			m.site_card.select(other)
			_next()
		4:
			if _wait(800): return false
			var b: Button = m.site_card._cancel
			# el botón, a la vista y armado (10-dic: con la máquina cargada, el clic iba antes de que la ficha se armara)
			if not (b.is_visible_in_tree() and b.size.x > 1.0) and Reloj.ms() - t0 < 6000: return false
			_click_at(b.get_global_rect().get_center())
			fase = 40
			t0 = Reloj.ms()
		40:
			if _wait(800): return false
			var gone: bool = m.sites.get_site(other_id).is_empty()
			if not gone and clicks < 3:   # con la máquina cargada (seis sondas a la vez) a veces el clic no llega: otra vez, como una persona
				clicks += 1
				_click_at((m.site_card._cancel as Button).get_global_rect().get_center())
				t0 = Reloj.ms()
				return false
			_check("el clic canceló la obra", gone, "la obra sigue (el clic no llegó al botón)")
			_check("cancelada, desmarcó lo que había marcado ella", cut.all(func(i): return not m.harvest.marked.has(int(i))), "%d siguen marcados" % cut.filter(func(i): return m.harvest.marked.has(int(i))).size())
			fase = 5
		5:
			print("RESULTADO: %d fallas" % fails)
			quit(1 if fails > 0 else 0)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
