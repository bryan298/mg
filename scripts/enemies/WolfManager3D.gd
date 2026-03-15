extends Node
## ═══════════════════════════════════════════════════════════
##  WolfManager3D.gd — Spawner estacional de lobos
##  Primavera: pocos. Verano: moderado. Otoño: crece.
##  Invierno: máximo, más alfas, más agresivos.
## ═══════════════════════════════════════════════════════════

const WOLF_SCRIPT = preload("res://scripts/enemies/Wolf3D.gd")

var dens: Array[Dictionary] = [] # {position, wolves, max_wolves, base_max}
var _world: Node3D = null
var _gm: Node = null
var _wolf_pool: Array[CharacterBody3D] = [] # Pool de lobos reciclables

var _spawn_timer: float = 30.0 # Primer check a los 30s

const DEN_MIN_DIST_FROM_CAMP: float = 70.0
const DEN_MAX_DIST_FROM_CAMP: float = 120.0
const MAX_DENS: int = 3

# ── Lobos base por guarida según estación ────────────────────
# season 0=Primavera, 1=Verano, 2=Otoño, 3=Invierno
const SEASON_PACK_SIZE: Dictionary = {
	0: {"min": 2, "max": 3}, # Primavera — manadas pequeñas, lobos activos pero pocos
	1: {"min": 2, "max": 4}, # Verano — moderado
	2: {"min": 4, "max": 6}, # Otoño — crecen las manadas
	3: {"min": 6, "max": 9}, # Invierno — máxima amenaza, hambre extrema
}

# Intervalo de respawn según estación (segundos)
const SEASON_SPAWN_INTERVAL: Dictionary = {
	0: 120.0, # Primavera — lento
	1: 90.0, # Verano — moderado
	2: 60.0, # Otoño — más frecuente
	3: 35.0, # Invierno — muy frecuente
}

# Probabilidad de respawn (0.0-1.0) por estación
const SEASON_RESPAWN_CHANCE: Dictionary = {
	0: 0.15,
	1: 0.25,
	2: 0.45,
	3: 0.80,
}

# Proporción de alfas y cachorros por estación
# [alfa_chance, pup_chance, resto=normal]
const SEASON_WOLF_COMPOSITION: Dictionary = {
	0: {"alpha": 0.10, "pup": 0.40}, # Primavera: muchos cachorros nacen
	1: {"alpha": 0.12, "pup": 0.25}, # Verano: equilibrado
	2: {"alpha": 0.18, "pup": 0.15}, # Otoño: más alfas
	3: {"alpha": 0.25, "pup": 0.08}, # Invierno: principalmente adultos y alfas
}


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_world = svc.world_generator
		_gm = svc.game_manager
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")

	if _gm:
		_gm.connect("season_changed", _on_season_changed)

	if _world:
		_create_dens()


func _create_dens() -> void:
	# Bug fix: usar posición REAL del campamento, NO el centro del mapa
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else null
	if not bm:
		bm = get_node_or_null("/root/Main/BuildingManager")
	if not bm:
		bm = get_tree().get_first_node_in_group("building_manager")
	
	var camp_pos: Vector3 = Vector3.ZERO
	if bm and bm.has_method("get_camp_pos"):
		camp_pos = bm.get_camp_pos()
	elif _world:
		camp_pos = _world.get_center()
	
	var season: int = _gm.season if _gm else 1

	for _i in range(MAX_DENS):
		for _attempt in range(25):
			var angle: float = randf() * TAU
			var dist: float = randf_range(DEN_MIN_DIST_FROM_CAMP, DEN_MAX_DIST_FROM_CAMP)
			var pos := Vector3(
				camp_pos.x + cos(angle) * dist,
				0,
				camp_pos.z + sin(angle) * dist
			)

			if _world.is_water_at(pos.x, pos.z):
				continue

			pos.y = _world.get_height(pos.x, pos.z)

			# Verificar distancia mínima contra TODOS los edificios del jugador
			var too_close_to_buildings: bool = false
			if bm:
				for building in bm.placed_buildings:
					var bpos: Vector3 = building.get("position", Vector3.ZERO)
					if bpos.distance_to(pos) < DEN_MIN_DIST_FROM_CAMP * 0.7:
						too_close_to_buildings = true
						break
			if too_close_to_buildings: continue

			# Verificar distancia mínima entre guaridas
			var too_close: bool = false
			for den in dens:
				if den["position"].distance_to(pos) < 25.0:
					too_close = true
					break
			if too_close: continue

			var pack_range: Dictionary = SEASON_PACK_SIZE[season]
			var base_max: int = randi_range(pack_range["min"], pack_range["max"])

			dens.append({
				"position": pos,
				"wolves": [] as Array[CharacterBody3D],
				"max_wolves": base_max,
				"base_max": base_max, # Guardar base para ajustar por estación
			})

			_create_den_visual(pos)
			break

	if OS.is_debug_build():
		print("[Lobos] 🐺 %d guaridas creadas (Estación %d)" % [dens.size(), season])

	# Spawn inicial según estación actual
	for den in dens:
		_spawn_initial_pack(den, season)


