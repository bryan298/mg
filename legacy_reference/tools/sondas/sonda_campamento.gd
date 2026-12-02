extends SceneTree
## El campamento del naufragio al arrancar: la carpa de vela y la fogata, de cerca y
## desde la cámara de juego.
var fase := 0
var t0 := 0
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
var _cam: Camera3D = null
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
			var ws = m.get_node_or_null("WeatherSystem")
			if ws:
				ws._today_can_rain = false; ws._stop_rain(); ws._target_intensity = 0.0; ws._rain_intensity = 0.0; ws._apply_rain_intensity(0.0)
			var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
			_mirar(m, camp + Vector3(5.5, 3.2, 7.5), camp + Vector3(-0.5, 0.6, 0.5))
			_next()
		1:
			if _wait(5000): return false
			_shot("campamento_cerca.png")
			m.get_node("RTSCamera").position = m.get_node("BuildingManager").get_camp_pos() + Vector3(0, 1, 0)
			m.get_node("RTSCamera")._zoom_target = 22.0
			_cam.current = false
			_next()
		2:
			if _wait(4000): return false
			_shot("campamento_juego.png")
			quit()
	return false
