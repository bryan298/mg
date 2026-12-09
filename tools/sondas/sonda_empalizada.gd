extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La empalizada en el juego (7-dic, pedido del usuario: "prueba bien que los muros funcionen y se adapten bien como
## quiera el jugador o se unan a otro"; Walls, WallTool, WallsView). Contra la navegación DE VERDAD (las pruebas de
## unidad usan un camino recto: no prueban que tape):
##   1. un cuadrado girado (~29°, los muros en diagonal) trazado con la herramienta, cerrado sobre la primera esquina:
##      en obra se ve la zanja; terminado, nadie sale ni entra (ningún camino cruza un muro);
##   2. un portón sobre un tramo terminado: el muro queda partido, los caminos pasan por el portón y por ningún otro lado;
##   3. una T: un muro de adentro pegado a las uniones del cuadrado; la mitad sin portón queda cerrada, la otra no;
##   4. un trazo que cruza un muro: se parte el nuevo en el cruce y el viejo queda igual;
##   5. un portón sobre un tramo a medio hacer: lo que le llevaron vuelve a la pila;
##   6. un ciervo que quiere entrar se planta en el portón; las hojas se abren cuando pasa alguien;
##   7. los peones levantan un tramo de verdad (llevan los troncos y lo construyen);
##   8. guardar y cargar las obras deja los mismos muros y los mismos obstáculos.
## Fotos: la zanja, el cuadrado con su portón y la T, las hojas abiertas, el ciervo en el portón.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_empalizada.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/empalizada/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var C := Vector3.INF        ## el centro del cuadrado
var ang := 0.5
const H := 8.0              ## medio lado (16 m)
var K: Array = []           ## las esquinas
var ring_ids: Array = []
var gate_id := -1
var gate_c := Vector3.INF
var deer := -1
var person = null
var build_id := -1
var build_t0 := 0
var WallsC = null           ## las clases del juego, por nombre (regla 8)

func _initialize() -> void:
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
func _g(p: Vector3) -> Vector3: return Vector3(p.x, t.ground_height(p.x, p.z), p.z)
func _rot(x: float, z: float) -> Vector3: return C + Basis(Vector3.UP, ang) * Vector3(x, 0, z)

## Un cuadrado de 16 m girado, en un lugar que se pueda trazar y sin árboles en el medio.
func _find_square() -> bool:
	for ring in range(30, 140, 6):
		for j in 16:
			C = _g(t.spawn + Vector3(cos(j * TAU / 16.0), 0, sin(j * TAU / 16.0)) * float(ring))
			K = [_g(_rot(-H, -H)), _g(_rot(H, -H)), _g(_rot(H, H)), _g(_rot(-H, H))]
			if m.wall_tool.check(K + [K[0]]) != "": continue
			var trees := 0
			for i in 4: trees += m.wall_tool.trees_on(K[i], K[(i + 1) % 4]).size()
			if trees > 0: continue
			if m.wall_tool.check([_g(_rot(-H - 6, H * 0.5)), _g(_rot(-H + 3, H * 0.5))]) == "":   # el cruce (paso 4) va sobre el lado 3 (fase 12 de Gemini: un `or true` lo salteaba)
				return true
	return false

func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	if s.is_empty(): return
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s))
	s.estado = "lista"
	m.sites.changed.emit(id)

func _half(id: int, f: float) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s)) * f
	m.sites.changed.emit(id)

func _wall_lines(only_walls: bool) -> Array:
	var out: Array = []
	for w in m.sites.wall_list(m.sites.sites, true):
		if only_walls and String(w[3]) != "empalizada": continue
		out.append([w[1], w[2]])
	return out

## El camino de la malla de `a` a `b`: {llega, cruza: si algún tramo del camino atraviesa un muro, cerca: lo más cerca que pasa de `c`}.
func _path(a: Vector3, b: Vector3, c := Vector3.INF) -> Dictionary:
	var p: PackedVector3Array = m.nav.find_path(a, b)
	var reach: bool = p.size() > 0 and Vector2(p[p.size() - 1].x - b.x, p[p.size() - 1].z - b.z).length() < 1.0
	var crosses := false
	var near := INF
	var lines := _wall_lines(true)
	for i in range(1, p.size()):
		if WallsC.blocks_step(p[i - 1], p[i], lines) and WallsC.first_hit(p[i - 1], p[i], lines) >= 0.0:
			crosses = crosses or _really_crosses(p[i - 1], p[i])
		if c != Vector3.INF: near = minf(near, WallsC.dist_to(p[i - 1], p[i], c))
	return {"llega": reach, "cruza": crosses, "cerca": near, "n": p.size()}

