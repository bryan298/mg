extends SceneTree
## Casas pulidas del kit: una calle de muestra junto al campamento (solo lo visual, con
## BuildingVisuals), con un camino empedrado al medio, de cerca y a altura de juego.
var fase := 0
var t0 := 0
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
const NORTE := ["house", "stone_house", "bakery", "blacksmith"]
const SUR := ["hut", "storehouse", "well", "granary"]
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
	var ws = m.get_node_or_null("WeatherSystem")
	if ws == null: return
	ws._today_can_rain = false; ws._today_can_snow = false
	ws._stop_rain(); ws._target_intensity = 0.0; ws._rain_intensity = 0.0; ws._apply_rain_intensity(0.0)
func _calle(m) -> Vector3:
	var wg = m.get_node("WorldGenerator")
	var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
	var c := camp + Vector3(2, 0, 26)
	for z in [0.0, 14.0, 26.0]: m.get_node("TreeManager").clear_area(c + Vector3(0, 0, z), 26.0)
	var gd = wg.get_node_or_null("GroundDetail")
	if gd: gd.clear_area(c, 24.0)
	for i in NORTE.size():
		var p := c + Vector3(-15 + i * 10, 0, -6.5)
		p.y = wg.get_height(p.x, p.z)
		var b: Node3D = BuildingVisuals.create_building_visual(NORTE[i], p, {})
		m.add_child(b)
	for i in SUR.size():
		var p := c + Vector3(-15 + i * 10, 0, 6.5)
		p.y = wg.get_height(p.x, p.z)
		var b: Node3D = BuildingVisuals.create_building_visual(SUR[i], p, {})
		b.rotation.y = PI       # de frente a la calle
		m.add_child(b)
	var rp = m.find_child("RoadPlacement", true, false)
	var pts := []
	for x in [-22.0, -8.0, 6.0, 22.0]: pts.append({"x": c.x + x, "y": 0.0, "z": c.z})
	rp.deserialize([{"points": pts}])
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
			_c = _calle(m)
			_mirar(m, _c + Vector3(-4, 3.2, 1.5), _c + Vector3(-12, 1.8, -6.5))
			_next()
		1:
			if _wait(5000): return false
			_shot("casas_cerca.png")
			_mirar(m, _c + Vector3(1, 3.6, -3.5), _c + Vector3(-7, 1.2, 6.5))
			_next()
		2:
			if _wait(2500): return false
			_shot("casas_cerca_sur.png")
			# desde el lado del campamento: del otro lado hay árboles decorativos que
			# clear_area no saca
			_mirar(m, _c + Vector3(-3, 15.0, -22.0), _c + Vector3(-3, 0, 2))
			_next()
		3:
			if _wait(2500): return false
			_shot("casas_calle.png")
			quit()
	return false
