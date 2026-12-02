extends SceneTree
## ═══════════════════════════════════════════════════════════════════════════
##  Partida emulada: un jugador automático juega Salmar de punta a punta
## ═══════════════════════════════════════════════════════════════════════════
##  Uso (con ventana, para las fotos; el audio apagado):
##    Godot --audio-driver Dummy --resolution 1600x900 --path . -s tools/sondas/partida_emulada.gd [-- dias velocidad]
##
##  Juega como una persona: elige la caja del naufragio, pone planos que los aldeanos
##  tienen que construir (con las mismas reglas de lugar que el jugador), parcelas de
##  casa, sigue un orden de obra razonable sin abrir más de dos obras a la vez, compra
##  ganado si junta oro, y responde las decisiones con la primera opción. La partida
##  corre acelerada (×8 por defecto).
##  Cada día anota en /tmp/salmar_sondas/partida/registro.md: población, vivienda,
##  muertes, comida, madera, piedra, oro, desocupados, obras abiertas (y si alguna no
##  avanza), FPS y los avisos del juego. Saca fotos de la aldea en los días hito.
##  Termina al llegar a los días pedidos, en un Game Over o a los 55 minutos reales.
## ═══════════════════════════════════════════════════════════════════════════

const DIR := "/tmp/salmar_sondas/partida/"
const PHOTO_DAYS := [1, 3, 7, 14, 21, 28, 35, 42, 49, 56, 70, 84]
const REAL_LIMIT_MS := 55 * 60 * 1000
var MAX_DAYS := 56
var SPEED := 8.0

## Orden de obra: [tipo, condición]. "house" va por parcela.
const ORDER := [
	"lumberjack", "forager", "hut", "hut", "well", "storehouse", "granary", "farm", "hut", "hut",
	"fisher_hut", "miner_hut", "house", "kitchen", "latrine", "house",
	"farm", "lumberjack", "dock", "house", "charcoal_kiln", "barracks", "house", "house",
]

var fase := 0
var t0 := 0
var _m: Node = null
var _gm: Node = null
var _bm: Node = null
var _bp: Node = null
var _pp: Node = null
var _world: Node = null
var _vm: Node = null
var _next_build := 0
var _failed := {}            ## tipo → veces que no encontró lugar
var _log := PackedStringArray()
var _notes := {}             ## aviso → veces
var _notes_today := PackedStringArray()
var _site_progress := {}     ## id de obra → [progreso, días sin avanzar]
var _start_ms := 0
var _last_day := -1
var _dialogs := 0
var _summary := {"muertes": 0, "pico_poblacion": 0, "obras_terminadas": 0, "dialogos": 0}

func _initialize() -> void:
	Legacy.file_path = "user://legado_sonda.json"
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1: MAX_DAYS = int(a[0])
	if a.size() >= 2: SPEED = float(a[1])
	DirAccess.make_dir_recursive_absolute(DIR)
	change_scene_to_file("res://scenes/Main.tscn")

func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(DIR + n)

func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1

func _w(line: String) -> void:
	_log.append(line)
	print("PARTIDA ", line)
	var f := FileAccess.open(DIR + "registro.md", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_log) + "\n")
		f.close()

func _process(_d: float) -> bool:
	_m = root.get_node_or_null("/root/Main")
	var ls = _m.get_node_or_null("LighthouseSystem") if _m else null
	if ls == null or not ls._initialized: return false
	match fase:
		0:
			if _wait(2500): return false
			_setup()
			_next()
		1:
			_tick()
	return false

func _setup() -> void:
	_gm = root.get_node("/root/GameManager3D")
	_bm = _m.get_node("BuildingManager")
	_bp = _m.get_node_or_null("BuildPlacement")
	_pp = _m.get_node_or_null("PlotPlacement")
	_world = _m.get_node("WorldGenerator")
	_vm = root.get_node("/root/Services").villager_manager
	_start_ms = Time.get_ticks_msec()
	_gm.game_notification.connect(func(msg, kind):
		var key := str(msg)
		_notes[key] = int(_notes.get(key, 0)) + 1
		# Lo de todos los minutos no va al día (sí al conteo del resumen)
		for ruido in ["depositó", "abasteció", "se mudó", "asignado como", "recursos completos"]:
			if ruido in key: return
		if int(_notes[key]) == 1 or kind == "danger":
			_notes_today.append("%s %s" % ["⚠" if kind in ["danger", "warning"] else "·", key]))
	_w("# Partida emulada de Salmar")
	_w("")
	_w("Velocidad ×%d, hasta %d días. Empieza: %s." % [int(SPEED), MAX_DAYS, Time.get_datetime_string_from_system()])
	_w("")
	var op = _m.get_node_or_null("OpeningScenario")
	_shot("dia_0_naufragio.png")
	if op: op._apply("herramientas")
	_w("- Naufragio: se rescata la caja de **herramientas**.")
	var hud = _m.get_node_or_null("HUD")
	if hud and hud.has_method("_on_speed_pressed"): hud._on_speed_pressed(SPEED)
	else:
		_gm.game_speed = SPEED; Engine.time_scale = SPEED
	var rig = _m.get_node("RTSCamera")
	rig.position = _bm.get_camp_pos() + Vector3(0, 1, 0)
	rig._zoom_target = 48.0