func _create_den_visual(pos: Vector3) -> void:
	var den_node := Node3D.new()
	den_node.position = pos

	# Usar modelo GLB si existe
	var model_path: String = "res://assets/structures/wolf_den.glb"
	if ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			model.scale = Vector3.ONE * 0.6
			den_node.add_child(model)
	else:
		# Fallback: piedras procedurales
		for j in range(5):
			var rock := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = randf_range(0.25, 0.55)
			rock.mesh = mesh
			var angle: float = j * TAU / 5.0
			rock.position = Vector3(cos(angle) * 0.7, mesh.radius * 0.5, sin(angle) * 0.7)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.2, 0.18, 0.16)
			rock.material_override = mat
			den_node.add_child(rock)

	# Etiqueta
	var lbl := Label3D.new()
	lbl.name = "DenLabel"
	lbl.text = "🐺 Guarida"
	lbl.position.y = 1.8
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1, 0.5, 0.5, 0.65)
	lbl.no_depth_test = true
	den_node.add_child(lbl)

	add_child(den_node)


func _spawn_wolf_at_den(den: Dictionary, wolf_type: String = "normal") -> void:
	if den["wolves"].size() >= den["max_wolves"]: return

	var wolf: CharacterBody3D = null
	
	# Bug #32 fix: solo reciclar lobos del MISMO tipo para preservar modelo visual
	var pool_match_idx: int = -1
	for i in range(_wolf_pool.size()):
		if is_instance_valid(_wolf_pool[i]) and _wolf_pool[i].wolf_type == wolf_type:
			pool_match_idx = i
			break
	
	if pool_match_idx >= 0:
		wolf = _wolf_pool[pool_match_idx]
		_wolf_pool.remove_at(pool_match_idx)
		wolf.visible = true
		wolf.set_physics_process(true)
		wolf.set_process(true)
		wolf.set("is_alive", true)
		wolf.set("wolf_type", wolf_type)
		wolf.set("state", 0) # IDLE
		wolf.den_pos = den["position"]
		wolf.collision_layer = 4
		wolf.scale = Vector3.ONE # Reiniciar escala (se hizo 0 al morir)
		# Reiniciar stats según tipo (Bug #81 fix: alineados con Wolf3D._ready())
		match wolf_type:
			"pup": wolf.health = 30.0; wolf.max_health = 30.0; wolf.speed = 2.0; wolf.damage = 4.0
			"normal": wolf.health = 60.0; wolf.max_health = 60.0; wolf.speed = 2.5; wolf.damage = 8.0
			"alpha": wolf.health = 100.0; wolf.max_health = 100.0; wolf.speed = 3.0; wolf.damage = 12.0
		# Reiniciar timers y cache
		wolf._chase_timer = 0.0
		wolf._detect_timer = 0.0
		wolf._cached_prey = null
		wolf._target = null
		wolf._howl_cooldown = 0.0
		wolf._attack_cooldown = 0.0
		wolf._state_timer = randf_range(2.0, 5.0)
		wolf._roam_timer = randf_range(3.0, 8.0)
		# Bug #10 fix: reiniciar variables de IA avanzada
		wolf._stalk_pause_timer = 0.0
		wolf._circle_angle = 0.0
		wolf._circle_direction = [-1.0, 1.0][randi() % 2]
		wolf._attack_lunge = false
		wolf._lunge_timer = 0.0
		wolf._bite_retreat_timer = 0.0
	else:
		# Crear nuevo solo si el pool está vacío
		wolf = CharacterBody3D.new()
		wolf.set_script(WOLF_SCRIPT)
		wolf.set("wolf_type", wolf_type)
		wolf.den_pos = den["position"]
		add_child(wolf)

	wolf.global_position = den["position"] + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	if _world:
		wolf.global_position.y = _world.get_height(wolf.global_position.x, wolf.global_position.z)
	# BUG-N4 fix: asegurar que el lobo esté en el grupo "wolves" al spawnearlo
	if not wolf.is_in_group("wolves"):
		wolf.add_to_group("wolves")
	
	den["wolves"].append(wolf)


