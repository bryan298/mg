extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La choza con fuego de noche (paso 11a, panel 4 de docs/referencias/fase11/lena_11a.jpg): la
## ventana encendida en naranja y la luz del fuego sobre la nieve, contra la noche azul
## (NightGrade solo deja cálido lo que es brillante y saturado). Al lado, una choza sin leña,
## oscura y escarchada. Rápida: para ajustar la luz sin correr toda la sonda de la leña.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_noche_choza.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/noche_choza/"
var fase := 0
var t0 := 0
var m = null
var t = null
var warm := -1
var cold := -1
var fails := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _spot(from_r: int) -> Vector3:
	m.build_tool.tipo = "choza"
	for ring in range(from_r, 80, 3):
		for k in 24:
			var a := k * TAU / 24.0 + 0.3
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF
func _hut(at: Vector3, firewood: float) -> int:
	var id: int = m.sites.place("choza", Vector3(at.x, t.ground_height(at.x, at.z), at.z), 0.0)
	var s = m.sites.get_site(id)
	s.llego = {"madera": 6}
	s.trabajo = 90.0
	s.estado = "lista"
	s["lena"] = firewood
	m.sites.changed.emit(id)
	return id

func _process(_d: float) -> bool:
	if Reloj.ms() > 200000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "sites_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 3 * 7 + 3
			clock.hour = 20.6
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(20.6)
			# La simulación sigue (el reloj no): es la que anota qué casas tienen gente, y una casa
			# vacía no prende el fuego
			for c in m.find_children("*", "CanvasLayer", true, false): c.visible = false
			var a := _spot(26)
			warm = _hut(a, 8.0)
			var b := _spot(40)
			cold = _hut(b, 0.0)
			m.camera_rig.yaw = 0.7
			m.camera_rig.focus(Vector3(a.x, t.ground_height(a.x, a.z), a.z), 16.0)
			_next()
		1:
			if _wait(2500): return false
			_check("es de noche", m.atmosphere.night_amount > 0.9, "%.2f" % m.atmosphere.night_amount)
			_check("la choza con leña tiene la ventana y la luz prendidas", m.sites_view._nodes[warm].luz.visible and m.sites_view._nodes[warm].light.visible)
			_check("la sin leña, apagada", not m.sites_view._nodes[cold].luz.visible and not m.sites_view._nodes[cold].light.visible)
			_shot("noche_choza.png")
			print("NOCHE_CHOZA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
