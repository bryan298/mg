class_name TideSystem
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Marea y Crecida — fuente única de verdad del nivel del mar (Salmar, pilar 1)
## ═══════════════════════════════════════════════════════════════════════════
##  - Dos mareas por día (semidiurna). Pleamar a las 03:00 y 15:00, bajamar a las
##    09:00 y 21:00. Antes la marea era solo visual (DayNightCycle3D movía el
##    océano ±0,35 m) y la lógica usaba un nivel fijo.
##  - La Crecida: al empezar cada invierno el nivel base sube. Cada faro encendido
##    la reduce (ver LighthouseSystem.get_protection()).
##  - Una vez por hora de juego revisa la costa: los edificios bajo el agua pierden
##    lo perecedero guardado, las pilas en el suelo se las lleva el mar y un
##    edificio que queda bajo el agua incluso en bajamar se da por perdido.
## ═══════════════════════════════════════════════════════════════════════════

signal high_tide(level: float)
signal low_tide(level: float)
signal crecida_risen(added: float, total: float)
signal buildings_flooded(buildings: Array)

const TIDE_AMPLITUDE: float = 0.5          ## ±0,5 m: la bajamar descubre la plataforma costera
const TIDE_PERIOD_HOURS: float = 12.0      ## marea semidiurna
const HIGH_TIDE_HOUR: float = 15.0         ## pleamar a las 15:00 (y 03:00)
const CRECIDA_PER_WINTER: float = 0.45     ## metros por invierno sin ningún faro encendido
const CRECIDA_MIN_FACTOR: float = 0.0      ## con todos los faros, la Crecida se detiene
const FLOOD_SPOIL_PER_HOUR: float = 0.25   ## fracción de comida guardada que se arruina por hora inundada
const SAFE_MARGIN: float = 0.15            ## margen sobre la pleamar para poder construir

const PERISHABLE: Array[String] = [
	"berries", "apple", "vegetable", "bread", "raw_meat", "fish", "stew",
	"smoked_meat", "pumpkin_food", "wheat_grain", "flour", "hide", "egg", "milk",
]

var crecida: float = 0.0                   ## metros acumulados sobre el nivel original
var spring_tide_mult: float = 1.0          ## marea viva (luna llena): WorldEvents lo sube un día
var winters_survived: int = 0

var _gm: Node = null
var _world: Node = null
var _last_was_rising: bool = true
var _lost_notified: Dictionary = {}

func _ready() -> void:
	add_to_group("tide_system")
	_gm = get_node_or_null("/root/GameManager3D")
	var svc = get_node_or_null("/root/Services")
	_world = svc.world_generator if svc and svc.world_generator else get_tree().get_first_node_in_group("world")
	if _gm:
		if _gm.has_signal("hour_changed"):
			_gm.hour_changed.connect(_on_hour_changed)
		if _gm.has_signal("season_changed"):
			_gm.season_changed.connect(_on_season_changed)

# ── Consultas ──────────────────────────────────────────────────────────────

func base_sea_level() -> float:
	return (_world.sea_level if _world and "sea_level" in _world else 0.0) + crecida

func tide_offset_at(hour: float) -> float:
	# Presagio «Mareas vivas»: el doble de amplitud
	return cos((hour - HIGH_TIDE_HOUR) / TIDE_PERIOD_HOURS * TAU) * amplitude()

## Amplitud de la marea de hoy: luna llena (WorldEvents) y el presagio «Mareas vivas».
func amplitude() -> float:
	return TIDE_AMPLITUDE * spring_tide_mult * Presagios.tide_amp_mult()

func _now_hour() -> float:
	if _gm == null: return 12.0
	if _gm.has_method("get_precise_hour"):
		return _gm.get_precise_hour()
	return float(_gm.hour)

## Nivel del mar en este momento (base + Crecida + marea).
func get_level() -> float:
	return base_sea_level() + tide_offset_at(_now_hour())

func get_high_tide_level() -> float:
	return base_sea_level() + amplitude()

func get_low_tide_level() -> float:
	return base_sea_level() - amplitude()

## Cuánto subiría el mar el próximo invierno con la protección actual de los faros.
func next_crecida_estimate() -> float:
	return CRECIDA_PER_WINTER * _crecida_factor()

## Nivel que alcanzará la pleamar después del próximo invierno.
func get_next_winter_high_level() -> float:
	return get_high_tide_level() + next_crecida_estimate()

func is_rising() -> bool:
	var h := _now_hour()
	return tide_offset_at(h + 0.1) > tide_offset_at(h)

