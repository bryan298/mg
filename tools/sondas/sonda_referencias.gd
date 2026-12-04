extends SceneTree
## Encuadres como las referencias de docs/referencias/fase0/, para compararlas lado a lado:
##   40_ref_pradera       (pradera_viento.jpg): prado al borde de un acantilado, el mar a
##                        la derecha, de cerca, a la tarde.
##   41_ref_pradera_juego la misma pradera con el zoom de juego.
##   42_viento_a / _b     el mismo encuadre con 3 s de diferencia, para ver el viento.
##   43_lineas_viento     el mismo encuadre con cinco líneas de viento a mitad de camino.
##   44_lluvia_juego / 45_lluvia_costa   tormenta (lluvia.jpg) con la vista del jugador.
##   46_lluvia_cerca      tormenta de cerca.
##   47_ref_lago / 48_lago_cerca   el lago más grande (lago_arroyo.jpg).
## El lugar se elige sin azar (recorrido fijo): el borde de acantilado con el prado más
## denso (ruido de manchones del pasto) y el mar a menos de 18 m.
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_referencias.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
## [nombre, zoom, hora, giro respecto de mirar al mar]
const FOTOS := [
	["40_ref_pradera", 34.0, 18.6, -0.75],
	["41_ref_pradera_juego", 62.0, 18.6, -0.5],
	["42_viento_a", 40.0, 15.0, -0.75],   # el mismo encuadre dos veces, 3 s después:
	["42_viento_b", 40.0, 15.0, -0.75],   # lo que se movió es el viento (tools/sondas/diferencia.py)
	["43_lineas_viento", 40.0, 15.0, -0.75],   # con líneas de viento forzadas a mitad de camino
	["44_lluvia_juego", 60.0, 13.0, -0.9],     # tormenta (lluvia.jpg), vista del jugador
	["45_lluvia_costa", 95.0, 13.0, -0.6],     # tormenta más de lejos, con la costa y el mar
	["46_lluvia_cerca", 28.0, 13.0, -0.9],     # de cerca: charcos, rocas mojadas, anillos
	["47_ref_lago", 80.0, 16.5, 0.6],          # el lago grande (lago_arroyo.jpg)
	["48_lago_cerca", 42.0, 16.5, 0.6],        # de cerca: barro, juncos, nenúfares, muelle
	["49_relampago_lluvia", 60.0, 13.0, -0.9], # tormenta en el instante de un relámpago
	["50_lago_lluvia", 42.0, 13.0, 0.6],       # el lago con lluvia (anillos, gris)
]
var fase := 0
var i := 0
var t0 := 0
var punto := Vector3.ZERO
var al_mar := Vector3.ZERO

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 150000: print("TIMEOUT"); quit(); return false
	var m = current_scene
	if m == null or not "camera_rig" in m or m.camera_rig == null: return false
	var t = root.get_node("/root/Game").terrain
	if t == null: return false
	var clock = root.get_node("/root/Clock")
	clock.running = false
	if punto == Vector3.ZERO:
		_elegir(t, root.get_node("/root/Game").seed)
	if fase == 0:
		if i >= FOTOS.size(): quit(); return false
		var f: Array = FOTOS[i]
		m.camera_rig.yaw = atan2(-al_mar.x, -al_mar.z) + f[3]
		var foco := punto
		if String(f[0]).contains("lago") and not t.lakes.is_empty():
			var grande: Dictionary = t.lakes[0]
			for l in t.lakes:
				if float(l.radius) > float(grande.radius): grande = l
			var c: Vector2 = grande.center
			foco = Vector3(c.x, float(grande.level), c.y)
			m.camera_rig.yaw = f[3]
		m.camera_rig.focus(foco, f[1])
		clock.hour = f[2]
		m.weather.force_now("tormenta" if String(f[0]).contains("lluvia") else "despejado")
		m.atmosphere.apply_hour(f[2])
		t0 = Time.get_ticks_msec(); fase = 1
	elif Time.get_ticks_msec() - t0 > 3000:
		if FOTOS[i][0] == "49_relampago_lluvia":
			m.weather.state.strike_now()
			m.atmosphere.apply_hour(FOTOS[i][2])
			m.weather_fx.bolts._process(0.0)
			RenderingServer.force_draw(true, 0.0)
		if FOTOS[i][0] == "43_lineas_viento":
			var streaks = m.weather_fx.streaks
			if streaks:
				for k in 5:
					streaks.spawn(punto + al_mar * 6.0, m.weather.state.wind.dir, 0.5)
				RenderingServer.force_draw(true, 0.0)
		RenderingServer.force_draw(true, 0.0)
		root.get_viewport().get_texture().get_image().save_png(OUT + FOTOS[i][0] + ".png")
		print("FOTO ", FOTOS[i][0], " en ", punto)
		i += 1; fase = 0
	return false

func _elegir(t, seed: int) -> void:
	var VP = load("res://src/world/vegetation_planner.gd")
	var manchones: FastNoiseLite = VP._noise(seed + 17, 0.028)
	var w: float = t.world_size()
	var mejor := -INF
	var paso := 12.0
	var x := paso
	while x < w - paso:
		var z := paso
		while z < w - paso:
			var q := Vector3(x, 0.0, z)
			z += paso
			var h: float = t.get_height(q.x, q.z)
			if h < 6.0 or t.slope_deg(q.x, q.z) > 12.0: continue
			if t.layer_at("forest", q.x, q.z) > 0.5: continue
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
	print("PRADERA en ", punto, " puntaje ", mejor)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