func _tick() -> void:
	_answer_dialogs()
	# Si algo dejó el juego en pausa sin un diálogo abierto, se anota y se sigue.
	if _gm.game_speed <= 0.0 and DecisionDialog._open.is_empty() and not _gm.is_game_over:
		_w("- ⚠ El juego quedó en pausa sin diálogo abierto (día %d): se reanuda." % int(_gm.day))
		var hud = _m.get_node_or_null("HUD")
		if hud and hud.has_method("_on_speed_pressed"): hud._on_speed_pressed(SPEED)
	if Engine.get_process_frames() % 30 == 0:
		_player_brain()
	var day := int(_gm.day)
	if day != _last_day:
		if _last_day >= 0: _daily_report(_last_day)
		_last_day = day
		if day in PHOTO_DAYS: _photo(day)
	if _gm.is_game_over:
		_w("")
		_w("## ☠ Game Over el día %d" % day)
		_finish()
	elif day > MAX_DAYS:
		_finish()
	elif Time.get_ticks_msec() - _start_ms > REAL_LIMIT_MS:
		_w("")
		_w("## ⏱ Se cortó por tiempo real (55 min) en el día %d" % day)
		_finish()

func _answer_dialogs() -> void:
	for d in DecisionDialog._open.duplicate():
		if not is_instance_valid(d): continue
		var opts: Array = d._options
		var label: String = str(opts[0].get("label", "?")) if not opts.is_empty() else "?"
		_notes_today.append("🗨 Decisión: «%s» → %s" % [label, label])
		_dialogs += 1
		d._choose(0)

# ── El jugador ──────────────────────────────────────────────────────────────

func _res(k: String) -> int:
	return int(_gm.resources.get(k, 0))

func _cost_ok(t: String) -> bool:
	var cost: Dictionary = BuildingData3D.CATALOG.get(t, {}).get("cost", {})
	for r in cost:
		if _res(r) < int(cost[r]): return false
	return true

## Obras abiertas que cuentan para no abrir más de dos (el faro que pone la historia
## el día 1 es de largo plazo: una persona sigue construyendo mientras tanto).
func _open_sites() -> int:
	var n := 0
	for s in _bm.construction_sites:
		if s.type != "lighthouse": n += 1
	return n

func _player_brain() -> void:
	if _open_sites() >= 2: return
	var pop := _alive()
	var cap: int = _bm.get_housing_cap()
	# Vivienda primero si se llenó (como haría una persona)
	if pop >= cap - 1 and _open_sites() < 2:
		var want := "house" if _res("stone") >= 5 and _res("wood") >= 14 else "hut"
		if _cost_ok(want if want == "hut" else "house") or want == "house":
			if _try_build(want): return
	# Reservas para el invierno (lo que avisa WinterForecast): en verano y otoño, si la
	# comida guardada no alcanza para una semana, otro oficio de comida (cada dos días).
	var season := int(_gm.season)
	var need := int(float(pop) * 1.3 * 7.0)
	if season in [1, 2] and _food_total() < need and int(_gm.day) >= _next_food_day:
		for t in ["fisher_hut", "hunter_hut", "forager", "farm"]:
			if _count(t) >= int(BuildingData3D.CATALOG[t].get("max_count", 4)): continue
			if not _cost_ok(t): continue
			if _try_build(t):
				_next_food_day = int(_gm.day) + 2
				_notes_today.append("🍖 Reserva de invierno: la comida no alcanza (%d de %d), se suma un %s" % [_food_total(), need, BuildingData3D.CATALOG[t].name])
				return
	if _next_build >= ORDER.size():
		# Después del orden: casas mientras crezca, y otra granja cada tanto
		if pop >= cap - 2: _try_build("house")
		return
	var t: String = ORDER[_next_build]
	if t != "house" and not _cost_ok(t): return
	if _try_build(t):
		_next_build += 1
	else:
		_failed[t] = int(_failed.get(t, 0)) + 1
		if int(_failed[t]) > 6:
			_w("- ⚠ No encontró lugar para **%s** (día %d): lo saltea." % [t, int(_gm.day)])
			_next_build += 1

