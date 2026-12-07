extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La caza en el juego (paso 12b; docs/ALDEANOS.md 5.21; docs/referencias/fase12/caza_1_cazador.jpg,
## paneles HUNTER'S LODGE, THE HUNTER, THE HUNT, BRINGING IT HOME y HUNTING GROUND). La cabaña del
## cazador al borde del bosque, rumbo al manchón de ciervos más cerca, con su cazador: sale con el arco,
## el último tramo agachado (foto), tensa el arco (foto), la flecha vuela, el ciervo cae y la manada huye;
## se lo carga al hombro (foto), lo carnea en la mesa (foto) y quedan la carne en su pila y la piel
## apilada (foto). El panel de la cabaña dice la manada y el límite.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_caza.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/caza/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var lodge := -1
var herd := -1
var hunter = null
var herd0 := 0
var meat0 := 0
var shots := {"acecha": false, "tensa": false, "trae": false, "carnea": false}
var phase_seen := {}
var fled_after_kill := false
var kill_pos := Vector3.INF

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
## La cámara del lado abierto (el del campamento: el bosque queda atrás y no tapa), de tres cuartos,
## mirando a `p` y a lo que mira (`toward` entra en el cuadro). La cámara queda en el pivote + (sin yaw, cos yaw).
func _side_view(p: Vector3, toward: Vector3, zoom: float) -> void:
	var open := Vector2(t.spawn.x - p.x, t.spawn.z - p.z).normalized()
	var aim := Vector2(toward.x - p.x, toward.z - p.z).normalized()
	var side := 1.0 if open.angle_to(aim) < 0.0 else -1.0   # de costado al tiro, del lado abierto
	m.camera_rig.yaw = atan2(open.x, open.y) + side * 0.5
	_focus_on(p.lerp(toward, 0.25) if p.distance_to(toward) < 20.0 else p, zoom)

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if hunter != null:
		var st: Dictionary = hunter.current_step()
		var key := "%s:%s" % [st.get("k", ""), st.get("fase", st.get("anim", ""))]
		phase_seen[key] = true
	match fase:
		0:
			m = current_scene
			if m == null or not "wildlife" in m or m.wildlife == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 7.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			# El manchón más cerca y la cabaña a ~38 m de él, del lado del campamento
			var best := INF
			for pl in m.wildlife.places:
				var d: float = Vector2(pl.centro.x - t.spawn.x, pl.centro.z - t.spawn.z).length()
				if d < best:
					best = d
					herd = int(pl.i)
			var c: Vector3 = m.wildlife.places[herd].centro
			var dir := Vector3(t.spawn.x - c.x, 0, t.spawn.z - c.z).normalized()
			m.build_tool.tipo = "cazador"
			var q := Vector3.INF
			for r in range(30, 60, 2):
				for k in 9:
					var cand: Vector3 = c + dir.rotated(Vector3.UP, (k - 4) * 0.12) * float(r)
					if m.build_tool.check(cand) == "" and m.harvest.ids_in(cand, 5.5, "arbol", 1).is_empty():   # sin árboles encima (el chequeo de obra no los mira)
						q = cand
						break
				if q != Vector3.INF: break
			_check("hay lugar para la cabaña al borde del bosque", q != Vector3.INF)
			if q == Vector3.INF: quit(1); return false
			m.build_tool.set_active(true, "cazador")
			m.build_tool.yaw = atan2(c.x - q.x, c.z - q.z) + PI   # la puerta mira al campamento
			lodge = m.build_tool.place_at(q)
			m.build_tool.set_active(false)
			var s = m.sites.get_site(lodge)
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = m.sites.work_of(s)
			s.estado = "lista"
			m.sites.changed.emit(lodge)
			m.sites.set_cupo(lodge, 1)
			m.people_sim.jobs_dirty = true
			herd0 = m.wildlife.count(herd)
			meat0 = m.stocks.amount("carne")
			_next()
		1:   # su cazador
			if _wait(1500): return false
			for p in m.people.all():
				if p.job == lodge: hunter = p
			if hunter == null:
				if _wait(30000): return false
				_check("tiene su cazador", false)
				quit(1)
				return false
			_check("tiene su cazador", true, hunter.name)
			m.site_card.select(lodge)
			var lp: Vector3 = m.sites.get_site(lodge).pos
			var open := Vector2(t.spawn.x - lp.x, t.spawn.z - lp.z).normalized()
			m.camera_rig.yaw = atan2(open.x, open.y) + 0.4   # del lado del campamento
			_focus_on(lp, 40.0)
			_next()
		2:
			if _wait(1500): return false
			var txt: String = m.site_card._zone_text.text if "_zone_text" in m.site_card else ""
			_check("el panel dice la manada y el límite", txt.contains("ciervos") and txt.to_lower().contains("deja 3"), txt.replace("\n", " / "))
			_check("la zona a la vista", m.site_card._zone != null and m.site_card._zone.visible)
			_shot("caza_00_cabana_zona.png")
			m.site_card.close()
			clock.set_speed(2.0)
			_next()
		3:   # agachado
			var st: Dictionary = hunter.current_step()
			if String(st.get("anim", "")) == "acechar" and hunter.walking:
				var prey: Dictionary = m.wildlife.animals.get(int(st.get("presa", -1)), {})
				clock.set_speed(1.0)
				if not prey.is_empty(): _side_view(hunter.position, prey.pos, 22.0)
				t0 = Reloj.ms()
				fase = 4
				return false
			if _wait(150000): return false
			_check("se acerca agachado", false, str(st))
			quit(1)
			return false
		4:
			if _wait(900): return false
			_shot("caza_01_acecha.png")
			shots.acecha = true
			_check("agachado de verdad (el gesto)", _archer().x > 0.6, str(_archer()))
			_next()
		5:   # tensa el arco
			var st: Dictionary = hunter.current_step()
			if String(st.get("k", "")) == "cazar" and String(st.get("fase", "")) == "apuntar" and hunter.step_t > 1.15:
				var prey: Dictionary = m.wildlife.animals.get(int(st.get("presa", -1)), {})
				if not prey.is_empty(): _side_view(hunter.position, prey.pos, 20.0)
				_shot("caza_02_tensa.png")
				shots.tensa = true
				_check("el arco arriba y la cuerda tensa", _archer().y > 0.8 and _archer().z > 0.5, str(_archer()))
				_next()
				return false
			if _wait(150000): return false
			_check("tensa el arco", false, str(st))
			quit(1)
			return false
		6:   # cae
			if m.wildlife.carcasses.size() > 0:
				var id: int = m.wildlife.carcasses.keys()[0]
				kill_pos = m.wildlife.carcasses[id].pos
				_check("la flecha vuela", m.get_node("Flechas").shot >= 1, "%d flechas" % m.get_node("Flechas").shot)
				_check("cae el ciervo", true, "%d tiros" % int(m.people_sim.stats.get("flechas", 0)))
				_next()
				return false
			if _wait(120000): return false
			_check("cae el ciervo", false, "%d flechas" % int(m.people_sim.stats.get("flechas", 0)))
			quit(1)
			return false
		7:
			if _wait(1500): return false
			var fleeing := 0
			for id in m.wildlife.animals:
				if int(m.wildlife.animals[id].lugar) == herd and m.wildlife_run.state(id) == "huye": fleeing += 1
			_check("la manada huye", fleeing >= 1, "%d" % fleeing)
			_next()
		8:   # al hombro
			if hunter.carry.begins_with("presa_") and hunter.walking:
				clock.set_speed(1.0)
				var h: Vector3 = hunter.heading
				_side_view(hunter.position, hunter.position + h, 18.0)
				t0 = Reloj.ms()
				fase = 9
				return false
			if _wait(90000): return false
			_check("se lo carga al hombro", false, str(hunter.current_step()))
			quit(1)
			return false
		9:
			if _wait(700): return false
			_shot("caza_03_lo_trae.png")
			var c: Dictionary = m.wildlife.carcasses.values()[0] if not m.wildlife.carcasses.is_empty() else {}
			_check("lo lleva él", not c.is_empty() and int(c.por) == hunter.id)
			clock.set_speed(3.0)
			_next()
		10:   # carnea
			var st: Dictionary = hunter.current_step()
			if String(st.get("k", "")) == "carnear" and hunter.step_t > 3.0:
				clock.set_speed(1.0)
				var s = m.sites.get_site(lodge)
				_side_view(hunter.position, m.sites.table_of(s), 16.0)
				t0 = Reloj.ms()
				fase = 11
				return false
			if _wait(150000): return false
			_check("lo carnea en la mesa", false, str(st))
			quit(1)
			return false
		11:
			if _wait(900): return false
			_shot("caza_04_carnea.png")
			var c: Dictionary = m.wildlife.carcasses.values()[0] if not m.wildlife.carcasses.is_empty() else {}
			_check("el ciervo en la mesa", not c.is_empty() and int(c.get("mesa", -1)) == lodge)
			clock.set_speed(3.0)
			_next()
		12:   # la carne y la piel
			if m.stocks.amount("carne") > meat0:
				_check("la carne en su pila", m.stocks.amount("carne") - meat0 >= 10, "%d" % (m.stocks.amount("carne") - meat0))
				_check("y la piel", m.stocks.amount("piel") >= 1, "%d" % m.stocks.amount("piel"))
				_check("la manada tiene uno menos", m.wildlife.count(herd) == herd0 - 1 + _births(), "%d → %d" % [herd0, m.wildlife.count(herd)])
				var s = m.sites.get_site(lodge)
				clock.set_speed(1.0)
				var open := Vector2(t.spawn.x - s.pos.x, t.spawn.z - s.pos.z).normalized()
				m.camera_rig.yaw = atan2(open.x, open.y) + 0.5
				_focus_on(s.pos, 16.0)
				_next()
				return false
			if _wait(120000): return false
			_check("la carne en su pila", false)
			quit(1)
			return false
		13:
			if _wait(1500): return false
			_shot("caza_05_pilas.png")
			_check("pasó por todo: acercarse, acechar, apuntar", phase_seen.has("ir:acechar") and phase_seen.has("cazar:apuntar"), str(phase_seen.keys()))
			print("SONDA_CAZA ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

## Las crías que nacieron mientras tanto (para no confundirlas con la que se cazó).
func _births() -> int:
	return 0

## El gesto del cazador (crouch, aim, draw).
func _archer() -> Vector3:
	var body: Dictionary = m.people_view._near.get(hunter.id, {})
	var a = body.get("archer")
	return Vector3(a.crouch, a.aim, a.draw) if a != null else Vector3(-1, -1, -1)

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
