extends SceneTree
## Animales de la aldea: con granja, casas, cuartel y leñador junto al campamento,
## cuenta cuántos hay de cada especie y saca capturas de cerca.
var fase := 0
var t0 := 0
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _shot(n):
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 240000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var fa: FarmAnimals = FarmAnimals.current
	if fa == null or RivalLord.current == null or not RivalLord.current.active: return false
	var bm = m.get_node("BuildingManager")
	var camp: Vector3 = bm.get_camp_pos()
	var w = m.get_node("WorldGenerator")
	match fase:
		0:
			if _wait(1500): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			m.get_node("TreeManager").clear_area(camp + Vector3(14, 0, 0), 30.0)
			var gd = m.get_node_or_null("WorldGenerator/GroundDetail")
			if gd: gd.clear_area(camp + Vector3(14, 0, 0), 30.0)
			for e in [["farm", Vector3(18, 0, -8)], ["hut", Vector3(-12, 0, 10)], ["house", Vector3(-4, 0, 16)], ["barracks", Vector3(24, 0, 12)], ["lumberjack", Vector3(8, 0, -20)], ["storehouse", Vector3(-14, 0, -8)]]:
				var p: Vector3 = camp + e[1]
				p.y = w.get_height(p.x, p.z)
				bm._register_building(e[0], p)
			fa.sync()
			var cuenta := {}
			for sp in FarmAnimals.CAPS: cuenta[sp] = fa.count(sp)
			print("ANIMALES ", cuenta)
			var rig = m.get_node("RTSCamera")
			rig.position = camp + Vector3(10, 2, 4); rig._zoom_target = 30.0
			_next()
		1:
			if _wait(9000): return false
			_shot("animales_aldea.png")
			var rig = m.get_node("RTSCamera")
			rig.position = camp + Vector3(18, 2, -8); rig._zoom_target = 14.0
			_next()
		2:
			if _wait(6000): return false
			_shot("animales_granja.png")
			var rig = m.get_node("RTSCamera")
			rig.position = camp + Vector3(0, 1, 2); rig._zoom_target = 10.0
			_next()
		3:
			if _wait(5000): return false
			_shot("animales_campamento.png")
			quit()
	return false
