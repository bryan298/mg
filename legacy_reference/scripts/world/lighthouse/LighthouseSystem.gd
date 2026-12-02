class_name LighthouseSystem
extends Node3D
## ═══════════════════════════════════════════════════════════════════════════
##  Los faros y la Bruma (Salmar, pilar 2)
## ═══════════════════════════════════════════════════════════════════════════
##  - Siete faros en el archipiélago. El de la isla de inicio aparece como ruina
##    en un alto; el primer atardecer Nerea la señala y aparece la obra para
##    restaurarlo (usa el flujo normal de construcción: "lighthouse").
##  - Restaurado, se enciende con sal-de-luz (radio completo, no se consume) o con
##    carbón (mitad de radio y de protección, gasta 10 cada 24 h de juego).
##  - Encendido: frena la Crecida (TideSystem lee get_protection()), despeja la
##    Bruma en su radio y revela la isla vecina más cercana.
##  - La Bruma es niebla volumétrica (assets/shaders/bruma.gdshader). De noche,
##    quien está fuera de la luz de un faro y fuera de su casa puede enfermar de
##    fiebre de la Bruma.
## ═══════════════════════════════════════════════════════════════════════════

signal faro_restored(index: int)
signal faro_lit(index: int, fuel: String)
signal faro_out(index: int)

const TOTAL_FAROS: int = 7
const LIGHT_RADIUS_SAL: float = 110.0
const LIGHT_RADIUS_CARBON: float = 60.0
const CHARCOAL_PER_DAY: int = 10
const WHALE_OIL_PER_DAY: int = 4          ## el aceite de ballena rinde más que el carbón
const FEVER_CHANCE_PER_HOUR: float = 0.012
const ANNOUNCE_HOUR: float = 18.0          ## la tarde del día 1: Nerea señala la torre

const FARO_NAMES: Array[String] = [
	"Faro de la Llegada", "Faro del Manglar", "Faro de las Salinas",
	"Faro de Ceniza", "Faro del Norte", "Faro de la Tundra", "Faro Madre",
]

## Cada faro: {name, pos: Vector3, state: "ruina"|"en_obra"|"reparado"|"encendido",
##             fuel: ""|"sal"|"carbon", charcoal_hours: int, home: bool}
var faros: Array[Dictionary] = []
## El cristal que Ilda rescató del naufragio. La sal-de-luz minada llega en la Fase 2.
var sal_de_luz_reserve: int = 1
var _announced: bool = false
var _first_light_done: bool = false

var _gm: Node = null
var _world: Node = null
var _ruin_nodes: Dictionary = {}           ## índice → Node3D de la ruina
var _remote_nodes: Dictionary = {}         ## índice → Node3D del faro restaurado en otra isla
## Cuántas horas arde un faro lejano con el carbón que lleva la expedición.
const REMOTE_CHARCOAL_HOURS: int = 240
var _fog: FogVolume = null
var _fog_mat: ShaderMaterial = null
var _initialized: bool = false

func _ready() -> void:
	add_to_group("lighthouse_system")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("hour_changed"):
		_gm.hour_changed.connect(_on_hour_changed)

## Gira el haz de los faros encendidos: una vuelta cada 12 s.
func _process(delta: float) -> void:
	if not _initialized: return
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	for i in faros.size():
		if faros[i].state != "encendido": continue
		var node := _faro_node(i)
		if node == null: continue
		var pivot: Node3D = node.get_node_or_null("Lantern/BeamPivot")
		if pivot:
			pivot.rotation.y += real_delta * TAU / 12.0

