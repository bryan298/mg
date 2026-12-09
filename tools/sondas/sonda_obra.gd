extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 9.2 en el juego: una obra puesta por el jugador, de punta a punta, con mouse de
## verdad. B prende la herramienta, el fantasma va al lugar (rumbo al bosque), clic pone la obra;
## a ×5 los peones llevan los troncos de la pila y la levantan; terminada, el depósito trae sus
## pilas y su cerca (recortada de la malla). Después se marcan árboles cerca y los troncos van a
## la pila del DEPÓSITO, no a la del campamento. Fotos de cada momento.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_obra.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/obra/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var spot := Vector3.INF
var site_id := -1
var shots := {}
var trees: Array = []
var camp_wood_before := 0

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
func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _screen(pos: Vector3) -> Vector2:
	return root.get_viewport().get_camera_3d().unproject_position(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z))
func _mouse_move(at: Vector2) -> void:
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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _site_wood() -> int:
	var n := 0
	for p in m.stocks.piles:
		if p.tipo == "madera" and int(p.get("obra", -1)) == site_id: n += int(p.n)
	return n

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "build_tool" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			# Lo que ya se cosechó (como si se hubieran talado antes): seis troncos en la pila
			m.stocks.deposit("madera", 6)
			m.stocks.harvested("madera", 6)
			# Un lugar que se pueda, rumbo al árbol más cerca, a 2/3 del camino
			var h = m.harvest
			var best := -1
			var bd := INF
			for i in h.nodes.size():
				if h.nodes[i].tipo != "arbol": continue
				var dd: float = Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(Vector2(t.spawn.x, t.spawn.z))
				if dd < bd:
					bd = dd
					best = i
			var tree: Vector3 = h.nodes[best].pos
			for k in 40:
				var f := 0.62 - k * 0.012
				var q: Vector3 = t.spawn.lerp(tree, f) + Vector3(sin(k) * 3.0, 0, cos(k) * 3.0)
				if m.build_tool.check(q) == "":
					spot = q
					break
			_check("hay un lugar para el depósito", spot != Vector3.INF, str(spot))
			m.camera_rig.yaw = 0.8
			_focus_on(spot, 30.0)
			_next()
		1:
			if _wait(1500): return false
			_key(KEY_B)
			_next()
		2:
			if _wait(300): return false
			_check("B prende la herramienta", m.build_tool.active)
			_mouse_move(_screen(spot))
			_next()
		3:
			if _wait(600): return false
			_check("el fantasma va al lugar y se puede", m.build_tool.valid and m.build_tool.ghost_pos.distance_to(spot) < 1.0, "%s · fantasma en %s, lugar %s, pantalla %s" % [m.build_tool.why_not, str(m.build_tool.ghost_pos), str(spot), str(_screen(spot))])
			_shot("obra_01_fantasma.png")
			_click(_screen(spot))
			_next()
		4:
			if _wait(500): return false
			_check("el clic pone la obra", m.sites.sites.size() == 1 and not m.build_tool.active)
			site_id = m.sites.sites[0].id
			_shot("obra_02_puesta.png")
			clock.running = true
			clock.set_speed(5.0)
			_next()
		5:
			var s = m.sites.get_site(site_id)
			if not shots.has("llevan") and int(s.llego.get("madera", 0)) >= 2:
				clock.set_speed(1.0)
				_focus_on(s.pos, 16.0)
				shots["llevan"] = Reloj.ms()
			if shots.get("llevan") is int and Reloj.ms() - shots["llevan"] > 800:
				_shot("obra_03_llega_material.png")
				shots["llevan"] = "ok"
				clock.set_speed(5.0)
			if not shots.has("sube") and m.sites.progress(site_id) > 0.4:
				clock.set_speed(1.0)
				_focus_on(s.pos, 12.0)
				shots["sube"] = Reloj.ms()
			if shots.get("sube") is int and Reloj.ms() - shots["sube"] > 800:
				_shot("obra_04_la_levantan.png")
				shots["sube"] = "ok"
				clock.set_speed(5.0)
			if s.estado == "lista" or clock.hour > 19.0:
				clock.set_speed(1.0)
				_check("la obra se terminó", s.estado == "lista", "a las %.1f, %.0f %%" % [clock.hour, m.sites.progress(site_id) * 100.0])
				var carried := 0
				for p in m.people.all(): carried += p.carry_n if p.carry == "madera" else 0
				_check("los troncos cuadran", m.stocks.amount("madera") + carried + m.sites.delivered("madera") == 6, "%d en pilas, %d en manos, %d en la obra" % [m.stocks.amount("madera"), carried, m.sites.delivered("madera")])
				_check("el depósito trae sus pilas", m.stocks.piles.filter(func(p): return int(p.get("obra", -1)) == site_id).size() == 2)
				_focus_on(s.pos, 14.0)
				_next()
		6:
			if _wait(2500) or m.nav._dirty.size() > 0 or m.nav._baking.size() > 0: return false
			_shot("obra_05_terminada.png")
			# La cerca, recortada: ningún camino la atraviesa (Sites.fence_obstacles; devlog, los bueyes parte a).
			# Antes se miraba que el punto de la malla más cerca del medio del tramo de atrás quedara a más de
			# 0,3 m, y eso depende de dónde cae la obra: el contorno simplificado (edge_max_error, media celda)
			# puede llegar a 0,17 m del eje sin abrir paso. Ahora: caminos de adentro a afuera, cada 0,25 m por
			# el fondo y los dos costados, que llegan y no cortan el eje de la cerca.
			var s = m.sites.get_site(site_id)
			var mp = m.get_world_3d().navigation_map
			var leak := _fence_leaks(s, mp)
			_check("la cerca se rodea", leak.cortan == 0 and leak.no_llegan == 0, "%d caminos: %d la cortan, %d no llegan" % [leak.probados, leak.cortan, leak.no_llegan])
			# Árboles cerca del depósito: sus troncos van a la pila del depósito
			var h = m.harvest
			var cands: Array = []
			for i in h.nodes.size():
				if h.nodes[i].tipo == "arbol" and not h.gone.has(i): cands.append([Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(Vector2(s.pos.x, s.pos.z)), i])
			cands.sort_custom(func(a, b): return a[0] < b[0])
			trees = cands.slice(0, 3).map(func(e): return e[1])
			h.mark(trees, true)
			camp_wood_before = m.stocks.amount("madera") - _site_wood()
			clock.hour = 9.0
			clock.set_speed(5.0)
			_next()
		7:
			var on_way: int = m.people.all().filter(func(p): return p.carry == "madera").size()
			if (not m.harvest.marked.is_empty() or on_way > 0) and clock.hour < 19.0: return false
			clock.set_speed(1.0)
			_check("lo talado cerca va a la pila del depósito", _site_wood() == trees.size(), "%d en el depósito, campamento %d → %d" % [_site_wood(), camp_wood_before, m.stocks.amount("madera") - _site_wood()])
			_focus_on(m.sites.get_site(site_id).pos, 12.0)
			_next()
		8:
			if _wait(1500): return false
			_shot("obra_06_deposito_con_troncos.png")
			var st: Dictionary = m.people_sim.stats
			print("OBRA llevaron=%d construyeron=%d cosecharon=%d · agua %d · no llegaron %d" % [st.hauled, st.built, st.harvested, st.wet, st.unreachable])
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0)
			print("OBRA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Caminos de adentro del corral del depósito a 1,3 m afuera del fondo y de los costados, cada 0,25 m
## (sin salir de la caja de la cerca de atrás, que llega a 1,6 m del medio): cuántos cortan el eje de la
## cerca y cuántos no llegan.
func _fence_leaks(s, mp) -> Dictionary:
	var b := Basis(Vector3.UP, float(s.yaw))
	var inv := b.inverse()
	var info: Dictionary = m.sites.BUILDINGS[s.tipo]
	var hw: float = float(info.ancho) * 0.5
	var hd: float = float(info.fondo) * 0.5
	var axes := [[Vector2(-hw, -hd), Vector2(hw, -hd)], [Vector2(-hw, -hd), Vector2(-hw, hd)], [Vector2(hw, -hd), Vector2(hw, hd)]]
	var pairs: Array = []
	for k in 16:
		var u := -1.9 + 0.25 * k
		pairs.append([Vector3(u, 0, -1.3), Vector3(u, 0, -hd - 1.3)])
	for k in 13:
		var v := -1.3 + 0.25 * k
		pairs.append([Vector3(-1.9, 0, v), Vector3(-hw - 1.3, 0, v)])
		pairs.append([Vector3(1.9, 0, v), Vector3(hw + 1.3, 0, v)])
	var out := {"probados": pairs.size(), "cortan": 0, "no_llegan": 0}
	for e in pairs:
		var a: Vector3 = s.pos + b * (e[0] as Vector3)
		var z: Vector3 = s.pos + b * (e[1] as Vector3)
		var to := Vector3(z.x, t.ground_height(z.x, z.z), z.z)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(mp, Vector3(a.x, t.ground_height(a.x, a.z), a.z), to, true)
		if path.is_empty() or Vector2(path[path.size() - 1].x - to.x, path[path.size() - 1].z - to.z).length() > 0.5:
			out.no_llegan += 1
			continue
		for i in range(1, path.size()):
			var p0: Vector3 = inv * (path[i - 1] - s.pos)
			var p1: Vector3 = inv * (path[i] - s.pos)
			if axes.any(func(ax): return Geometry2D.segment_intersects_segment(Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), ax[0], ax[1]) != null):
				out.cortan += 1
				break
	return out

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
