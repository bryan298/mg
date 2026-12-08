extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Los 8 náufragos (paso 7.1 de docs/ALDEANOS.md): de día pasean cerca del campamento y de
## noche se juntan en él. Fotos de cerca (con nombres y rasgos), de lejos y de noche; y que
## nadie pise el agua, que todos se muevan, que todos tengan algo que hacer y los FPS.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var start := {}
var fails := 0
var frames := 0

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
func _people() -> Array: return m.people.all()

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	frames += 1
	match fase:
		0:
			m = current_scene
			if m == null or not "nav" in m or m.nav == null or m.nav.pending > 0 or m.nav.tiles == 0: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			var names := []
			for p in _people():
				names.append(p.name)
				start[p.id] = p.position
				print("PERSONA %d %s · %s · %d años (%s) · %s" % [p.id, p.name, "mujer" if p.sex == "f" else "hombre", roundi(p.age(clock.day)), p.stage(clock.day), p.trait_text()])
			_check("son 8", names.size() == 8)
			var uniq := {}
			for n in names: uniq[n] = true
			_check("sin nombres repetidos", uniq.size() == names.size())
			m.camera_rig.yaw = 0.7
			m.camera_rig.focus(t.spawn, 22.0)
			_next()
		1:
			if _wait(9000): return false
			_shot("gente_01_cerca.png")
			var moved := 0
			for p in _people():
				if (p.position as Vector3).distance_to(start[p.id]) > 1.0: moved += 1
			_check("todos se mueven", moved == 8, "%d de 8" % moved)
			var idle := _people().filter(func(p): return p.plan.is_empty())
			_check("todos tienen algo que hacer", idle.is_empty())
			for p in _people(): print("   %s: %s · porqué %s" % [p.name, p.plan[p.step].que if p.step < p.plan.size() else "?", str(p.why)])
			m.camera_rig.focus(t.spawn, 60.0)
			frames = 0
			_next()
		2:
			if _wait(3000): return false
			print("RENDIMIENTO con los 8 a la vista: %.0f FPS · el bucle %.3f ms por cuadro" % [frames / 3.0, m.people_sim.stats.step_us / 1000.0 / maxf(m.people_sim.stats.steps, 1)])
			_shot("gente_02_campamento.png")
			# La noche: desde el 7-dic es solo visual (como Manor Lords): sin cansancio, nadie se acuesta porque oscurezca
			clock.hour = 22.0
			m.atmosphere.apply_hour(22.0)
			for p in _people():   # que decidan de nuevo ya, con la hora de la noche
				m.people_sim.interrupt(p)
			_next()
		3:
			if _wait(14000): return false
			var near := _people().filter(func(p): return p.hidden() or Vector2(p.position.x, p.position.z).distance_to(Vector2(t.spawn.x, t.spawn.z)) < 14.0)
			var inside := _people().filter(func(p): return p.hidden())
			_check("de noche siguen con lo suyo (sin cansancio nadie se acuesta)", inside.size() <= 2, "%d en el campamento, %d en las carpas" % [near.size(), inside.size()])
			m.camera_rig.focus(t.spawn, 24.0)
			_next()
		4:
			if _wait(1500): return false
			_shot("gente_03_noche.png")
			var s: Dictionary = m.people_sim.stats
			_check("nadie pisa el agua", s.wet == 0, "%d de %d" % [s.wet, s.samples])
			_check("todos los caminos llegan", s.unreachable == 0, "%d no llegaron" % s.unreachable)
			for u in m.people_sim.unreachable_log:
				print("   no llegó: %s iba a %s y quedó en %s (a %.1f m) · camino de %d puntos" % [m.people.get_person(u.id).name, str(u.adonde), str(u.quedo), (u.adonde as Vector2).distance_to(u.quedo), u.puntos])
			print("DECISIONES %d · caminos %d (%.2f ms cada uno) · interrupciones %d · caminos viejos descartados %d" % [s.decisions, s.paths, s.path_us / 1000.0 / maxf(s.paths, 1), s.interrupts, s.stale])
			print("GENTE: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