## Main lo llama al terminar de armar la aldea (o de cargar la partida).
func initialize(_loading_save: bool) -> void:
	if _initialized: return
	_initialized = true
	var svc = get_node_or_null("/root/Services")
	_world = svc.world_generator if svc and svc.world_generator else get_tree().get_first_node_in_group("world")
	var bm = _get_bm()
	if bm and bm.has_signal("building_placed") and not bm.building_placed.is_connected(_on_building_placed):
		bm.building_placed.connect(_on_building_placed)
	var boats = svc.boat_manager if svc else null
	if boats:
		if boats.has_signal("island_explored") and not boats.island_explored.is_connected(_on_island_explored):
			boats.island_explored.connect(_on_island_explored)
		if boats.has_signal("faro_expedition_arrived") and not boats.faro_expedition_arrived.is_connected(_on_faro_expedition):
			boats.faro_expedition_arrived.connect(_on_faro_expedition)
		if boats.has_signal("lost_faro_expedition_arrived") and not boats.lost_faro_expedition_arrived.is_connected(_restore_remote_index):
			boats.lost_faro_expedition_arrived.connect(_restore_remote_index)
	if faros.is_empty():
		_create_faros()
	_rebuild_visuals()
	_create_bruma()
	_update_fog_uniforms()

# ── Consultas ──────────────────────────────────────────────────────────────

func lit_count() -> int:
	var n := 0
	for f in faros:
		if f.state == "encendido": n += 1
	return n

## 0..1: cuánto frenan los faros la Crecida. Sal = 1 faro entero, carbón = medio.
func get_protection() -> float:
	var p := 0.0
	for f in faros:
		if f.state == "encendido":
			p += 1.0 if f.fuel == "sal" else Saberes.charcoal_faro_protection()
	return clampf(p / float(TOTAL_FAROS) * Saberes.faro_protection_mult(), 0.0, 1.0)

func light_radius(f: Dictionary) -> float:
	if f.state != "encendido": return 0.0
	# Saber «Haz largo»: un 25 % más de alcance
	return (LIGHT_RADIUS_SAL if f.fuel == "sal" else LIGHT_RADIUS_CARBON) * Saberes.light_mult()

## Combustible por día con el Saber «Lámpara frugal» (la mitad).
static func fuel_need(base: int) -> int:
	return maxi(int(ceil(float(base) * Saberes.fuel_mult() * NereaStory.fuel_mult())), 1)

func is_in_light(pos: Vector3) -> bool:
	for f in faros:
		var r := light_radius(f)
		if r > 0.0 and Vector2(pos.x, pos.z).distance_to(Vector2(f.pos.x, f.pos.z)) <= r:
			return true
	return false

func home_faro_index() -> int:
	for i in faros.size():
		if faros[i].get("home", false): return i
	return -1

# ── Creación ───────────────────────────────────────────────────────────────

func _create_faros() -> void:
	faros.clear()
	var site := _find_home_site()
	faros.append({"name": FARO_NAMES[0], "pos": site, "state": "ruina", "fuel": "", "charcoal_hours": 0, "home": true, "island_id": 0})
	# Los faros 2 a 5 están en las islas de las facciones (ids 1–4): se ubican
	# explorando y se restauran con una expedición. Los dos últimos están perdidos
	# en la Bruma (acto III).
	for i in range(1, TOTAL_FAROS):
		faros.append({"name": FARO_NAMES[i], "pos": Vector3.ZERO, "state": "ruina", "fuel": "", "charcoal_hours": 0, "home": false, "island_id": i if i <= 4 else -1})

func _camp_center() -> Vector3:
	var bm = _get_bm()
	if bm and bm.has_method("get_camp_pos"):
		var c: Vector3 = bm.get_camp_pos()
		if c != Vector3.ZERO: return c
	if _world and _world.has_method("get_center"):
		return _world.get_center()
	return Vector3.ZERO

## El alto más alto, construible y sin pendiente fuerte a 40–100 m del campamento.
func _find_home_site() -> Vector3:
	return _find_high_site(_camp_center(), [40.0, 55.0, 70.0, 85.0, 100.0])