var _next_food_day := 0
var _to_cancel: Array = []

func _count(t: String) -> int:
	var n := 0
	for b in _bm.placed_buildings:
		if b and b.type == t: n += 1
	for s in _bm.construction_sites:
		if s.type == t: n += 1
	return n

func _alive() -> int:
	var n := 0
	for v in _vm.villagers:
		if is_instance_valid(v) and v.is_alive: n += 1
	return n

func _try_build(t: String) -> bool:
	var camp: Vector3 = _bm.get_camp_pos()
	var coastal: bool = BuildingData3D.CATALOG.get(t, {}).get("is_coastal", false) or t == "dock" or t == "lighthouse"
	var rings: Array = [10.0, 14.0, 18.0, 22.0, 27.0, 32.0, 38.0, 45.0, 55.0]
	if coastal: rings = [30.0, 45.0, 60.0, 75.0, 90.0, 110.0, 130.0, 150.0]
	for r in rings:
		var steps := int(max(10.0, r * 0.9))
		var off := randf() * TAU
		for i in steps:
			var ang := off + TAU * i / steps
			var p := Vector3(camp.x + cos(ang) * r, 0.0, camp.z + sin(ang) * r)
			p.y = _world.get_height(p.x, p.z)
			if t == "house":
				if _try_plot(p): return true
				continue
			if _bp == null: return false
			_bp.current_type = t
			var ok: bool = _bp._validate_position(p)
			_bp.current_type = ""
			if not ok: continue
			if not _has_resource_near(t, p): continue
			var site = _bm.place_blueprint(t, p)
			if site:
				_notes_today.append("🏗 Plano: %s a %d m del campamento" % [BuildingData3D.CATALOG[t].name, int(r)])
				return true
	return false

## Como una persona: el leñador junto a los árboles, el recolector junto a los arbustos.
func _has_resource_near(t: String, p: Vector3) -> bool:
	var svc = root.get_node("/root/Services")
	match t:
		"lumberjack":
			var tm = svc.tree_manager
			return tm == null or tm.get_nearest_tree(p, 16.0) >= 0
		"forager":
			var bpm = _m.get_node_or_null("BerryPatchManager")
			if bpm == null: bpm = get_first_node_in_group("berry_patch_manager")
			return bpm == null or bpm.get_nearest_patch_pos(p, 20.0) != Vector3.ZERO
	return true

func _try_plot(p: Vector3) -> bool:
	var corners: Array[Vector3] = []
	for o in [Vector3(-3, 0, -4), Vector3(3, 0, -4), Vector3(3, 0, 4), Vector3(-3, 0, 4)]:
		var c: Vector3 = p + o
		c.y = _world.get_height(c.x, c.z) + 0.05
		corners.append(c)
	var house_pos: Vector3 = (corners[0] + corners[1]) / 2.0 + (corners[3] - corners[0]).normalized() * 1.5
	house_pos.y = _world.get_height(house_pos.x, house_pos.z)
	if PlacementRules.validate_plot(self, _world, _bm, corners, house_pos) != "": return false
	if _pp == null: return false
	var cost: Dictionary = _pp._calc_cost(corners)
	if _res("wood") < int(cost.wood) or _res("stone") < int(cost.stone): return false
	var plot := {"corners": corners, "house_pos": house_pos, "front_dir": (corners[1] - corners[0]).normalized(),
		"depth": corners[0].distance_to(corners[3]), "front_width": corners[0].distance_to(corners[1]),
		"cost": cost, "perimeter": _pp._perimeter(corners), "area": _pp._area(corners)}
	var site = _bm.place_house_plot(plot)
	if site:
		_notes_today.append("🏗 Parcela de casa (🪵%d 🪨%d)" % [int(cost.wood), int(cost.stone)])
		return true
	return false

# ── El registro ─────────────────────────────────────────────────────────────

func _food_total() -> int:
	var n := 0
	for b in _bm.placed_buildings:
		if b == null or not b.active: continue
		for f in ResourceManager.FOOD_TYPES:
			n += int(b.stored.get(f, 0))
	return n

