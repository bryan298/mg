extends SceneTree
## El señor de bloques en modo señor (tercera persona): quieto y caminando.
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
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	var m = root.get_node_or_null("/root/Main")
	var ls = m.get_node_or_null("LighthouseSystem") if m else null
	if ls == null or not ls._initialized: return false
	if RivalLord.current == null or not RivalLord.current.active: return false
	var lm = m.get_node_or_null("LordMode")
	match fase:
		0:
			if _wait(1500): return false
			var op = m.get_node_or_null("OpeningScenario")
			if op: op._apply("herramientas")
			lm.activate()
			print("SEÑOR modelo=", lm._lord_model.scene_file_path if lm._lord_model else "-", " anim=", lm._anim != null)
			_next()
		1:
			if _wait(3000): return false
			_shot("senor_quieto.png")
			print("ANIM ", lm._anim.current_animation if lm._anim else "-")
			Input.action_press("move_forward") if InputMap.has_action("move_forward") else null
			_next()
		2:
			if _wait(2500): return false
			_shot("senor_caminando.png")
			print("ANIM ", lm._anim.current_animation if lm._anim else "-")
			quit()
	return false
