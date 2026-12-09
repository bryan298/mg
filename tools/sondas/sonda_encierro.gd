extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## ¿Qué pasa si se encierra a la gente sin portón? (7-dic, pedido del usuario: "los muros no se traspasan, ¿qué pasa si
## los encerramos sin puerta?"). Una empalizada cerrada alrededor del campamento, con la gente adentro y sin portón:
##   - nadie la atraviesa en dos días de juego (se mira cada cuadro quién está de qué lado);
##   - qué dice el juego (los avisos), qué les pasa (sed, hambre, muertes) y si la simulación se traba;
##   - con un portón, vuelven a salir.
## Fotos: el campamento encerrado y la gente junto al muro. (Sin tipos del juego ni autoloads directos: regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_encierro.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/encierro/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var WallsC = null
var C := Vector3.INF
var ang := 0.0
var H := 14.0
var K: Array = []
var side0 := {}             ## persona → adentro (true) o afuera, al cerrar
var crossed: Array = []     ## [nombre, hora] de quien pasó de un lado al otro sin portón
var msgs: Array = []
var deaths: Array = []
var day0 := 0
var real0 := 0
var frames := 0
var gate_id := -1
var out_after_gate := {}
var t_gate := 0.0
var walker = null
var gate_c := Vector3.INF
var near_gate := INF
var PlanC = null
var small: Array = []
var trapped_names: Array = []
var hut_id := -1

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
func _inside(p: Vector3) -> bool:
	var loc: Vector3 = Basis(Vector3.UP, ang).inverse() * (p - C)
	return absf(loc.x) < H and absf(loc.z) < H
func _now() -> float: return float(clock.day) * 24.0 + clock.hour

## El cuadrado más chico (de 14 a 30 m de medio lado) que encierra el campamento y se puede trazar.
func _find_ring() -> bool:
	C = m.people_sim.camp
	for h in range(14, 31, 2):
		for k in 6:
			H = float(h)
			ang = k * PI / 12.0
			K = [_g(_rot(-H, -H)), _g(_rot(H, -H)), _g(_rot(H, H)), _g(_rot(-H, H))]
			if m.wall_tool.check(K + [K[0]]) == "": return true
	return false

