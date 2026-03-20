extends Node
## ═══════════════════════════════════════════════════════════
##  DeerManager3D.gd — Spawner de ciervos en el mapa
##  Los ciervos aparecen lejos del campamento, en zonas
##  de pradera. Más en primavera/verano, menos en invierno.
## ═══════════════════════════════════════════════════════════

const DEER_SCRIPT = preload("res://scripts/entities/wildlife/Deer3D.gd")

var _world: Node3D = null
var _gm: Node = null
var _tracker: Node = null  # Cache EntityTracker
var deer: Array[CharacterBody3D] = []
var _deer_pool: Array[CharacterBody3D] = [] # Pool de ciervos reciclables

var _spawn_timer: float = 10.0 # Primer check
var _cleanup_timer: float = 2.0 # Timer para limpieza de muertos
var _max_deer: int = 8

# ── ESC-E2: LOD para ciervos ──────────────────────
const DEER_LOD_DIST: float = 80.0  # >80m: procesamiento reducido
var _deer_lod_timer: float = 0.0
const DEER_LOD_INTERVAL: float = 1.0  # Revisar LOD cada 1s

const SPAWN_DIST_MIN: float = 25.0
const SPAWN_DIST_MAX: float = 70.0
const SPAWN_INTERVAL: float = 45.0

# Ciervos máximos según estación
const SEASON_MAX_DEER: Dictionary = {
	0: 10, # Primavera — muchos
	1: 8, # Verano — moderado
	2: 6, # Otoño — se reducen
	3: 3, # Invierno — pocos (escasean)
}


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_world": "world_generator", "_gm": "game_manager", "_tracker": "entity_tracker"})
	else:
		_world = get_tree().get_first_node_in_group("world")
		if not _world: _world = get_node_or_null("/root/Main/WorldGenerator")
		_gm = get_node_or_null("/root/GameManager3D")
		_tracker = get_node_or_null("/root/EntityTracker")
	
	if _world:
		_spawn_initial_deer()


func _spawn_initial_deer() -> void:
	var season: int = _gm.season if _gm else 1
	_max_deer = SEASON_MAX_DEER.get(season, 6)
	var initial: int = mini(_max_deer, 5)
	
	for _i in range(initial):
		_try_spawn_deer()
	
	if OS.is_debug_build():
		print("[Ciervos] 🦌 %d ciervos spawneados" % deer.size())


func _try_spawn_deer() -> void:
	if deer.size() >= _max_deer: return
	if not _world: return
	
	var camp_pos: Vector3 = _world.get_center()
	
	for _attempt in range(15):
		var angle: float = randf() * TAU
		var dist: float = randf_range(SPAWN_DIST_MIN, SPAWN_DIST_MAX)
		var pos := Vector3(
			camp_pos.x + cos(angle) * dist,
			0,
			camp_pos.z + sin(angle) * dist
		)
		
		# No en agua
		if _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
			continue
		
		pos.y = _world.get_height(pos.x, pos.z)
		
		# No muy cerca de lobos — usar EntityTracker O(1)
		var too_close_wolf: bool = false
		var tracker = _tracker
		if not tracker:
			_tracker = get_node_or_null("/root/EntityTracker")
			tracker = _tracker
		if tracker:
			var wolf = tracker.get_nearest(pos, 15.0, "wolves")
			too_close_wolf = wolf != null
		else:
			var wolves = get_tree().get_nodes_in_group("wolves")
			for w in wolves:
				if is_instance_valid(w) and w.global_position.distance_to(pos) < 15.0:
					too_close_wolf = true
					break
		if too_close_wolf: continue
		
		var roll: float = randf()
		var new_type: String = "buck"
		if roll < 0.30:
			new_type = "fawn"
		elif roll < 0.75:
			new_type = "doe"
			
		# Spawn con tipo aleatorio — intentar pool primero
		var d: CharacterBody3D = null
		# Buscar un ciervo válido en el pool
		while not _deer_pool.is_empty():
			var candidate = _deer_pool.pop_back()
			if is_instance_valid(candidate):
				d = candidate
				break
		
		if d != null:
			# Re-habilitar procesamiento (fue deshabilitado al morir)
			d.visible = true
			d.set_physics_process(true)
			d.set_process(true)
			d.collision_layer = 8  # Layer 8 (ciervos), no 2 (aldeanos)
			d.scale = Vector3.ONE
			# H-07: Resetear NavigationAgent3D para evitar path residual
			if d.has_node("NavigationAgent3D"):
				d.get_node("NavigationAgent3D").target_position = d.global_position
			if d.has_method("reset"):
				d.reset(new_type)
		else:
			d = CharacterBody3D.new()
			d.set_script(DEER_SCRIPT)
			d.set("deer_type", new_type)
			add_child(d)
		
		d.global_position = pos
		deer.append(d)
		
		# asignar líder de manada (buck más cercano)
		if new_type in ["doe", "fawn"]:
			var best_leader: Node = null
			var best_dist: float = 50.0  # Solo buscar líderes cercanos
			for other in deer:
				if not is_instance_valid(other) or not other.is_alive: continue
				if other.deer_type != "buck": continue
				var d_dist: float = pos.distance_to(other.global_position)
				if d_dist < best_dist:
					best_dist = d_dist
					best_leader = other
			if best_leader:
				d._herd_leader = best_leader
		return