func _spawn_initial_pack(den: Dictionary, season: int) -> void:
	"""Crear la manada inicial según la composición estacional."""
	var pack_size: int = den["max_wolves"]
	var comp: Dictionary = SEASON_WOLF_COMPOSITION[season]
	var types: Array[String] = []

	# Siempre al menos 1 alfa
	types.append("alpha")

	# Rellenar según composición estacional
	while types.size() < pack_size:
		var roll: float = randf()
		if roll < comp["pup"]:
			types.append("pup")
		elif roll < comp["pup"] + comp["alpha"] and types.count("alpha") < 2:
			types.append("alpha")
		else:
			types.append("normal")

	for wtype in types:
		_spawn_wolf_at_den(den, wtype)

	if OS.is_debug_build():
		print("[Lobos] 🐺 Manada spawneada (%d lobos): %s" % [types.size(), str(types)])


func _process(delta: float) -> void:
	if _gm and _gm.game_speed <= 0.0: return

	# ── Check estacional del intervalo de spawn ──
	var season: int = _gm.season if _gm else 1
	var spawn_interval: float = SEASON_SPAWN_INTERVAL[season]

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		_respawn_wolves_seasonal(season)
		# Reciclar lobos muertos al pool (antes: cada frame, ahora: cada spawn interval)
		_recycle_dead_wolves()


func _recycle_dead_wolves() -> void:
	const MAX_POOL_SIZE: int = 10 # Bug #48 fix: limitar pool para evitar memory leak
	for den in dens:
		var alive: Array[CharacterBody3D] = []
		for w in den["wolves"]:
			if is_instance_valid(w) and w.is_alive:
				alive.append(w)
			elif is_instance_valid(w) and not w.is_alive:
				# Reciclar al pool en vez de destruir
				w.visible = false
				w.set_physics_process(false)
				w.set_process(false)
				w.collision_layer = 0
				w.velocity = Vector3.ZERO
				# BUG-N4 fix: remover del grupo para que EntityTracker no lo procese
				if w.is_in_group("wolves"):
					w.remove_from_group("wolves")
				if w not in _wolf_pool:
					if _wolf_pool.size() < MAX_POOL_SIZE:
						_wolf_pool.append(w)
					else:
						w.queue_free() # Pool lleno → destruir definitivamente
		den["wolves"] = alive


func _respawn_wolves_seasonal(season: int) -> void:
	"""Respawn con probabilidad y composición según estación."""
	var spawn_chance: float = SEASON_RESPAWN_CHANCE[season]
	var comp: Dictionary = SEASON_WOLF_COMPOSITION[season]
	var spawned_total: int = 0

	for den in dens:
		# Actualizar max_wolves según la estación actual
		var pack_range: Dictionary = SEASON_PACK_SIZE[season]
		den["max_wolves"] = den["base_max"]
		# En invierno, las guaridas pueden crecer más allá de su tamaño base
		if season == 3:
			den["max_wolves"] = min(den["base_max"] + 3, pack_range["max"])

		var slots_free: int = den["max_wolves"] - den["wolves"].size()
		if slots_free <= 0: continue

		# Intentar rellenar cada slot vacío
		for _slot in range(slots_free):
			if randf() > spawn_chance: continue

			var roll: float = randf()
			var wtype: String = "normal"
			if roll < comp["alpha"] and _count_alphas_in_den(den) < 1:
				wtype = "alpha"
			elif roll < comp["alpha"] + comp["pup"]:
				wtype = "pup"

			_spawn_wolf_at_den(den, wtype)
			spawned_total += 1

	if spawned_total > 0:
		var msg: String
		match season:
			3: msg = "❄️ El invierno atrae más lobos (+%d)" % spawned_total
			2: msg = "🍂 Los lobos se preparan para el invierno (+%d)" % spawned_total
			_: msg = "🐺 Nuevos lobos en las guaridas (+%d)" % spawned_total
		if _gm:
			_gm.game_notification.emit( msg, "warning" if season == 3 else "info")

	if OS.is_debug_build():
		print("[Lobos] 🔄 Estación %s — %d lobos respawneados" % [["Primavera", "Verano", "Otoño", "Invierno"][season], spawned_total])