func _daily_report(day: int) -> void:
	var pop := _alive()
	_summary.pico_poblacion = maxi(int(_summary.pico_poblacion), pop)
	var idle := 0
	var hungry := 0
	var sick := 0
	var happy := 0.0
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.job == "idle": idle += 1
		if v.needs:
			if v.needs.hunger < 25.0: hungry += 1
			if v.needs.is_sick: sick += 1
			if "happiness" in v.needs: happy += float(v.needs.happiness)
	var stuck := PackedStringArray()
	for s in _bm.construction_sites:
		var id: int = s.get_instance_id()
		var prog := 0.0
		if "build_progress" in s: prog = float(s.build_progress)
		var deliv := 0
		for r in s.resources_delivered: deliv += int(s.resources_delivered[r])
		var key := prog + deliv * 0.001
		var prev: Array = _site_progress.get(id, [-1.0, 0])
		var still: int = int(prev[1]) + 1 if absf(key - float(prev[0])) < 0.0001 else 0
		_site_progress[id] = [key, still]
		if still >= 2: stuck.append("%s (%d días sin avanzar, estado %s)" % [s.type, still, str(s.construction_state)])
		# Como una persona: una obra que en 4 días no recibió nada se cancela (no el faro de la historia).
		if still >= 4 and deliv == 0 and s.type != "lighthouse":
			_to_cancel.append(s)
	for s in _to_cancel:
		if _bm.has_method("cancel_construction"): _bm.cancel_construction(s)
		_notes_today.append("✂ Se canceló la obra de %s: en 4 días no recibió materiales" % s.type)
	_to_cancel.clear()
	var built := {}
	for b in _bm.placed_buildings:
		if b and b.active and b.type != "road": built[b.type] = int(built.get(b.type, 0)) + 1
	var season_names := ["primavera", "verano", "otoño", "invierno"]
	_w("")
	_w("## Día %d (%s)" % [day, season_names[int(_gm.season) % 4]])
	_w("- Gente %d / vivienda %d · muertes %d · desocupados %d · con hambre %d · enfermos %d · ánimo medio %d" % [
		pop, _bm.get_housing_cap(), int(_gm.villagers_died), idle, hungry, sick, int(happy / maxf(pop, 1))])
	_w("- Comida guardada %d · madera %d · piedra %d · oro %d · herramientas %d · FPS %d" % [
		_food_total(), _res("wood"), _res("stone"), _res("gold"), _res("tools"), int(Engine.get_frames_per_second())])
	_w("- Rendimiento: nodos %d · llamadas de dibujo %d · objetos en cuadro %d · lobos %d · pilas %d" % [
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), get_nodes_in_group("wolves").size(), get_nodes_in_group("resource_piles").size()])
	_w("- Obras abiertas %d · edificios: %s" % [_bm.construction_sites.size(), _fmt(built)])
	if not stuck.is_empty(): _w("- ⚠ Obras trabadas: " + ", ".join(stuck))
	if FarmAnimals.current:
		_w("- Animales: " + _fmt(Livestock.shown(FarmAnimals.current.owned, FarmAnimals.current.capacity())))
	for n in _notes_today.slice(0, 14): _w("  - " + n)
	if _notes_today.size() > 14: _w("  - … y %d avisos más" % (_notes_today.size() - 14))
	_notes_today.clear()

func _fmt(d: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in d:
		if int(d[k]) > 0: parts.append("%s %d" % [k, int(d[k])])
	return ", ".join(parts)

func _photo(day: int) -> void:
	var rig = _m.get_node("RTSCamera")
	rig.position = _bm.get_camp_pos() + Vector3(0, 1, 6)
	rig._zoom_target = 55.0
	await create_timer(0.6, true, false, true).timeout
	_shot("dia_%02d.png" % day)

func _finish() -> void:
	if fase >= 99: return
	fase = 99
	_daily_report(int(_gm.day))
	_photo(int(_gm.day))
	_w("")
	_w("## Resumen")
	_w("- Días jugados: %d · minutos reales: %d" % [int(_gm.day), (Time.get_ticks_msec() - _start_ms) / 60000])
	_w("- Pico de población %d · muertes %d · decisiones respondidas %d" % [int(_summary.pico_poblacion), int(_gm.villagers_died), _dialogs])
	_w("- Construcciones sin lugar: %s" % str(_failed))
	var top := _notes.keys()
	top.sort_custom(func(a, b): return int(_notes[a]) > int(_notes[b]))
	_w("- Avisos más repetidos:")
	for k in top.slice(0, 15): _w("  - %d× %s" % [int(_notes[k]), k])
	await create_timer(1.0, true, false, true).timeout
	quit()
