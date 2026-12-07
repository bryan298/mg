extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La navegación horneada: caminos reales del servidor desde el campamento al faro y a
## puntos repartidos por la isla. Controla que no pisen agua y que no sean absurdamente
## largos, los dibuja en naranja y saca fotos.
## (Sin tipos del juego ni autoloads directos: ver docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var ready := false
var paths: Array = []
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _process(_d: float) -> bool:
	if Reloj.ms() > 180000: print("TIMEOUT"); quit(); return false
	var m = current_scene
	if m == null or not "nav" in m or m.nav == null: return false
	var t = root.get_node("/root/Game").terrain
	match fase:
		0:
			if m.nav.pending > 0: return false
			root.get_node("/root/Clock").running = false
			_next()
		1:
			if _wait(1500): return false   # el mapa de navegación se sincroniza en el cuadro siguiente
			var map: RID = m.get_world_3d().navigation_map
			var from: Vector3 = t.spawn
			# El faro es la ruina, un obstáculo de 6 m: se camina hasta su borde.
			var targets: Array = [NavigationServer3D.map_get_closest_point(map, t.landmarks["faro"])]
			for a in 10:
				for r in [380.0, 300.0, 220.0, 150.0]:
					var p: Vector3 = t.spawn + Vector3(cos(a * TAU / 10.0), 0, sin(a * TAU / 10.0)) * r
					if not t.is_water(p.x, p.z) and t.get_height(p.x, p.z) > 1.8:
						targets.append(Vector3(p.x, t.get_height(p.x, p.z), p.z))
						break
			var ok := 0
			for to in targets:
				var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, to, true)
				var length := 0.0
				var wet := 0
				for i in range(1, path.size()):
					length += path[i - 1].distance_to(path[i])
				for i in range(0, path.size()):
					if t.is_water(path[i].x, path[i].z): wet += 1
				var straight: float = Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z))
				var reached: bool = path.size() > 1 and Vector2(path[path.size() - 1].x, path[path.size() - 1].z).distance_to(Vector2(to.x, to.z)) < 3.0
				print("CAMINO a %s: puntos=%d largo=%.0f recta=%.0f proporcion=%.2f mojados=%d llega=%s" % [
					str(Vector2i(int(to.x), int(to.z))), path.size(), length, straight, length / maxf(straight, 1.0), wet, reached])
				if reached and wet == 0 and length / maxf(straight, 1.0) < 2.0: ok += 1
				paths.append(path)
			print("CAMINOS BUENOS %d de %d" % [ok, targets.size()])
			# Ninguna arista compartida por más de dos polígonos (lo que el servidor avisa)
			var left := 0
			for r in m.nav.get_children():
				if r.navigation_mesh == null: continue
				var nm: NavigationMesh = r.navigation_mesh
				var polys: Array = []
				for i in nm.get_polygon_count(): polys.append(nm.get_polygon(i))
				left += m.nav.overlapping_polygons(nm.get_vertices(), polys, m.nav.merge_key_size()).size()
			print("ENCIMADOS fuera %d · quedan %d" % [m.nav.dropped, left])
			_draw_paths(m)
			var cam = m.camera_rig
			cam.dof_enabled = false
			cam.yaw = 0.0
			var mid: Vector3 = (t.spawn + t.landmarks["faro"]) * 0.5
			cam.focus(mid, 170.0)
			m.atmosphere.apply_hour(11.0)
			_next()
		2:
			if _wait(2000): return false
			_shot("07_caminos_desde_arriba.png")
			var cam = m.camera_rig
			cam.focus(t.spawn, 60.0)
			cam.yaw = 0.8
			_next()
		3:
			if _wait(1500): return false
			_shot("08_caminos_campamento.png")
			quit()
	return false

func _draw_paths(m) -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.45, 0.1)
	mat.no_depth_test = true
	for p in paths:
		if p.size() < 2: continue
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, mat)
		for v in p: im.surface_add_vertex(v + Vector3(0, 0.6, 0))
		im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	m.add_child(mi)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
