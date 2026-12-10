extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La vitrina (7-dic, pedido del usuario: "¿cómo se ve una aldea grande con 100 personas, todo construido, muros y
## calles, como una aldea medieval auténtica?"). No es una partida jugada: arma con las herramientas del juego la aldea
## que armaría un jugador con todo a mano y saca fotos.
##   - el claro: se talan los árboles y las rocas a menos de 72 m del campamento (la plaza);
##   - las calles: cuatro que salen de la plaza (empedradas) y una de ronda (de tierra), terminadas;
##   - la empalizada de ocho lados, con un portón donde cada calle la cruza;
##   - adentro, las casas mirando a la calle (de piedra cerca de la plaza, de madera y chozas hacia el muro), el mercado,
##     los pozos, la campana y los talleres; afuera, las granjas con sus campos, los corrales, el cementerio, el molino
##     y los oficios del bosque;
##   - la gente hasta 100, con casa y puesto, y el reloj corriendo un rato para que anden por las calles.
## Todo con las mismas reglas del juego (BuildTool.check, WallTool.check, RoadTool.place): lo que no entra, no se pone.
## (Sin tipos del juego ni autoloads directos: regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_vitrina.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/vitrina/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var C := Vector3.INF
var a0 := 0.0
const R_CLEAR := 74.0
const R_WALL := 58.0
var rng := RandomNumberGenerator.new()
var placed := {}           ## tipo → [ids]
var road_ids: Array = []
var wall_m := 0.0
var gates := 0
var shots: Array = []
var shot_i := 0
var WallsC = null
var market_id := -1
var measure := false   ## medir=1: los FPS de cada vista
var meas_t := 0
var meas_n := 0
var meas_gpu := 0.0
var meas_draw := true

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	measure = "medir=1" in OS.get_cmdline_user_args()
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _g(p: Vector3) -> Vector3: return Vector3(p.x, t.ground_height(p.x, p.z), p.z)
func _dir(a: float) -> Vector3: return Vector3(cos(a), 0, sin(a))
func _at(a: float, r: float) -> Vector3: return _g(C + _dir(a) * r)

func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	if s.is_empty() or String(s.estado) == "lista": return
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s))
	s.estado = "lista"
	m.sites.changed.emit(id)

## Pone `tipo` en `pos` mirando hacia `look` (la puerta, +Z, a la calle). -1 si no entra.
func _put(tipo: String, pos: Vector3, look: Vector3, nivel := 1) -> int:
	m.build_tool.tipo = tipo
	var d := look - pos
	m.build_tool.yaw = atan2(d.x, d.z)
	if m.build_tool.check(pos) != "": return -1
	var id: int = m.build_tool.place_at(pos)
	if id < 0: return -1
	if tipo == "choza" and nivel > 1: m.sites.get_site(id)["nivel"] = nivel
	if not placed.has(tipo): placed[tipo] = []
	placed[tipo].append(id)
	return id

## Busca lugar para `tipo` entre los radios `r0` y `r1`, mirando a la plaza (o afuera). -1 si no hay.
func _find(tipo: String, r0: float, r1: float, face_in := true, from_a := -1.0) -> int:
	var start := from_a if from_a >= 0.0 else rng.randf() * TAU
	for r in range(int(r0), int(r1) + 1, 3):
		for k in 36:
			var a := start + k * TAU / 36.0
			var p := _at(a, float(r))
			var id := _put(tipo, p, C if face_in else C + _dir(a) * (float(r) + 30.0))
			if id >= 0: return id
	return -1

