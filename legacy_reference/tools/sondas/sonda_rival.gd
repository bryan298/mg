extends SceneTree
var fase := 0
var t0 := 0
var first_scene = null
var antes := ""
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _shot(n):
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _desc(r: RivalLord) -> String:
	var tipos := {}
	for b in r.buildings: tipos[b.type] = int(tipos.get(b.type, 0)) + 1
	return "activo=%s region=%d asiento=%s pop=%d dia=%d edificios=%d %s" % [r.active, r.region_id, r.seat.snapped(Vector3.ONE), int(r.eco.get("pop", 0)), int(r.eco.get("day", 0)), r.buildings.size(), tipos]
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 330000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var reg: IslandRegions = IslandRegions.current
	var r: RivalLord = RivalLord.current
	var sm = root.get_node("/root/SaveManager")
	if r == null or not r.active:
		return false
	match fase:
		0:
			if _wait(1500): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
			print("CAMPAMENTO ", camp.snapped(Vector3.ONE))
			print("RIVAL AL FUNDAR ", _desc(r), " distancia=", int(Vector2(r.seat.x, r.seat.z).distance_to(Vector2(camp.x, camp.z))))
			for x in reg.regions: print("  REGION ", x.id, " ", x.name, " ", x.owner)
			print("CONSTRUIR en la región rival=", IslandRegions.can_build_at("house", r.seat))
			for d in 30: r._on_day(d)
			print("RIVAL A LOS 30 DIAS ", _desc(r))
			var rig = m.get_node("RTSCamera")
			rig.position = Vector3(r.seat.x, r.seat.y + 3, r.seat.z + 6); rig._zoom_target = 62.0
			_next()
		1:
			if _wait(6000): return false
			_shot("rival_aldea.png")
			var rig = m.get_node("RTSCamera")
			rig._zoom_target = 30.0
			_next()
		2:
			if _wait(4000): return false
			_shot("rival_cerca.png")
			m.get_node("RegionsPanel").toggle()
			_next()
		3:
			if _wait(1500): return false
			_shot("rival_regiones.png")
			m.get_node("RegionsPanel").toggle()
			antes = _desc(r)
			sm.save_game(9)
			first_scene = current_scene
			_next()
		4:
			if _wait(2000): return false
			sm.reload_and_load_game(9)
			_next()
		5:
			if current_scene == first_scene: return false
			if _wait(14000): return false
			print("ANTES   ", antes)
			print("DESPUES ", _desc(r), " visuales=", r._visuals.size(), " dueño=", reg.regions[r.region_id].owner)
			quit()
	return false
