extends Node
## ═══════════════════════════════════════════════════════════
##  ThreatManager.gd — ESC-E3: Detección de amenazas centralizada
##
##  En vez de que cada miliciano/vigía escanee independientemente,
##  este manager hace UN solo scan por ciclo y distribuye los resultados.
##  Reduce de O(n×m) a O(n+m) donde n=defensores, m=amenazas.
## ═══════════════════════════════════════════════════════════

signal threat_detected(position: Vector3)
signal threats_cleared()

const SCAN_INTERVAL: float = 0.5  # Scan cada 0.5s (compartido entre todos)
const CACHE_LIFETIME: float = 1.0  # Cache válido por 1 segundo

var _scan_timer: float = 0.0
var _tracker: Node = null
var _gm: Node = null

# Cache de amenazas activas
var active_threats: Array = []  # Array de {node: Node, position: Vector3, type: String}
var _threats_exist: bool = false
var _last_scan_time: float = 0.0


func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_tracker": "entity_tracker", "_gm": "game_manager"})
	else:
		_tracker = get_node_or_null("/root/Main/EntityTracker")
		_gm = get_node_or_null("/root/GameManager3D")


func _process(delta: float) -> void:
	_scan_timer += delta
	if _scan_timer >= SCAN_INTERVAL:
		_scan_timer = 0.0
		_scan_all_threats()


func _scan_all_threats() -> void:
	"""Scan global de todas las amenazas activas. Se ejecuta UNA vez por ciclo."""
	var new_threats: Array = []
	var now: float = Time.get_ticks_msec() / 1000.0
	_last_scan_time = now
	
	# === Lobos ===
	var wolves: Array = []
	if _tracker:
		wolves = _tracker.get_all("wolves")
	else:
		var tree = get_tree()
		if tree: wolves = tree.get_nodes_in_group("wolves")
	
	for wolf in wolves:
		if not is_instance_valid(wolf): continue
		if not wolf.is_alive: continue
		if wolf.global_position.y < -10.0: continue  # H-09: cayó del mapa
		new_threats.append({
			"node": wolf,
			"position": wolf.global_position,
			"type": "wolf"
		})
	
	# === Bandidos ===
	var bandits: Array = []
	if _tracker:
		bandits = _tracker.get_all("bandits")
	else:
		var tree = get_tree()
		if tree: bandits = tree.get_nodes_in_group("bandits")
	
	for bandit in bandits:
		if not is_instance_valid(bandit): continue
		if "is_alive" in bandit and not bandit.is_alive: continue
		if bandit.global_position.y < -10.0: continue  # H-09: cayó del mapa
		new_threats.append({
			"node": bandit,
			"position": bandit.global_position,
			"type": "bandit"
		})
	
	var had_threats: bool = _threats_exist
	active_threats = new_threats
	_threats_exist = not active_threats.is_empty()
	
	if _threats_exist and not had_threats:
		threat_detected.emit(active_threats[0].position)
	elif not _threats_exist and had_threats:
		threats_cleared.emit()


## ── API pública para MilitiaState / WatchmanState ──

func has_threats() -> bool:
	"""¿Hay alguna amenaza activa?"""
	return _threats_exist


func get_nearest_threat(from: Vector3, max_range: float = INF) -> Node:
	"""Obtener la amenaza más cercana a una posición dada."""
	var best: Node = null
	var best_dist_sq: float = max_range * max_range
	
	for threat in active_threats:
		var node = threat.node
		if not is_instance_valid(node): continue
		var dist_sq: float = from.distance_squared_to(threat.position)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = node
	
	return best


func get_threats_in_range(from: Vector3, radius: float) -> Array:
	"""Obtener todas las amenazas dentro de un radio."""
	var result: Array = []
	var radius_sq: float = radius * radius
	
	for threat in active_threats:
		if not is_instance_valid(threat.node): continue
		if from.distance_squared_to(threat.position) <= radius_sq:
			result.append(threat.node)
	
	return result


func get_threat_positions_in_range(from: Vector3, radius: float) -> Array[Vector3]:
	"""Obtener posiciones de amenazas para alertas (sin devolver nodos)."""
	var result: Array[Vector3] = []
	var radius_sq: float = radius * radius
	
	for threat in active_threats:
		if from.distance_squared_to(threat.position) <= radius_sq:
			result.append(threat.position)
	
	return result