## Horas que faltan para la próxima pleamar y bajamar.
func hours_to_next_high() -> float:
	return fposmod(HIGH_TIDE_HOUR - _now_hour(), TIDE_PERIOD_HOURS)

func hours_to_next_low() -> float:
	return fposmod(HIGH_TIDE_HOUR + TIDE_PERIOD_HOURS * 0.5 - _now_hour(), TIDE_PERIOD_HOURS)

func _terrain_height(x: float, z: float) -> float:
	if _world and _world.has_method("get_height"):
		return _world.get_height(x, z)
	return 10.0

func is_flooded_at(x: float, z: float) -> bool:
	return _terrain_height(x, z) + protection_at(x, z) < get_level()

# ── Defensas (FloodDefense): diques y pilotes ──────────────────────────────

var _dikes_cache: Array = []
var _dikes_key: Vector2i = Vector2i(-1, -1)

## Diques activos. Se recalcula una vez por cuadro, o enseguida si cambió la
## cantidad de edificios (un dique recién puesto cuenta en el mismo cuadro).
func _dike_positions() -> Array:
	var bm = _get_bm()
	if bm == null: return []
	var key := Vector2i(Engine.get_process_frames(), bm.placed_buildings.size())
	if key == _dikes_key: return _dikes_cache
	_dikes_key = key
	_dikes_cache = []
	for b in bm.placed_buildings:
		if b.active and b.type == "dike": _dikes_cache.append(b.position)
	return _dikes_cache

## Cuánto más alto está este punto para el mar gracias a un dique cercano.
func protection_at(x: float, z: float) -> float:
	return FloodDefense.dike_bonus(Vector3(x, 0.0, z), _dike_positions())

## La altura del piso de un edificio para el mar (terreno + pilotes + dique).
func building_floor(b) -> float:
	return FloodDefense.effective_height(_terrain_height(b.position.x, b.position.z),
		float(b.stilts) if "stilts" in b else 0.0, protection_at(b.position.x, b.position.z))

## 0 = seguro · 1 = lo alcanzará la Crecida del próximo invierno
## 2 = se inunda en pleamar · 3 = bajo el agua aun en bajamar
func flood_risk_at(x: float, z: float) -> int:
	var h := _terrain_height(x, z) + protection_at(x, z)
	if h < get_low_tide_level(): return 3
	if h < get_high_tide_level() + SAFE_MARGIN: return 2
	if h < get_next_winter_high_level() + SAFE_MARGIN: return 1
	return 0

## ¿Se puede construir acá sin que la pleamar lo moje?
func is_buildable_height(x: float, z: float) -> bool:
	return _terrain_height(x, z) + protection_at(x, z) >= get_high_tide_level() + SAFE_MARGIN

## Texto corto para el HUD: "🌊↑ pleamar en 2 h".
func hud_text() -> String:
	if is_rising():
		var h := hours_to_next_high()
		return "🌊↑ pleamar en %d h" % maxi(int(round(h)), 0) if h >= 0.5 else "🌊 pleamar"
	var l := hours_to_next_low()
	return "🌊↓ bajamar en %d h" % maxi(int(round(l)), 0) if l >= 0.5 else "🌊 bajamar"

# ── Crecida ────────────────────────────────────────────────────────────────

func _crecida_factor() -> float:
	var protection: float = 0.0
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	if ls and ls.has_method("get_protection"):
		# Presagio «Sin faros»: alumbran pero no frenan la Crecida
		protection = clampf(ls.get_protection(), 0.0, 1.0) * Presagios.faro_protection_mult()
	# Saber «Muros de marea»: un 15 % menos
	return lerpf(1.0, CRECIDA_MIN_FACTOR, protection) * Saberes.crecida_mult()

func _on_season_changed(new_season: int, _old_season: int) -> void:
	# GameManager3D.Season: SPRING, SUMMER, AUTUMN, WINTER
	if new_season != 3: return
	var added: float = next_crecida_estimate()
	crecida += added
	winters_survived += 1
	crecida_risen.emit(added, crecida)
	if _gm and added > 0.01:
		_gm.game_notification.emit(
			"🌊 La Crecida: el mar subió %.2f m (total %.2f m). Encendé faros para frenarla." % [added, crecida],
			"danger")
	elif _gm:
		_gm.game_notification.emit("🗼 Los faros contuvieron la Crecida este invierno.", "success")
	_check_coast()

# ── Revisión de la costa (1 vez por hora de juego) ──────────────────────────

