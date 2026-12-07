extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 9.1 en el juego: Cosechar, la primera orden del jugador (como la herramienta de
## Farthest Frontier). Con input de verdad: H prende la herramienta y se ARRASTRA un recuadro
## con el mouse sobre un grupo del borde del bosque. Después, a ×5, los peones van, talan,
## pican o juntan, y lo traen a las pilas; lo talado desaparece. Fotos: lo marcado con sus
## íconos, alguien talando (cuadro por cuadro), alguien volviendo con la carga y las pilas.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_cosecha.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/cosecha/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var h = null
var fails := 0
var target_ids: Array = []
var marked: Array = []
var shots := {}
var chop_id := -1
var chop_n := 0
var start_food := 0
var fps: Array = []
var game_t := 0.0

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
func _mouse(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _screen(pos: Vector3) -> Vector2:
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	return cam.unproject_position(Vector3(pos.x, t.ground_height(pos.x, pos.z) + 0.8, pos.z))
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _process(d: float) -> bool:
	if Reloj.ms() > 400000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "harvest_tool" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			h = m.harvest
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			# Un grupo del borde del bosque: el árbol más cerca del campamento y lo que tiene a 14 m
			var best := -1
			var bd := INF
			for i in h.nodes.size():
				if h.nodes[i].tipo != "arbol": continue
				var dd: float = Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(Vector2(t.spawn.x, t.spawn.z))
				if dd < bd:
					bd = dd
					best = i
			var c: Vector3 = h.nodes[best].pos
			for i in h.nodes.size():
				if Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(Vector2(c.x, c.z)) < 14.0: target_ids.append(i)
			var kinds := {}
			for i in target_ids: kinds[h.nodes[i].tipo] = kinds.get(h.nodes[i].tipo, 0) + 1
			print("GRUPO a %.0f m del campamento: %s" % [bd, str(kinds)])
			start_food = m.stocks.total()
			m.camera_rig.yaw = 0.6
			_focus_on(c, 36.0)
			_next()
		1:
			if _wait(1500): return false
			_key(KEY_H)   # la herramienta
			_next()
		2:
			if _wait(300): return false
			_check("H prende la herramienta", m.harvest_tool.active)
			# Un recuadro que abarque el grupo (con margen), arrastrado con el mouse
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for i in target_ids:
				var sp := _screen(h.nodes[i].pos)
				lo = lo.min(sp)
				hi = hi.max(sp)
			lo -= Vector2(14, 14)
			hi += Vector2(14, 14)
			_move(lo)
			_mouse(lo, true)
			_move((lo + hi) * 0.5)
			_move(hi)
			set_meta("rect", [lo, hi])
			_next()
		3:
			if _wait(200): return false
			_shot("cosecha_01_arrastrando.png")
			var r: Array = get_meta("rect")
			_mouse(r[1], false)
			_next()
		4:
			if _wait(500): return false
			marked = h.marked.keys()
			var inside := target_ids.filter(func(i): return h.marked.has(i)).size()
			_check("el recuadro marca lo de adentro", inside >= target_ids.size() - 1 and marked.size() > 0, "%d marcadas, %d del grupo de %d" % [marked.size(), inside, target_ids.size()])
			_shot("cosecha_02_marcado.png")
			# Un clic derecho apaga la herramienta
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_RIGHT
			e.pressed = true
			e.position = Vector2(800, 450)
			Input.parse_input_event(e)
			_next()
		5:
			if _wait(300): return false
			_check("clic derecho la apaga", not m.harvest_tool.active)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		6:
			# A ×5, hasta que no quede nada marcado (o medio día de juego)
			game_t += d
			fps.append(Engine.get_frames_per_second())
			if chop_id < 0:
				for p in m.people.all():
					if p.current_step().get("k") == "trabajar" and p.current_step().get("anim") == "talar" and p.step_t > 0.5:
						chop_id = p.id
						clock.set_speed(1.0)
						_focus_on(p.position, 7.0)
						t0 = Reloj.ms()
						break
			elif chop_n < 4:
				var cp = m.people.get_person(chop_id)
				if cp: _focus_on(cp.position, 5.0)
				if _wait(400 + chop_n * 350): return false
				_shot("cosecha_03_tala_%d.png" % chop_n)
				chop_n += 1
				if chop_n == 4:
					clock.set_speed(5.0)
					m.camera_rig.yaw = 0.6
				return false
			if not shots.has("lleva"):
				for p in m.people.all():
					if p.carry == "madera" and p.walking:
						clock.set_speed(1.0)
						_focus_on(p.position, 6.0)
						shots["lleva"] = Reloj.ms()
						break
			elif shots["lleva"] is int and Reloj.ms() - shots["lleva"] > 500:
				var who = m.people.all().filter(func(p): return p.carry == "madera")
				if not who.is_empty(): m.camera_rig.position = Vector3(who[0].position.x, m.camera_rig.position.y, who[0].position.z)
				_shot("cosecha_04_lleva_tronco.png")
				shots["lleva"] = "ok"
				clock.set_speed(5.0)
			var on_way: int = m.people.all().filter(func(p): return p.carry in ["madera", "piedra"] or (p.carry == "bayas" and p.carry_n > 1)).size()
			if (h.marked.is_empty() and on_way == 0) or clock.hour > 19.4:
				clock.set_speed(1.0)
				_focus_on(m.stocks.piles[m.stocks.pile_for("madera")].centro, 12.0)
				_next()
		7:
			if _wait(1500) or m.nav._dirty.size() > 0 or m.nav._baking.size() > 0: return false
			_shot("cosecha_05_pilas.png")
			# Donde había un tronco ahora hay piso: la malla se volvió a hornear
			var mp = m.get_world_3d().navigation_map
			var worst := 0.0
			for i in marked:
				if h.nodes[i].tipo != "arbol": continue
				var c: Vector3 = h.nodes[i].pos
				var q: Vector3 = NavigationServer3D.map_get_closest_point(mp, Vector3(c.x, t.ground_height(c.x, c.z), c.z))
				worst = maxf(worst, Vector2(q.x - c.x, q.z - c.z).length())
			_check("donde se taló se puede caminar", worst < 0.35 and m.nav.rebakes > 0, "peor %.2f m del centro del tronco · %d teselas horneadas de nuevo" % [worst, m.nav.rebakes])
			var st: Dictionary = m.people_sim.stats
			var trees: int = marked.filter(func(i): return h.nodes[i].tipo == "arbol").size()
			var rocks: int = marked.filter(func(i): return h.nodes[i].tipo == "roca").size()
			var bushes: int = marked.filter(func(i): return h.nodes[i].tipo == "bayas").size()
			print("COSECHA cosechadas=%d llevadas=%d · madera %d piedra %d bayas %d · a las %.1f" % [st.harvested, st.delivered,
				m.stocks.amount("madera"), m.stocks.amount("piedra"), m.stocks.produced.get("bayas", 0), clock.hour])
			for p in m.people.all():
				print("PERSONA %-14s lleva %s×%d · paso %d/%d %s · camina %s · %s" % [p.name, p.carry, p.carry_n, p.step, p.plan.size(), p.current_step().get("que", ""), str(p.walking), str(p.why.slice(0, 2))])
			_check("todo lo marcado se cosechó", h.marked.is_empty(), "%d quedan" % h.marked.size())
			var in_hand: int = m.people.all().filter(func(p): return p.carry == "madera").reduce(func(a, p): return a + p.carry_n, 0)
			_check("los troncos llegaron (o los están dejando)", m.stocks.amount("madera") + in_hand == trees, "%d en la pila y %d en la mano de %d" % [m.stocks.amount("madera"), in_hand, trees])
			_check("las piedras llegaron", m.stocks.amount("piedra") == rocks, "%d de %d" % [m.stocks.amount("piedra"), rocks])
			_check("las bayas se juntaron", m.stocks.produced.get("bayas", 0) == bushes * 4, "%d" % m.stocks.produced.get("bayas", 0))
			var hidden := marked.filter(func(i): return h.nodes[i].tipo != "bayas" and not m.vegetation.is_shown(h.nodes[i].kind, h.nodes[i].idx)).size()
			_check("lo talado y picado desapareció", hidden == trees + rocks, "%d de %d" % [hidden, trees + rocks])
			var bare := marked.filter(func(i): return h.nodes[i].tipo == "bayas" and not m.vegetation.has_fruit(h.nodes[i].kind, h.nodes[i].idx)).size()
			_check("las matas juntadas quedaron sin bayas", bare == bushes, "%d de %d" % [bare, bushes])
			_check("quedaron los tocones", m.felling.stats.stumps == trees, "%d de %d" % [m.felling.stats.stumps, trees])
			var carried: int = m.people.all().filter(func(p): return m.stocks.is_food(p.carry)).size()
			_check("la comida cuadra", m.stocks.total() + m.stocks.eaten_total() + m.stocks.spoiled_total() + m.sites.stored_food() + carried == start_food + m.stocks.produced_food())
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			fps.sort()
			# Con los gráficos de las sondas (baja y tope de 30) no se mide si sobra: que llegue al tope
			_check("FPS", fps[fps.size() / 2] > (50 if OS.get_environment("SALMAR_GRAFICOS").to_lower() in ["alta", "alto"] else 27), "mediana %.0f" % fps[fps.size() / 2])
			print("COSECHA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
