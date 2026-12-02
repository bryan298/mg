extends Node

signal alarm_raised(threat_pos: Vector3)
signal alarm_cleared

var is_alarm_active: bool = false
var threats: Array[Node] = []
var _alarm_timer: float = 0.0
var _scan_timer: float = 0.0
var _clear_delay: float = 0.0
## La tocó el jugador (tecla B): no se apaga sola por no ver enemigos. Antes se
## apagaba a los 8 s y no servía para formar a la milicia en el estandarte cuando
## avisan que vienen.
var _manual_hold: bool = false

const SCAN_INTERVAL: float = 1.0
const AUTO_DETECT_RANGE: float = 35.0
const CLEAR_DELAY: float = 8.0
const MANUAL_ALARM_KEY: int = KEY_B

var _gm: Node = null
var _vm: Node = null
var _bm: Node = null
var _tracker: Node = null
var _camp_pos: Vector3 = Vector3.ZERO

const WALKING_HOME_STATE = preload("res://scripts/entities/villagers/states/WalkingHomeState.gd")

func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager", "_tracker": "entity_tracker"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_tracker = get_node_or_null("/root/EntityTracker")

func initialize() -> void:
	"""Llamar después de que Main esté listo."""
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_vm": "villager_manager", "_bm": "building_manager"})
	else:
		var main = get_parent()
		if main:
			_vm = main.get_node_or_null("VillagerManager")
			_bm = main.get_node_or_null("BuildingManager")
	if _bm:
		_camp_pos = _bm.get_camp_pos()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == MANUAL_ALARM_KEY:
		if is_alarm_active:
			_manual_clear()
		else:
			_manual_raise()

func _process(delta: float) -> void:
	if not _vm: return
	
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = SCAN_INTERVAL
		_scan_threats()
	
	if is_alarm_active:
		_alarm_timer += delta
		
		if threats.is_empty() and not _manual_hold:
			_clear_delay -= delta
			if _clear_delay <= 0.0:
				_deactivate_alarm()
		else:
			_clear_delay = CLEAR_DELAY

func _scan_threats() -> void:
	"""Escanear amenazas cerca de la aldea."""
	threats.clear()
	
	var scan_center: Vector3 = _camp_pos
	var scan_range: float = AUTO_DETECT_RANGE
	
	if _bm and _bm.has_method("get_buildings_of_type"):
		var towers: Array = _bm.get_buildings_of_type("watchtower")
		for b in towers:
			if b.active:
				scan_range = maxf(scan_range, 50.0)
				break
	elif _bm:
		for b in _bm.placed_buildings:
			if b.type == "watchtower" and b.active:
				scan_range = maxf(scan_range, 50.0)
				break
	
	var wolves: Array = []
	if _tracker:
		wolves = _tracker.get_nearby(scan_center, scan_range, "wolves")
	
	for wolf in wolves:
		if not is_instance_valid(wolf) or not wolf.is_alive: continue
		if wolf.state in [wolf.WolfState.STALKING, wolf.WolfState.CIRCLING,
			wolf.WolfState.CHASING, wolf.WolfState.ATTACKING]:
			threats.append(wolf)
	
	var bandits: Array = []
	if _tracker:
		bandits = _tracker.get_nearby(scan_center, scan_range, "bandits")
	else:
		var tree = get_tree()
		if tree:
			bandits = tree.get_nodes_in_group("bandits")
	
	for bandit in bandits:
		if not is_instance_valid(bandit): continue
		if "is_alive" in bandit and not bandit.is_alive: continue
		var d: float = scan_center.distance_to(bandit.global_position)
		if d <= scan_range:
			threats.append(bandit)
	
	if not threats.is_empty() and not is_alarm_active:
		if _has_barracks():
			_activate_alarm(threats[0].global_position)

func report_threat(threat_pos: Vector3) -> void:
	"""Reportar amenaza desde un vigía — activa alarma si no está activa."""
	if is_alarm_active: return
	if _has_barracks():
		_activate_alarm(threat_pos)