func _find_high_site(c: Vector3, radii: Array) -> Vector3:
	if _world == null or not _world.has_method("get_height"):
		return c + Vector3(45, 0, 0)
	var best := c + Vector3(45, 0, 0)
	var best_h := -INF
	for r in radii:
		for i in range(24):
			var ang := TAU * i / 24.0
			var x: float = c.x + cos(ang) * r
			var z: float = c.z + sin(ang) * r
			if _world.has_method("is_water_at") and _world.is_water_at(x, z): continue
			var h: float = _world.get_height(x, z)
			var flat := true
			for o in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
				if absf(_world.get_height(x + o.x, z + o.y) - h) > 1.6:
					flat = false
					break
			if not flat: continue
			if h > best_h:
				best_h = h
				best = Vector3(x, h, z)
	best.y = _world.get_height(best.x, best.z)
	return best

func _rebuild_visuals() -> void:
	for k in _ruin_nodes:
		if is_instance_valid(_ruin_nodes[k]): _ruin_nodes[k].queue_free()
	_ruin_nodes.clear()
	for i in faros.size():
		var f: Dictionary = faros[i]
		if f.pos == Vector3.ZERO: continue
		if f.state in ["ruina", "en_obra"]:
			var root := Node3D.new()
			root.name = "FaroRuina_%d" % i
			root.position = f.pos
			add_child(root)
			LighthouseVisual.build(root, true)
			_ruin_nodes[i] = root
		else:
			if not f.get("home", false):
				_ensure_remote_node(i)
			var node := _faro_node(i)
			if node:
				LighthouseVisual.set_lit(node, f.state == "encendido", light_radius(f) * 1.4)
	if faros.size() > 0 and faros[0].state == "en_obra" and _site_at(faros[0].pos) == null and _building_at(faros[0].pos) == null:
		_place_restoration_site(0)

## Nodo visual de un faro restaurado: el edificio en la isla propia o el remoto.
func _faro_node(i: int) -> Node3D:
	if faros[i].get("home", false):
		var b = _building_at(faros[i].pos)
		return b.node if b and b.node and is_instance_valid(b.node) else null
	var n = _remote_nodes.get(i)
	return n if n and is_instance_valid(n) else null

func faro_index_for_island(island_id: int) -> int:
	for i in faros.size():
		if int(faros[i].get("island_id", -99)) == island_id and not faros[i].get("home", false):
			return i
	return -1

## Faros perdidos ya ubicados por una botella y todavía apagados (para el Consejo).
func lost_faros_ready() -> Array[int]:
	var r: Array[int] = []
	for i in faros.size():
		if int(faros[i].get("island_id", 0)) == -2 and faros[i].pos != Vector3.ZERO and faros[i].state != "encendido":
			r.append(i)
	return r

## El Consejo lanza la expedición al faro perdido con el primer mercante libre.
func send_lost_faro_expedition(i: int) -> bool:
	var svc = get_node_or_null("/root/Services")
	var boats = svc.boat_manager if svc else null
	if boats == null: return false
	var boat = boats.first_free_merchant()
	if boat == null:
		_notify("⛵ Hace falta un barco mercante libre (se encarga en el muelle).", "warning")
		return false
	return boats.order_lost_faro_expedition(boat, i, faros[i].pos)

## Para la interfaz del muelle: "sin_ubicar" | "ruina" | "encendido" | "" (la isla no tiene faro).
func faro_status_for_island(island_id: int) -> String:
	var i := faro_index_for_island(island_id)
	if i < 0: return ""
	if faros[i].pos == Vector3.ZERO: return "sin_ubicar"
	return str(faros[i].state)

func _island_center(island_id: int) -> Vector3:
	var svc = get_node_or_null("/root/Services")
	var boats = svc.boat_manager if svc else null
	if boats and boats.has_method("get_island"):
		var isl = boats.get_island(island_id)
		if isl: return isl.world_center
	return Vector3.ZERO

func _locate(i: int) -> void:
	if faros[i].pos != Vector3.ZERO: return
	var c := _island_center(int(faros[i].get("island_id", -1)))
	if c == Vector3.ZERO: return
	faros[i].pos = _find_high_site(c, [15.0, 30.0, 45.0, 60.0])

