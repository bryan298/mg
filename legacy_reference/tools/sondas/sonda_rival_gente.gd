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
func _desc(r: RivalLord) -> String:
	var ald := 0; var sol := 0
	for u in r._units:
		if is_instance_valid(u) and u.is_alive:
			if u.role == "soldado": sol += 1
			else: ald += 1
	return "%s | compañías=%s | aldeanos a la vista=%d soldados=%d" % [RivalLord.summary(r.eco), r.eco.get("companies", []), ald, sol]
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 330000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	var r: RivalLord = RivalLord.current
	if r == null or not r.active: return false
	var sm = root.get_node("/root/SaveManager")
	match fase:
		0:
			if _wait(1500): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			for d in 45: r._on_day(d)
			print("A LOS 45 DIAS ", _desc(r))
			var rig = m.get_node("RTSCamera")
			var b := r.company_banner(0)
			print("EXPLANADA ", r.muster().snapped(Vector3.ONE), " a ", int(Vector2(r.muster().x - r.seat.x, r.muster().z - r.seat.z).length()), " m del fogón")
			var tm = m.get_node("TreeManager")
			var vivos := 0
			for i in tm.get_trees_in_area(r.muster(), 16.0):
				if String(tm.trees[i].get("status", "")) != "dead": vivos += 1
			print("ARBOLES en la explanada: vivos=", vivos, " total=", tm.get_trees_in_area(r.muster(), 16.0).size(), " limpiar ahora=", tm.clear_area(r.muster(), 16.0), " banner0=", b.snapped(Vector3.ONE))
			rig.position = Vector3(b.x, b.y + 3, b.z); rig._zoom_target = 40.0
			_next()
		1:
			if _wait(9000): return false
			_shot("rival_gente.png")
			var rig = m.get_node("RTSCamera")
			rig.position = Vector3(r.seat.x, r.seat.y + 3, r.seat.z); rig._zoom_target = 22.0
			_next()
		2:
			if _wait(5000): return false
			_shot("rival_aldeanos.png")
			# Saqueadores que pasan por delante de su formación
			var f := r._front()
			var b := r.company_banner(0) + Vector3(f.x, 0, f.y) * 14.0
			m.get_node("BanditManager").spawn_landing_party(b, 3, "saqueadores")
			var rig = m.get_node("RTSCamera")
			rig.position = Vector3(b.x, b.y + 3, b.z); rig._zoom_target = 30.0
			_next()
		3:
			if _wait(22000): return false
			var vivos := 0
			for x in get_nodes_in_group("bandits"):
				if is_instance_valid(x) and x.is_alive: vivos += 1
			print("BANDIDOS VIVOS ", vivos, " · ", _desc(r))
			_shot("rival_pelea.png")
			print("EN PAZ enemy_soldiers=", get_nodes_in_group("enemy_soldiers").size())
			r.set_war(true)
			print("EN GUERRA enemy_soldiers=", get_nodes_in_group("enemy_soldiers").size())
			r.set_war(false)
			print("PAZ OTRA VEZ enemy_soldiers=", get_nodes_in_group("enemy_soldiers").size())
			antes = _desc(r)
			sm.save_game(9)
			first_scene = current_scene
			_next()
		4:
			if _wait(2000): return false
			sm.reload_and_load_game(9)
			_next()
		5:
			if current_scene == first_scene: return false
			if _wait(14000): return false
			print("ANTES   ", antes)
			print("DESPUES ", _desc(r))
			quit()
	return false
