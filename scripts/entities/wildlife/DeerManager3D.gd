extends Node

## DeerManager3D — Gestiona zonas de ciervos estilo Manor Lords.
## Los ciervos spawnean y viven alrededor de zonas fijas generadas
## por WorldGenerator3D, con un ResourceMarker3D visible en el mapa.

const DEER_SCRIPT = preload("res://scripts/entities/wildlife/Deer3D.gd")
const _MarkerScene = preload("res://scripts/world/resources/ResourceMarker3D.gd")

var _world: Node3D = null
var _gm: Node = null
var _tracker: Node = null
var _initialized: bool = false

## ── Ciervos vivos ────────────────────────────────────────────────
var deer: Array[CharacterBody3D] = []
var _deer_pool: Array[CharacterBody3D] = []

## ── Zonas de spawn ──────────────────────────────────────────────
var _zones: Array[Dictionary] = []
var _zone_markers: Array[Node3D] = []

## ── Configuración por calidad ───────────────────────────────────
## Máximo de venados VIVOS a la vez por zona
const QUALITY_MAX_ALIVE: Dictionary = {
	1: 3,
	2: 4,
	3: 5,
}

## Presupuesto TOTAL de spawns por estación por zona (calidad 1)
## Una vez agotado, no nacen más hasta la siguiente estación
const SEASON_BUDGET_BASE: Dictionary = {
	0: 15,    # Primavera — reproducción alta
	1: 12,    # Verano — estable
	2: 8,     # Otoño — migración parcial
	3: 5,     # Invierno — escasez severa
}
## Bonus de budget por nivel de calidad extra (calidad 2 = +4, calidad 3 = +8)
const QUALITY_BUDGET_BONUS: int = 4

const MAX_GLOBAL_DEER: int = 5         # tope absoluto de venados vivos en todo el mapa
const SPAWN_RADIUS: float = 25.0       # Radio alrededor del centro de la zona
const SPAWN_INTERVAL: float = 120.0    # Segundos entre intentos de respawn
const CLEANUP_INTERVAL: float = 2.0
const MAX_POOL_SIZE: int = 8

## ── LOD ─────────────────────────────────────────────────────────
const DEER_LOD_DIST: float = 80.0
const DEER_LOD_INTERVAL: float = 1.0

## ── Timers ──────────────────────────────────────────────────────
var _spawn_timer: float = 10.0
var _cleanup_timer: float = 2.0
var _deer_lod_timer: float = 0.0

# ══════════════════════════════════════════════════════════════════
# INICIALIZACIÓN
# ══════════════════════════════════════════════════════════════════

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

func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true

	if not _world:
		var svc = get_node_or_null("/root/Services")
		if svc:
			svc.inject(self, {"_world": "world_generator"})
		if not _world:
			_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")

	if _world and _world.has_method("get_deer_zones"):
		_initialize_zones()

	if _gm:
		_gm.connect("season_changed", _on_season_changed)

func _initialize_zones() -> void:
	"""Tomar zonas del WorldGenerator y poblar con ciervos iniciales."""
	var raw_zones: Array[Dictionary] = _world.get_deer_zones()

	for i in raw_zones.size():
		var zone: Dictionary = raw_zones[i]
		var quality: int = zone.get("quality", 1)
		var max_alive: int = QUALITY_MAX_ALIVE.get(quality, 3)
		var season: int = _gm.season if _gm else 1
		var budget: int = _get_season_budget(quality, season)

		var zone_data: Dictionary = {
			"center": zone["center"],
			"quality": quality,
			"island_id": zone.get("island_id", 0),
			"max_alive": max_alive,
			"season_budget": budget,
			"season_spawned": 0,  # cuántos han nacido esta estación
		}
		_zones.append(zone_data)

		# Spawn inicial: 2 venados por zona (conservador)
		var initial_count: int = mini(2, max_alive)
		for _d in range(initial_count):
			_try_spawn_deer_in_zone(i)

	_create_deer_markers()



# ══════════════════════════════════════════════════════════════════
# SPAWN
# ══════════════════════════════════════════════════════════════════