## Un mensaje en una botella revela uno de los faros perdidos (6 y 7) en un cayo.
## Devuelve true si reveló alguno.
func reveal_lost_faro(cay_center: Vector3) -> bool:
	for i in faros.size():
		if int(faros[i].get("island_id", 0)) == -1 and faros[i].pos == Vector3.ZERO:
			faros[i].pos = _find_high_site(cay_center, [5.0, 15.0, 25.0, 35.0])
			if faros[i].pos == Vector3.ZERO: return false
			faros[i].island_id = -2   # perdido pero ubicado: se restaura como uno lejano
			_rebuild_visuals()
			_notify("🍾 Un mensaje en una botella, con la letra de un Farero: «El %s duerme en el cayo donde arden las hogueras de los Saqueadores»." % faros[i].name, "warning")
			return true
	return false

func _on_island_explored(island_id: int) -> void:
	var we = get_tree().get_first_node_in_group("world_events")
	if we and we.has_method("mark_explored"):
		we.mark_explored()
	var i := faro_index_for_island(island_id)
	if i < 0 or faros[i].pos != Vector3.ZERO: return
	_locate(i)
	if faros[i].pos == Vector3.ZERO: return
	_rebuild_visuals()
	_notify("🔭 La expedición encontró el %s en ruinas. Una expedición de restauración puede encenderlo." % faros[i].name, "success")

func _on_faro_expedition(island_id: int, fuel: String) -> void:
	var i := faro_index_for_island(island_id)
	if i < 0: return
	_locate(i)
	_restore_remote_index(i, fuel)

## Restaura y enciende un faro lejano o perdido ya ubicado.
func _restore_remote_index(i: int, fuel: String) -> void:
	if i < 0 or i >= faros.size() or faros[i].pos == Vector3.ZERO: return
	if faros[i].state == "encendido": return
	if _ruin_nodes.has(i) and is_instance_valid(_ruin_nodes[i]):
		_ruin_nodes[i].queue_free()
	_ruin_nodes.erase(i)
	faros[i].state = "reparado"
	faros[i].remote = true
	_ensure_remote_node(i)
	faro_restored.emit(i)
	_set_lit(i, fuel)
	if fuel == "carbon":
		faros[i].charcoal_hours = REMOTE_CHARCOAL_HOURS

func _ensure_remote_node(i: int) -> void:
	if _remote_nodes.has(i) and is_instance_valid(_remote_nodes[i]): return
	var root := Node3D.new()
	root.name = "FaroLejano_%d" % i
	root.position = faros[i].pos
	add_child(root)
	LighthouseVisual.build(root, false)
	_remote_nodes[i] = root

# ── Restauración ───────────────────────────────────────────────────────────

func _on_hour_changed(hour: float) -> void:
	if not _initialized: return
	if not _announced and _gm and _gm.day >= 1 and hour >= ANNOUNCE_HOUR:
		_announced = true
		var idx := home_faro_index()
		if idx >= 0 and faros[idx].state == "ruina":
			_notify("👧 Nerea señala la colina: hay una torre de piedra apagada. ¡Un faro de los Fareros!", "info")
			_place_restoration_site(idx)
	_tick_fuel()
	_retry_lighting()
	_bruma_fever(hour)
	_update_fog_uniforms()

func _place_restoration_site(idx: int) -> void:
	var bm = _get_bm()
	if bm == null or not bm.has_method("place_blueprint"): return
	var site = bm.place_blueprint("lighthouse", faros[idx].pos, 0.0)
	if site:
		faros[idx].state = "en_obra"
		# Un solo acarreador al principio: con tres (lo de cualquier obra) se llevaba a
		# todos los desocupados días enteros y el almacén o las chozas no se terminaban
		# (partidas emuladas del 2-dic). Desde la obra se pueden sumar más.
		site.max_builders = 1
		_notify("🗼 Restaurar el %s: necesita madera y piedra. Lo empieza un acarreador; desde la obra se pueden sumar más." % faros[idx].name, "info")

