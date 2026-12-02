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
func _por_region(r: RivalLord) -> Dictionary:
	var reg := IslandRegions.current
	var out := {}
	for b in r.buildings:
		var n: String = reg.regions[reg.region_at(b.pos)].name
		out[n] = int(out.get(n, 0)) + 1
	return out
func _desc(r: RivalLord) -> String:
	return "%s | influencia=%d | regiones=%s | puestos=%d | por región=%s" % [RivalLord.summary(r.eco), int(r.eco.influence), IslandRegions.current.owned_by("rival"), r.outposts.size(), _por_region(r)]
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 330000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var r: RivalLord = RivalLord.current
	if r == null or not r.active: return false
	var sm = root.get_node("/root/SaveManager")
	var reg := IslandRegions.current
	match fase:
		0:
			if _wait(1500): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			var owned := 1
			for d in 70:
				if int(r.eco.day) == 16: print("DIA 16 influencia ", int(r.eco.influence), " skip ", r.eco.get("skip", []))
				r._on_day(d)
				if int(r.eco.owned) != owned:
					owned = int(r.eco.owned)
					var last: int = reg.owned_by("rival")[-1] if false else -1
					print("DIA ", r.eco.day, " RECLAMO -> regiones ", reg.owned_by("rival"), " influencia ", int(r.eco.influence))
			print("A LOS 70 DIAS ", _desc(r))
			print("SALTEADAS ", r.eco.get("skip", []), " BLOQUEADOS ", r.eco.get("blocked", {}), " proximo=", RivalLord.next_build(r.eco.built, int(r.eco.pop), {}, RivalLord.max_buildings(int(r.eco.owned))))
			for rid in reg.owned_by("rival"): print("  VECINAS de ", rid, ": ", reg.neighbors(rid))
			for x in reg.regions: print("  REGION ", x.id, " ", x.name, " ", x.owner, " toca a Salmar=", reg.adjacent_to_player(x.id))
			if r.outposts.size() > 0:
				var o: Vector3 = r.outposts[0]
				var rig = m.get_node("RTSCamera")
				rig.position = Vector3(o.x, o.y + 3, o.z); rig._zoom_target = 45.0
			_next()
		1:
			if _wait(7000): return false
			_shot("rival_puesto.png")
			m.get_node("RegionsPanel").toggle()
			_next()
		2:
			if _wait(1500): return false
			_shot("rival_reclamos_panel.png")
			m.get_node("RegionsPanel").toggle()
			antes = _desc(r)
			sm.save_game(9)
			first_scene = current_scene
			_next()
		3:
			if _wait(2000): return false
			sm.reload_and_load_game(9)
			_next()
		4:
			if current_scene == first_scene: return false
			if _wait(14000): return false
			print("ANTES   ", antes)
			print("DESPUES ", _desc(r), " banderas de puesto=", r._post_flags.size())
			quit()
	return false
