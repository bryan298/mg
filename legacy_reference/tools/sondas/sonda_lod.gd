extends SceneTree
## LOD lejano de la gente: los mismos aldeanos con el modelo animado y con la malla
## estática del MultiMesh (forzando el LOD 2 a corta distancia para poder compararlos).
## Después, como en el juego: la cámara de juego al máximo y la gente caminando.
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
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var vm = root.get_node("/root/Services").villager_manager
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			_c = m.get_node("BuildingManager").get_camp_pos() + Vector3(6, 0, 6)
			m.get_node("TreeManager").clear_area(_c, 22.0)
			var i := 0
			for x in vm.villagers:
				x.global_position = _c + Vector3((i % 4) * 1.4, 0, (i / 4) * 1.6)
				x.global_position.y = m.get_node("WorldGenerator").get_height(x.global_position.x, x.global_position.z)
				x.rotation.y = 0.0; x.velocity = Vector3.ZERO
				x.set_physics_process(false)
				i += 1
			_mirar(m, _c + Vector3(2.1, 4.0, 9.0), _c + Vector3(2.1, 0.8, 0.8))
			_next()
		1:
			if _wait(3000): return false
			_shot("lod_animado.png")
			vm._lod0_dist = 0.5; vm._lod1_dist = 1.0      # todos al LOD 2
			_next()
		2:
			if _wait(3000): return false
			var n := 0
			for x in vm.villagers: if x._lod_level == 2: n += 1
			print("LOD2 ", n, " de ", vm.villagers.size())

			for mmi in m.find_children("MMI_*", "MultiMeshInstance3D", true, false):
				var mm: MultiMesh = mmi.multimesh
				print("MMI ", mmi.name, " visible=", mmi.is_visible_in_tree(), " mesh=", mm.mesh != null, " n=", mm.visible_instance_count,
					" aabb=", mm.mesh.get_aabb() if mm.mesh else "-", " t0=", mm.get_instance_transform(0).origin if mm.visible_instance_count > 0 else "-")
			_shot("lod_estatico.png")
			# Ahora como en el juego: umbrales de siempre, la gente suelta y la cámara de
			# juego al máximo (antes, a más de 60 m la aldea quedaba vacía).
			vm._lod0_dist = vm.LOD0_DIST_DEFAULT; vm._lod1_dist = vm.LOD1_DIST_DEFAULT
			for x in vm.villagers: x.set_physics_process(true)
			_cam.current = false
			var rig = m.get_node("RTSCamera")
			rig.position = _c + Vector3(0, 1, 0); rig._zoom_target = rig.max_zoom
			_next()
		3:
			if _wait(9000): return false
			var n := 0
			for x in vm.villagers: if x._lod_level == 2: n += 1
			var dibujados := 0
			for mmi in m.find_children("MMI_*", "MultiMeshInstance3D", true, false):
				if mmi.visible: dibujados += mmi.multimesh.visible_instance_count
			print("LEJOS lod2=", n, " dibujados=", dibujados, " camara=", m.get_viewport().get_camera_3d().global_position.distance_to(_c))
			_shot("lod_lejos.png")
			quit()
	return false