func _process(delta: float) -> void:
	if _gm and _gm.game_speed <= 0.0: return
	
	# Actualizar max según estación
	var season: int = _gm.season if _gm else 1
	_max_deer = SEASON_MAX_DEER.get(season, 6)
	
	# Limpiar muertos cada 2s (antes: cada frame)
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = 2.0
		const MAX_DEER_POOL: int = 8
		var alive: Array[CharacterBody3D] = []
		for d in deer:
			if is_instance_valid(d) and d.is_alive:
				alive.append(d)
			elif is_instance_valid(d) and not d.is_alive:
				# Reciclar al pool
				d.visible = false
				d.set_physics_process(false)
				d.set_process(false)
				d.collision_layer = 0
				d.velocity = Vector3.ZERO
				if d not in _deer_pool:
					if _deer_pool.size() < MAX_DEER_POOL:
						_deer_pool.append(d)
					else:
						d.queue_free() # Pool lleno → destruir
		deer = alive
	
	# Respawn periódico
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		if deer.size() < _max_deer:
			_try_spawn_deer()
	
	# ESC-E2: LOD para ciervos — reducir physics de ciervos lejanos
	_deer_lod_timer -= delta
	if _deer_lod_timer <= 0.0:
		_deer_lod_timer = DEER_LOD_INTERVAL
		_update_deer_lod()


func get_deer_count() -> int:
	return deer.size()


func _update_deer_lod() -> void:
	"""ESC-E2: Degradar ciervos lejanos a procesamiento reducido."""
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam: return
	var cam_pos: Vector3 = cam.global_position
	var lod_dist_sq: float = DEER_LOD_DIST * DEER_LOD_DIST
	var frame: int = Engine.get_frames_drawn()
	
	for d in deer:
		if not is_instance_valid(d) or not d.is_alive: continue
		var dist_sq: float = cam_pos.distance_squared_to(d.global_position)
		
		if dist_sq > lod_dist_sq:
			# Lejano: invisible, physics cada 4 frames
			if d.visible: d.visible = false
			d.set_physics_process(frame % 4 == (d.get_instance_id() % 4))  # instance_id es estable
		else:
			# Cercano: visible, physics cada frame
			if not d.visible: d.visible = true
			if not d.is_physics_processing():
				d.set_physics_process(true)


## ═══════════════════════════════════════════════════════════
##  SAVE / LOAD
## ═══════════════════════════════════════════════════════════

func serialize() -> Array:
	"""Guardar ciervos vivos (posición, tipo, health)."""
	var result: Array = []
	for d in deer:
		if not is_instance_valid(d) or not d.is_alive: continue
		result.append({
			"type": d.deer_type,
			"health": d.health,
			"px": d.global_position.x,
			"py": d.global_position.y,
			"pz": d.global_position.z,
		})
	return result


func deserialize(data: Array) -> void:
	"""Restaurar ciervos desde save."""
	# Limpiar ciervos existentes (spawneados por _ready)
	for d in deer:
		if is_instance_valid(d):
			d.queue_free()
	deer.clear()
	for p in _deer_pool:
		if is_instance_valid(p):
			p.queue_free()
	_deer_pool.clear()
	
	for entry in data:
		var dtype: String = entry.get("type", "doe")
		var d: CharacterBody3D = CharacterBody3D.new()
		d.set_script(DEER_SCRIPT)
		d.set("deer_type", dtype)
		add_child(d)
		d.global_position = Vector3(entry.get("px", 0), entry.get("py", 0), entry.get("pz", 0))
		d.health = entry.get("health", d.health)
		deer.append(d)
	
	# reconectar herd_leader al cargar partida (pre-filtrar bucks para O(n*k))
	var bucks: Array = deer.filter(func(d): return d.deer_type == "buck" and d.is_alive)
	for d in deer:
		if d.deer_type in ["doe", "fawn"]:
			var best_leader: Node = null
			var best_dist: float = 50.0
			for buck in bucks:
				if buck == d or not is_instance_valid(buck): continue
				var dist: float = d.global_position.distance_to(buck.global_position)
				if dist < best_dist:
					best_dist = dist
					best_leader = buck
			if best_leader:
				d._herd_leader = best_leader
	
	if OS.is_debug_build():
		print("[Ciervos] 🔄 Restaurados %d ciervos" % deer.size())
