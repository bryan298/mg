extends SceneTree
## El año entero en los mismos encuadres (pradera al borde del mar, borde del bosque y el
## lago grande): primavera en flor, verano, fin de verano seco, otoño, la primera nevada
## del invierno (empezando, a la mitad y al final: la nieve se junta mientras cae), lo
## hondo del invierno con el lago helado y el deshielo.
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_estaciones.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/estaciones/"
## [nombre, día, hora (−1 = durante la nevada del día 22, en la fracción `extra`), vista, extra]
const FOTOS := [
	["70_primavera", 4, 15.0, "pradera", 0.0],
	["71_primavera_bosque", 4, 15.0, "bosque", 0.0],
	["72_verano", 10, 15.0, "pradera", 0.0],
	["73_fin_verano", 13, 15.0, "pradera", 0.0],
	["74_otono", 18, 15.0, "pradera", 0.0],
	["75_otono_bosque", 18, 15.0, "bosque", 0.0],
	["76_otono_lago", 18, 15.0, "lago", 0.0],
	["77_nevada_empieza", 22, -1.0, "pradera", 0.12],
	["78_nevada_mitad", 22, -1.0, "pradera", 0.5],
	["79_nevada_fin", 22, -1.0, "pradera", 0.95],
	["80_nevada_bosque", 22, -1.0, "bosque", 0.95],
	["81_invierno", 26, 13.0, "pradera", 0.0],
	["82_invierno_lago", 26, 13.0, "lago", 0.0],
	["83_deshielo", 28, 9.0, "pradera", 0.0],
]
var fase := 0
var i := 0
var t0 := 0
var punto := Vector3.ZERO
var al_mar := Vector3.ZERO
var bosque := Vector3.ZERO

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = current_scene
	if m == null or not "camera_rig" in m or m.camera_rig == null: return false
	var g = root.get_node("/root/Game")
	var t = g.terrain
	if t == null: return false
	var clock = root.get_node("/root/Clock")
	clock.running = false
	if punto == Vector3.ZERO:
		_elegir(t, g.seed)
	if fase == 0:
		if i >= FOTOS.size(): quit(); return false
		var f: Array = FOTOS[i]
		var hora: float = f[2]
		var auto: bool = hora < 0.0
		if auto:
			var fr: Dictionary = WeatherPlanner.front(g.seed, f[1])
			hora = float(fr.start) + float(fr.length) * float(f[4])
		clock.day = f[1]
		clock.hour = hora
		var foco := punto
		var zoom := 62.0
		m.camera_rig.yaw = atan2(-al_mar.x, -al_mar.z) - 0.5
		if f[3] == "lago" and not t.lakes.is_empty():
			var grande: Dictionary = t.lakes[0]
			for l in t.lakes:
				if float(l.radius) > float(grande.radius): grande = l
			var c: Vector2 = grande.center
			foco = Vector3(c.x, float(grande.level), c.y)
			m.camera_rig.yaw = 0.6
			zoom = 80.0
		elif f[3] == "bosque":
			foco = bosque
			m.camera_rig.yaw = 0.3
			zoom = 55.0
		m.camera_rig.focus(foco, zoom)
		m.weather.force_now("" if auto else "despejado")
		t0 = Time.get_ticks_msec(); fase = 1
	elif Time.get_ticks_msec() - t0 > 3500:
		for c in m.get_children():   # la regresión mira el mundo: sin la interfaz (barra de arriba, botones, avisos)
			if c is CanvasLayer: c.visible = false
		RenderingServer.force_draw(true, 0.0)
		root.get_viewport().get_texture().get_image().save_png(OUT + FOTOS[i][0] + ".png")
		var a = m.weather.state
		print("FOTO %s día %d %.1f h · nieve %.2f nevando %.2f lluvia %.2f · %s" % [FOTOS[i][0], clock.day, clock.hour, a.snow, a.snowfall, a.rain, a.condition()])
		i += 1; fase = 0
	return false

func _elegir(t, seed: int) -> void:
	var VP = load("res://src/world/vegetation_planner.gd")
	var manchones: FastNoiseLite = VP._noise(seed + 17, 0.028)
	var w: float = t.world_size()
	var mejor := -INF
	var mejor_b := -INF
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var paso := 12.0
	var x := paso
	while x < w - paso:
		var z := paso
		while z < w - paso:
			var q := Vector3(x, 0.0, z)
			z += paso
			var h: float = t.get_height(q.x, q.z)
			if h < 4.0 or t.slope_deg(q.x, q.z) > 12.0: continue
			var fo: float = t.layer_at("forest", q.x, q.z)
			# El borde del bosque más cerca del campamento: árboles y claro en la misma foto
			if fo > 0.4 and fo < 0.6:
				var sb := -Vector2(q.x, q.z).distance_to(camp)
				if sb > mejor_b: mejor_b = sb; bosque = q
			if h < 6.0 or fo > 0.5: continue
			for a in 8:
				var d := Vector3(cos(a * TAU / 8.0), 0.0, sin(a * TAU / 8.0))
				var o := q + d * 18.0
				if t.get_height(o.x, o.z) < t.sea_level:
					var s: float = manchones.get_noise_2d(q.x, q.z) + t.layer_at("cliff", q.x, q.z) * 0.5
					if s > mejor:
						mejor = s; punto = q; al_mar = d
					break
		x += paso
	punto.y = t.get_height(punto.x, punto.z)
	punto -= al_mar * 4.0
	bosque.y = t.get_height(bosque.x, bosque.z)
	print("PRADERA en ", punto, " BOSQUE en ", bosque)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