func _on_building_placed(building) -> void:
	if building == null or building.type != "lighthouse": return
	for i in faros.size():
		if faros[i].pos != Vector3.ZERO and Vector2(faros[i].pos.x, faros[i].pos.z).distance_to(Vector2(building.position.x, building.position.z)) < 6.0:
			faros[i].state = "reparado"
			if _ruin_nodes.has(i) and is_instance_valid(_ruin_nodes[i]):
				_ruin_nodes[i].queue_free()
			_ruin_nodes.erase(i)
			faro_restored.emit(i)
			_notify("🗼 El %s está restaurado." % faros[i].name, "success")
			_try_light(i)
			return

func _retry_lighting() -> void:
	for i in faros.size():
		if faros[i].state == "reparado" and not faros[i].get("remote", false):
			_try_light(i)

func _try_light(i: int) -> void:
	var f: Dictionary = faros[i]
	if f.state != "reparado": return
	var council = get_tree().get_first_node_in_group("salt_council")
	var may_use_stock: bool = council == null or council.allows_faros()
	if sal_de_luz_reserve > 0 or (may_use_stock and _take_global("sal_de_luz", 1) > 0):
		if sal_de_luz_reserve > 0: sal_de_luz_reserve -= 1
		_set_lit(i, "sal")
		SaltCouncil.record_use("faros")
		return
	if _take_global("charcoal", fuel_need(CHARCOAL_PER_DAY)) >= fuel_need(CHARCOAL_PER_DAY) or _take_global("whale_oil", fuel_need(WHALE_OIL_PER_DAY)) >= fuel_need(WHALE_OIL_PER_DAY):
		f.charcoal_hours = 24
		_set_lit(i, "carbon")
		return
	if not f.get("_warned", false):
		f["_warned"] = true
		_notify("🗼 El %s está listo pero apagado: hace falta sal-de-luz o %d de carbón." % [f.name, fuel_need(CHARCOAL_PER_DAY)], "warning")

func _set_lit(i: int, fuel: String) -> void:
	var f: Dictionary = faros[i]
	if not f.get("ever_lit", false):
		f["ever_lit"] = true
		IslandRegions.reward("faro", "se encendió el %s por primera vez" % String(f.name))
	f.state = "encendido"
	f.fuel = fuel
	f.erase("_warned")
	var node := _faro_node(i)
	if node:
		LighthouseVisual.set_lit(node, true, light_radius(f) * 1.4)
	faro_lit.emit(i, fuel)
	_update_fog_uniforms()
	if fuel == "sal":
		_notify("✨ Ilda enciende el %s con sal-de-luz. La Bruma retrocede." % f.name, "success")
	else:
		_notify("🔥 El %s arde con carbón: luz a medias, hay que alimentarlo." % f.name, "info")
	if not _first_light_done:
		_first_light_done = true
		_reveal_neighbor_island(f.pos)

func _tick_fuel() -> void:
	for i in faros.size():
		var f: Dictionary = faros[i]
		if f.state != "encendido" or f.fuel != "carbon": continue
		f.charcoal_hours = int(f.charcoal_hours) - 1
		if f.charcoal_hours > 0: continue
		if not f.get("remote", false) and (_take_global("charcoal", fuel_need(CHARCOAL_PER_DAY)) >= fuel_need(CHARCOAL_PER_DAY) or _take_global("whale_oil", fuel_need(WHALE_OIL_PER_DAY)) >= fuel_need(WHALE_OIL_PER_DAY)):
			f.charcoal_hours = 24
		else:
			f.state = "reparado"
			f.fuel = ""
			var node := _faro_node(i)
			if node:
				LighthouseVisual.set_lit(node, false, 0.0)
			faro_out.emit(i)
			_update_fog_uniforms()
			_notify("🌫️ El %s se apagó: se terminó el carbón." % f.name, "danger")