## Atraviesa de verdad (sin el alargue de las puntas): de un lado al otro de la línea de un muro.
func _really_crosses(p0: Vector3, p1: Vector3) -> bool:
	for ln in _wall_lines(true):
		if WallsC.cross_t(p0, p1, ln[0], ln[1], 0.0, 0.0) >= 0.0: return true
	return false

func _inside(p: Vector3) -> bool:
	var loc: Vector3 = Basis(Vector3.UP, ang).inverse() * (p - C)
	return absf(loc.x) < H - 0.3 and absf(loc.z) < H - 0.3

func _logs_in_piles() -> int:
	var n := 0
	for p in m.stocks.piles: if String(p.tipo) == "madera": n += int(p.n)
	return n

func _look(at: Vector3, zoom: float, yaw: float) -> void:
	m.camera_rig.yaw = yaw
	m.camera_rig.focus(at, zoom)

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "wall_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			WallsC = load("res://src/work/walls.gd")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			_check("hay lugar para el cuadrado", _find_square())
			# 1 · el cuadrado, con la herramienta: cuatro esquinas y la quinta sobre la primera (cierra)
			m.wall_tool.set_active(true, "empalizada")
			for i in 4: m.wall_tool.mark(K[i])
			var snapped: Dictionary = m.wall_tool.snap_at(K[0] + Vector3(0.6, 0, 0.5))
			_check("la quinta esquina se pega a la primera", String(snapped.get("tipo", "")) == "punta" and Vector3(snapped.pos).distance_to(K[0]) < 0.01)
			m.wall_tool.aim = snapped.pos
			m.wall_tool.aim_snap = snapped
			var before: int = m.sites.sites.size()
			_check("se traza", m.wall_tool.confirm(), m.wall_tool.why_not)
			m.wall_tool.set_active(false)
			ring_ids = m.sites.sites.slice(before).map(func(s): return int(s.id))
			_check("ocho obras de 8 m (cada lado de 16 se parte en dos)", ring_ids.size() == 8, str(ring_ids.size()))
			var logs := 0
			for id in ring_ids: logs += int(m.sites.pide_of(m.sites.get_site(id)).madera)
			_check("pide 96 troncos (3 por módulo de 2 m)", logs == 96, str(logs))
			var last = m.sites.get_site(ring_ids[-1])
			_check("cerró sobre la primera esquina", Vector3(last.b).distance_to(K[0]) < 0.01)
			for k in 3: _half(ring_ids[k], [0.0, 0.35, 0.8][k])
			_look(_rot(-H * 0.5, -H), 14.0, ang + 0.6)
			_next()
		1:
			if _wait(1200): return false
			_shot("empalizada_01_zanja.png")
			for id in ring_ids: _finish(id)
			_look(C, 26.0, ang + 0.4)
			_next()
		2:   # la malla con el cuadrado cerrado
			if _wait(400) or not m.nav.idle(): return false
			var out := _rot(H + 7.0, 1.0)
			var r1 := _path(C, out)
			_check("cerrado: de adentro no se sale", not r1.llega and not r1.cruza, str(r1))
			var r2 := _path(out, C)
			_check("cerrado: de afuera no se entra", not r2.llega and not r2.cruza, str(r2))
			_check("los animales también tienen el muro", m.wildlife_run.barriers.size() == 8, str(m.wildlife_run.barriers.size()))
			# 2 · el portón, sobre el lado 1 a un cuarto (el medio de su primer tramo)
			gate_c = _g(K[1].lerp(K[2], 0.25))
			m.wall_tool.set_active(true, "porton")
			var n_before: int = m.sites.sites.size()
			gate_id = m.wall_tool.place_gate(gate_c + Vector3(0.4, 0, 0.3))
			m.wall_tool.set_active(false)
			_check("se pone el portón", gate_id >= 0, m.wall_tool.why_not)
			var gs = m.sites.get_site(gate_id)
			_check("el portón mide 3 m", absf(WallsC.length_of(gs.a, gs.b) - 3.0) < 0.01, "%.2f" % WallsC.length_of(gs.a, gs.b))
			_check("el tramo cortado: dos pedazos terminados y el portón (en obra)", m.sites.sites.size() == n_before + 2 and m.sites.sites.filter(func(s): return String(s.tipo) == "empalizada" and String(s.estado) == "lista").size() == 9, "%d obras" % (m.sites.sites.size() - n_before))
			gate_c = _g((gs.a as Vector3).lerp(gs.b, 0.5))
			fase = 21
			t0 = Reloj.ms()
		21:   # la malla sin la caja del tramo cortado
			if _wait(400) or not m.nav.idle(): return false
			var r3 := _path(C, _rot(H + 7.0, 1.0), gate_c)
			_check("portón en obra: ya es un hueco (la gente pasa)", r3.llega and not r3.cruza and r3.cerca < 1.6, str(r3))
			_finish(gate_id)
			fase = 3
			t0 = Reloj.ms()
		3:
			if _wait(400) or not m.nav.idle(): return false
			var out := _rot(H + 7.0, -3.0)
			var r := _path(C, out, gate_c)
			_check("con portón: se sale, por el portón y sin cruzar un muro", r.llega and not r.cruza and r.cerca < 1.6, str(r))
			var r_far := _path(C, _rot(-H - 7.0, 0.0), gate_c)
			_check("hacia el otro lado también se sale por el portón (rodea)", r_far.llega and not r_far.cruza and r_far.cerca < 1.6, str(r_far))
			_check("el portón no frena a la gente pero sí a los animales", m.wildlife_run.barriers.size() == 10, str(m.wildlife_run.barriers.size()))
			# 3 · la T: de la unión del lado 0 a la del lado 2 (pegada a las puntas que hay)
			var a0: Dictionary = m.wall_tool.snap_at(K[0].lerp(K[1], 0.5) + Vector3(0.5, 0, -0.4))
			var a1: Dictionary = m.wall_tool.snap_at(K[2].lerp(K[3], 0.5) + Vector3(-0.3, 0, 0.6))
			_check("las puntas de la T se pegan a las uniones", String(a0.tipo) == "punta" and String(a1.tipo) == "punta", "%s %s" % [a0.tipo, a1.tipo])
			var ids_before: Array = m.sites.sites.map(func(s): return [int(s.id), str(s.get("a")), str(s.get("b"))])
			var t_ids: Array = m.wall_tool.place([a0.pos, a1.pos])
			_check("la T: dos obras de 8 m", t_ids.size() == 2, str(t_ids.size()))
			var same := true
			for e in ids_before:
				var s = m.sites.get_site(int(e[0]))
				if s.is_empty() or str(s.get("a")) != e[1] or str(s.get("b")) != e[2]: same = false
			_check("lo que había quedó igual (no se parte)", same)
			for id in t_ids: _finish(id)
			_next()
		4:
			if _wait(400) or not m.nav.idle(): return false
			var in_a := _rot(H * 0.5, 0.0)    # la mitad del lado 1 (con portón)
			var in_b := _rot(-H * 0.5, 0.0)   # la mitad del lado 3 (sin portón)
			var out := _rot(H + 7.0, -3.0)
			var ra := _path(in_a, out, gate_c)
			_check("la mitad con portón sale por el portón", ra.llega and not ra.cruza and ra.cerca < 1.6, str(ra))
			var rb := _path(in_b, out)
			_check("la mitad sin portón queda cerrada", not rb.llega and not rb.cruza, str(rb))
			var rab := _path(in_b, in_a)
			_check("de una mitad a la otra no se pasa", not rab.llega and not rab.cruza, str(rab))
			# 4 · un trazo que cruza el lado 3 a un cuarto (el medio de un tramo): se parte el nuevo
			var p0 := _g(_rot(-H - 5.0, H * 0.5 + 0.7))
			var p1 := _g(_rot(-H + 3.0, H * 0.5 + 0.7))
			var walls_now: Array = m.sites.wall_list(m.sites.sites)
			var crossed: Array = WallsC.crossings(p0, p1, walls_now)
			var old_id: int = int(crossed[0][0]) if not crossed.is_empty() else -1
			var old_ab: String = str([m.sites.get_site(old_id).get("a"), m.sites.get_site(old_id).get("b")]) if old_id >= 0 else ""
			var c_ids: Array = m.wall_tool.place([p0, p1])
			_check("el cruce: el nuevo se parte en dos", c_ids.size() == 2, "%d · %s" % [c_ids.size(), m.wall_tool.why_not])
			if c_ids.size() == 2:
				var cut_at: Vector3 = m.sites.get_site(c_ids[0]).b
				var old = m.sites.get_site(old_id)
				_check("el corte cae sobre el muro viejo", WallsC.dist_to(old.a, old.b, cut_at) < 0.05, "%.3f" % WallsC.dist_to(old.a, old.b, cut_at))
				_check("el viejo queda entero", str([old.a, old.b]) == old_ab)
			for id in c_ids: m.sites.get_site(id)  # quedan en obra: se ven las zanjas
			# 5 · un portón sobre un tramo a medio hacer devuelve los troncos
			var q0 := _g(_rot(H + 5.0, -H))
			var q1 := _g(_rot(H + 5.0, H))
			var lone: Array = m.wall_tool.place([q0, q1])
			_check("un tramo suelto afuera", lone.size() == 2, "%d · %s" % [lone.size(), m.wall_tool.why_not])
			if lone.size() >= 1:
				var ls = m.sites.get_site(lone[0])
				ls.llego = {"madera": 7}
				var logs0 := _logs_in_piles()
				m.wall_tool.set_active(true, "porton")
				var g2: int = m.wall_tool.place_gate((ls.a as Vector3).lerp(ls.b, 0.5))
				m.wall_tool.set_active(false)
				_check("portón sobre un tramo a medio hacer", g2 >= 0, m.wall_tool.why_not)
				_check("los 7 troncos vuelven a la pila", _logs_in_piles() == logs0 + 7, "%d → %d" % [logs0, _logs_in_piles()])
			_look(C, 30.0, ang + 0.35)
			_next()
		5:
			if _wait(1500): return false
			_shot("empalizada_02_cuadrado_porton_T.png")
			# 6 · un ciervo afuera del portón que quiere entrar
			for id in m.wildlife.animals:
				if String(m.wildlife.animals[id].especie) == "ciervo":
					deer = int(id)
					break
			_check("hay un ciervo", deer >= 0)
			if deer >= 0:
				var a: Dictionary = m.wildlife.animals[deer]
				var gs = m.sites.get_site(gate_id)
				var side := Basis(Vector3.UP, ang) * Vector3(1, 0, 0)   # el lado 1 mira a +X del cuadrado
				a.pos = _g(gate_c + side * 4.0)
				var b: Dictionary = m.wildlife_run._body(deer)
				b.estado = "camina"
				m.wildlife_run._walk_to(a, b, _rot(H * 0.5, 0.0), "camina")
			clock.running = true
			clock.set_speed(1.0)
			_look(gate_c, 12.0, ang + PI * 0.5 + 0.5)
			_next()
		6:
			if deer >= 0:
				var a: Dictionary = m.wildlife.animals.get(deer, {})
				if not a.is_empty() and _inside(a.pos): fase = 60   # entró: falla
			if _wait(14000): return false
			var a: Dictionary = m.wildlife.animals.get(deer, {})
			if not a.is_empty():
				_check("el ciervo no entra", not _inside(a.pos), str(a.pos))
				_check("se planta en el portón", WallsC.length_of(a.pos, gate_c) < 3.5, "a %.1f m" % WallsC.length_of(a.pos, gate_c))
			_shot("empalizada_03_ciervo_en_el_porton.png")
			# las hojas se abren cuando pasa alguien
			for p in m.people.all():
				if p.fallen < 0.0:
					person = p
					break
			if person:
				person.position = _g(gate_c + Basis(Vector3.UP, ang) * Vector3(-1.2, 0, 0))
				person.plan = []
				person.step = 0
			_next()
		7:
			if person: person.position = _g(gate_c + Basis(Vector3.UP, ang) * Vector3(-1.2, 0, 0))   # que se quede ahí
			if _wait(1500): return false
			var e: Dictionary = m.walls_view._roots.get(gate_id, {})
			var hojas: Array = e.get("hojas", [])
			_check("el portón terminado tiene sus dos hojas", hojas.size() == 2, str(hojas.size()))
			if hojas.size() == 2: _check("se abren cuando pasa alguien", absf((hojas[0] as Node3D).rotation.y) > 1.0, "%.2f rad" % (hojas[0] as Node3D).rotation.y)
			_shot("empalizada_04_porton_abierto.png")
			if person: person.position = _g(gate_c + Basis(Vector3.UP, ang) * Vector3(-14.0, 0, 0))
			_next()
		8:
			if _wait(2500): return false
			var e: Dictionary = m.walls_view._roots.get(gate_id, {})
			var hojas: Array = e.get("hojas", [])
			if hojas.size() == 2: _check("y se cierran solas", absf((hojas[0] as Node3D).rotation.y) < 0.05, "%.2f rad" % (hojas[0] as Node3D).rotation.y)
			# 7 · los peones levantan un tramo de verdad, cerca del campamento
			var built := false
			for ring in range(16, 60, 4):
				for j in 12:
					var a := _g(t.spawn + Vector3(cos(j * TAU / 12.0), 0, sin(j * TAU / 12.0)) * float(ring))
					var b := _g(a + Vector3(cos(j * TAU / 12.0 + PI * 0.5), 0, sin(j * TAU / 12.0 + PI * 0.5)) * 6.0)
					if m.wall_tool.check([a, b]) != "" or not m.wall_tool.trees_on(a, b).is_empty(): continue
					var ids: Array = m.wall_tool.place([a, b])
					if ids.size() == 1:
						build_id = int(ids[0])
						built = true
						break
				if built: break
			_check("un tramo de 6 m para los peones", build_id >= 0)
			if build_id >= 0:
				var s = m.sites.get_site(build_id)
				s.prioridad = 1
				var at: Vector3 = (s.a as Vector3).lerp(s.b, 0.5) + Vector3(3, 0, 3)
				var pile: int = m.stocks.add_pile("madera", Transform3D(Basis(), _g(at)), _g(at) + Vector3(-1.2, 0, 0))
				m.camp_view.add_pile(pile, "madera", Transform3D(Basis(), _g(at)))
				m.stocks.deposit_at(pile, "madera", 12)
				m.stocks.harvested("madera", 12)
			clock.set_speed(5.0)
			m.people_sim.jobs_dirty = true
			build_t0 = Reloj.ms()
			_next()
		9:
			var s = m.sites.get_site(build_id)
			if not s.is_empty() and String(s.estado) != "lista" and Reloj.ms() - build_t0 < 240000:
				if int(s.llego.get("madera", 0)) >= 9 and m.sites.progress(build_id) > 0.45 and m.sites.progress(build_id) < 0.75 and not s.has("_foto"):
					s["_foto"] = true
					_look((s.a as Vector3).lerp(s.b, 0.5), 11.0, float(s.yaw) + 0.8)
					fase = 91
					t0 = Reloj.ms()
				return false
			_check("los peones la levantaron", not s.is_empty() and String(s.estado) == "lista", "avance %.2f · troncos %s" % [m.sites.progress(build_id), str(s.get("llego", {}))])
			clock.running = false
			# 8 · guardar y cargar
			var back = m.sites.get_script().new()
			back.load_state(m.sites.save_state())
			var w0: Array = m.sites.wall_list(m.sites.sites).map(func(w): return [w[0], (w[1] as Vector3).snapped(Vector3.ONE * 0.001), (w[2] as Vector3).snapped(Vector3.ONE * 0.001), w[3]])
			var w1: Array = back.wall_list(back.sites).map(func(w): return [w[0], (w[1] as Vector3).snapped(Vector3.ONE * 0.001), (w[2] as Vector3).snapped(Vector3.ONE * 0.001), w[3]])
			_check("guardar y cargar: los mismos muros", str(w0) == str(w1), "%d / %d" % [w0.size(), w1.size()])
			_check("y las mismas líneas para los animales", back.barrier_lines().size() == m.sites.barrier_lines().size())
			var obs0 := 0
			var obs1 := 0
			for x in m.sites.sites: if String(x.estado) == "lista": obs0 += m.sites.fence_obstacles(x).size()
			for x in back.sites: if String(x.estado) == "lista": obs1 += back.fence_obstacles(x).size()
			_check("y los mismos obstáculos de la malla", obs0 == obs1, "%d / %d" % [obs0, obs1])
			_check("el número de trazo sigue", back.next_trace() > m.sites.sites.map(func(x): return int(x.get("traza", 0))).max())
			_look(C, 22.0, ang - 0.5)
			_next()
		91:   # la cámara llega y la foto de los peones levantándola
			if _wait(1000): return false
			_shot("empalizada_05_levantandose.png")
			fase = 9
			t0 = Reloj.ms()
		10:
			if _wait(1200): return false
			_shot("empalizada_06_esquinas_postes.png")
			print("EMPALIZADA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
		60:
			_check("el ciervo no entra", false, "entró al cuadrado")
			fase = 6
			t0 = Reloj.ms() - 14000
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
