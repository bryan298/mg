extends SceneTree
## Matas, flores y rocas de bloques: una fila de muestra junto al campamento (con la luz
## del juego) y una vista del borde del bosque tal como las reparte GroundDetail.
var fase := 0
var t0 := 0
const OUT := "/tmp/salmar_sondas/"   ## capturas: crear la carpeta antes de correr
const PIEZAS := ["roca_a", "roca_b", "roca_c", "piedra_grande", "mata_a", "mata_b", "mata_bayas",
	"helecho", "flores_amarillas", "flores_blancas", "flores_violetas", "tronco_deriva"]
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _shot(n):
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _fila(m) -> Vector3:
	var wg = m.get_node("WorldGenerator")
	var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
	var base: Vector3 = camp + Vector3(-9, 0, 10)
	m.get_node("TreeManager").clear_area(base + Vector3(7, 0, 6), 24.0)
	var gd = wg.get_node_or_null("GroundDetail")
	if gd: gd.clear_area(base + Vector3(7, 0, 4), 14.0)
	for i in PIEZAS.size():
		var path: String = "res://assets/ground/salmar/%s.glb" % PIEZAS[i]
		if not ResourceLoader.exists(path): continue
		var n: Node3D = load(path).instantiate()
		m.add_child(n)
		var p := base + Vector3((i % 6) * 2.6, 0, (i / 6) * 2.8)
		p.y = wg.get_height(p.x, p.z)
		n.global_position = p
		if PIEZAS[i].begins_with("flores"): n.scale = Vector3.ONE * 2.0
	_fila_centro = base + Vector3(6.5, wg.get_height(base.x + 6.5, base.z + 1.4) - base.y, 1.4)
	return _fila_centro
func _borde_del_bosque(m) -> Vector3:
	# Busca una mata ya repartida (borde del bosque) cerca del campamento.
	var gd = m.get_node("WorldGenerator").get_node_or_null("GroundDetail")
	var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
	var mejor := Vector3.ZERO; var dmin := INF
	if gd:
		for key in gd._instances:
			for e in gd._instances[key]:
				var mmi: MultiMeshInstance3D = e[0]
				if mmi.multimesh.mesh != gd._meshes.get("mata_a"): continue
				var d: float = (e[2] as Vector3).distance_to(camp)
				if d > 35.0 and d < dmin: dmin = d; mejor = e[2]
	return mejor
var _cam: Camera3D = null
var _fila_centro := Vector3.ZERO
func _mirar(m, desde: Vector3, hacia: Vector3) -> void:
	## Cámara propia de la sonda (la RTS queda atrás): encuadre fijo y repetible.
	if _cam == null:
		_cam = Camera3D.new(); m.add_child(_cam); _cam.fov = 50.0
	_cam.global_position = desde; _cam.look_at(hacia, Vector3.UP); _cam.current = true
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var rig = m.get_node("RTSCamera")
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")      # cierra el cartel del naufragio
			var c := _fila(m)
			_mirar(m, c + Vector3(0, 4.5, 10.5), c + Vector3(0, 0.4, 0))
			_next()
		1:
			if _wait(5000): return false
			_shot("suelo_fila.png")
			var c2 := _fila_centro
			_mirar(m, c2 + Vector3(-3.5, 1.6, 5.0), c2 + Vector3(-3.5, 0.3, 0))
			_next()
		2:
			if _wait(3000): return false
			_shot("suelo_fila_cerca.png")
			var b := _borde_del_bosque(m)
			print("BORDE ", b)
			if b != Vector3.ZERO:
				var camp: Vector3 = m.get_node("BuildingManager").get_camp_pos()
				var hacia_claro := (camp - b); hacia_claro.y = 0; hacia_claro = hacia_claro.normalized()
				var desde := b + hacia_claro * 13.0
				desde.y = m.get_node("WorldGenerator").get_height(desde.x, desde.z) + 6.0
				# que ningún árbol se meta entre la cámara y la mata
				for k in 4: m.get_node("TreeManager").clear_area(b.lerp(desde, 0.35 + k * 0.2), 4.0)
				_mirar(m, desde, b + Vector3(0, 0.5, 0))
			_next()
		3:
			if _wait(5000): return false
			_shot("suelo_bosque.png")
			quit()
	return false
