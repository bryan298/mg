extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El cartel de estado sobre cada edificio con un problema (10-dic, SiteStatus; como Manor Lords). Tres puestos
## terminados al lado del campamento: la cabaña del leñador con la pila llena (lleno), la choza de la recolectora sin
## gente (sin gente) y el molino con su molinero y sin grano en ninguna pila (sin insumo). Mira que SitesView muestre
## uno por edificio, que la ficha diga lo producido y saca una foto de los tres.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh carteles
var OUT: String = _fotos() + "/salmar_sondas/reinicio/carteles/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var wood := -1
var berry := -1
var mill := -1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1

func _spot(tipo: String, from: int, to: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _place_done(tipo: String, from: int, cupo: int) -> int:
	var at := _spot(tipo, from, from + 40)
	if at == Vector3.INF: return -1
	m.build_tool.tipo = tipo
	var id := int(m.build_tool.place_at(at))
	if id < 0: return id
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	s["auto"] = false
	s["cupo"] = cupo   # fijado: el reparto no lo cambia
	m.sites.changed.emit(id)
	return id

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = 8   # verano: de día y sin frío
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			clock.set_speed(0.0)
			wood = _place_done("lenador", 16, 1)
			berry = _place_done("recolectora", 20, 0)
			mill = _place_done("molino", 24, 1)
			_check("hay lugar para los tres", wood >= 0 and berry >= 0 and mill >= 0)
			if wood < 0 or berry < 0 or mill < 0:
				quit()
				return false
			_next()
		1:
			if _wait(500): return false   # que armen sus pilas
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == wood and String(m.stocks.piles[i].tipo) == "madera": m.stocks.deposit_at(i, "madera", 24)
			var adults: Array = m.people.all().filter(func(p): return p.stage(float(clock.day)) == "adulto")
			if adults.size() >= 2:
				adults[0].job = wood   # el leñador (su pila llena: lleno le gana)
				adults[1].job = mill   # el molinero (sin grano: sin insumo)
			m.update_status()
			_next()
		2:
			if _wait(800): return false   # el repaso de SitesView (cada medio segundo)
			var shown: Dictionary = m.sites_view.status_shown
			print("CARTELES ", shown, " · grano libre: ", m.stocks.amount("grano"))
			_check("la cabaña del leñador con la pila llena: lleno", String(shown.get(wood, "")) == "lleno", str(shown.get(wood, "")))
			_check("la recolectora sin nadie: sin gente", String(shown.get(berry, "")) == "sin_gente", str(shown.get(berry, "")))
			_check("el molino sin grano: sin insumo", String(shown.get(mill, "")) == ("sin_insumo" if int(m.stocks.amount("grano")) == 0 else ""), str(shown.get(mill, "")))
			_check("un medallón por cartel", m.sites_view._status.multimesh.instance_count == shown.size(), "%d" % m.sites_view._status.multimesh.instance_count)
			m.site_card.select(wood)
			var c: Vector3 = (m.sites.get_site(wood).pos + m.sites.get_site(berry).pos + m.sites.get_site(mill).pos) / 3.0
			m.camera_rig.yaw = 0.5
			m.camera_rig.focus(Vector3(c.x, t.ground_height(c.x, c.z), c.z), 34.0)
			_next()
		3:
			if _wait(1500): return false
			var made: String = m.site_card._made_text.text if m.site_card._made_text else ""
			print("FICHA ", made)
			_check("la ficha del leñador dice lo producido", made.begins_with("Esta estación: 24") and m.site_card._made_text.visible, made)
			_shot("carteles_01.png")
			_check("se marca el molino para demoler", m.sites.mark_demolish(mill))   # lleva su medallón, no el cartel (no se tapan)
			clock.set_speed(1.0)   # los medallones se repasan con el tiempo de juego (en pausa quedan como estaban)
			_next()
		4:
			if _wait(800): return false
			var shown: Dictionary = m.sites_view.status_shown
			_check("el molino marcado para demoler: el de demoler, sin cartel", m.sites_view.tear_shown.has(mill) and not shown.has(mill), str(shown))
			_check("los otros siguen con el suyo", shown.has(wood) and shown.has(berry))
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