func _on_hour_changed(_hour: float) -> void:
	# El terreno oscurece la arena mojada hasta la pleamar de hoy.
	if _world and _world.has_meta("terrain_material"):
		(_world.get_meta("terrain_material") as ShaderMaterial).set_shader_parameter("tide_high", get_high_tide_level() - base_sea_level() + crecida)
	var rising := is_rising()
	if rising != _last_was_rising:
		if rising:
			low_tide.emit(get_level())
		else:
			high_tide.emit(get_level())
			if _gm and _coastal_risk_count() > 0:
				_gm.game_notification.emit("🌊 Pleamar: revisá lo que está en la costa.", "warning")
		_last_was_rising = rising
	_check_coast()

func _coastal_risk_count() -> int:
	var bm = _get_bm()
	if not bm: return 0
	var n := 0
	for b in bm.placed_buildings:
		if b.active and b.type != "road" and not b.data.get("is_coastal", false):
			if building_floor(b) < get_high_tide_level():
				n += 1
	return n

func _get_bm() -> Node:
	var svc = get_node_or_null("/root/Services")
	return svc.building_manager if svc else get_node_or_null("/root/Main/BuildingManager")

func _check_coast() -> void:
	var level := get_level()
	var low := get_low_tide_level()
	var flooded: Array = []
	var bm = _get_bm()
	if bm:
		for b in bm.placed_buildings:
			if not b.active or b.type == "road": continue
			if b.data.get("is_coastal", false): continue   # muelle: está hecho para el agua
			var h := building_floor(b)
			if h >= level: continue
			flooded.append(b)
			_spoil_stored(b)
			if h < low and not _lost_notified.has(b):
				_lost_notified[b] = true
				if _gm:
					_gm.game_notification.emit(
						"🌊 %s quedó bajo el mar." % b.data.get("name", b.type), "danger")
	if not flooded.is_empty():
		buildings_flooded.emit(flooded)
	_wash_away_piles(level)

func _spoil_stored(b) -> void:
	var lost := 0
	for t in PERISHABLE:
		var n: int = int(b.stored.get(t, 0))
		if n <= 0: continue
		var gone: int = maxi(int(ceil(n * FLOOD_SPOIL_PER_HOUR)), 1)
		b.stored[t] = n - gone
		lost += gone
	if lost > 0 and _gm:
		if _gm.has_method("recalc_resources"):
			_gm.recalc_resources()
		_gm.game_notification.emit(
			"🌊 El agua arruinó %d de comida en %s." % [lost, b.data.get("name", b.type)], "warning")

func _wash_away_piles(level: float) -> void:
	var washed := 0
	for pile in get_tree().get_nodes_in_group("resource_piles"):
		if not is_instance_valid(pile): continue
		if pile.global_position.y < level - 0.05 and _terrain_height(pile.global_position.x, pile.global_position.z) + protection_at(pile.global_position.x, pile.global_position.z) < level:
			washed += int(pile.get_meta("resource_amount", 0))
			pile.queue_free()
	if washed > 0 and _gm:
		_gm.game_notification.emit("🌊 La marea se llevó %d recursos que estaban en la orilla." % washed, "warning")

# ── Mapa de riesgo de inundación (tecla F) ────────────────────────────────
# Un "mar fantasma" translúcido a la altura que tendrá la pleamar después del
# próximo invierno: todo lo que queda debajo se va a mojar.

var _overlay: MeshInstance3D = null

func toggle_flood_overlay() -> bool:
	if _overlay == null:
		var ws: float = (_world.world_size * 2.0) if _world and "world_size" in _world else 1400.0
		_overlay = MeshInstance3D.new()
		_overlay.name = "FloodRiskOverlay"
		var pm := PlaneMesh.new()
		pm.size = Vector2(ws, ws)
		_overlay.mesh = pm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.2, 0.15, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_overlay.material_override = m
		_overlay.position = Vector3(ws * 0.5, 0.0, ws * 0.5)
		_overlay.visible = false
		var main := get_tree().current_scene
		(main if main else self).add_child(_overlay)
	_overlay.visible = not _overlay.visible
	_overlay.position.y = get_next_winter_high_level()
	if _overlay.visible and _gm:
		_gm.game_notification.emit(
			"🟥 Riesgo de inundación: lo que queda bajo el rojo se moja con la pleamar del próximo invierno (+%.2f m)." % next_crecida_estimate(),
			"info")
	return _overlay.visible

# ── Guardado ───────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"crecida": crecida, "winters_survived": winters_survived}

func deserialize(data: Dictionary) -> void:
	crecida = float(data.get("crecida", 0.0))
	winters_survived = int(data.get("winters_survived", 0))
