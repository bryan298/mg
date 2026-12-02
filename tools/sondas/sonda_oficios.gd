extends SceneTree
## ¿Por qué quedan desocupados con oficios vacantes? Levanta leñador, recolector y
## granja al instante, intenta asignar y muestra a cada aldeano.
var fase := 0
var t0 := 0
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _dump(vm, tag: String) -> void:
	for v in vm.villagers:
		if not is_instance_valid(v): continue
		var wp = v.workplace_ref
		print(tag, " ", v.villager_name, " job=", v.job, " edad=", snapped(v.needs.age, 0.1), " cat=", v.needs.age_category,
			" niño=", v.is_child(), " trabajo=", (wp.type if wp else "-"), " estado=", v.current_state.get_state_name() if v.current_state else "-")
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 120000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var vm = root.get_node("/root/Services").villager_manager
	var bm = m.get_node("BuildingManager")
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			_dump(vm, "ANTES")
			var c: Vector3 = bm.get_camp_pos()
			var wg = m.get_node("WorldGenerator")
			for spec in [["lumberjack", Vector3(18, 0, 0)], ["forager", Vector3(-18, 0, 0)], ["farm", Vector3(0, 0, 20)]]:
				var p: Vector3 = c + spec[1]
				p.y = wg.get_height(p.x, p.z)
				var b = bm._register_building(spec[0], p)
				bm._try_assign_worker_to_building(b)
				print("EDIFICIO ", spec[0], " trabajadores=", b.workers.size())
			_next()
		1:
			if _wait(3000): return false
			_dump(vm, "DESPUES")
			quit()
	return false
