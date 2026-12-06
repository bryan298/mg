extends SceneTree
## Las fotos de la aldea que armó el jugador emulado (aldea=1; docs/ALDEANOS.md 5.25). Carga la partida
## que dejó en la ranura «aldea» (la misma carpeta de sondas: correr con el mismo SALMAR_SONDAS), dice su
## huella (gente, edificios, caminos, raciones: tiene que ser la que se guardó) y saca las fotos: desde
## arriba, a lo largo de la calle, los talleres, y cada edificio con lugar propio.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: SALMAR_SONDAS=ald_1234 Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_aldea_fotos.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/aldea_fotos%s/" % ("" if OS.get_environment("SALMAR_SONDAS") == "" else "_" + OS.get_environment("SALMAR_SONDAS"))
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var first_scene = null
var shots: Array = []      ## [nombre, centro, zoom, giro]
var shot_i := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _ready_world() -> bool:
	var cs = current_scene
	return cs != null and "nav" in cs and cs.nav != null and cs.nav.pending == 0 and cs.nav.tiles > 0 and "people_sim" in cs and cs.people_sim != null and cs.people_sim.running
func _shot(n: String, ui := false) -> void:
	for c in m.get_children(): if c is CanvasLayer: c.visible = ui
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _mid(list: Array) -> Vector3:
	var c := Vector3.ZERO
	for s in list: c += s.pos
	c /= float(maxi(list.size(), 1))
	return Vector3(c.x, t.ground_height(c.x, c.z), c.z)
func _of(tipos: Array) -> Array:
	return m.sites.sites.filter(func(s): return String(s.tipo) in tipos)

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 300000: print("TIMEOUT"); quit(1); return false
	match fase:
		0:
			if not _ready_world(): return false
			first_scene = current_scene
			var r: Dictionary = current_scene.partidas.load_from("aldea")
			if not bool(r.get("ok", false)):
				# Sin partida no hay nada que fotografiar (el lote de sondas la corre sin haber jugado la aldea): no es una falla
				print("SIN_PARTIDA no hay ranura «aldea» en esta carpeta de sondas (%s): corré antes partida_emulada con aldea=1" % String(r.get("error", "?")))
				quit(0)
				return false
			_next()
		1:
			if current_scene == first_scene or not _ready_world() or _wait(1500): return false
			m = current_scene
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			var by_type := {}
			for sd in m.sites.sites: by_type[String(sd.tipo)] = int(by_type.get(String(sd.tipo), 0)) + 1
			print("ALDEA_HUELLA gente=%d edificios=%d caminos=%d raciones=%d tipos=%d" % [int(m.people.count()), m.sites.sites.size(), m.roads.roads.size(), int(m.stocks.total()), by_type.size()])
			print("ALDEA_CARGADA día %d · %s" % [clock.day, str(by_type)])
			# Qué mirar
			var homes := _of(["choza"])
			var shops := _of(["molino", "panaderia", "tejedor", "sastre", "zapatero", "aserradero", "horno_tejas", "curtiduria", "saladero", "granero", "curandera", "puesto"])
			var all_c := _mid(m.sites.sites)
			shots.append(["01_la_aldea_desde_arriba.png", all_c, 150.0, 0.5])
			shots.append(["02_la_aldea_de_cerca.png", _mid(homes) if not homes.is_empty() else all_c, 85.0, 0.5])
			if not homes.is_empty():
				# A lo largo de la calle: el camino más largo que pase cerca de las casas
				var best_len := 0.0
				var a := Vector3.ZERO
				var b := Vector3.ZERO
				for r in m.roads.roads:
					var l: float = m.roads.length_of(r.puntos)
					var mid: Vector3 = r.puntos[r.puntos.size() / 2]
					if l > best_len and mid.distance_to(_mid(homes)) < 70.0:
						best_len = l
						a = r.puntos[0]
						b = r.puntos[r.puntos.size() - 1]
				if best_len > 0.0:
					var along := atan2(b.x - a.x, b.z - a.z)
					shots.append(["03_por_la_calle.png", a.lerp(b, 0.35), 38.0, along])
					shots.append(["04_por_la_calle_al_reves.png", a.lerp(b, 0.65), 38.0, along + PI])
					shots.append(["05_la_calle_de_costado.png", a.lerp(b, 0.5), 55.0, along + PI * 0.5])
				shots.append(["06_las_casas.png", _mid(homes), 45.0, float(homes[0].yaw) + 0.6])
			if not shops.is_empty(): shots.append(["07_los_talleres.png", _mid(shops), 55.0, float(shops[0].yaw) + 0.6])
			var k := 8
			for tipos in [["granja"], ["pescador", "salina"], ["cantera"], ["barrero"], ["cazador"], ["cementerio"], ["corral"], ["campana"]]:
				var list := _of(tipos)
				if list.is_empty(): continue
				shots.append(["%02d_%s.png" % [k, String(tipos[0])], list[0].pos, 60.0 if tipos[0] == "granja" else 26.0, float(list[0].yaw) + 0.6])
				k += 1
			_next()
		2:
			if shot_i >= shots.size():
				fase = 4
				return false
			var e: Array = shots[shot_i]
			m.camera_rig.yaw = float(e[3])
			m.camera_rig.focus(e[1], float(e[2]))
			_next()
		3:
			if _wait(1700): return false
			_shot(String(shots[shot_i][0]))
			if shot_i == 1: _shot("02b_con_la_interfaz.png", true)
			shot_i += 1
			fase = 2
		4:
			print("FOTOS_LISTAS %d" % shots.size())
			quit(0)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
