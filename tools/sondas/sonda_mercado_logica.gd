extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La lógica del mercado por área en el juego (7-dic, docs/ALDEANOS.md 5.51; Marketplace, Market): se traza y se termina
## un mercado junto al campamento, con pilas de nabos, pescado, leña y ropa cerca, dos casas a su alcance y una lejos.
##   - abre un puesto por lugar, con los rubros de lo que hay (verduras, pescado, leña, paños);
##   - con un mercader por rubro, cada puesto se llena solo con lo suyo (el de verduras sin pescado, el de paños con ropa
##     en sus pilas);
##   - el reparto llega a la casa cerca y no a la lejana;
##   - la ropa del puesto de paños la toma quien la necesita (la pila más cerca).
## Fotos: el mercado abierto con su mercadería. (Sin tipos del juego ni autoloads directos: regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_mercado_logica.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/mercado_logica/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var MP = null
var market := -1
var stalls: Array = []
var by_rubro := {}
var near_home := -1
var far_home := -1
var delivered := {}       ## casa → true: un mercader le dejó algo
var vendors := {}         ## puesto → persona
var coat_taker = null
var coat_from_stall := false
var last_h := -1
var wood_max := 0.0
var fish_had := false   ## el puesto de pescado llegó a tener pescado (10-dic: a las 16 h justo podía haberlo sacado para repartir)
var fish_nabo := false  ## y nunca nabos

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _g(p: Vector3) -> Vector3: return Vector3(p.x, t.ground_height(p.x, p.z), p.z)

func _clear(c: Vector3, r: float) -> void:
	for i in m.harvest.nodes.size():
		var nd: Dictionary = m.harvest.nodes[i]
		if m.harvest.gone.has(i) or not String(nd.tipo) in ["arbol", "roca", "bayas"]: continue
		if Vector2(nd.pos.x - c.x, nd.pos.z - c.z).length() < r:
			m.harvest.gone[i] = true
			m.harvest.changed.emit(i)

func _pile(kind: String, n: int, at: Vector3) -> void:
	at = _g(at)
	var p: int = m.stocks.add_pile(kind, Transform3D(Basis(), at), at + Vector3(-1.2, 0, 0))
	m.camp_view.add_pile(p, kind, Transform3D(Basis(), at))
	m.stocks.deposit_at(p, kind, n)
	m.stocks.harvested(kind, n)

