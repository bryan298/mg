extends Node
## ═══════════════════════════════════════════════════════════
##  AlarmSystem.gd — Sistema de alarma para coordinar defensa
##  Fase 2, Paso 4: Conecta enemigos ↔ milicia ↔ civiles
## ═══════════════════════════════════════════════════════════

signal alarm_raised(threat_pos: Vector3)
signal alarm_cleared

## ── Estado ──
var is_alarm_active: bool = false
var threats: Array[Node] = []   # Enemigos activos dentro del perímetro
var _alarm_timer: float = 0.0   # Tiempo desde que se activó la alarma
var _scan_timer: float = 0.0    # Timer de escaneo de amenazas
var _clear_delay: float = 0.0   # Delay antes de desactivar (evitar flicker)

## ── Configuración ──
const SCAN_INTERVAL: float = 1.0     # Escanear cada 1 segundo
const AUTO_DETECT_RANGE: float = 35.0 # Radio de detección automática
const CLEAR_DELAY: float = 8.0       # Esperar 8s sin amenazas para desactivar
const MANUAL_ALARM_KEY: int = KEY_B   # Tecla para alarma manual

## ── Referencias ──
var _gm: Node = null
var _vm: Node = null
var _bm: Node = null
var _tracker: Node = null
var _camp_pos: Vector3 = Vector3.ZERO

const WALKING_HOME_STATE = preload("res://scripts/entities/states/WalkingHomeState.gd")


func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_gm = svc.game_manager
		_tracker = svc.entity_tracker
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if not _tracker: _tracker = get_node_or_null("/root/EntityTracker")


func initialize() -> void:
	"""Llamar después de que Main esté listo."""
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_vm = svc.villager_manager
		_bm = svc.building_manager
	if not _vm or not _bm:
		var main = get_parent()
		if main:
			if not _vm: _vm = main.get_node_or_null("VillagerManager")
			if not _bm: _bm = main.get_node_or_null("BuildingManager")
	if _bm:
		_camp_pos = _bm.get_camp_pos()


func _unhandled_input(event: InputEvent) -> void:
	# Tecla B = alarma manual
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
		
		# Verificar si las amenazas se fueron
		if threats.is_empty():
			_clear_delay -= delta
			if _clear_delay <= 0.0:
				_deactivate_alarm()
		else:
			_clear_delay = CLEAR_DELAY  # Reset delay mientras haya amenazas


## ═══════════════════════════════════════════════════════════
##  ESCANEO DE AMENAZAS
## ═══════════════════════════════════════════════════════════

func _scan_threats() -> void:
	"""Escanear amenazas cerca de la aldea."""
	threats.clear()
	
	var scan_center: Vector3 = _camp_pos
	var scan_range: float = AUTO_DETECT_RANGE
	
	# Si hay torre de vigilancia, ampliar rango (SCALE-5: via index)
	if _bm and _bm.has_method("get_buildings_of_type"):
		var towers: Array = _bm.get_buildings_of_type("watchtower")
		for b in towers:
			if b.get("active", false):
				scan_range = maxf(scan_range, 50.0)
				break
	elif _bm:
		for b in _bm.placed_buildings:
			if b.get("type") == "watchtower" and b.get("active", false):
				scan_range = maxf(scan_range, 50.0)
				break
	
	# Buscar lobos agresivos
	var wolves: Array = []
	if _tracker:
		wolves = _tracker.get_nearby(scan_center, scan_range, "wolves")
	
	for wolf in wolves:
		if not is_instance_valid(wolf) or not wolf.is_alive: continue
		# Solo contar lobos en estados agresivos
		if wolf.state in [wolf.WolfState.STALKING, wolf.WolfState.CIRCLING,
			wolf.WolfState.CHASING, wolf.WolfState.ATTACKING]:
			threats.append(wolf)
	
	# Buscar bandidos (Paso 5)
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
	
	# Auto-activar alarma si hay amenazas y hay cuartel
	if not threats.is_empty() and not is_alarm_active:
		if _has_barracks():
			_activate_alarm(threats[0].global_position)


func report_threat(threat_pos: Vector3) -> void:
	"""Reportar amenaza desde un vigía — activa alarma si no está activa."""
	if is_alarm_active: return
	if _has_barracks():
		_activate_alarm(threat_pos)


## ═══════════════════════════════════════════════════════════
##  ACTIVAR / DESACTIVAR ALARMA
## ═══════════════════════════════════════════════════════════