func _process(_d: float) -> bool:
	if Reloj.ms() > 900000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "wall_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			WallsC = load("res://src/work/walls.gd")
			rng.seed = 77
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			C = m.people_sim.camp
			# el claro
			var felled := 0
			for i in m.harvest.nodes.size():
				var n: Dictionary = m.harvest.nodes[i]
				if m.harvest.gone.has(i) or not String(n.tipo) in ["arbol", "roca"]: continue
				if Vector2(n.pos.x - C.x, n.pos.z - C.z).length() < R_CLEAR:
					m.harvest.gone[i] = true
					m.harvest.changed.emit(i)
					felled += 1
			print("EL CLARO: %d árboles y rocas talados" % felled)
			# hacia dónde salen las calles: el giro en que las cuatro y el cerco tienen más tierra firme
			var best := -1
			for k in 18:
				var a := k * PI / 36.0
				var ok := 0
				for j in 8:
					for r in [20.0, 40.0, R_WALL, 80.0]:
						var q := _at(a + j * PI / 4.0, r)
						if not t.is_water(q.x, q.z) and t.layer_at("lake", q.x, q.z) < 0.2 and t.slope_deg(q.x, q.z) < 14.0: ok += 1
				if ok > best:
					best = ok
					a0 = a
			_next()
		1:
			if _wait(600) or not m.nav.idle(): return false
			# las calles: cuatro de la plaza hacia afuera (empedradas) y la ronda (de tierra)
			for k in 4:
				var a := a0 + k * PI * 0.5
				for far in [92.0, 80.0, 68.0]:
					var ctrl := [_at(a, 13.0), _at(a + 0.03, 40.0), _at(a, R_WALL), _at(a - 0.04, far)]
					var id: int = m.road_tool.place(ctrl, [{}, {}])
					if id >= 0:
						road_ids.append([id, 2])
						break
			for k in 4:
				var a := a0 + k * PI * 0.5
				var ctrl: Array = []
				for j in range(1, 8): ctrl.append(_at(a + j * PI * 0.5 / 8.0, 31.0))
				var id: int = m.road_tool.place(ctrl, [{}, {}])
				if id >= 0: road_ids.append([id, 0])
			for e in road_ids:   # empedrado adentro del cerco, tierra afuera y en la ronda
				var r: Dictionary = m.roads.get_road(int(e[0]))
				for tr in r.tramos:
					var mid: Vector3 = load("res://src/work/roads.gd").point_at(r.puntos, (float(tr.a) + float(tr.b)) * 0.5)
					var lvl: int = int(e[1]) if Vector2(mid.x - C.x, mid.z - C.z).length() < R_WALL - 3.0 else 0
					tr.nivel = lvl
					tr.meta = lvl
				m.roads.changed.emit(int(e[0]))
			print("CALLES: %d" % road_ids.size())
			# la empalizada: ocho lados, los de las calles con su portón en el medio
			for k in 8:
				var a := a0 + k * PI * 0.25
				var done := false
				for rr in [R_WALL, R_WALL + 4.0, R_WALL - 4.0, R_WALL + 8.0]:
					var v0 := _at(a - PI / 8.0, rr / cos(PI / 8.0))
					var v1 := _at(a + PI / 8.0, rr / cos(PI / 8.0))
					var mid := _at(a, rr)
					var u: Vector3 = (v1 - v0).normalized()
					var parts: Array = [[v0, _g(mid - u * 1.5)], [_g(mid - u * 1.5), _g(mid + u * 1.5)], [_g(mid + u * 1.5), v1]] if k % 2 == 0 else [[v0, v1]]
					var ok := true
					for pp in parts: if m.wall_tool.check(pp) != "": ok = false
					if not ok: continue
					for pi in parts.size():
						if k % 2 == 0 and pi == 1:   # el hueco de 3 m donde cruza la calle: el portón
							var g: int = m.sites.place_wall("porton", parts[pi][0], parts[pi][1], m.sites.next_trace())
							_finish(g)
							gates += 1
							continue
						var ids: Array = m.wall_tool.place(parts[pi])
						for id in ids:
							_finish(int(id))
							wall_m += float(m.sites.get_site(int(id)).get("largo", 0.0))
					done = true
					break
				if not done: print("   el lado %d del cerco no entra: %s" % [k, m.wall_tool.why_not])
			print("EMPALIZADA: %d m, %d portones" % [int(wall_m), gates])
			# el mercado por área (7-dic): un trapecio entre dos calles, junto a la plaza, antes que las casas
			market_id = -1
			for k in 4:
				var am := a0 + PI * 0.25 + k * PI * 0.5
				var poly := [_at(am - 0.6, 13.0), _at(am + 0.6, 13.0), _at(am + 0.42, 29.0), _at(am - 0.42, 29.0)]
				if m.market_tool.check(poly) != "": continue
				market_id = m.market_tool.place(poly)
				if market_id >= 0:
					placed["mercado"] = [market_id]
					break
			print("MERCADO: %s" % ("%d puestos" % int(m.sites.get_site(market_id).puestos_n) if market_id >= 0 else "no entró: " + m.market_tool.why_not))
			# las casas, a los dos lados de las calles, mirando a la calle
			for k in 4:
				var a := a0 + k * PI * 0.5
				for dist in range(17, 54, 8):
					for side in [-1.0, 1.0]:
						if rng.randf() < 0.12: continue   # algún lote vacío (una huerta, un patio)
						var on_road := _at(a + rng.randf_range(-0.02, 0.02), float(dist) + rng.randf_range(-1.5, 1.5))
						var p := _g(on_road + _dir(a + PI * 0.5) * side * rng.randf_range(7.0, 9.0) + _dir(a) * rng.randf_range(-1.2, 1.2))
						var lvl := 3 if dist < 27 else (2 if dist < 42 or rng.randf() < 0.3 else 1)
						_put("choza", p, on_road, lvl)
			for k in 4:   # y a lo largo de la ronda, de los dos lados
				var a := a0 + k * PI * 0.5
				for j in range(1, 5):
					var aa := a + j * PI * 0.5 / 5.0
					for rr in [23.5, 38.5]:
						var rj: float = rr + rng.randf_range(-1.2, 1.5) * (1.0 if rr > 31.0 else -1.0)
						_put("choza", _at(aa + rng.randf_range(-0.03, 0.03), rj), _at(aa + rng.randf_range(-0.08, 0.08), 31.0), 2 if rng.randf() < 0.6 else 1)
			# la plaza: el mercado, los pozos y la campana
			for tipo in ["pozo", "campana"]: _find(tipo, 12.0, 24.0)
			# adentro: los talleres y los depósitos
			for tipo in ["granero", "almacen", "almacen", "deposito", "panaderia", "tejedor", "sastre", "zapatero", "curandera", "arqueria", "ahumadero", "carbonera", "horno_metales", "aserradero", "curtiduria", "saladero", "pozo"]:
				_find(tipo, 18.0, 52.0)
			# afuera: el campo, los corrales, el molino, el cementerio y el bosque
			for tipo in ["granja", "granja", "granja", "granja", "molino", "corral", "gallinero", "corral_cabras", "lenera", "lenera", "lenador", "lenador", "lenador", "lenador", "recolectora", "recolectora", "recolectora", "cazador", "cazador", "horno_tejas", "fosa", "aserradero"]:
				_find(tipo, 66.0, 110.0, false)
			for tipo in ["cantera", "barrero", "pescador", "pescador", "pescador", "mina_hierro", "salina"]: _find(tipo, 66.0, 160.0, false)
			for k in 24:   # el cementerio, afuera, mirando a la aldea
				var p := _at(a0 + PI * 0.25 + k * TAU / 24.0, 72.0)
				m.build_tool.tipo = "cementerio"
				if m.build_tool.check(p) != "": continue
				var id: int = m.sites.place_cemetery(p, atan2((C - p).x, (C - p).z), 6, 3)
				placed["cementerio"] = [id]
				break
			# los campos, junto a cada granja
			var fields_n := 0
			for gid in placed.get("granja", []):   # hasta tres campos por granja, donde el suelo es plano
				var g = m.sites.get_site(gid)
				var mine := 0
				for rr in [16.0, 24.0, 32.0, 40.0]:
					for j in 16:
						if mine >= 3: break
						var aa := j * TAU / 16.0
						var c := _g(g.pos + _dir(aa) * rr)
						if Vector2(c.x - C.x, c.z - C.z).length() < R_WALL + 8.0: continue   # afuera del cerco
						m.field_tool.yaw = aa
						if m.field_tool.place(c, 5, 4) >= 0:
							fields_n += 1
							mine += 1
			print("CAMPOS: %d" % fields_n)
			for s in m.sites.sites: _finish(int(s.id))
			for s in m.sites.sites:   # con 100 personas, todos los puestos llenos (como haría el jugador)
				var n := int(m.sites.BUILDINGS[s.tipo].get("puestos", 0))
				if n > 0: m.sites.set_cupo(int(s.id), n)
			_next()
		2:
			if _wait(600) or not m.nav.idle(): return false
			# la gente: hasta 100, con casa, comida y leña
			var beds := 0
			for s in m.sites.sites: if String(s.tipo) == "choza": beds += int(load("res://src/work/house_levels.gd").beds(int(s.get("nivel", 1))))
			var n0: int = m.people.all().size()
			m.people.add_arrivals(maxi(100 - n0, 0), 77, C, 22.0, t, float(clock.day))
			for p in m.people.all():
				for k in ["saciedad", "hidratacion", "descanso", "calor"]: p.needs[k] = 85.0
			m.people_sim.rehouse()
			for s in m.sites.sites:
				if String(s.tipo) == "choza": s["lena"] = 8.0
			for i in m.stocks.piles.size():
				var tp := String(m.stocks.piles[i].tipo)
				if tp in ["galleta", "manzanas", "pescado_salado", "queso", "nabo", "habas", "pan", "harina", "madera", "leña", "piedra", "tablones"]:
					m.stocks.deposit_at(i, tp, 60)
				elif tp in ["ropa", "abrigo", "zapatos", "carbon"] and not bool(m.sites.get_site(int(m.stocks.piles[i].get("obra", -1))).has("mercado_de")):   # para el puesto de paños y el de leña
					m.stocks.deposit_at(i, tp, 20)
			for s in m.sites.sites:   # media despensa en cada casa: una aldea que ya come (si no, el mercader repartía apenas traía)
				if String(s.tipo) == "choza":
					m.sites.store_food(int(s.id), "pan", 3)
					m.sites.store_food(int(s.id), "nabo", 3)
			if market_id >= 0:   # el mercado funcionando (5.51): un mercader en cada puesto, como un jugador que lo usa
				var rub := {}
				var stalls: Array = m.sites.stalls_of_market(market_id)
				var order: Array = load("res://src/work/marketplace.gd").assign_rubros(stalls.size(), load("res://src/work/market.gd").supply(m.stocks, m.sites))   # con las pilas ya llenas (se abrió antes que se llenaran); con load: la sonda no compila el juego antes que el reloj

				for i in stalls.size():
					var x: Dictionary = stalls[i]
					x["rubro"] = String(order[i])
					m._ensure_stall_piles(x)
					m.sites.changed.emit(int(x.id))
					m.sites.set_cupo(int(x.id), 1)
					rub[String(x.rubro)] = int(rub.get(String(x.rubro), 0)) + 1
				print("EL MERCADO: %d puestos · %s" % [m.sites.stalls_of_market(market_id).size(), str(rub)])
			m.people_sim.jobs_dirty = true
			var summary: Array = []
			for k in placed: summary.append("%s %d" % [k, (placed[k] as Array).size()])
			print("LA ALDEA: %d personas · %d camas · %d obras · %s" % [m.people.all().size(), beds, m.sites.sites.size(), ", ".join(summary)])
			print("CAMINOS VESTIDOS: %s" % str(m.roads_view.dress_stats))   # los módulos, props y matas (10-dic, RoadDressing)
			clock.hour = 6.0
			clock.running = true
			clock.set_speed(4.0)
			_next()
		3:   # que anden: a la mañana salen a sus puestos
			if clock.hour < 12.0: return false
			clock.set_speed(1.0)   # las fotos con el reloj andando: la gente camina y trabaja
			var what := {}
			for p in m.people.all():
				var w := String(p.current_step().get("que", "-")).left(40)
				what[w] = int(what.get(w, 0)) + 1
			var keys := what.keys()
			keys.sort_custom(func(x, y): return int(what[x]) > int(what[y]))
			print("QUÉ HACEN AL MEDIODÍA: ", ", ".join(keys.slice(0, 12).map(func(k): return "%s %d" % [k, what[k]])))
			if market_id >= 0:
				for x in m.sites.stalls_of_market(market_id):
					var ropa := 0
					var SI = load("res://src/work/sites.gd")
					for i in load("res://src/work/market.gd").clothes_piles(x, m.stocks).values(): ropa += int(m.stocks.piles[i].n)
					print("PUESTO %d %s: comida %d · leña %.0f · agua %d · ropa %d · mercader %s" % [int(x.id), String(x.rubro), SI.pantry_total(x), SI.fuel_bundles(x), SI.water_of(x), ropa, "sí" if int(m.sites.staffed.get(int(x.id), 0)) > 0 else "no"])
				print("REPARTOS: %d" % int(m.people_sim.stats.get("deliveries", 0)))
			m.atmosphere.apply_hour(clock.hour)
			var homes: Array = m.sites.sites.filter(func(s): return String(s.tipo) == "choza")
			var r0: Dictionary = m.roads.get_road(int(road_ids[0][0])) if not road_ids.is_empty() else {}
			var mk: Vector3 = m.sites.get_site(market_id).pos if market_id >= 0 else C
			shots = [["00_la_aldea_y_el_mercado.png", mk, 60.0, a0 + 0.35],
				["00b_el_mercado.png", mk, 26.0, a0 + 2.6],
				["00c_el_mercado_de_cerca.png", mk, 15.0, a0 + 1.2],
				["00d_los_puestos.png", mk, 11.0, a0 + 4.0],
				["01_la_aldea_desde_arriba.png", C, 175.0, a0 + 0.6],
				["02_la_aldea_tres_cuartos.png", C, 120.0, a0 + 2.2],
				["03_la_plaza_y_el_mercado.png", C, 42.0, a0 + 0.9],
				["04_la_calle_principal.png", _at(a0, 32.0), 30.0, a0 + PI * 0.5 + 0.15],
				["05_el_porton_de_la_calle.png", _at(a0 + PI, R_WALL), 34.0, a0 + PI + 0.55],
				["06_la_empalizada_desde_afuera.png", _at(a0 + PI * 0.75, R_WALL + 18.0), 70.0, a0 + PI * 0.75 - PI * 0.5],
				["07_las_casas_de_piedra.png", _at(a0 + PI * 0.5, 21.0), 30.0, a0 + 1.4],
				["08_los_campos_y_las_granjas.png", (m.fields.fields[0].pos if not m.fields.fields.is_empty() else _at(a0 + PI * 1.5, 90.0)), 55.0, a0 + 0.4],
				["09_la_ronda.png", _at(a0 + PI * 0.25, 31.0), 34.0, a0 + PI * 0.25 + 0.3]]
			if placed.has("cementerio"): shots.append(["10_el_cementerio.png", m.sites.get_site(placed.cementerio[0]).pos, 32.0, a0 + 0.8])
			shot_i = 0
			_next()
		4:
			if shot_i >= shots.size():
				print("VITRINA LISTA")
				quit()
				return false
			var e: Array = shots[shot_i]
			m.camera_rig.yaw = float(e[3])
			m.camera_rig.focus(e[1], float(e[2]))
			t0 = Reloj.ms()
			fase = 5
		5:
			if _wait(1600): return false
			if measure:   # medir=1: los FPS de esta vista, 2 s de tiempo real, y lo que se dibuja (10-dic: los modelos de Gemini)
				if meas_t == 0:
					var q := ""   # calidad=baja|media|alta: la de los ajustes, sin guardarla (10-dic)
					for arg in OS.get_cmdline_user_args(): if arg.begins_with("calidad="): q = arg.trim_prefix("calidad=")
					if q != "" and m.graphics.quality != q:
						m.graphics.quality = q
						m.graphics.apply()
					Engine.max_fps = 0   # sin tope ni sincronización: si no, la pantalla topa a 60 solo cuando la ventana está al frente
					DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
					RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
					meas_t = Time.get_ticks_msec()
					meas_n = 0
					meas_gpu = 0.0
					meas_draw = DisplayServer.window_can_draw()
					return false
				meas_n += 1
				meas_gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
				meas_draw = meas_draw and DisplayServer.window_can_draw()
				if Time.get_ticks_msec() - meas_t < 2000: return false
				var fps := float(meas_n) * 1000.0 / float(Time.get_ticks_msec() - meas_t)
				# La GPU por cuadro no depende de que la ventana esté a la vista; los FPS sí (macOS no dibuja una ventana tapada)
				print("FPS %s %.1f calidad=%s gpu_ms=%.2f dibuja=%s tope=%d vsync=%d triangulos=%d dibujos=%d" % [String(shots[shot_i][0]).trim_suffix(".png"), fps, m.graphics.quality, meas_gpu / maxf(1.0, float(meas_n)), str(meas_draw), Engine.max_fps, DisplayServer.window_get_vsync_mode(),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
				meas_t = 0
			_shot(String(shots[shot_i][0]))
			shot_i += 1
			fase = 4
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
