extends SceneTree
## ¿A qué obra van los acarreadores y por qué no llegan? Almacén y pozo planeados junto
## al faro que pone la historia; cada tres horas: obra, fase, distancia y entregas.
var fase := 0
var t0 := 0
var _last_h := -1
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _place(m, bm, t: String) -> void:
	var bp = m.get_node("BuildPlacement")
	var c: Vector3 = bm.get_camp_pos()
	for r in [14.0, 18.0, 22.0]:
		for k in 12:
			var p := c + Vector3(cos(k * TAU / 12) * r, 0, sin(k * TAU / 12) * r)
			p.y = m.get_node("WorldGenerator").get_height(p.x, p.z)
			bp.current_type = t
			var ok: bool = bp._validate_position(p)
			bp.current_type = ""
			if ok and bm.place_blueprint(t, p): return
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 420000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var vm = root.get_node("/root/Services").villager_manager
	var bm = m.get_node("BuildingManager")
	var gm = root.get_node("/root/GameManager3D")
	match fase:
		0:
			if _wait(2000): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			_place(m, bm, "storehouse")
			_place(m, bm, "well")
			m.get_node("HUD")._on_speed_pressed(8.0)
			_next()
		1:
			var h := int(gm.day) * 24 + int(gm.hour)
			if h != _last_h and (int(gm.day) >= 2 or int(gm.hour) >= 18):
				_last_h = h
				var camp: Vector3 = bm.get_camp_pos()
				var line := "D%d %02dh madera=%d piedra=%d |" % [int(gm.day), int(gm.hour), int(gm.resources.get("wood", 0)), int(gm.resources.get("stone", 0))]
				for s in bm.construction_sites:
					line += " %s[%s entregado=%s acarreadores=%d a %dm alto %+.1f]" % [s.type, s.construction_state, str(s.resources_delivered), s.haulers.size(),
						int(s.position.distance_to(camp)), s.position.y - camp.y]
				print(line)
				for v in vm.villagers:
					if not is_instance_valid(v) or not v.is_alive: continue
					var st = v.current_state
					if st is ConstructionState:
						var site = st._site
						print("   ", v.villager_name, " ", st.get_state_name(), " fase=", st.phase if "phase" in st else "?",
							" obra=", site.type if site else "-", " dist=", int(v.global_position.distance_to(site.position)) if site else -1,
							" e=", int(v.needs.energy), " pos=", v.global_position.snapped(Vector3.ONE * 0.1), " vel=", snapped(Vector2(v.velocity.x, v.velocity.z).length(), 0.01),
							" lod=", v._lod_level, " camino=", v._road_waypoints.size(), " meta=", v._target_pos.snapped(Vector3.ONE * 0.1))
			if int(gm.day) >= 2 and int(gm.hour) >= 14: quit()
	return false