func _try_spawn_deer_in_zone(zone_idx: int) -> void:
	"""Spawnea un ciervo dentro del radio de la zona indicada."""
	if zone_idx < 0 or zone_idx >= _zones.size(): return

	# Tope global: no spawnear si ya hay demasiados venados vivos
	if deer.size() >= MAX_GLOBAL_DEER: return

	var zone: Dictionary = _zones[zone_idx]
	var zone_center: Vector3 = zone["center"]
	var max_alive: int = zone.get("max_alive", 3)
	var budget: int = zone.get("season_budget", 10)
	var spawned: int = zone.get("season_spawned", 0)

	# Presupuesto de estación agotado — no más venados hasta próxima estación
	if spawned >= budget: return

	# Contar ciervos vivos en esta zona
	var alive_in_zone: int = _count_deer_in_zone(zone_idx)
	if alive_in_zone >= max_alive: return

	for _attempt in range(15):
		var angle: float = randf() * TAU
		var dist: float = randf_range(5.0, SPAWN_RADIUS)
		var pos := Vector3(
			zone_center.x + cos(angle) * dist,
			0,
			zone_center.z + sin(angle) * dist
		)

		# Validar agua
		if _world and _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
			continue

		# Ajustar Y al terreno
		if _world:
			pos.y = _world.get_height(pos.x, pos.z)

		# Evitar lobos cercanos
		var too_close_wolf: bool = false
		if _tracker:
			var wolf = _tracker.get_nearest(pos, 15.0, "wolves")
			too_close_wolf = wolf != null
		else:
			var wolves = get_tree().get_nodes_in_group("wolves")
			for w in wolves:
				if is_instance_valid(w) and w.global_position.distance_to(pos) < 15.0:
					too_close_wolf = true
					break
		if too_close_wolf: continue

		# Determinar tipo — en primavera más fawns
		var season: int = _gm.season if _gm else 1
		var roll: float = randf()
		var new_type: String = "buck"
		if season == 0:  # Primavera: 50% fawn, 35% doe, 15% buck
			if roll < 0.50:
				new_type = "fawn"
			elif roll < 0.85:
				new_type = "doe"
		else:  # otras estaciones: 30% fawn, 45% doe, 25% buck
			if roll < 0.30:
				new_type = "fawn"
			elif roll < 0.75:
				new_type = "doe"

		# Object pooling
		var d: CharacterBody3D = _get_from_pool(new_type)
		if d == null:
			d = CharacterBody3D.new()
			d.set_script(DEER_SCRIPT)
			d.set("deer_type", new_type)
			add_child(d)

		d.global_position = pos
		d.set_meta("deer_zone_idx", zone_idx)
		deer.append(d)

		# Incrementar contador de spawns de esta estación
		_zones[zone_idx]["season_spawned"] = spawned + 1

		# Asignar líder de manada
		if new_type in ["doe", "fawn"]:
			_assign_herd_leader(d, pos)
		return

func _get_from_pool(new_type: String) -> CharacterBody3D:
	"""Obtener un ciervo reciclado del pool."""
	while not _deer_pool.is_empty():
		var candidate = _deer_pool.pop_back()
		if is_instance_valid(candidate):
			candidate.visible = true
			candidate.set_physics_process(true)
			candidate.set_process(true)
			candidate.collision_layer = 8
			candidate.scale = Vector3.ONE
			if candidate.has_node("NavigationAgent3D"):
				candidate.get_node("NavigationAgent3D").target_position = candidate.global_position
			if candidate.has_method("reset"):
				candidate.reset(new_type)
			return candidate
	return null

func _assign_herd_leader(d: CharacterBody3D, pos: Vector3) -> void:
	"""Buscar el buck más cercano como líder de manada."""
	var best_leader: Node = null
	var best_dist: float = 50.0
	for other in deer:
		if not is_instance_valid(other) or not other.is_alive: continue
		if other.deer_type != "buck": continue
		var d_dist: float = pos.distance_to(other.global_position)
		if d_dist < best_dist:
			best_dist = d_dist
			best_leader = other
	if best_leader:
		d._herd_leader = best_leader