func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	if s.is_empty(): return
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s))
	s.estado = "lista"
	m.sites.changed.emit(id)

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "wall_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			WallsC = load("res://src/work/walls.gd")
			var ev = root.get_node("/root/Events")
			ev.notify.connect(func(text: String, kind: String): msgs.append("%s [%s] %s" % [_stamp(), kind, text]))
			ev.person_died.connect(func(_id: int, nm: String, cause: String): deaths.append("%s %s: %s" % [_stamp(), nm, cause]))
			clock.running = false
			clock.hour = 9.0
			m.weather.force_now("despejado")
			_check("hay lugar para encerrar el campamento", _find_ring(), "medio lado %d m" % int(H))
			var well_in := false
			for w in m.people_sim.water: if _inside(w.uso): well_in = true
			print("EL POZO VIEJO queda %s del muro" % ("ADENTRO" if well_in else "AFUERA"))
			var ids: Array = m.wall_tool.place(K + [K[0]])
			_check("se traza el cerco", ids.size() > 0, m.wall_tool.why_not)
			for id in ids: _finish(id)
			for p in m.people.all(): side0[p.id] = _inside(p.position)
			print("AL CERRAR: %d adentro, %d afuera" % [side0.values().count(true), side0.values().count(false)])
			m.camera_rig.yaw = 0.6
			m.camera_rig.focus(C, 34.0)
			_next()
		1:
			if _wait(400) or not m.nav.idle(): return false
			_shot("encierro_01_cerrado.png")
			var far := _g(_rot(H + 12.0, 0.0))
			var p: PackedVector3Array = m.nav.find_path(C, far)
			_check("la malla: del campamento no se sale", p.size() == 0 or WallsC.length_of(p[p.size() - 1], far) > 2.0)
			day0 = clock.day
			real0 = Time.get_ticks_msec()
			walker = _order_out("quiere salir del cerco")
			clock.running = true
			clock.set_speed(10.0)
			_next()
		2:   # dos días de juego encerrados
			frames += 1
			_watch()
			if _now() < float(day0) * 24.0 + 9.0 + 48.0: return false
			clock.running = false
			var secs := (Time.get_ticks_msec() - real0) / 1000.0
			print("DOS DÍAS ENCERRADOS en %.1f s de reloj (%d cuadros, %.1f ms por cuadro)" % [secs, frames, secs * 1000.0 / maxf(frames, 1)])
			_check("nadie atravesó el muro", crossed.is_empty(), str(crossed.slice(0, 6)))
			if walker:
				var lw: Vector3 = Basis(Vector3.UP, ang).inverse() * (walker.position - C)
				_check("el que quiso salir quedó adentro", maxf(absf(lw.x), absf(lw.z)) < H, "%s en %s" % [walker.name, str(lw)])
			_check("el juego avisa que el campamento quedó cerrado", msgs.any(func(x): return "cerró el campamento sin portón" in x), str(msgs.filter(func(x): return "empalizada" in x.to_lower())))
			_check("una sola vez", msgs.filter(func(x): return "cerró el campamento" in x).size() == 1)
			_report()
			for pp in m.people.all():
				if _inside(pp.position):
					m.camera_rig.yaw = 0.3
					m.camera_rig.focus(pp.position, 16.0)
					break
			_next()
		3:
			if _wait(1200): return false
			_shot("encierro_02_adentro.png")
			# un portón: vuelven a salir
			var mid: Vector3 = K[1].lerp(K[2], 0.35)
			m.wall_tool.set_active(true, "porton")
			gate_id = m.wall_tool.place_gate(mid)
			m.wall_tool.set_active(false)
			_check("se pone un portón", gate_id >= 0, m.wall_tool.why_not)
			_finish(gate_id)
			msgs.clear()
			t_gate = _now()
			gate_c = (m.sites.get_site(gate_id).a as Vector3).lerp(m.sites.get_site(gate_id).b, 0.5)
			fase = 31
			t0 = Reloj.ms()
		31:   # la malla con el portón; recién ahí sale
			if _wait(400) or not m.nav.idle(): return false
			walker = _order_out("sale por el portón")
			t_gate = _now()
			clock.running = true
			fase = 4
			t0 = Reloj.ms()
		4:   # un día con portón
			for pp in m.people.all():
				if bool(side0.get(pp.id, true)) and not _inside(pp.position): out_after_gate[pp.id] = true
				if pp == walker: near_gate = minf(near_gate, WallsC.length_of(pp.position, gate_c))
			if _now() < t_gate + 24.0 and _wait(200000): return false
			clock.running = false
			_check("con el portón salen", out_after_gate.has(walker.id) if walker else false, "%d salieron" % out_after_gate.size())
			_check("y salen por el portón", near_gate < 2.5, "pasó a %.1f m del portón" % near_gate)
			_check("y avisa que ya hay salida", msgs.any(func(x): return "ya se puede salir" in x), str(msgs.slice(0, 4)))
			print("AVISOS CON PORTÓN (%d):" % msgs.size())
			for x in msgs.slice(0, 12): print("   ", x)
			# Dos encerrados lejos del campamento: el aviso los nombra
			var spot := Vector3.INF
			for ring in range(50, 140, 6):
				for j in 16:
					var c := _g(C + Vector3(cos(j * TAU / 16.0), 0, sin(j * TAU / 16.0)) * float(ring))
					var sq := [_g(c + Vector3(-4, 0, -4)), _g(c + Vector3(4, 0, -4)), _g(c + Vector3(4, 0, 4)), _g(c + Vector3(-4, 0, 4))]
					if m.wall_tool.check(sq + [sq[0]]) != "": continue
					spot = c
					small = sq
					break
				if spot != Vector3.INF: break
			_check("hay lugar para un cerco chico lejos", spot != Vector3.INF)
			var two: Array = []
			for pp in m.people.all():
				if pp.fallen < 0.0 and not pp.in_cradle and two.size() < 2:
					pp.position = _g(spot + Vector3(-1.0 + two.size() * 2.0, 0, 0.5))
					pp.plan = [PlanC.wait(400.0, "espera")]
					pp.step = 0
					m.people_sim._walks.erase(pp.id)
					two.append(String(pp.name).get_slice(" ", 0))
			trapped_names = two
			msgs.clear()
			for id in m.wall_tool.place(small + [small[0]]): _finish(id)
			clock.running = false
			fase = 5
			t0 = Reloj.ms()
		5:
			if _wait(600) or not m.nav.idle(): return false
			if _wait(1500): return false
			var warn: Array = msgs.filter(func(x): return "sin salida" in x)
			_check("avisa a los encerrados lejos, por su nombre", warn.size() == 1 and trapped_names.all(func(nm): return nm in warn[0]), str(msgs))
			# Una choza que tapa el portón (la revisión de la fase 10: una obra que no es muro ya no miraba el encierro)
			msgs.clear()
			hut_id = m.sites.place("choza", _g(gate_c), ang)
			_finish(hut_id)
			fase = 6
			t0 = Reloj.ms()
		6:
			if _wait(600) or not m.nav.idle(): return false
			if _wait(1500): return false
			_check("una choza en el portón también cierra el campamento, y avisa", msgs.any(func(x): return "cerró el campamento sin portón" in x), str(msgs))
			msgs.clear()
			var why: String = m.demolish_site(hut_id)
			_check("se demuele la choza", why == "", why)
			fase = 7
			t0 = Reloj.ms()
		7:
			if _wait(600) or not m.nav.idle(): return false
			if _wait(1500): return false
			_check("al demolerla, el campamento vuelve a tener salida", String(m._enclosed_key).begins_with("true"), "%s · %s" % [m._enclosed_key, str(msgs)])
			print("ENCIERRO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Manda a alguien de adentro a un punto lejos, afuera del cerco (del lado del portón).
func _order_out(what: String):
	if PlanC == null: PlanC = load("res://src/people/plan.gd")
	for p in m.people.all():
		if p.fallen >= 0.0 or not _inside(p.position) or p.in_cradle: continue
		var far := _g(_rot(H + 14.0, H * 0.3))
		p.plan = [PlanC.go_to(far, what), PlanC.wait(600.0, "mira el campo")]
		p.step = 0
		p.step_t = 0.0
		m.people_sim._walks.erase(p.id)
		return p
	return null

func _stamp() -> String:
	return "día %d %02d:%02d" % [clock.day, int(clock.hour), int(fmod(clock.hour, 1.0) * 60.0)] if clock else "?"

## Cada cuadro: quién cambió de lado (sin portón no se puede).
var in_wall := {}   ## persona → la primera vez que se metió en la franja del muro (a menos de medio metro de la línea)
func _watch() -> void:
	for p in m.people.all():
		var lc: Vector3 = Basis(Vector3.UP, ang).inverse() * (p.position - C)
		var dl := minf(absf(absf(lc.x) - H), absf(absf(lc.z) - H))
		if dl < 0.5 and (absf(lc.x) < H + 0.5 and absf(lc.z) < H + 0.5) and not in_wall.has(p.id):
			var w = m.people_sim._walks.get(p.id, {}).get("walk")
			in_wall[p.id] = true
			print("EN EL MURO: %s %s local %s · %s · %s · camino %s" % [_stamp(), p.name, str(lc), String(p.current_step().get("k", "-")), String(p.current_step().get("que", "")), str(Array(w.points).map(func(q): return Basis(Vector3.UP, ang).inverse() * (q - C))) if w else "-"])
		if not side0.has(p.id): side0[p.id] = _inside(p.position)   # nacido o llegado después
		var lc2: Vector3 = Basis(Vector3.UP, ang).inverse() * (p.position - C)
		var far := maxf(absf(lc2.x), absf(lc2.z))
		if far > H - 0.5 and far < H + 0.15: continue   # sobre la franja del muro: todavía de ningún lado
		var now := far <= H - 0.5
		if now != bool(side0[p.id]):   # del otro lado, aunque sea pegado al muro (Ciriaco quedó a 0,28 m: eso también es un cruce)
			crossed.append([p.name, _stamp(), str(lc2)])
			side0[p.id] = now

func _report() -> void:
	var inside := 0
	var low_water := 0
	var low_food := 0
	var hyd := 100.0
	var sat := 100.0
	for p in m.people.all():
		if not _inside(p.position): continue
		inside += 1
		hyd = minf(hyd, float(p.needs.get("hidratacion", 100.0)))
		sat = minf(sat, float(p.needs.get("saciedad", 100.0)))
		if float(p.needs.get("hidratacion", 100.0)) < 30.0: low_water += 1
		if float(p.needs.get("saciedad", 100.0)) < 30.0: low_food += 1
	print("ADENTRO: %d vivos · sed (hidratación más baja) %.0f · hambre (saciedad más baja) %.0f · con mucha sed %d · con mucha hambre %d" % [inside, hyd, sat, low_water, low_food])
	print("MUERTES (%d):" % deaths.size())
	for d in deaths: print("   ", d)
	var kinds := {}
	for x in msgs:
		var k: String = x.get_slice("] ", 1).left(60)
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("AVISOS (%d, %d distintos):" % [msgs.size(), kinds.size()])
	for k in kinds: print("   %3d × %s" % [kinds[k], k])
	var why := {}
	for p in m.people.all():
		var st: Dictionary = p.current_step()
		var w := "%s · %s" % [String(st.get("k", "-")), String(st.get("que", "")).left(50)]
		why[w] = int(why.get(w, 0)) + 1
	print("QUÉ HACEN AL FINAL:")
	for w in why: print("   %2d × %s" % [why[w], w])
	print("CAMINOS: ", m.people_sim.stats.get("retargets", 0), " destinos cambiados · ", m.people_sim.stats.get("unreachable_work", 0), " trabajos inalcanzables")
	for p in m.people.all():
		if _inside(p.position): continue
		var loc: Vector3 = Basis(Vector3.UP, ang).inverse() * (p.position - C)
		print("NO ADENTRO: %s en %s (local %s) · %s · %s · caído %s" % [p.name, str(p.position), str(loc), String(p.current_step().get("k", "-")), String(p.current_step().get("que", "")), str(p.fallen)])
		var w = m.people_sim._walks.get(p.id, {}).get("walk")
		if w: print("   camino: ", Array(w.points).map(func(q): return Basis(Vector3.UP, ang).inverse() * (q - C)))
		var st: Dictionary = p.current_step()
		var tg := Vector3(float(st.get("x", st.get("mx", 0.0))), 0.0, float(st.get("z", st.get("mz", 0.0))))
		print("   destino local: ", Basis(Vector3.UP, ang).inverse() * (tg - C), " · paso: ", st)
		print("   en la malla: ", NavigationServer3D.map_get_closest_point(m.get_world_3d().navigation_map, p.position).distance_to(p.position))

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
