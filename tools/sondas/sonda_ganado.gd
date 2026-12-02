extends SceneTree
## El ganado: muelle, granja y casas al instante, oro, la pestaña Ganado del muelle,
## comprar una vaca, dos ovejas, un buey y gallinas; pasar días hasta que llega el
## barco; ver los animales y lo que producen.
var fase := 0
var t0 := 0
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
var _cam: Camera3D = null
var _c := Vector3.ZERO
var _dock = null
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
func _pasar_dia(gm) -> void:
	gm.day += 1
	gm.day_changed.emit(gm.day)
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var gm = root.get_node("/root/GameManager3D")
	var fa: FarmAnimals = FarmAnimals.current
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			var ws = m.get_node_or_null("WeatherSystem")
			if ws:
				ws._today_can_rain = false; ws._stop_rain(); ws._target_intensity = 0.0; ws._rain_intensity = 0.0; ws._apply_rain_intensity(0.0)
			var bm = m.get_node("BuildingManager")
			_c = bm.get_camp_pos() + Vector3(4, 0, 22)
			for z in [0.0, 12.0]: m.get_node("TreeManager").clear_area(_c + Vector3(0, 0, z), 26.0)
			var wg = m.get_node("WorldGenerator")
			for spec in [["storehouse", Vector3(-12, 0, -4)], ["farm", Vector3(0, 0, 0)], ["hut", Vector3(12, 0, -6)],
					["hut", Vector3(12, 0, 2)], ["hut", Vector3(12, 0, 10)], ["lumberjack", Vector3(-12, 0, 8)], ["dock", Vector3(0, 0, 18)]]:
				var p: Vector3 = _c + spec[1]
				p.y = wg.get_height(p.x, p.z)
				var b = bm._register_building(spec[0], p)
				if spec[0] == "dock": _dock = b
			print("ORO antes ", gm.resources.get("gold", 0), " sobrante ", gm.add_resource("gold", 200), " despues ", gm.resources.get("gold", 0))
			var hud = m.get_node("HUD")
			hud._dock_panel.show(_dock)
			hud._dock_panel._switch_tab(HUDDockPanel.Tab.LIVESTOCK)
			_next()
		1:
			if _wait(2500): return false
			print("LUGAR ", fa.capacity(), " TIENE ", fa.owned, " MUELLE ", fa.has_dock())
			_shot("ganado_panel.png")
			for sp in ["vaca", "oveja", "oveja", "buey", "gallina", "gallina", "cabra", "caballo"]:
				print("COMPRA ", sp, " -> '", fa.buy(sp), "'")
			m.get_node("HUD")._dock_panel._refresh_livestock()
			print("EN CAMINO ", Livestock.pending(fa.orders, fa.today()), " ORO ", gm.resources.get("gold", 0))
			_next()
		2:
			if _wait(1500): return false
			_shot("ganado_pedido.png")
			m.get_node("HUD")._dock_panel.hide()
			for k in Livestock.ARRIVAL_DAYS: _pasar_dia(gm)
			print("LLEGARON ", fa.owned, " VISTOS vaca=", fa.count("vaca"), " oveja=", fa.count("oveja"), " buey=", fa.count("buey"), " gallina=", fa.count("gallina"))
			var huevos0: int = int(gm.resources.get("egg", 0)); var leche0: int = int(gm.resources.get("milk", 0))
			_pasar_dia(gm)
			var guardado := {}
			for b in m.get_node("BuildingManager").placed_buildings:
				for r in ["egg", "milk", "hide", "raw_meat"]:
					if b.stored.get(r, 0) > 0: guardado[b.type + ":" + r] = b.stored[r]
			print("PRODUCCION en los edificios ", guardado, " | resources egg=", gm.resources.get("egg", 0))
			_mirar(m, _c + Vector3(-2, 7, -14), _c + Vector3(0, 0, 2))
			_next()
		3:
			if _wait(4000): return false
			_shot("ganado_granja.png")
			quit()
	return false
