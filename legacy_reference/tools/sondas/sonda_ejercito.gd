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
	if Time.get_ticks_msec() > 300000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var army: Army = Army.current
	var bm = m.get_node("BuildingManager")
	var camp: Vector3 = bm.get_camp_pos()
	var gm = root.get_node("/root/GameManager3D")
	match fase:
		0:
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			_next()
		1:
			if _wait(2500): return false
			# Un cuartel ya hecho y materiales para equipar (solo para la sonda)
			var bi = BuildingInstance.new()
			bi.type = "barracks"; bi.data = BuildingData3D.get_building("barracks").duplicate(true)
			bi.position = camp + Vector3(-10, 0, 8); bi.active = true
			bm.placed_buildings.append(bi)
			if not bm._buildings_by_type.has("barracks"): bm._buildings_by_type["barracks"] = []
			bm._buildings_by_type["barracks"].append(bi)
			var bs = BuildingInstance.new()
			bs.type = "blacksmith"; bs.data = BuildingData3D.get_building("blacksmith").duplicate(true)
			bs.position = camp + Vector3(-16, 0, 8); bs.active = true
			bm.placed_buildings.append(bs)
			if not bm._buildings_by_type.has("blacksmith"): bm._buildings_by_type["blacksmith"] = []
			bm._buildings_by_type["blacksmith"].append(bs)
			for r in [["wood", 80], ["iron_ingot", 80], ["leather", 30]]:
				for b in bm.placed_buildings:
					if b.type == "camp": b.stored[r[0]] = int(b.stored.get(r[0], 0)) + r[1]
			gm.recalc_resources()
			var tm = get_first_node_in_group("tree_manager")
			if tm == null: tm = m.find_child("TreeManager", true, false)
			if tm and tm.has_method("clear_area"):
				print("ARBOLES QUITADOS ", tm.clear_area(camp + Vector3(10, 0, 4), 14.0), " ", tm.clear_area(camp + Vector3(22, 0, -6), 16.0))
			print("SEQUITO '", army.create_company("espadachines"), "'")
			print("LANCEROS '", army.create_company("lanceros"), "'")
			print("ARQUEROS '", army.create_company("arqueros"), "'")
			for c in army.companies: print("COMPAÑIA ", c.name, " miembros=", c.members)
			for c in army.companies: army.raise(int(c.id))
			var rig = m.get_node("RTSCamera")
			rig.position = Vector3(camp.x + 10, camp.y + 2, camp.z + 6); rig._zoom_target = 13.0
			_next()
		2:
			if _wait(9000): return false
			var vm = root.get_node("/root/Services").villager_manager
			var armed := []
			for v in vm.villagers:
				if v.is_militia: armed.append("%s(%s, %s)" % [v.villager_name, v.weapon, v.armor])
			print("FORMADOS ", armed)
			_shot("ejercito_formado.png")
			# Mover la primera compañía y abrir el panel
			var spot := camp + Vector3(22, 0, -6)
			var trees = get_first_node_in_group("tree_manager")
			if not army.companies.is_empty():
				army.order_move(int(army.companies[0].id), spot)
				army.set_stance(int(army.companies[0].id), "atacar")
			var rig2 = m.get_node("RTSCamera")
			rig2.position = Vector3(spot.x, spot.y + 3, spot.z); rig2._zoom_target = 40.0
			m.get_node("ArmyPanel").toggle()
			_next()
		3:
			if _wait(7000): return false
			_shot("ejercito_panel.png")
			m.get_node("ArmyPanel").toggle()
			_shot("ejercito_movido.png")
			m.get_node("ArmyPanel").toggle()
			m.get_node("ArmyPanel").toggle()
			# Bandidos que llegan por el costado de los lanceros
			var bdm = m.get_node("BanditManager")
			bdm.spawn_landing_party(camp + Vector3(36, 0, 4), 3, "saqueadores")
			_next()
		4:
			if _wait(25000): return false
			var alive := 0
			for b in get_nodes_in_group("bandits"):
				if is_instance_valid(b) and b.is_alive: alive += 1
			for c in army.companies: print("TRAS LA PELEA ", c.name, " moral=", int(c.morale), " miembros=", c.members.size(), " ", Army.current and c.routed)
			print("BANDIDOS VIVOS ", alive)
			_shot("ejercito_pelea.png")
			quit()
	return false
