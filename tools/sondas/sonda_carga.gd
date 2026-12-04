extends SceneTree
## Lo que se lleva al hombro, de cerca (paso 11a): un aldeano quieto con dos atados de leña y otro
## con un tronco, fotografiados de costado, de frente y de espaldas, para ver que el atado se lee
## (el primero quedaba metido en la cabeza y no se veía). Sin la simulación andando: solo el dibujo.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_carga.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/carga/"
var fase := 0
var t0 := 0
var m = null
var t = null
var a = null
var b = null
var c = null   # el que pesca (11b): la caña y la línea hacia un punto conocido
var shots := [["costado", 0.6], ["frente", 2.17], ["espalda", 5.31]]
var k := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			m.people_sim.running = false
			for c in m.find_children("*", "CanvasLayer", true, false): c.visible = false
			m.camera_rig.dof_enabled = false
			var all: Array = m.people.all().filter(func(p): return p.stage(float(clock.day)) == "adulto")
			a = all[0]
			b = all[1]
			var c0: Vector3 = t.spawn
			for r in range(16, 60, 2):   # un lugar libre, lejos de las carpas y las pilas
				var q: Vector3 = t.spawn + Vector3(r, 0, -r * 0.5)
				m.build_tool.tipo = "choza"
				if m.build_tool.check(q) == "":
					c0 = q
					break
			a.position = Vector3(c0.x, t.ground_height(c0.x, c0.z), c0.z)
			b.position = Vector3(c0.x + 1.6, t.ground_height(c0.x + 1.6, c0.z), c0.z)
			for p in [a, b]:
				p.plan = []
				p.step = 0
				p.walking = false
			a.carry = "leña"
			a.carry_n = 2
			b.carry = "madera"
			b.carry_n = 1
			c = all[2]
			c.position = Vector3(c0.x - 1.8, t.ground_height(c0.x - 1.8, c0.z), c0.z)
			c.walking = false
			c.step = 0
			var look: Vector3 = c.position + Vector3(0, 0, 4.0)   # pesca hacia +z (hacia la cámara de "frente")
			c.plan = [{"k": "trabajar", "nodo": -1, "s": 999.0, "anim": "pescar", "mx": look.x, "mz": look.z, "que": "pesca"}]
			_next()
		1:
			if _wait(600): return false
			m.camera_rig.yaw = shots[k][1]
			m.camera_rig.focus(a.position + Vector3(-0.2, 0, 0), 6.0)
			_next()
		2:
			if _wait(1300): return false
			_shot("carga_%s.png" % shots[k][0])
			k += 1
			if k < shots.size():
				fase = 1
				t0 = Time.get_ticks_msec()
				return false
			print("CARGA: fotos listas")
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