## Los Saqueadores apagan un faro encendido (RaidPlanner los manda por la luz).
## Queda reparado pero apagado: se vuelve a encender solo con sal-de-luz o carbón,
## así que el ataque cuesta combustible y una noche de Bruma.
func sabotage_at(pos: Vector3) -> bool:
	for i in faros.size():
		var f: Dictionary = faros[i]
		if f.state != "encendido": continue
		if Vector2(f.pos.x, f.pos.z).distance_to(Vector2(pos.x, pos.z)) > 10.0: continue
		f.state = "reparado"
		f.fuel = ""
		f.charcoal_hours = 0
		var node := _faro_node(i)
		if node:
			LighthouseVisual.set_lit(node, false, 0.0)
		faro_out.emit(i)
		_update_fog_uniforms()
		_notify("🌫️ Los Saqueadores apagaron el %s. La Bruma vuelve a avanzar." % f.name, "danger")
		Chronicle.write("ataque", "Los Saqueadores apagaron el %s." % f.name)
		return true
	return false

## ¿Hay un faro encendido en este lugar? (para elegir el objetivo de una incursión)
func is_lit_at(pos: Vector3) -> bool:
	for f in faros:
		if f.state == "encendido" and Vector2(f.pos.x, f.pos.z).distance_to(Vector2(pos.x, pos.z)) < 10.0:
			return true
	return false

func _reveal_neighbor_island(from: Vector3) -> void:
	var svc = get_node_or_null("/root/Services")
	var boats = svc.boat_manager if svc else null
	if boats == null or not "_island_states" in boats: return
	var best = null
	var best_d := INF
	for k in boats._island_states:
		var isl = boats._island_states[k]
		if isl == null: continue
		var p: Vector3 = isl.world_center if "world_center" in isl else Vector3.ZERO
		var d := from.distance_to(p) if p != Vector3.ZERO else 1e9
		if d < best_d:
			best_d = d
			best = isl
	if best and not best.is_discovered and best.has_method("discover"):
		best.discover()
		_notify("🌅 La luz del faro revela una isla vecina... y velas negras en el horizonte.", "warning")

# ── La Bruma ───────────────────────────────────────────────────────────────

func _create_bruma() -> void:
	if _fog != null: return
	var shader: Shader = load("res://assets/shaders/bruma.gdshader") if ResourceLoader.exists("res://assets/shaders/bruma.gdshader") else null
	if shader == null: return
	var ws: float = (_world.world_size * 2.0) if _world and "world_size" in _world else 1400.0
	var sea: float = _world.sea_level if _world and "sea_level" in _world else 0.0
	_fog = FogVolume.new()
	_fog.name = "Bruma"
	_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_fog.size = Vector3(ws + 600.0, 45.0, ws + 600.0)
	_fog.position = Vector3(ws * 0.5, sea + 18.0, ws * 0.5)
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = shader
	_fog_mat.set_shader_parameter("sea_level", sea)
	_fog.material = _fog_mat
	add_child(_fog)

func _update_fog_uniforms() -> void:
	if _fog_mat == null: return
	var arr: Array = []
	for f in faros:
		var r := light_radius(f)
		if r > 0.0 and arr.size() < 8:
			arr.append(Vector4(f.pos.x, f.pos.y, f.pos.z, r))
	while arr.size() < 8:
		arr.append(Vector4.ZERO)
	_fog_mat.set_shader_parameter("faros", arr)
	_fog_mat.set_shader_parameter("faro_count", mini(lit_count(), 8))
	var night: float = 1.0
	if _gm and _gm.has_method("is_daytime") and _gm.is_daytime():
		night = 0.4
	_fog_mat.set_shader_parameter("night_factor", night)
	_fog_mat.set_shader_parameter("night_glow", 1.0 if night > 0.5 else 0.0)
	# El haz se ve de noche; de día apenas un velo.
	for i in faros.size():
		if faros[i].state == "encendido":
			var node := _faro_node(i)
			if node: LighthouseVisual.set_beam_strength(node, 1.0 if night > 0.5 else 0.12)

