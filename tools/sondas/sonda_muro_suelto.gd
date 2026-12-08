extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las puntas sueltas de un muro (7-dic, el revisor: lo normal mientras se levanta un cerco son tramos terminados con
## las puntas al aire). Un tramo de 12 m terminado, derecho (0°) y girado (35°): los caminos de la malla que lo rodean
## por la punta no cruzan su línea (si la cruzaran, el freno de la gente, Walls.person_blocked, los dejaría trabados) ni
## la línea alargada que frena a los animales; y una persona y un ciervo mandados al otro lado llegan rodeando, sin
## chocar contra el muro. (Sin tipos del juego ni autoloads directos: regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_muro_suelto.gd -- semilla=1234
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var WallsC = null
var PlanC = null
var walls: Array = []      ## [id, a, b, giro]
var k := 0
var walker = null
var target := Vector3.INF
var deer := -1
var deer_target := Vector3.INF
var muro0 := 0
var animal0 := 0

func _initialize() -> void:
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _g(p: Vector3) -> Vector3: return Vector3(p.x, t.ground_height(p.x, p.z), p.z)

## Un tramo de 12 m con `yaw`, en un lugar que se pueda trazar, sin árboles y con 14 m libres alrededor.
func _place(yaw: float, from_ring: int) -> Array:
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	for ring in range(from_ring, 160, 6):
		for j in 16:
			var c := _g(t.spawn + Vector3(cos(j * TAU / 16.0), 0, sin(j * TAU / 16.0)) * float(ring))
			var a := _g(c - dir * 6.0)
			var b := _g(c + dir * 6.0)
			if m.wall_tool.check([a, b]) != "" or not m.wall_tool.trees_on(a, b).is_empty(): continue
			var side := Vector3(-dir.z, 0, dir.x)
			if m.wall_tool.check([_g(a - dir * 8.0 + side * 8.0), _g(b + dir * 8.0 - side * 8.0)]) != "": continue   # lugar alrededor
			var ids: Array = m.wall_tool.place([a, b])
			if ids.size() != 1: continue
			var s = m.sites.get_site(ids[0])
			s.llego = m.sites.pide_of(s).duplicate()
			s.trabajo = float(m.sites.work_of(s))
			s.estado = "lista"
			m.sites.changed.emit(ids[0])
			return [int(ids[0]), a, b, yaw]
	return []

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "wall_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			WallsC = load("res://src/work/walls.gd")
			PlanC = load("res://src/people/plan.gd")
			clock.running = false
			for yaw in [0.0, deg_to_rad(35.0)]:
				var w := _place(yaw, 40 if walls.is_empty() else 70)
				_check("hay lugar para un tramo suelto a %d°" % int(rad_to_deg(yaw)), not w.is_empty())
				if not w.is_empty(): walls.append(w)
			t0 = Reloj.ms()
			fase = 1
		1:
			if _wait(400) or not m.nav.idle(): return false
			for w in walls:
				var a: Vector3 = w[1]
				var b: Vector3 = w[2]
				var dir := (b - a).normalized()
				var side := Vector3(-dir.z, 0, dir.x)
				var crosses := 0
				var animal := 0
				var arrive := 0
				var n := 0
				for along in [-7.0, -6.5, -6.0, -5.0, -3.0, 0.0, 3.0, 5.0, 6.0, 6.5, 7.0]:   # de un costado al otro, cerca de las puntas sobre todo
					for off in [1.5, 3.0, 6.0]:
						var mid: Vector3 = a.lerp(b, 0.5) + dir * float(along)
						var p0 := _g(mid + side * float(off))
						var p1 := _g(mid - side * float(off))
						var path: PackedVector3Array = m.nav.find_path(p0, p1)
						n += 1
						if path.size() > 0 and WallsC.length_of(path[path.size() - 1], p1) < 1.0: arrive += 1
						if WallsC.path_crosses(path, [[a, b]]): crosses += 1
						for i in range(1, path.size()):
							if WallsC.first_hit(path[i - 1], path[i], [[a, b]]) >= 0.0:
								animal += 1
								break
				_check("a %d°: ningún camino de la malla cruza la línea del muro" % int(rad_to_deg(float(w[3]))), crosses == 0, "%d de %d" % [crosses, n])
				_check("a %d°: todos llegan rodeando" % int(rad_to_deg(float(w[3]))), arrive == n, "%d de %d" % [arrive, n])
				print("   a %d°: %d de %d caminos rozan la línea alargada de los animales (%.2f m más allá de cada punta)" % [int(rad_to_deg(float(w[3]))), animal, n, WallsC.BARRIER_PAD])
			# una persona y un ciervo, mandados al otro lado del primer tramo, cerca de la punta
			var w0: Array = walls[0]
			var dir0 := (Vector3(w0[2]) - Vector3(w0[1])).normalized()
			var side0 := Vector3(-dir0.z, 0, dir0.x)
			var mid0: Vector3 = Vector3(w0[1]).lerp(w0[2], 0.5)
			target = _g(mid0 + dir0 * 4.0 - side0 * 4.0)
			for p in m.people.all():
				if p.fallen < 0.0 and not p.in_cradle:
					walker = p
					break
			walker.position = _g(mid0 + dir0 * 4.0 + side0 * 4.0)
			walker.plan = [PlanC.go_to(target, "rodea el muro"), PlanC.wait(600.0, "espera")]
			walker.step = 0
			walker.step_t = 0.0
			m.people_sim._walks.erase(walker.id)
			muro0 = int(m.people_sim.stats.get("muro", 0))
			for id in m.wildlife.animals:
				if String(m.wildlife.animals[id].especie) == "ciervo":
					deer = int(id)
					break
			if deer >= 0:
				var an: Dictionary = m.wildlife.animals[deer]
				an.pos = _g(mid0 - dir0 * 4.0 + side0 * 4.0)
				deer_target = _g(mid0 - dir0 * 4.0 - side0 * 4.0)
				var bd: Dictionary = m.wildlife_run._body(deer)
				m.wildlife_run._walk_to(an, bd, deer_target, "camina")
				animal0 = int(m.wildlife_run.stats.get("muros", 0))
			clock.running = true
			clock.set_speed(1.0)
			t0 = Reloj.ms()
			fase = 2
		2:
			var done_p: bool = WallsC.length_of(walker.position, target) < 1.2
			if not done_p and _wait(40000): return false
			_check("la persona llega rodeando la punta", done_p, "a %.1f m" % WallsC.length_of(walker.position, target))
			_check("sin chocar con el muro", int(m.people_sim.stats.get("muro", 0)) == muro0, "%d choques" % (int(m.people_sim.stats.get("muro", 0)) - muro0))
			if deer >= 0 and m.wildlife.animals.has(deer):
				var an: Dictionary = m.wildlife.animals[deer]
				print("   el ciervo: a %.1f m de su destino · %d choques con muros · estado %s" % [WallsC.length_of(an.pos, deer_target), int(m.wildlife_run.stats.get("muros", 0)) - animal0, m.wildlife_run.state(deer)])
			print("MURO SUELTO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false
