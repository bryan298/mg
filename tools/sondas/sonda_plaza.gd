extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El atardecer del día típico del GDD (paso 8.2): a las 17:30 los que terminaron se juntan en
## ronda en el medio del campamento, mirando al medio, sin encimarse; y pasado el atardecer la ronda se
## desarma (la noche es solo visual: se duerme por cansancio, no por la hora, 7-dic). (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_plaza.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/plaza/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var most := 0
var shot := false

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms

func _chatting() -> Array:
	return m.people.all().filter(func(p): return not p.walking and p.current_step().get("que", "") == "charla en la plaza")

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "top_bar" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 17.3
			for p in m.people.all(): p.needs = {"saciedad": 90.0, "hidratacion": 90.0, "descanso": 70.0, "calor": 90.0}   # sin hambre ni sed: que se vea la plaza
			m.weather.force_now("despejado")
			m.camera_rig.yaw = 0.5
			m.camera_rig.focus(Vector3(m.people_sim.camp.x, t.ground_height(m.people_sim.camp.x, m.people_sim.camp.z), m.people_sim.camp.z), 16.0)
			clock.set_speed(3.0)
			fase = 1
		1:
			var c: Array = _chatting()
			most = maxi(most, c.size())
			if c.size() >= 5 and not shot:
				shot = true
				clock.set_speed(1.0)
				t0 = Reloj.ms()
			if shot and not _wait(1500) and not has_meta("foto"):
				set_meta("foto", true)
				RenderingServer.force_draw(true, 0.0)
				root.get_viewport().get_texture().get_image().save_png(OUT + "plaza_01_ronda.png")
				var camp: Vector3 = m.people_sim.camp
				var ring_ok := c.all(func(p): return absf(Vector2(p.position.x - camp.x, p.position.z - camp.z).length() - 2.4) < 0.8)
				var gap := INF
				for i in c.size():
					for j in range(i + 1, c.size()): gap = minf(gap, Vector2(c[i].position.x - c[j].position.x, c[i].position.z - c[j].position.z).length())
				_check("en ronda alrededor del medio", ring_ok)
				_check("sin encimarse", gap > 0.9, "%.2f m entre los más cerca" % gap)
				var facing := 0
				for p in c:
					var yaw: float = m.people_view._state[p.id].yaw
					var want := atan2(camp.x - p.position.x, camp.z - p.position.z)
					if absf(wrapf(yaw - want, -PI, PI)) < 0.5: facing += 1
				_check("mirando al medio", facing >= c.size() - 1, "%d de %d" % [facing, c.size()])
				clock.set_speed(3.0)
			if clock.hour < 23.0: return false
			_check("al atardecer se juntan en la plaza", most >= 5, "%d a la vez" % most)
			var still: int = m.people.all().filter(func(p): return String(p.current_step().get("que", "")).begins_with("charla en la plaza")).size()
			_check("pasado el atardecer, la ronda se desarma", still == 0, "%d siguen charlando a las %.1f" % [still, clock.hour])
			print("PLAZA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
