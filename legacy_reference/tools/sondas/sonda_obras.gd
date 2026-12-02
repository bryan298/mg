extends SceneTree
## ¿Por qué no se termina una choza con gente desocupada? Dos chozas por construir y,
## cada tres horas de juego, energía, estado, casa y oficio de cada uno.
var fase := 0
var t0 := 0
var _last_h := -1
func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	change_scene_to_file("res://scenes/Main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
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
			var bp = m.get_node("BuildPlacement")
			var c: Vector3 = bm.get_camp_pos()
			var placed := 0
			for r in [12.0, 16.0, 20.0]:
				for k in 12:
					if placed >= 2: break
					var p := c + Vector3(cos(k * TAU / 12) * r, 0, sin(k * TAU / 12) * r)
					p.y = m.get_node("WorldGenerator").get_height(p.x, p.z)
					bp.current_type = "hut"
					var ok: bool = bp._validate_position(p)
					bp.current_type = ""
					if ok and bm.place_blueprint("hut", p): placed += 1
			print("CHOZAS ", placed, " vivienda ", bm.get_housing_cap())
			m.get_node("HUD")._on_speed_pressed(8.0)
			_next()
		1:
			var h := int(gm.day) * 24 + int(gm.hour)
			if h / 3 != _last_h / 3:
				_last_h = h
				var line := "D%d %02dh obras=" % [int(gm.day), int(gm.hour)]
				for s in bm.construction_sites:
					line += "%s[%s %.0f%% madera %d/%d constructores %d] " % [s.type, s.construction_state, s.build_progress * 100.0,
						int(s.resources_delivered.get("wood", 0)), int(s.resources_needed.get("wood", 0)), s.builders.size()]
				print(line)
				for v in vm.villagers:
					if not is_instance_valid(v) or not v.is_alive: continue
					print("   ", v.villager_name, " e=", int(v.needs.energy), " h=", int(v.needs.hunger), " job=", v.job,
						" casa=", v.home_ref != null, " est=", v.current_state.get_state_name() if v.current_state else "-")
			if int(gm.day) >= 3: quit()
	return false
