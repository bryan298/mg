class_name HunterState
extends WorkerState

## Cazador: busca ciervos en la zona de trabajo, los caza y lleva
## raw_meat a la cabaña. hide también se deposita en la cabaña
## y luego se transporta al almacén como material.

const HUNT_DURATION: float  = 5.0   # tiempo de caza al llegar junto al ciervo
const HUNT_DAMAGE:   float  = 100.0  # daño instantáneo — mata al ciervo

var _current_deer: CharacterBody3D = null  # referencia al ciervo objetivo

# --- Overrides de identidad ---
func _get_resource_key()         -> String: return "raw_meat"
func _get_emoji()                -> String: return "🏹"
func _get_skill_id()             -> String: return "hunter"
func _get_default_max()          -> int:    return 20
func _get_walk_timeout()         -> float:  return 45.0
func _get_work_radius()          -> float:  return 30.0
func _get_transport_threshold()  -> int:    return 6

func _get_search_enum()  -> int: return villager.State.HUNTER_SEARCH
func _get_walk_enum()    -> int: return villager.State.HUNTER_WALK
func _get_action_enum()  -> int: return villager.State.HUNTER_HUNT
func _get_return_enum()  -> int: return villager.State.HUNTER_RETURN

func _get_search_name()  -> String: return "HUNTER_SEARCH"
func _get_walk_name()    -> String: return "HUNTER_WALK"
func _get_action_name()  -> String: return "HUNTER_HUNT"
func _get_return_name()  -> String: return "HUNTER_RETURN"

func _get_no_resource_alert()  -> String: return "🦌🐺 Sin presas en la zona — reubica el área de trabajo (🎯)"
func _get_hut_full_alert()     -> String: return "⚠️ Cabaña del cazador llena — construye un Almacén"
func _get_no_storage_alert()   -> String: return "⚠️ Construye un Almacén para guardar la carne"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó 🥩×%d en la despensa" % [villager.villager_name, deposited]

# --- Limpieza al salir ---
func _worker_exit_cleanup() -> void:
	_current_deer = null

# --- Buscar presa (ciervo o lobo) mas cercana en el radio de trabajo ---
func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	var best_prey: CharacterBody3D = null
	var best_dist: float = _get_work_radius()

	# Buscar ciervos
	var deer_list = villager.get_tree().get_nodes_in_group("deer")
	for d in deer_list:
		if not is_instance_valid(d): continue
		if not d.get("is_alive"): continue
		if not d.is_alive: continue
		var dist: float = d.global_position.distance_to(work_pos)
		if dist < best_dist:
			best_dist = dist
			best_prey = d

	# Buscar lobos (el cazador tambien caza lobos)
	var wolf_list = villager.get_tree().get_nodes_in_group("wolves")
	for wf in wolf_list:
		if not is_instance_valid(wf): continue
		if not wf.get("is_alive"): continue
		if not wf.is_alive: continue
		var dist: float = wf.global_position.distance_to(work_pos)
		if dist < best_dist:
			best_dist = dist
			best_prey = wf

	if best_prey == null:
		return false

	_current_deer = best_prey
	villager._target_pos = best_prey.global_position
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	return true

# --- Validar que el ciervo siga vivo mientras caminamos ---
func _validate_walk_target() -> bool:
	if not is_instance_valid(_current_deer) or not _current_deer.is_alive:
		_current_deer = null
		return false
	# Actualizar posición objetivo en movimiento (ciervo puede moverse)
	villager._target_pos = _current_deer.global_position
	return true

# --- Acción de caza: espera HUNT_DURATION y mata al ciervo ---
func _do_work_action(delta: float) -> Dictionary:
	villager._mine_timer += delta  # reutilizamos _mine_timer del villager

	if not is_instance_valid(_current_deer) or not _current_deer.is_alive:
		_current_deer = null
		return {"amount": 0}

	if villager._mine_timer >= HUNT_DURATION:
		villager._mine_timer = 0.0

		if not is_instance_valid(_current_deer) or not _current_deer.is_alive:
			_current_deer = null
			return {"amount": 0}

		# Calcular loot segun tipo de presa
		var is_wolf: bool = _current_deer.is_in_group("wolves")
		var meat: int = 1
		var hide: int = 1
		if is_wolf:
			var wolf_type: String = str(_current_deer.get("wolf_type")) if _current_deer.get("wolf_type") != null else ""
			match wolf_type:
				"pup":   meat = 1; hide = 1
				"alpha": meat = 3; hide = 2
				_:       meat = 2; hide = 1
		else:
			var deer_type: String = str(_current_deer.get("deer_type")) if _current_deer.get("deer_type") != null else "doe"
			match deer_type:
				"fawn": meat = 1; hide = 1
				"doe":  meat = 2; hide = 1
				"buck": meat = 3; hide = 2

		# Matar a la presa (usa sistema nativo de dano)
		var prey_label: String = "lobo" if is_wolf else "ciervo"
		_current_deer.take_damage(HUNT_DAMAGE)
		_current_deer = null
		notify("[DEBUG] %s caza exitosa — %s eliminado" % [villager.villager_name, prey_label], "success")

		notify("🏹 %s caza: 🥩x%d + cuero×%d" % [villager.villager_name, meat, hide], "success")
		villager.gain_skill_xp("hunter", float(meat))

		return {"amount": meat, "extras": {"hide": hide}}

	return {}

# --- Depósito secundario: hide va al storehouse ---
func _find_storage(pos: Vector3):
	var bm = get_bm()
	if not bm or not bm._construction:
		return {}
	return bm._construction.find_nearest_storehouse(pos, "raw_meat")

func _deposit_to_storage(storage, amount: int) -> int:
	var key: String = "raw_meat"
	var s_stored: Dictionary = storage.stored
	var s_max: int = storage.data.get("storage", {}).get(key, 50)
	var can_fit: int = s_max - s_stored.get(key, 0)
	var deposit: int = mini(amount, can_fit)
	if deposit > 0:
		s_stored[key] = s_stored.get(key, 0) + deposit
		storage.stored = s_stored
	return deposit

# --- Transporte: cuando la cabaña tiene suficiente hide también ---
func _should_transport() -> bool:
	if super._should_transport(): return true
	var hide_stored: int = villager.workplace_ref.stored.get("hide", 0) if villager.workplace_ref else 0
	return hide_stored >= _get_transport_threshold()