func _count_deer_in_zone(zone_idx: int) -> int:
	"""Contar ciervos vivos asignados a una zona."""
	var count: int = 0
	for d in deer:
		if not is_instance_valid(d) or not d.is_alive: continue
		if d.get_meta("deer_zone_idx", -1) == zone_idx:
			count += 1
	return count

func _get_season_budget(quality: int, season: int) -> int:
	"""Presupuesto total de spawns para una zona esta estación."""
	var base: int = SEASON_BUDGET_BASE.get(season, 10)
	var bonus: int = (quality - 1) * QUALITY_BUDGET_BONUS
	return base + bonus

# ══════════════════════════════════════════════════════════════════
# LOOP PRINCIPAL
# ══════════════════════════════════════════════════════════════════

func _process(delta: float) -> void:
	if not _initialized: return
	if _gm and _gm.game_speed <= 0.0: return

	# ── Cleanup de muertos ────────────────────────────────────────
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = CLEANUP_INTERVAL
		_cleanup_dead_deer()

	# ── Respawn periódico ─────────────────────────────────────────
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		_respawn_in_zones()

	# ── LOD ───────────────────────────────────────────────────────
	_deer_lod_timer -= delta
	if _deer_lod_timer <= 0.0:
		_deer_lod_timer = DEER_LOD_INTERVAL
		_update_deer_lod()

func _cleanup_dead_deer() -> void:
	"""Mover ciervos muertos al pool o liberar."""
	var alive: Array[CharacterBody3D] = []
	for d in deer:
		if is_instance_valid(d) and d.is_alive:
			alive.append(d)
		elif is_instance_valid(d) and not d.is_alive:
			d.visible = false
			d.set_physics_process(false)
			d.set_process(false)
			d.collision_layer = 0
			d.velocity = Vector3.ZERO
			if d not in _deer_pool:
				if _deer_pool.size() < MAX_POOL_SIZE:
					_deer_pool.append(d)
				else:
					d.queue_free()
	deer = alive

func _respawn_in_zones() -> void:
	"""Intentar respawnear en zonas que tengan presupuesto disponible."""
	for i in _zones.size():
		var alive: int = _count_deer_in_zone(i)
		var max_alive: int = _zones[i].get("max_alive", 3)
		var budget: int = _zones[i].get("season_budget", 10)
		var spawned: int = _zones[i].get("season_spawned", 0)
		if alive < max_alive and spawned < budget:
			_try_spawn_deer_in_zone(i)

func _update_deer_lod() -> void:
	"""Degradar ciervos lejanos a procesamiento reducido."""
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam: return
	var cam_pos: Vector3 = cam.global_position
	var lod_dist_sq: float = DEER_LOD_DIST * DEER_LOD_DIST

	for d in deer:
		if not is_instance_valid(d) or not d.is_alive: continue
		var dist_sq: float = cam_pos.distance_squared_to(d.global_position)

		# Antes se apagaba el proceso físico de los lejanos y se revisaba una vez por
		# segundo: quedaban congelados segundos enteros. Ahora siguen procesando y el
		# propio ciervo espacia su IA (far_lod).
		if not d.is_physics_processing():
			d.set_physics_process(true)
		if dist_sq > lod_dist_sq:
			if d.visible: d.visible = false
			d.far_lod = true
		else:
			if not d.visible: d.visible = true
			d.far_lod = false

# ══════════════════════════════════════════════════════════════════
# ESTACIONES
# ══════════════════════════════════════════════════════════════════

func _on_season_changed(new_season: int, _old_season: int) -> void:
	"""Resetear presupuestos al cambiar de estación."""
	for i in _zones.size():
		var quality: int = _zones[i].get("quality", 1)
		_zones[i]["season_budget"] = _get_season_budget(quality, new_season)
		_zones[i]["season_spawned"] = 0  # resetear contador
	if OS.is_debug_build():
		var total_budget: int = 0
		for z in _zones: total_budget += z.get("season_budget", 0)
		print("[Ciervos] 🦌 Nueva estación %d — budget total: %d" % [new_season, total_budget])

# ══════════════════════════════════════════════════════════════════
# MARCADORES (ResourceMarker3D)
# ══════════════════════════════════════════════════════════════════

