extends SceneTree
## Diagnóstico de la navegación: polígonos por tesela, navmesh cerca de cada destino,
## caminos cortos dentro de una tesela y entre teselas vecinas.
var fase := 0
var t0 := 0
func _initialize() -> void:
	change_scene_to_file("res://src/main/main.tscn")
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 120000: print("TIMEOUT"); quit(); return false
	var m = current_scene
	if m == null or not "nav" in m or m.nav == null or m.nav.pending > 0 or m.nav.tiles == 0: return false
	if fase == 0:
		fase = 1; t0 = Time.get_ticks_msec(); return false
	if Time.get_ticks_msec() - t0 < 1500: return false
	var t = root.get_node("/root/Game").terrain
	var map: RID = m.get_world_3d().navigation_map
	var polys := 0
	var empty := 0
	for r in m.nav.get_children():
		var nm = r.navigation_mesh
		var c: int = nm.get_polygon_count() if nm else -1
		polys += maxi(c, 0)
		if c <= 0: empty += 1
	print("TESELAS ", m.nav.get_child_count(), " polígonos ", polys, " vacías ", empty, " regiones en el mapa ", NavigationServer3D.map_get_regions(map).size())
	print("MAPA celda ", NavigationServer3D.map_get_cell_size(map), " margen ", NavigationServer3D.map_get_edge_connection_margin(map), " usa bordes ", NavigationServer3D.map_get_use_edge_connections(map))
	var s: Vector3 = t.spawn
	for off in [Vector3(30, 0, 0), Vector3(0, 0, 60), Vector3(100, 0, 0), Vector3(-140, 0, 0), Vector3(0, 0, -150)]:
		var to: Vector3 = s + off
		to.y = t.get_height(to.x, to.z)
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, to)
		var path := NavigationServer3D.map_get_path(map, s, to, true)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3.ZERO
		print("A ", off, " cercano=", cp.snapped(Vector3.ONE * 0.1), " dist_al_mesh=", snapped(cp.distance_to(to), 0.1), " camino_puntos=", path.size(), " termina_a=", snapped(Vector2(end.x, end.z).distance_to(Vector2(to.x, to.z)), 0.1))
	var tile_of_spawn := Vector2i(int(s.x / 128.0), int(s.z / 128.0))
	print("CAMPAMENTO en tesela ", tile_of_spawn, " pos ", s)
	quit()
	return false
