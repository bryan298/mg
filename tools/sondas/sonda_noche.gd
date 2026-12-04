extends SceneTree
## Sonda corta de la luz: la isla de noche y al atardecer desde el faro, y de cerca
## mirando al mar (ahí se ve el cielo: estrellas, luna y la bruma del horizonte).
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
## [nombre, hora, zoom, a dónde mira: "faro" | "mar" (desde la orilla) | "sol" (hacia el sol)]
const FOTOS := [
	["30_noche_faro", 23.0, 120.0, "faro"],
	["31_atardecer_faro", 19.0, 120.0, "faro"],
	["32_noche_mar", 23.0, 18.0, "mar"],
	["33_dia_mar", 10.5, 18.0, "mar"],
	["34_destellos", 16.8, 55.0, "sol"],
	["35_atardecer_sol", 19.3, 22.0, "sol"],
	["36_atardecer_isla", 19.2, 90.0, "sol_tierra"],
]
var fase := 0
var i := 0
var t0 := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 120000: print("TIMEOUT"); quit(); return false
	var m = current_scene
	if m == null or not "camera_rig" in m or m.camera_rig == null: return false
	var t = root.get_node("/root/Game").terrain
	if t == null: return false
	var clock = root.get_node("/root/Clock")
	clock.running = false
	if fase == 0:
		if i >= FOTOS.size(): quit(); return false
		var f: Array = FOTOS[i]
		var faro: Vector3 = t.landmarks["faro"]
		var foco := faro
		if f[3] != "faro":
			# De espaldas a la isla: desde el faro hacia afuera hasta el agua, y la cámara
			# parada en la orilla mirando al mar
			var c := Vector3(t.world_size() * 0.5, 0.0, t.world_size() * 0.5)
			var d := Vector3(faro.x - c.x, 0.0, faro.z - c.z).normalized()
			var p := faro
			for k in 400:
				p += d * 2.0
				if t.get_height(p.x, p.z) < t.sea_level: break
			foco = p - d * 6.0
			foco.y = t.get_height(foco.x, foco.z)
			m.camera_rig.yaw = atan2(-d.x, -d.z)
			if f[3] == "sol" or f[3] == "sol_tierra":
				# Mirando hacia el sol bajo de la tarde, sobre el mar: ahí brillan las caras
				m.atmosphere.apply_hour(f[1])
				var sd: Vector3 = m.atmosphere.sun.global_transform.basis.z
				var sh := Vector3(sd.x, 0.0, sd.z).normalized()
				foco = p + d * 60.0 if f[3] == "sol" else faro
				if f[3] == "sol" and f[2] < 40.0: foco = p - d * 6.0   # de cerca, parado en la orilla
				m.camera_rig.yaw = atan2(-sh.x, -sh.z)
		else:
			m.camera_rig.yaw = 0.8
		m.camera_rig.focus(foco, f[2])
		m.atmosphere.apply_hour(f[1]); clock.hour = f[1]
		t0 = Time.get_ticks_msec(); fase = 1
	elif Time.get_ticks_msec() - t0 > 2500:
		RenderingServer.force_draw(true, 0.0)
		root.get_viewport().get_texture().get_image().save_png(OUT + FOTOS[i][0] + ".png")
		print("FOTO ", FOTOS[i][0])
		i += 1; fase = 0
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