func _activate_alarm(threat_pos: Vector3) -> void:
	if is_alarm_active: return
	is_alarm_active = true
	_alarm_timer = 0.0
	_clear_delay = CLEAR_DELAY
	
	alarm_raised.emit(threat_pos)
	
	# Reclutar milicianos automáticamente
	_auto_recruit_militia()
	
	# Hacer que no-milicia se refugie
	_civilians_flee()
	
	if _gm:
		var threat_count: int = threats.size()
		var type_str: String = "enemigos"
		if threat_count == 1:
			type_str = "enemigo"
		_gm.game_notification.emit(
			"🔔⚔️ ¡ALARMA! %d %s detectado(s) — ¡milicia desplegada!" % [threat_count, type_str],
			"danger")
	
	if OS.is_debug_build():
		print("[Alarma] 🔔 ACTIVADA — %d amenazas detectadas" % threats.size())


func _deactivate_alarm() -> void:
	if not is_alarm_active: return
	is_alarm_active = false
	
	alarm_cleared.emit()
	
	# Despedir milicia → vuelven a trabajo
	_dismiss_all_militia()
	
	if _gm:
		_gm.game_notification.emit(
			"✅ Alarma desactivada — milicianos vuelven al trabajo", "success")
	
	if OS.is_debug_build():
		print("[Alarma] ✅ DESACTIVADA — sin amenazas por %.0fs" % CLEAR_DELAY)


func _manual_raise() -> void:
	"""Alarma manual (tecla B)."""
	if not _has_barracks():
		if _gm:
			_gm.game_notification.emit(
				"🏰 Construye un Cuartel para usar la alarma", "warning")
		return
	_activate_alarm(_camp_pos)


func _manual_clear() -> void:
	"""Desactivar alarma manualmente."""
	_deactivate_alarm()


func toggle_alarm() -> void:
	"""Toggle público (para HUD y otros sistemas)."""
	if is_alarm_active:
		_manual_clear()
	else:
		_manual_raise()


## ═══════════════════════════════════════════════════════════
##  RECLUTAMIENTO AUTOMÁTICO
## ═══════════════════════════════════════════════════════════

func _auto_recruit_militia() -> void:
	"""Reclutar aldeanos disponibles hasta llenar los slots del cuartel.
	GAMEPLAY fix: priorizar aldeanos mejor equipados para mayor efectividad."""
	if not _vm: return
	
	# Recolectar candidatos elegibles
	var candidates: Array = []
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.is_militia: continue
		if v.state == v.State.SLEEPING: continue
		if v.job == "watchman": continue  # Los vigías defienden desde la torre
		candidates.append(v)
	
	# Ordenar por daño de arma descendente (los mejor equipados primero)
	candidates.sort_custom(func(a, b):
		var dmg_a: float = CombatData.WEAPONS.get(a.weapon, {}).get("damage", 0)
		var dmg_b: float = CombatData.WEAPONS.get(b.weapon, {}).get("damage", 0)
		return dmg_a > dmg_b
	)
	
	for v in candidates:
		var recruited: bool = v.recruit_militia()
		if not recruited:
			break  # Slots llenos


func _dismiss_all_militia() -> void:
	"""Despedir a todos los milicianos."""
	if not _vm: return
	
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.is_militia:
			v.dismiss_militia()


func _civilians_flee() -> void:
	"""Hacer que los civiles (no milicia) corran a sus casas."""
	if not _vm: return
	
	for v in _vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.is_militia: continue  # Los milicianos pelean
		if v.job == "watchman": continue  # Los vigías defienden desde la torre
		# Solo alterar a los que están al aire libre
		if v.state in [v.State.SLEEPING, v.State.HIDING, v.State.FLEEING_WOLF, v.State.WALKING_HOME]:
			continue
		# BUG-C1 fix: usar _change_state() para transición atómica (libera reservas, pilas, árboles)
		v._target_pos = v.home_pos if v.home_pos != Vector3.ZERO else _camp_pos
		v._change_state(WALKING_HOME_STATE.new(v))


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _has_barracks() -> bool:
	"""¿Hay al menos un cuartel construido?"""
	if not _bm: return false
	# SCALE-5: O(1) via index
	var barracks: Array = _bm.get_buildings_of_type("barracks") if _bm.has_method("get_buildings_of_type") else []
	for b in barracks:
		if b.get("active", false): return true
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
	# SCALE-6: via index
	var barracks: Array = _bm.get_buildings_of_type("barracks") if _bm.has_method("get_buildings_of_type") else []
	for b in barracks:
		if b.get("active", false):
			total += b.get("data", {}).get("provides", {}).get("militia_slots", 6)
	return total


func get_threat_count() -> int:
	return threats.size()


## ═══════════════════════════════════════════════════════════
##  SERIALIZACIÓN
## ═══════════════════════════════════════════════════════════

func serialize() -> Dictionary:
	return {
		"is_alarm_active": is_alarm_active,
		"alarm_timer": _alarm_timer,
	}


func deserialize(_data: Dictionary) -> void:
	# Al cargar, la alarma se resetea — se re-evalúa con el scan
	is_alarm_active = false
	_alarm_timer = 0.0
	threats.clear()
