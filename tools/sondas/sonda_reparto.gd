extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El reparto del mercado en el juego (paso 10·4b y c; docs/referencias/fase10/logistica_3_mercado.jpg,
## paneles 4 y 5, y logistica_4_interfaz.jpg, paneles 4 y 5). Un puesto lleno con tres chozas en su radio
## y una afuera. Cuando a una casa del radio le falta comida, el mercader carga el canasto en el puesto y
## se lo lleva (foto en camino y al dejarlo); los de esas casas no salen a buscar mientras al puesto le
## quede. El aviso al terminarlo ("El mercado abastece N casas"), el panel con cuántas abastece y el
## radio con un canasto sobre cada casa (foto).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_reparto.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/reparto/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var stall := -1
var huts: Array = []
var far := -1
var merchant = null
var notices: Array = []
var delivered := {}          ## casa → raciones que le llegaron del mercader
var self_fetch := 0          ## veces que alguien de una casa cubierta salió a buscar comida para su casa
var shot_carry := false
var to_far := 0              ## planes del mercader que iban a la casa de afuera (tiene que quedar en 0)
var full_level := false      ## al empezar, la comida del puesto se veía llena (el nivel 3 del modelo)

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _market():
	return load("res://src/work/market.gd")
func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
func _spot(tipo: String, from: Vector3, r0: int, r1: int, turn := 0.4) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 2):
		for k in 24:
			var q: Vector3 = from + Vector3(cos(k * TAU / 24.0 + turn), 0, sin(k * TAU / 24.0 + turn)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF
func _place(tipo: String, at: Vector3) -> int:
	m.build_tool.set_active(true, tipo)
	m.build_tool.yaw = 0.0
	var id: int = m.build_tool.place_at(at)
	m.build_tool.set_active(false)
	return id

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if merchant != null and fase < 6:   # el mercader nunca le lleva a la casa de afuera
		for st in merchant.plan:
			if int(st.get("casa", -1)) == far and st.get("k") == "guardar": to_far += 1
	if fase >= 2 and fase < 6:   # mientras corre: nadie de una casa cubierta sale a buscar comida para su casa
		for p in m.people.all():
			if p.home in huts and not p.why.is_empty() and p.why[0][0] == "despensa" and p.plan.size() > 0 and p.plan[0].get("k") == "ir" and p.step == 0:
				if m.sites.pantry_total(m.sites.get_site(p.home)) > 0: self_fetch += 1
	match fase:
		0:
			m = current_scene
			if m == null or not "sites_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			root.get_node("/root/Events").notify.connect(func(text, _k): notices.append(String(text)))
			var q := _spot("puesto", t.spawn, 14, 50)
			_check("hay lugar para el puesto", q != Vector3.INF)
			stall = _place("puesto", q)
			var sp: Vector3 = m.sites.get_site(stall).pos
			for i in 3:   # tres chozas en su radio
				var hq := _spot("choza", sp, 9, 22, 0.4 + i * 2.1)
				if hq == Vector3.INF: continue
				var h := _place("choza", hq)
				if h >= 0:
					huts.append(h)
					_finish(h)
			var fq := _spot("choza", sp, 46, 80, 3.0)   # y una afuera
			if fq != Vector3.INF:
				far = _place("choza", fq)
				if far >= 0: _finish(far)
			_check("tres chozas en su radio y una afuera", huts.size() == 3 and far >= 0, "%d y %d" % [huts.size(), far])
			_finish(stall)
			var sid := stall
			m.sites.store_food(sid, "queso", 12)
			m.sites.store_food(sid, "galleta", 12)
			m.sites.store_firewood(sid, 12)
			m.sites.store_water(sid, 12)
			for h in huts + [far]:   # bajas de comida, con leña y agua
				m.sites.store_firewood(h, 6)
				m.sites.store_water(h, 5)
				m.sites.store_food(h, "nabo", 1)
			clock.set_speed(2.0)
			_next()
		1:   # el aviso y el mercader
			if _wait(1500): return false
			_check("el aviso al terminarlo", notices.any(func(n): return n == "El mercado abastece 3 casas."), str(notices.filter(func(n): return n.contains("mercado"))))
			for p in m.people.all():
				if p.job == stall: merchant = p
			if merchant == null:
				if _wait(30000): return false
				_check("tiene su mercader", false)
				quit(1)
				return false
			_check("tiene su mercader", true, merchant.name)
			full_level = _food_level_shown(3)
			_check("el puesto lleno se ve lleno", full_level)
			_next()
		2:   # carga el canasto y lo lleva a una casa
			_focus_on(merchant.position, 7.0)
			var cur: Dictionary = merchant.current_step()
			var to_home: bool = merchant.walking and String(cur.get("que", "")).begins_with("le lleva") and merchant.carry != ""
			if to_home and not shot_carry and _flat_to_stall() > 3.0:
				var face: Vector3 = m.people_sim.heading(merchant.id)
				if face.length() > 0.01: m.camera_rig.yaw = atan2(face.x, face.z) + 1.2
				_focus_on(merchant.position, 5.0)
				shot_carry = true
				t0 = Reloj.ms() - 100000   # la foto al próximo cuadro
				fase = 3
				return false
			if _wait(120000): return false
			_check("carga en el puesto y lo lleva a una casa", false, Plan_describe(cur))
			quit(1)
			return false
		3:
			if Reloj.ms() - t0 < 100600: return false
			_check("lleva el canasto con comida a una casa", merchant.carry != "" and merchant.carry_n > 0, "%s × %d" % [merchant.carry, merchant.carry_n])
			_shot("reparto_01_lleva.png")
			_next()
		4:   # lo deja en la casa
			for h in huts:
				var n: int = m.sites.pantry_total(m.sites.get_site(h))
				if n > 1: delivered[h] = n
			_focus_on(merchant.position, 6.0)
			if String(merchant.current_step().get("que", "")).begins_with("deja ") and not merchant.walking:
				_shot("reparto_02_deja.png")
			if delivered.size() < 2:
				if _wait(150000): return false
				_check("reparte a las casas de su radio", false, str(delivered))
				quit(1)
				return false
			_check("reparte a las casas de su radio", true, str(delivered))
			_check("a la de afuera, no (ningún plan del mercader la tuvo de destino)", to_far == 0, "%d" % to_far)
			_check("lo que sale del puesto se ve: la comida ya no está llena", not _food_level_shown(3), "%d raciones" % m.sites.pantry_total(m.sites.get_site(stall)))
			_next()
		5:
			_check("los de las casas cubiertas no salieron a buscar comida para su casa", self_fetch == 0, "%d veces" % self_fetch)
			# El panel y el radio
			m.site_card.select(stall)
			var s = m.sites.get_site(stall)
			m.camera_rig.yaw = float(s.yaw) + 0.6
			_focus_on(s.pos, 38.0)
			_next()
		6:
			if _wait(1500): return false
			var txt: String = m.site_card._zone_text.text
			_check("el panel dice a cuántas abastece", txt.contains("Abastece 3 casas"), txt.replace("\n", " / "))
			_check("el radio a la vista", m.site_card._zone != null and m.site_card._zone.visible)
			_shot("reparto_03_radio.png")
			m.site_card.close()
			clock.set_speed(1.0)
			print("SONDA_REPARTO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

## ¿Se ve el nivel `k` (1 a 3) de la comida en el modelo del puesto? (SitesView: "Nivel_comida_k")
func _food_level_shown(k: int) -> bool:
	var e: Dictionary = m.sites_view._nodes.get(stall, {})
	var lv: Dictionary = e.get("niveles", {})
	var row: Array = lv.get("comida", [])
	var n = row[k - 1] if row.size() >= k else null
	return n != null and n.is_visible_in_tree()

func _flat_to_stall() -> float:
	var s = m.sites.get_site(stall)
	return Vector2(merchant.position.x - s.pos.x, merchant.position.z - s.pos.z).length()

func Plan_describe(st: Dictionary) -> String:
	return String(st.get("que", "?"))

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
