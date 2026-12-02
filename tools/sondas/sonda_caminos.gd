extends SceneTree
## Caminos empedrados: dos caminos que se cruzan junto al campamento, de cerca, a media
## distancia y desde la altura de juego; también mojados (lluvia).
var fase := 0
var t0 := 0
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
var _cam: Camera3D = null
var _c := Vector3.ZERO
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _shot(n):
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _mirar(m, desde: Vector3, hacia: Vector3) -> void:
	if _cam == null:
		_cam = Camera3D.new(); m.add_child(_cam); _cam.fov = 50.0
	_cam.global_position = desde; _cam.look_at(hacia, Vector3.UP); _cam.current = true
func _sin_lluvia(m) -> void:
	## El clima sale al azar: para comparar fotos, cielo despejado.
	var ws = m.get_node_or_null("WeatherSystem")
	if ws == null: return
	ws._today_can_rain = false; ws._today_can_snow = false
	ws._stop_rain(); ws._target_intensity = 0.0; ws._rain_intensity = 0.0; ws._apply_rain_intensity(0.0)
func _caminos(m) -> Vector3:
	var wg = m.get_node("WorldGenerator")
	var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
	var c := camp + Vector3(-4, 0, 14)
	m.get_node("TreeManager").clear_area(c, 30.0)
	var gd = wg.get_node_or_null("GroundDetail")
	if gd: gd.clear_area(c, 16.0)
	var rp = m.find_child("RoadPlacement", true, false)
	var a := [c + Vector3(-18, 0, -3), c + Vector3(-6, 0, 1), c + Vector3(6, 0, -1), c + Vector3(18, 0, 3)]
	var b := [c + Vector3(1, 0, -14), c + Vector3(0, 0, 0), c + Vector3(-2, 0, 14)]
	var data := []
	for road in [a, b]:
		var pts := []
		for p in road: pts.append({"x": p.x, "y": 0.0, "z": p.z})
		data.append({"points": pts})
	rp.deserialize(data)
	c.y = wg.get_height(c.x, c.z)
	return c
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			_sin_lluvia(m)
			_c = _caminos(m)
			for z in [10.0, 20.0, 28.0]: m.get_node("TreeManager").clear_area(_c + Vector3(0, 0, z), 12.0)
			_mirar(m, _c + Vector3(3.0, 2.2, 5.0), _c + Vector3(0.5, 0, 0.5))
			_next()
		1:
			if _wait(5000): return false
			_shot("caminos_cerca.png")
			_mirar(m, _c + Vector3(0, 9.0, 14.0), _c)
			_next()
		2:
			if _wait(2500): return false
			_shot("caminos_medio.png")
			_mirar(m, _c + Vector3(0, 26.0, 26.0), _c)
			_next()
		3:
			if _wait(2500): return false
			_shot("caminos_alto.png")
			var rp = m.find_child("RoadPlacement", true, false)
			rp._wetness = 1.0
			if rp._road_mat: rp._road_mat.set_shader_parameter("wetness", 1.0)
			_mirar(m, _c + Vector3(3.0, 2.2, 5.0), _c + Vector3(0.5, 0, 0.5))
			_next()
		4:
			if _wait(1500): return false
			_shot("caminos_mojados.png")
			quit()
	return false