func _create_deer_markers() -> void:
	"""Crear marcadores estilo Manor Lords para zonas de ciervos."""
	for marker in _zone_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_zone_markers.clear()

	# Usar ícono de depósito como fallback, o crear un Label3D con emoji
	var deer_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/ui/icons/deposit_deer.png", "Texture2D"):
		deer_tex = ResourceLoader.load("res://assets/ui/icons/deposit_deer.png", "Texture2D", ResourceLoader.CACHE_MODE_REUSE)

	for i in _zones.size():
		var zone: Dictionary = _zones[i]
		var quality: int = zone["quality"]

		var stars: String = ""
		for _s in quality: stars += "⭐"

		if deer_tex:
			var marker: Node3D = _MarkerScene.build(
				deer_tex,
				quality,
				stars,
				zone["center"],
				4.0
			)
			marker.name = "DeerZoneMarker_%d" % i
			marker.add_to_group("deer_markers")
			add_child(marker)
			_zone_markers.append(marker)
		else:
			# Fallback: Label3D con emoji de ciervo
			var marker := Node3D.new()
			marker.name = "DeerZoneMarker_%d" % i
			marker.position = zone["center"] + Vector3(0, 4.0, 0)

			var lbl := Label3D.new()
			lbl.text = "🦌 %s" % stars
			lbl.font_size = 32
			lbl.pixel_size = 0.006
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.no_depth_test = true
			lbl.modulate = Color(1, 1, 1, 0.85)
			lbl.outline_size = 6
			lbl.outline_modulate = Color(0, 0, 0, 0.7)
			marker.add_child(lbl)

			marker.add_to_group("deer_markers")
			add_child(marker)
			_zone_markers.append(marker)

# ══════════════════════════════════════════════════════════════════
# API PÚBLICA
# ══════════════════════════════════════════════════════════════════

func get_deer_count() -> int:
	return deer.size()

func get_zone_count() -> int:
	return _zones.size()

func get_zone_info(zone_idx: int) -> Dictionary:
	"""Info de una zona para el HUD."""
	if zone_idx < 0 or zone_idx >= _zones.size(): return {}
	var z: Dictionary = _zones[zone_idx]
	var alive: int = _count_deer_in_zone(zone_idx)
	return {
		"center": z["center"],
		"quality": z["quality"],
		"quality_stars": "⭐".repeat(z["quality"]),
		"alive": alive,
		"max_alive": z.get("max_alive", 3),
		"season_budget": z.get("season_budget", 0),
		"season_spawned": z.get("season_spawned", 0),
		"budget_remaining": z.get("season_budget", 0) - z.get("season_spawned", 0),
		"fill_percent": int(float(alive) / float(z.get("max_alive", 3)) * 100) if z.get("max_alive", 3) > 0 else 0,
	}

func get_nearest_zone_center(world_pos: Vector3) -> Vector3:
	"""Retorna el centro de la zona de ciervos más cercana."""
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = INF
	for zone in _zones:
		var d: float = zone["center"].distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best_pos = zone["center"]
	return best_pos

# ══════════════════════════════════════════════════════════════════
# SERIALIZACIÓN
# ══════════════════════════════════════════════════════════════════

func serialize() -> Array:
	"""Guardar ciervos vivos (posición, tipo, health, zona)."""
	var result: Array = []
	for d in deer:
		if not is_instance_valid(d) or not d.is_alive: continue
		result.append({
			"type": d.deer_type,
			"health": d.health,
			"px": d.global_position.x,
			"py": d.global_position.y,
			"pz": d.global_position.z,
			"zone_idx": d.get_meta("deer_zone_idx", 0),
		})
	return result

func deserialize(data: Array) -> void:
	"""Restaurar ciervos desde save."""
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
		d.set_meta("deer_zone_idx", entry.get("zone_idx", 0))
		deer.append(d)

	# Re-asignar líderes de manada
	var bucks: Array = deer.filter(func(d): return d.deer_type == "buck" and d.is_alive)
	for d in deer:
		if d.deer_type in ["doe", "fawn"]:
			_assign_herd_leader(d, d.global_position)