func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s))
	s.estado = "lista"
	m.sites.changed.emit(id)

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "market_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			MP = load("res://src/work/marketplace.gd")
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			var camp: Vector3 = m.people_sim.camp
			# el mercado, junto al campamento, en lo plano
			for ring in range(26, 110, 4):
				for j in 16:
					var c := _g(camp + Vector3(cos(j * TAU / 16.0), 0, sin(j * TAU / 16.0)) * float(ring))
					var yaw := j * TAU / 16.0
					var poly: Array = [Vector3(-13, 0, -6), Vector3(13, 0, -6), Vector3(13, 0, 6), Vector3(-13, 0, 6)].map(func(q): return _g(c + Basis(Vector3.UP, yaw) * q))
					if m.market_tool.check(poly) != "": continue
					_clear(c, 22.0)
					market = m.market_tool.place(poly)
					if market >= 0: break
				if market >= 0: break
			_check("se traza el mercado", market >= 0, m.market_tool.why_not)
			if market < 0: quit(); return false
			var mc: Vector3 = m.sites.get_site(market).pos
			# lo que hay en la aldea, cerca: nabos, pescado salado, leña y ropa
			var out := (mc - camp).normalized()
			var side := Vector3(-out.z, 0, out.x)
			_pile("nabo", 40, mc - side * 20.0)
			_pile("pescado", 30, mc - side * 22.0 + out * 3.0)
			_pile("leña", 30, mc - side * 24.0 - out * 3.0)
			for k in 3: _pile(["abrigo", "ropa", "zapatos"][k], 6, mc + side * 20.0 + out * (k * 2.5 - 2.5))
			_finish(market)
			stalls = m.sites.stalls_of_market(market).map(func(x): return int(x.id))
			for sid in stalls:
				var r := String(m.sites.get_site(sid).rubro)
				if not by_rubro.has(r): by_rubro[r] = []
				by_rubro[r].append(sid)
			print("PUESTOS: %d · %s" % [stalls.size(), str(by_rubro.keys().map(func(k): return "%s %d" % [k, by_rubro[k].size()]))])
			_check("abre un puesto por lugar", stalls.size() == int(m.sites.get_site(market).puestos_n), "%d" % stalls.size())
			_check("con los cuatro rubros", by_rubro.size() == 4, str(by_rubro.keys()))
			# un mercader por rubro; los demás puestos sin gente
			for sid in stalls:
				m.sites.get_site(sid)["auto"] = false
				m.sites.get_site(sid).cupo = 0
			for r in by_rubro: m.sites.set_cupo(int(by_rubro[r][0]), 1)
			# dos casas: una a su alcance, una lejos
			for e in [[out * 18.0 + side * 4.0, "near"], [out * 75.0, "far"]]:
				m.build_tool.tipo = "choza"
				var q := _g(mc + e[0])
				for k in 24:
					if m.build_tool.check(q) == "": break
					q = _g(mc + e[0] + Vector3(cos(k), 0, sin(k)) * (3.0 + k))
				var h: int = m.build_tool.place_at(q)
				if h >= 0: _finish(h)
				if e[1] == "near": near_home = h
				else: far_home = h
			_check("hay una casa cerca y una lejos", near_home >= 0 and far_home >= 0)
			m.people_sim.rehouse()
			m.people_sim.jobs_dirty = true
			for p in m.people.all():   # nadie se llevó todavía: que las despensas arranquen vacías
				p.needs["saciedad"] = 90.0
			clock.running = true
			clock.set_speed(5.0)
			t0 = Reloj.ms()
			fase = 1
		1:   # el día corre: los mercaderes llenan y reparten
			for p in m.people.all():
				if stalls.has(int(p.job)): vendors[int(p.job)] = p
				var st: Dictionary = p.current_step()
				if stalls.has(int(p.job)) and int(st.get("casa", -1)) in [near_home, far_home] and String(st.get("k", "")) == "guardar":   # el reparto: "deja … en la casa"
					delivered[int(st.casa)] = true
				if String(st.get("k", "")) == "tomar" and String(p.carry) == "" and int(st.get("pila", -1)) >= 0 and int(st.get("pila", -1)) < m.stocks.piles.size():
					var pile: Dictionary = m.stocks.piles[int(st.pila)]
					if String(pile.tipo) in ["abrigo", "ropa", "zapatos"] and by_rubro.get("panos", []).has(int(pile.get("obra", -1))) and not stalls.has(int(p.job)): coat_from_stall = true
			if by_rubro.has("lena"): wood_max = maxf(wood_max, m.sites.firewood_of(m.sites.get_site(by_rubro.lena[0])))
			if by_rubro.has("pescado"):
				var fd: Dictionary = m.sites.get_site(by_rubro.pescado[0]).get("despensa", {})
				fish_had = fish_had or int(fd.get("pescado", 0)) > 0
				fish_nabo = fish_nabo or fd.has("nabo")
			if by_rubro.has("lena") and int(clock.hour * 2.0) != last_h:
				last_h = int(clock.hour * 2.0)
				var w = m.sites.get_site(by_rubro.lena[0])
				var v = vendors.get(int(by_rubro.lena[0]))
				print("   %.1f h: leña del puesto %.1f · mercader: %s" % [clock.hour, m.sites.firewood_of(w), (String(v.current_step().get("k", "")) + " · " + String(v.current_step().get("que", ""))) if v else "-"])
			if clock.hour < 16.0 and _wait(300000): return false
			clock.running = false
			var veg = m.sites.get_site(by_rubro.verduras[0]) if by_rubro.has("verduras") else {}
			var fish = m.sites.get_site(by_rubro.pescado[0]) if by_rubro.has("pescado") else {}
			var wood = m.sites.get_site(by_rubro.lena[0]) if by_rubro.has("lena") else {}
			var cloth = m.sites.get_site(by_rubro.panos[0]) if by_rubro.has("panos") else {}
			_check("tienen sus mercaderes", vendors.size() >= 4, "%d" % vendors.size())
			var vp: Dictionary = veg.get("despensa", {}) if not veg.is_empty() else {}
			_check("el de verduras tiene verduras y nada de pescado", not vp.is_empty() and not vp.has("pescado"), str(vp))
			var fp: Dictionary = fish.get("despensa", {}) if not fish.is_empty() else {}
			_check("el de pescado, pescado", (fish_had or fp.has("pescado")) and not fish_nabo and not fp.has("nabo"), "llegó a tener: %s · ahora %s" % [str(fish_had), str(fp)])
			_check("el de leña trae leña (y la reparte)", not wood.is_empty() and wood_max >= 1.0 and m.sites.pantry_total(wood) == 0, "llegó a tener %.0f atados" % wood_max)
			var cl := 0
			if not cloth.is_empty():
				for i in load("res://src/work/market.gd").clothes_piles(cloth, m.stocks).values(): cl += int(m.stocks.piles[i].n)
			_check("el de paños, ropa en sus pilas", cl > 0, "%d" % cl)
			_check("el reparto llegó a la casa cerca", delivered.has(near_home), str(delivered.keys()))
			_check("y no a la lejana", not delivered.has(far_home))
			print("   la ropa la tomó alguien del puesto: %s" % str(coat_from_stall))
			m.camera_rig.yaw = float(m.sites.get_site(stalls[0]).yaw) + 0.6
			m.camera_rig.focus(m.sites.get_site(market).pos, 20.0)
			t0 = Reloj.ms()
			fase = 2
		2:
			if _wait(1500): return false
			_shot("mercado_abierto.png")
			m.camera_rig.focus(m.sites.get_site(market).pos, 11.0)
			t0 = Reloj.ms()
			fase = 3
		3:
			if _wait(1500): return false
			_shot("mercado_de_cerca.png")
			print("MERCADO_LOGICA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
