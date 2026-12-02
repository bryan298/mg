class_name HunterState
extends WorkerState

## Cazador: busca ciervos en la zona de trabajo, los caza con flechas reales
## (ArrowProjectile vía ArrowShooter) y recoge el loot del suelo.
## El daño es progresivo — el deer huye entre flechas y el cazador lo persigue.

const HUNT_INTERVAL: float = 4.0    # segundos entre cada flecha disparada
const HUNT_DAMAGE:   float = 12.0   # daño por flecha (fawn=2 flechas, doe=3, buck=5)
const SHOOT_RANGE:   float = 12.0   # distancia máxima para disparar estático
const CHASE_RANGE:   float = 16.0   # rango de persecución — sale de ACTION solo si dist > esto (histéresis)
const ABANDON_RANGE: float = 50.0   # si el deer se aleja más de esto, buscamos otra presa
const CRITICAL_THIRST: float = 15.0 # umbral de sed para interrumpir la caza
const CRITICAL_HUNGER: float = 15.0 # umbral de hambre para interrumpir la caza

var _current_deer: CharacterBody3D = null  # referencia al ciervo/lobo objetivo
var _target_pile: Node3D = null            # referencia a la pila de loot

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
	_target_pile = null

# --- Buscar presa (ciervo o lobo) mas cercana en el radio de trabajo ---
func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	
	# 1. Buscar primero loot en el suelo marcado para hunters
	var piles = villager.get_tree().get_nodes_in_group("resource_piles")
	var best_pile: Node3D = null
	var best_pile_dist: float = 9999.0 # recoger siempre las pilas de caza sin importar si se salieron del radio por centímetros
	for p in piles:
		if p.is_queued_for_deletion(): continue
		if not is_instance_valid(p): continue
		if p.get_meta("hunter_only", false):
			var dist: float = p.global_position.distance_to(work_pos)
			if dist < best_pile_dist:
				best_pile_dist = dist
				best_pile = p
	
	if best_pile:
		_target_pile = best_pile
		_current_deer = null
		villager._target_pos = best_pile.global_position
		if villager._world:
			villager._target_pos.y = villager._world.get_height(
				villager._target_pos.x, villager._target_pos.z)
		_wlog("🛡️ Encontró loot en el suelo dist=%.0fm" % best_pile_dist)
		return true

	# 2. Buscar presas vivas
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
		_wlog("🦌 Sin presas en radio %.0fm" % _get_work_radius())
		return false

	var is_wolf: bool = best_prey.is_in_group("wolves")
	var prey_label: String = "lobo" if is_wolf else "ciervo"
	_wlog("🎯 Encontró %s dist=%.0fm" % [prey_label, best_dist])
	_current_deer = best_prey
	villager._target_pos = best_prey.global_position
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	return true

# --- Validar que el ciervo siga vivo mientras caminamos ---
func _validate_walk_target() -> bool:
	if _target_pile:
		if not is_instance_valid(_target_pile) or _target_pile.get_meta("resource_amount", 0) <= 0:
			_target_pile = null
			return false
		villager._target_pos = _target_pile.global_position
		return true

	if not is_instance_valid(_current_deer) or not _current_deer.is_alive:
		_current_deer = null
		return false
	if _prey_too_far():
		_current_deer = null
		return false
	# Actualizar posición objetivo — el deer puede moverse al huir
	villager._target_pos = _current_deer.global_position
	return true

# --- Verificar si estamos en rango de disparo ---
func _is_in_attack_range() -> bool:
	if not is_instance_valid(_current_deer): return false
	var dist: float = villager.global_position.distance_to(_current_deer.global_position)
	return dist <= SHOOT_RANGE

# --- Verificar si el deer se ha ido demasiado lejos para seguirlo ---
func _prey_too_far() -> bool:
	if not is_instance_valid(_current_deer): return true
	var dist: float = villager.global_position.distance_to(_current_deer.global_position)
	return dist > ABANDON_RANGE

# --- Verificar necesidades críticas del hunter ---
func _has_critical_needs() -> bool:
	return villager.needs.thirst <= CRITICAL_THIRST or villager.needs.hunger <= CRITICAL_HUNGER