func _activate_alarm(threat_pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	SoundScape.at(self, "campana", cam.global_position if cam else threat_pos, 0.0)
	if is_alarm_active: return
	is_alarm_active = true
	_alarm_timer = 0.0
	_clear_delay = CLEAR_DELAY
	
	alarm_raised.emit(threat_pos)
	
	_auto_recruit_militia()
	
	_civilians_flee()
	
	if _gm:
		var threat_count: int = threats.size()
		var type_str: String = "enemigos"
		if threat_count == 1:
			type_str = "enemigo"
		_gm.game_notification.emit(
			"🔔⚔️ ¡ALARMA! %d %s detectado(s) — ¡milicia desplegada!" % [threat_count, type_str],
			"danger")
	
func _deactivate_alarm() -> void:
	if not is_alarm_active: return
	is_alarm_active = false
	_manual_hold = false
	
	alarm_cleared.emit()
	
	_dismiss_all_militia()
	
	if _gm:
		_gm.game_notification.emit(
			"✅ Alarma desactivada — milicianos vuelven al trabajo", "success")
	
func _manual_raise() -> void:
	"""Alarma manual (tecla B)."""
	if not _has_barracks():
		if _gm:
			_gm.game_notification.emit(
				"🏰 Construye un Cuartel para usar la alarma", "warning")
		return
	_activate_alarm(RallyBanner.rally_point_or(_camp_pos))
	_manual_hold = true
	if _gm:
		_gm.game_notification.emit("🔔 La milicia queda formada hasta que desactives la alarma (B).", "info")

func _manual_clear() -> void:
	"""Desactivar alarma manualmente."""
	_deactivate_alarm()

func toggle_alarm() -> void:
	"""Toggle público (para HUD y otros sistemas)."""
	if is_alarm_active:
		_manual_clear()
	else:
		_manual_raise()

func _auto_recruit_militia() -> void:
	"""Reclutar aldeanos disponibles hasta llenar los slots del cuartel.
	Priorizar aldeanos mejor equipados para mayor efectividad."""
	if not _vm: return
	# Con compañías (Army), la alarma convoca a las compañías y nadie más: como en
	# Manor Lords, pelean las unidades que el jugador armó.
	if Army.current and not Army.current.companies.is_empty():
		for c in Army.current.companies:
			if not c.raised and not c.routed:
				Army.current.raise(int(c.id))
				c["by_alarm"] = true
		return
	
	var candidates: Array = []
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.is_militia: continue
		if v.state == v.State.SLEEPING: continue
		if v.job == "watchman": continue
		# Quien vio morir a un familiar en un ataque no toma las armas (Mourning).
		if Mourning.refuses_militia(v): continue
		if v.is_child(): continue
		candidates.append(v)
	
	candidates.sort_custom(func(a, b):
		var dmg_a: float = CombatData.WEAPONS.get(a.weapon, {}).get("damage", 0)
		var dmg_b: float = CombatData.WEAPONS.get(b.weapon, {}).get("damage", 0)
		return dmg_a > dmg_b
	)
	
	for v in candidates:
		var recruited: bool = v.recruit_militia()
		if not recruited:
			break

func _dismiss_all_militia() -> void:
	"""Despedir a todos los milicianos."""
	if not _vm: return
	
	# Las compañías que convocó la alarma vuelven a sus casas; las que convocó el
	# jugador siguen formadas hasta que él las licencie.
	if Army.current:
		for c in Army.current.companies:
			if c.get("by_alarm", false):
				c.erase("by_alarm")
				Army.current.disband(int(c.id))
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.is_militia and (Army.current == null or Army.current.company_of(v.villager_name).is_empty()):
			v.dismiss_militia()

func _civilians_flee() -> void:
	"""Hacer que los civiles (no milicia) corran a sus casas."""
	if not _vm: return
	
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.is_militia: continue
		if v.job == "watchman": continue
		if v.state in [v.State.SLEEPING, v.State.HIDING, v.State.FLEEING_WOLF, v.State.WALKING_HOME]:
			continue
		v._target_pos = v.home_pos if v.home_pos != Vector3.ZERO else _camp_pos
		v._change_state(WALKING_HOME_STATE.new(v))

func _has_barracks() -> bool:
	"""¿Hay al menos un cuartel construido?"""
	if not _bm: return false
	var barracks: Array = _bm.get_buildings_of_type("barracks") if _bm.has_method("get_buildings_of_type") else []
	for b in barracks:
		if b.active: return true
	return false

func get_militia_count() -> int:
	"""Cantidad de milicianos activos."""
	if not _vm: return 0
	var count: int = 0
	for v in _vm.villagers:
		if is_instance_valid(v) and v.is_militia:
			count += 1
	return count

func get_militia_slots() -> int:
	"""Total de slots de milicia disponibles."""
	if not _bm: return 0
	var total: int = 0
	var barracks: Array = _bm.get_buildings_of_type("barracks") if _bm.has_method("get_buildings_of_type") else []
	for b in barracks:
		if b.active:
			total += b.data.get("provides", {}).get("militia_slots", 6)
	return total * EdictSystem.militia_slot_mult_now()   # la leva dobla los lugares

func get_threat_count() -> int:
	return threats.size()

func serialize() -> Dictionary:
	return {
		"is_alarm_active": is_alarm_active,
		"alarm_timer": _alarm_timer,
	}

func deserialize(_data: Dictionary) -> void:
	is_alarm_active = false
	_alarm_timer = 0.0
	threats.clear()