func _on_season_changed(new_season: int, _old_season: int) -> void:
	"""Cuando cambia la estación: ajustar manadas y notificar."""
	var season_names: Array = ["🌿 Primavera", "🌻 Verano", "🍂 Otoño", "❄️ Invierno"]
	if OS.is_debug_build():
		print("[Lobos] 🌍 Nueva estación: %s" % season_names[new_season])

	# En invierno: spawn inmediato de refuerzos
	if new_season == 3:
		_respawn_wolves_seasonal(3)
		if _gm:
			_gm.game_notification.emit(
				"❄️🐺 El invierno despierta a los lobos... ¡Ten cuidado!", "danger")

	# En primavera: los cachorros nacen (spawn de pups)
	elif new_season == 0:
		for den in dens:
			if den["wolves"].size() < den["max_wolves"]:
				_spawn_wolf_at_den(den, "pup")
				_spawn_wolf_at_den(den, "pup")
		if _gm:
			_gm.game_notification.emit(
				"🌿🐺 Los cachorros han nacido en las guaridas", "info")


func _count_alphas_in_den(den: Dictionary) -> int:
	var count: int = 0
	for w in den["wolves"]:
		if is_instance_valid(w) and w.is_alive and w.wolf_type == "alpha":
			count += 1
	return count


func get_wolf_count() -> int:
	var total: int = 0
	for den in dens:
		total += den["wolves"].size()
	return total


## ═══════════════════════════════════════════════════════════
##  SAVE / LOAD
## ═══════════════════════════════════════════════════════════

func serialize() -> Dictionary:
	"""Guardar guaridas y lobos vivos."""
	var dens_data: Array = []
	for den in dens:
		var wolves_data: Array = []
		for w in den["wolves"]:
			if is_instance_valid(w) and w.is_alive:
				wolves_data.append({
					"type": w.wolf_type,
					"health": w.health,
					"px": w.global_position.x,
					"py": w.global_position.y,
					"pz": w.global_position.z,
				})
		dens_data.append({
			"px": den["position"].x,
			"py": den["position"].y,
			"pz": den["position"].z,
			"max_wolves": den["max_wolves"],
			"base_max": den["base_max"],
			"wolves": wolves_data,
		})
	return {"dens": dens_data}


func deserialize(data: Dictionary) -> void:
	"""Restaurar guaridas y lobos desde save."""
	# Limpiar lobos existentes (spawneados por _ready)
	for den in dens:
		for w in den["wolves"]:
			if is_instance_valid(w):
				w.queue_free()
		den["wolves"].clear()
	dens.clear()
	# Limpiar guaridas visuales (hijas directas tipo Node3D)
	for child in get_children():
		if child is CharacterBody3D or child is Node3D:
			child.queue_free()
	_wolf_pool.clear()
	
	var dens_data: Array = data.get("dens", [])
	for den_d in dens_data:
		var pos := Vector3(den_d.get("px", 0), den_d.get("py", 0), den_d.get("pz", 0))
		var den: Dictionary = {
			"position": pos,
			"wolves": [] as Array[CharacterBody3D],
			"max_wolves": den_d.get("max_wolves", 3),
			"base_max": den_d.get("base_max", 3),
		}
		dens.append(den)
		_create_den_visual(pos)
		
		# Restaurar lobos
		var wolves_data: Array = den_d.get("wolves", [])
		for wd in wolves_data:
			var wtype: String = wd.get("type", "normal")
			_spawn_wolf_at_den(den, wtype)
			# Aplicar posición y health
			if not den["wolves"].is_empty():
				var wolf = den["wolves"][den["wolves"].size() - 1]
				if is_instance_valid(wolf):
					wolf.global_position = Vector3(wd.get("px", pos.x), wd.get("py", pos.y), wd.get("pz", pos.z))
					wolf.health = wd.get("health", wolf.health)
	
	if OS.is_debug_build():
		print("[Lobos] 🔄 Restauradas %d guaridas con lobos" % dens.size())
