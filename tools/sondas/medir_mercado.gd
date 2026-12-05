extends SceneTree
## La medición del mercado (paso 10·4d; docs/ALDEANOS.md 5.18): tres chozas terminadas cerca del
## campamento, con un puesto de mercado entre ellas (puesto=1) o sin él (puesto=0), y varios días de
## verano a velocidad 30. Cuenta lo que el puesto tiene que cambiar: los mandados de la gente para su
## casa (despensa, leña, agua), los repartos del mercader, los metros que camina la gente y cuánto
## tiempo trabaja. El año emulado ponía el puesto recién en invierno y no medía nada (devlog del 5-dic).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/medir_mercado.gd -- semilla=1234 puesto=1 dias=4
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var stall := -1
var huts: Array = []
var work_sites: Array = []
var with_stall := true
var days := 4
var day0 := 0
var walked := 0.0           ## metros caminados por toda la gente (afuera)
var working := 0.0          ## segundos de juego de gente trabajando
var errands0 := 0
var last := {}              ## persona → dónde estaba el cuadro anterior
var waits := {}
var by_step := {}           ## paso → segundos de juego de gente haciéndolo (para el reparto del tiempo)
const WORK := ["trabajar", "construir", "partir", "campo", "trillar", "entregar", "dejar", "rastrillar", "salar", "cazar", "carnear", "huerta", "curar"]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "puesto=0": with_stall = false
		if a.begins_with("dias="): days = maxi(int(a.trim_prefix("dias=")), 1)
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
func _spot(tipo: String, from: Vector3, r0: int, r1: int, turn := 0.4) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 2):
		for k in 24:
			var q: Vector3 = from + Vector3(cos(k * TAU / 24.0 + turn), 0, sin(k * TAU / 24.0 + turn)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF
func _place(tipo: String, at: Vector3) -> int:
	m.build_tool.set_active(true, tipo)
	m.build_tool.yaw = 0.0
	var id: int = m.build_tool.place_at(at)
	m.build_tool.set_active(false)
	return id

func _process(d: float) -> bool:
	if Time.get_ticks_msec() > 1500000: print("MERCADO TIMEOUT"); quit(1); return false
	if fase == 2:   # lo que camina y trabaja la gente (en tiempo de juego)
		var dt: float = d   # el delta ya viene en tiempo de juego (el reloj escala el motor)
		for p in m.people.all():
			if not p.hidden() and last.has(p.id): walked += Vector2(p.position.x - last[p.id].x, p.position.z - last[p.id].z).length()
			last[p.id] = p.position
			var k := String(p.current_step().get("k", ""))
			by_step[k] = float(by_step.get(k, 0.0)) + dt
			if k in WORK: working += dt
			if k == "esperar" and p.job >= 0: waits[String(p.current_step().get("que", ""))] = true
	match fase:
		0:
			m = current_scene
			if m == null or not "sites_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = 8   # a principios del verano: no hiela ni nieva, el puesto tiene de dónde llenarse
			clock.hour = 7.0
			var center := _spot("puesto", t.spawn, 16, 50)
			if with_stall: stall = _place("puesto", center)
			for i in 3:
				var hq := _spot("choza", center, 9, 22, 0.4 + i * 2.1)
				if hq == Vector3.INF: continue
				var h := _place("choza", hq)
				if h >= 0:
					huts.append(h)
					_finish(h)
			if stall >= 0:
				_finish(stall)
				m.sites.set_cupo(stall, 1)
			# Oficios para que el tiempo que ahorra el mercado se pueda ir en trabajo (sin ellos, la gente
			# solo espera: la primera prueba dio 0 s de trabajo)
			for tipo in ["lenador", "recolectora", "recolectora"]:
				var wq := _spot(tipo, t.spawn, 20, 60, 1.3 + work_sites.size() * 1.7)
				if wq == Vector3.INF: continue
				var w := _place(tipo, wq)
				if w >= 0:
					_finish(w)
					m.sites.set_cupo(w, 2)
					work_sites.append(w)
					# La zona donde está su recurso, como haría el jugador con "Mover la zona"
					var kind: String = String(m.sites.BUILDINGS[tipo].cosecha)
					var ids: Array = m.harvest.ids_in(wq, 60.0, kind, clock.day)
					if not ids.is_empty():
						var acc := Vector3.ZERO
						for id in ids: acc += m.harvest.nodes[id].pos
						m.sites.set_zone(w, acc / float(ids.size()))
			m.people_sim.jobs_dirty = true
			clock.set_speed(30.0)
			day0 = clock.day
			_next()
		1:   # que se muden
			if _wait(3000): return false
			errands0 = int(m.people_sim.stats.get("errands", 0))
			for p in m.people.all(): last[p.id] = p.position
			_next()
		2:
			if clock.day < day0 + days: return false
			var homes: int = m.people.all().filter(func(p): return p.home in huts).size()
			var merchant: int = m.people.all().filter(func(p): return p.job == stall).size() if stall >= 0 else 0
			print("MERCADO puesto=%d dias=%d semilla=%d: mandados %d · repartos %d · metros %.0f · trabajo %.0f s · viven en las chozas %d · mercader %d · gente %d · oficios %d" % [
				1 if with_stall else 0, days, root.get_node("/root/Game").seed, int(m.people_sim.stats.get("errands", 0)) - errands0,
				int(m.people_sim.stats.get("deliveries", 0)), walked, working, homes, merchant, m.people.count(), work_sites.size()])
			var keys := by_step.keys()
			keys.sort_custom(func(x, y): return float(by_step[x]) > float(by_step[y]))
			for p in m.people.all(): print("  %s puesto %d: %s" % [p.name, p.job, str(p.current_step().get("que", ""))])
			print("ESPERAS " + str(waits.keys()))
			print("PASOS " + ", ".join(keys.slice(0, 12).map(func(k): return "%s %.0f" % [k, float(by_step[k])])))
			quit(0)
	return false