# --- Override _phase_walk para detenerse apenas esté en SHOOT_RANGE ---
func _phase_walk(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta

	# Timeout de caminata
	if _walk_timer > _get_walk_timeout():
		villager.state_timer = 1.0
		phase = Phase.SEARCH
		return null

	if _target_pile:
		if villager._arrived():
			_wlog("🚶 WALK → ACTION (llegó a loot)")
			phase = Phase.ACTION
			villager.state = _get_action_enum() as Villager3D.State
	elif is_instance_valid(_current_deer):
		# Si está cazando, pasar a ACTION tan pronto esté en rango (12m), no al llegar a 0.8m
		var dist = villager.global_position.distance_to(_current_deer.global_position)
		if dist <= SHOOT_RANGE:
			_wlog("🎯 WALK → ACTION (en rango de disparo dist=%.0fm)" % dist)
			phase = Phase.ACTION
			villager.state = _get_action_enum() as Villager3D.State
	else:
		if villager._arrived():
			_wlog("🚶 WALK → ACTION (llegó al objetivo)")
			phase = Phase.ACTION
			villager.state = _get_action_enum() as Villager3D.State

	if not _validate_walk_target():
		_wlog("⚠️ WALK → SEARCH (objetivo inválido/muerto/lejos)")
		phase = Phase.SEARCH

	return null

# --- Override de _phase_action: manejar persecución cuando el deer huye ---
func _phase_action(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO  # siempre estático en ACTION

	# Necesidades críticas → interrumpir
	if _has_critical_needs():
		_current_deer = null
		_target_pile = null
		if villager.needs.thirst <= CRITICAL_THIRST:
			var water_pos: Vector3 = villager._find_water_pos()
			if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
				water_pos = villager.home_ref.position
			villager._target_pos = water_pos
			return WaterState.new(villager)
		if villager.needs.hunger <= CRITICAL_HUNGER and villager._eat_cooldown <= 0.0:
			var eat_st = villager._try_eat()
			if eat_st != null:
				return eat_st
		return IdleState.new(villager)

	# --- MODO RECOLECTAR LOOT ---
	if _target_pile:
		if not is_instance_valid(_target_pile) or _target_pile.get_meta("resource_amount", 0) <= 0:
			_target_pile = null
			phase = Phase.SEARCH
			return null
		
		# Recogemos la pila entera y verificamos espacio
		var res: String = _target_pile.get_meta("resource_type", "")
		var amt: int = _target_pile.get_meta("resource_amount", 0)
		
		# Verificamos si podemos cargar todo
		var total_inv: int = 0
		for k in villager.inventory.keys(): total_inv += villager.inventory[k]
		var can_take: int = maxi(villager.max_carry - total_inv, 0)
		var take: int = mini(amt, can_take)
		
		if take > 0:
			villager.inventory[res] = villager.inventory.get(res, 0) + take
			amt -= take
			_target_pile.set_meta("resource_amount", amt)
			_wlog("🦴 Recogió loot: %s×%d (quedan:%d)" % [res, take, amt])
			
			var lbl = _target_pile.get_node_or_null("Label")
			if lbl and is_instance_valid(lbl):
				var icon: String = _target_pile.get_meta("pile_icon", "📦")
				lbl.text = "%s ×%d" % [icon, amt]
				
		if amt <= 0:
			_target_pile.queue_free()
			_target_pile = null
		else:
			# Si no pudimos recoger todo porque nos llenamos, nos desvinculamos de la pila
			_target_pile = null
		
		# Verificamos nuevo total para ver si vamos a casa
		var new_total_inv: int = 0
		for k in villager.inventory.keys(): new_total_inv += villager.inventory[k]
		
		# Revisar si hay otra pila del mismo venado a escasos metros
		var more_piles_nearby: bool = false
		if new_total_inv < villager.max_carry:
			var all_piles = villager.get_tree().get_nodes_in_group("resource_piles")
			for p in all_piles:
				if p.is_queued_for_deletion(): continue
				if p.get_meta("hunter_only", false) and is_instance_valid(p):
					if villager.global_position.distance_to(p.global_position) < 5.0:
						more_piles_nearby = true
						break
		
		# Regresar si estamos llenos, o si ya no hay más pilas del botín cerca
		if new_total_inv >= villager.max_carry or (new_total_inv > 0 and not more_piles_nearby):
			villager._target_pos = _get_hut_pos()
			phase = Phase.CARRY_TO_HUT
			villager.state = (_get_return_enum()) as Villager3D.State
		else:
			phase = Phase.SEARCH
			
		return null

	# --- MODO CAZAR DEER ---
	# Presa inválida → buscar otra
	if not is_instance_valid(_current_deer) or not _current_deer.is_alive:
		_wlog("💀 Presa murió/inválida → SEARCH")
		_current_deer = null
		phase = Phase.SEARCH
		return null

	# Presa demasiado lejos → abandonar
	if _prey_too_far():
		var prey_dist: float = villager.global_position.distance_to(_current_deer.global_position) if is_instance_valid(_current_deer) else -1.0
		_wlog("🏃 Presa demasiado lejos (%.0fm > %.0fm) → SEARCH" % [prey_dist, ABANDON_RANGE])
		_current_deer = null
		phase = Phase.SEARCH
		return null

	# Presa fuera de rango de persecución (histéresis: entra a 12m, sale a 16m)
	if not is_instance_valid(_current_deer): pass
	elif villager.global_position.distance_to(_current_deer.global_position) > CHASE_RANGE:
		var chase_dist: float = villager.global_position.distance_to(_current_deer.global_position)
		_wlog("🏃 Presa huyó (dist=%.0fm > %.0fm) → persiguiendo" % [chase_dist, CHASE_RANGE])
		villager._target_pos = _current_deer.global_position
		phase = Phase.WALK
		_walk_timer = 0.0
		villager.state = (_get_walk_enum()) as Villager3D.State
		return null

	# ── EN RANGO: detenerse y disparar ──
	var deer_hp_before: float = _current_deer.health if "health" in _current_deer else 999.0
	var pending_dmg: float = _current_deer.get_meta("pending_damage", 0.0)
	
	if deer_hp_before - pending_dmg <= 0.0:
		# Las flechas en el aire ya son suficientes para matarlo. Solo mirar y esperar.
		var dir: Vector3 = (_current_deer.global_position - villager.global_position)
		dir.y = 0
		if dir.length_squared() > 0.01:
			villager.rotation.y = lerp_angle(villager.rotation.y, atan2(dir.x, dir.z), delta * 5.0)
		return null
	
	villager.mine_timer += delta
	if villager.mine_timer >= HUNT_INTERVAL:
		villager.mine_timer = 0.0

		if not is_instance_valid(_current_deer) or not _current_deer.is_alive:
			_wlog("💀 Presa murió antes de disparar → SEARCH")
			_current_deer = null
			phase = Phase.SEARCH
			return null

		# Orientar hacia la presa
		var dir: Vector3 = (_current_deer.global_position - villager.global_position)
		dir.y = 0
		if dir.length_squared() > 0.01:
			villager.rotation.y = atan2(dir.x, dir.z)

		# Precisión: 70% base + skill bonus (max 85%)
		var accuracy: float = minf(0.70 + villager.get_skill_level("hunter") * 0.015, 0.85)
		var hit: bool = randf() < accuracy
		
		if hit:
			_current_deer.set_meta("pending_damage", pending_dmg + HUNT_DAMAGE)

		var shoot_dist: float = villager.global_position.distance_to(_current_deer.global_position)

		# La flecha SIEMPRE sale — si falla, se desvía del target
		var deer_ref = _current_deer  # capturar referencia para el callable
		var did_hit: bool = hit
		if villager._visual:
			villager._visual.play_shot_arrow(
				func(): 
					if not is_instance_valid(deer_ref): return
					if did_hit and deer_ref.is_alive:
						ArrowShooter.shoot(villager, deer_ref, HUNT_DAMAGE, villager)
					else:
						# Flecha desviada — sale pero no apunta al target directo
						var miss_offset := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
						var miss_pos: Vector3 = deer_ref.global_position + miss_offset
						ArrowShooter.shoot_miss(villager, miss_pos, HUNT_DAMAGE, villager)
			)
		else:
			if hit:
				ArrowShooter.shoot(villager, _current_deer, HUNT_DAMAGE, villager)
			else:
				var miss_offset := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
				var miss_pos: Vector3 = _current_deer.global_position + miss_offset
				ArrowShooter.shoot_miss(villager, miss_pos, HUNT_DAMAGE, villager)

		var is_wolf: bool = _current_deer.is_in_group("wolves")
		var prey_label: String = "lobo" if is_wolf else "ciervo"
		if hit:
			_wlog("🏹 DISPARO ✅ HIT → %s (hp:%.0f→? dmg:%.0f) dist=%.0fm acc=%.0f%%" % [
				prey_label, deer_hp_before, HUNT_DAMAGE, shoot_dist, accuracy * 100])
			notify("🏹 %s dispara al %s" % [villager.villager_name, prey_label], "info")
		else:
			_wlog("🏹 DISPARO ❌ MISS → %s dist=%.0fm acc=%.0f%%" % [
				prey_label, shoot_dist, accuracy * 100])
			notify("🏹 %s falla el tiro al %s" % [villager.villager_name, prey_label], "info")
		villager.gain_skill_xp("hunter", 0.5)

	return null  # Permanecer en ACTION

# --- Acción base (no se usa — sobreescrita por _phase_action arriba) ---
func _do_work_action(_delta: float) -> Dictionary:
	return {}


# --- Depósito: raw_meat → granary (es comida), hide → storehouse ---
func _find_storage(pos: Vector3):
	var bm = get_bm()
	if not bm or not bm._construction:
		return {}
	# raw_meat es food → granary; hide es material → storehouse
	var key: String = _get_resource_key()
	if key in ResourceManager.FOOD_TYPES:
		return bm._construction.find_nearest_granary(pos)
	return bm._construction.find_nearest_storehouse(pos, key)

# --- Transporte: cuando la cabaña tiene suficiente hide también ---
func _should_transport() -> bool:
	if super._should_transport(): return true
	var hide_stored: int = villager.workplace_ref.stored.get("hide", 0) if villager.workplace_ref else 0
	return hide_stored >= _get_transport_threshold()
