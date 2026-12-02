extends SceneTree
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
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var vm = root.get_node("/root/Services").villager_manager
	match fase:
		0:
			if _wait(5000): return false
			_shot("inicio_naufragio.png")
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			_next()
		1:
			if _wait(3000): return false
			_shot("inicio_playa.png")
			var rig = m.get_node("RTSCamera")
			for x in vm.villagers:
				var l := VillagerOutfit.look_for(x.job, x.gender, x.villager_name, x.is_militia)
				print("ALDEANO ", x.villager_name, " ", x.gender, " oficio=", x.job, " tocado=", l.hat, " pelo=", l.hair, " cuerpo=", VillagerOutfit.build_for(x.villager_name).snapped(Vector3.ONE * 0.01))
			# Juntarlos frente a la cámara, quietos, para verlos de cerca
			var c: Vector3 = m.get_node("BuildingManager").get_camp_pos() + Vector3(6, 0, 6)
			# Uno de anciano, para ver las tres edades juntas (Nerea es la niña).
			var viejo = vm.villagers[vm.villagers.size() - 1]
			pass
			m.get_node("TreeManager").clear_area(c, 22.0)
			var gd = m.get_node_or_null("WorldGenerator/GroundDetail")
			if gd: gd.clear_area(c, 12.0)
			var i := 0
			for x in vm.villagers:
				x.global_position = c + Vector3((i % 4) * 1.4, 0, (i / 4) * 1.6)
				x.global_position.y = m.get_node("WorldGenerator").get_height(x.global_position.x, x.global_position.z)
				x.rotation.y = 0.0
				x.set_physics_process(false)
				i += 1
			# Un oficio distinto a cada uno: su sombrero de bloques.
			var jobs := ["farmer", "hunter", "baker", "lumberjack", "watchman", "fisher", "herbalist", "idle"]
			for k in vm.villagers.size():
				var x = vm.villagers[k]
				x.job = jobs[k % jobs.size()]
				if x._visual: x._visual.refresh_outfit()
				var l := VillagerOutfit.look_for(x.job, x.gender, x.villager_name, false, "", x.needs.age)
				print("SOMBRERO ", x.villager_name, " ", x.job, " -> ", l.hat)
			rig.position = c + Vector3(2.1, 1.0, 1.0); rig._zoom_target = 8.0
			_next()
		2:
			if _wait(3500): return false
			_shot("aldeanos_cerca_1.png")
			var rig = m.get_node("RTSCamera")
			rig.rotation.y += PI   # del otro lado
			_next()
		3:
			if _wait(3500): return false
			_shot("aldeanos_cerca_2.png")
			var rig = m.get_node("RTSCamera")
			rig.rotation.y += PI * 0.5; rig._zoom_target = 11.0
			_next()
		4:
			if _wait(3500): return false
			_shot("aldeanos_grupo.png")
			quit()
	return false
