extends SceneTree
## Ciervos y lobos de bloques en el mundo: busca uno de cada y saca capturas de cerca.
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
func _look(m, n: Node3D, zoom: float) -> void:
	var rig = m.get_node("RTSCamera")
	n.set_physics_process(false)          # quieto para la foto
	n.set_process(false)
	# Al claro del campamento: en el bosque los árboles decorativos lo tapan.
	var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
	var p: Vector3 = camp + Vector3(7, 0, 9)
	p.y = m.get_node("WorldGenerator").get_height(p.x, p.z)
	n.global_position = p
	m.get_node("TreeManager").clear_area(n.global_position, 26.0)
	var gd = m.get_node_or_null("WorldGenerator/GroundDetail")
	if gd: gd.clear_area(n.global_position, 10.0)
	rig.position = n.global_position + Vector3(0, 1, 0); rig._zoom_target = zoom
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	if RivalLord.current == null or not RivalLord.current.active: return false
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			var ciervos := get_nodes_in_group("deer")
			var lobos := get_nodes_in_group("wolves")
			print("CIERVOS ", ciervos.size(), " LOBOS ", lobos.size())
			for c in ciervos.slice(0, 3): print("  ciervo ", c.deer_type, " modelo=", c._model.get_child(0).scene_file_path if c._model and c._model.get_child_count() > 0 else "-", " anim=", c._current_anim)
			if not ciervos.is_empty(): _look(m, ciervos[0], 14.0)
			_next()
		1:
			if _wait(5000): return false
			_shot("salvaje_ciervo.png")
			var lobos := get_nodes_in_group("wolves")
			for l in lobos.slice(0, 2): print("  lobo ", l.wolf_type, " anim=", l._current_anim)
			if not lobos.is_empty(): _look(m, lobos[0], 12.0)
			_next()
		2:
			if _wait(5000): return false
			_shot("salvaje_lobo.png")
			quit()
	return false