func _bruma_fever(hour: float) -> void:
	var night := hour >= 20.0 or hour < 7.0
	if not night: return
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	if vm == null or not "villagers" in vm: return
	var sick_now: Array[String] = []
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.needs.is_sick: continue
		var sheltered: bool = v.home_ref != null and v.state == v.State.SLEEPING
		if sheltered or is_in_light(v.global_position): continue
		# Con toque de queda la gente está adentro temprano: la fiebre baja a un cuarto.
		if randf() < FEVER_CHANCE_PER_HOUR * EdictSystem.fever_mult_now() * Saberes.fever_mult() * Presagios.fever_mult():
			v.needs.is_sick = true
			v.needs.sickness_type = "fiebre_bruma"
			v.needs.sickness_timer = randf_range(1.5, 3.0)
			v.needs.is_contagious = false
			sick_now.append(v.villager_name)
	if not sick_now.is_empty():
		_notify("🌫️ Fiebre de la Bruma: %s. Más luz y techo de noche la evitan." % ", ".join(sick_now), "warning")

# ── Utilidades ─────────────────────────────────────────────────────────────

func _get_bm() -> Node:
	var svc = get_node_or_null("/root/Services")
	return svc.building_manager if svc and svc.building_manager else get_node_or_null("/root/Main/BuildingManager")

func _building_at(pos: Vector3):
	var bm = _get_bm()
	if bm == null or not bm.has_method("get_buildings_of_type"): return null
	for b in bm.get_buildings_of_type("lighthouse"):
		if b.active and Vector2(b.position.x, b.position.z).distance_to(Vector2(pos.x, pos.z)) < 6.0:
			return b
	return null

func _site_at(pos: Vector3):
	var bm = _get_bm()
	if bm == null or not "construction_sites" in bm: return null
	for s in bm.construction_sites:
		if s.type == "lighthouse" and Vector2(s.position.x, s.position.z).distance_to(Vector2(pos.x, pos.z)) < 6.0:
			return s
	return null

## Saca de los edificios hasta `amount` de un recurso. Devuelve cuánto sacó.
func _take_global(res: String, amount: int) -> int:
	# spend_resource ya verifica que alcance y no gasta nada si falta.
	if _gm and _gm.has_method("spend_resource") and _gm.spend_resource(res, amount):
		return amount
	return 0

func _notify(msg: String, kind: String) -> void:
	# EventLog.log_event ya emite game_notification: llamar a los dos lo duplicaba.
	var el = get_node_or_null("/root/EventLog")
	if el and el.has_method("log_event"):
		el.log_event(msg, kind)
	elif _gm:
		_gm.game_notification.emit(msg, kind)

# ── Guardado ───────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var arr: Array = []
	for f in faros:
		arr.append({
			"name": f.name, "state": f.state, "fuel": f.fuel,
			"charcoal_hours": f.charcoal_hours, "home": f.get("home", false),
			"island_id": int(f.get("island_id", -1)), "remote": bool(f.get("remote", false)),
			"pos": {"x": f.pos.x, "y": f.pos.y, "z": f.pos.z},
		})
	return {"faros": arr, "reserve": sal_de_luz_reserve, "announced": _announced, "first_light": _first_light_done}

func deserialize(data: Dictionary) -> void:
	faros.clear()
	for e in data.get("faros", []):
		var p: Dictionary = e.get("pos", {})
		faros.append({
			"name": str(e.get("name", "Faro")), "state": str(e.get("state", "ruina")),
			"fuel": str(e.get("fuel", "")), "charcoal_hours": int(e.get("charcoal_hours", 0)),
			"home": bool(e.get("home", false)),
			"island_id": int(e.get("island_id", -1)), "remote": bool(e.get("remote", false)),
			"pos": Vector3(float(p.get("x", 0.0)), float(p.get("y", 0.0)), float(p.get("z", 0.0))),
		})
	sal_de_luz_reserve = int(data.get("reserve", 1))
	_announced = bool(data.get("announced", false))
	_first_light_done = bool(data.get("first_light", false))
	if _initialized:
		_rebuild_visuals()
		_update_fog_uniforms()
