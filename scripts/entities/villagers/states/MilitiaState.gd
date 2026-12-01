class_name MilitiaState
extends VillagerState

enum MilitiaPhase {
	RALLYING,
	PATROLLING,
	ENGAGING,
	FIGHTING,
	RETREATING,
}

const RALLY_SPEED: float = 2.2
const PATROL_SPEED: float = 1.5
const ENGAGE_SPEED: float = 2.0
const RETREAT_SPEED: float = 2.5
const RETREAT_THRESHOLD: float = 25.0
const PATROL_RADIUS: float = 12.0
const DETECT_RANGE: float = 20.0
const PATROL_WAIT: float = 2.0
const ATTACK_ANIM_TIME: float = 0.4

var phase: MilitiaPhase = MilitiaPhase.RALLYING
var rally_point: Vector3 = Vector3.ZERO
var combat_target: Node = null
var _attack_timer: float = 0.0
var _patrol_timer: float = 0.0
var _scan_timer: float = 0.0
var _weapon_node: Node3D = null
var _weapon_id: String = "fists"
var _armor_id: String = "none"
var _active_tween: Tween = null

func _init(v: Villager3D, p_rally: Vector3 = Vector3.ZERO,
		p_weapon: String = "fists", p_armor: String = "none") -> void:
	super._init(v)
	rally_point = p_rally if p_rally != Vector3.ZERO else v._camp_pos
	_weapon_id = p_weapon
	_armor_id = p_armor

## El estandarte se movió: quien estaba formando o patrullando va al nuevo lugar;
## quien está peleando termina su pelea y después vuelve ahí.
func regroup(pos: Vector3) -> void:
	rally_point = pos
	if phase == MilitiaPhase.RALLYING or phase == MilitiaPhase.PATROLLING:
		phase = MilitiaPhase.RALLYING
		villager.state = (villager.State.MILITIA_RALLYING) as Villager3D.State
		villager._target_pos = rally_point

# ── Compañías (Army) ───────────────────────────────────────────────────────

func _company() -> Dictionary:
	return Army.current.company_of(villager.villager_name) if Army.current else {}

func _slot() -> Vector3:
	return Army.current.slot_of(villager) if Army.current else rally_point

## En "mantener", nadie se aleja de su lugar más que la correa (los arqueros
## tiran desde su fila).
func _leash_broken(c: Dictionary) -> bool:
	if c.is_empty() or String(c.stance) != "mantener": return false
	var reach: float = Army.HOLD_LEASH
	if CombatData.is_ranged(_weapon_id): reach = 2.0
	return villager.global_position.distance_to(_slot()) > reach

func _face_company(c: Dictionary) -> void:
	var f: Vector2 = c.facing
	if f.length() > 0.01:
		# El modelo mira a +Z (como al caminar): look_at lo dejaba de espaldas.
		villager.rotation.y = atan2(f.x, f.y)

func get_state_name() -> String:
	match phase:
		MilitiaPhase.RALLYING: return "MILITIA_RALLYING"
		MilitiaPhase.PATROLLING: return "MILITIA_PATROLLING"
		MilitiaPhase.ENGAGING: return "MILITIA_ENGAGING"
		MilitiaPhase.FIGHTING: return "MILITIA_FIGHTING"
		MilitiaPhase.RETREATING: return "MILITIA_RETREATING"
	return "MILITIA"

func get_state_enum() -> int:
	match phase:
		MilitiaPhase.RALLYING: return villager.State.MILITIA_RALLYING
		MilitiaPhase.PATROLLING: return villager.State.MILITIA_PATROLLING
		MilitiaPhase.ENGAGING: return villager.State.MILITIA_ENGAGING
		MilitiaPhase.FIGHTING: return villager.State.MILITIA_FIGHTING
		MilitiaPhase.RETREATING: return villager.State.MILITIA_RETREATING
	return villager.State.MILITIA_RALLYING
func is_long_duration() -> bool: return true

func enter() -> void:
	phase = MilitiaPhase.RALLYING
	villager.state = (villager.State.MILITIA_RALLYING) as Villager3D.State

	villager._target_pos = rally_point
	_scan_timer = 0.0
	_attack_timer = 0.0
	_patrol_timer = 0.0
	
	_equip_weapon()
	
	var gm = villager._gm
	# Los de una compañía no avisan uno por uno: la compañía avisa una vez (Army).
	if gm and _company().is_empty():
		var weapon_data: Dictionary = CombatData.WEAPONS.get(_weapon_id, {})
		var icon: String = weapon_data.get("icon", "👊")
		gm.game_notification.emit(
			"%s %s se une a la milicia" % [icon, villager.villager_name], "info")

func exit() -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	_unequip_weapon()
	combat_target = null

func physics_update(delta: float) -> VillagerState:
	if not is_villager_valid(): return null
	if not villager.is_militia:
		return IdleState.new(villager)
	
	if villager.needs.hunger < 10.0 or villager.needs.energy < 10.0:
		villager.dismiss_militia()
		return IdleState.new(villager)
	
	if villager.needs.health < RETREAT_THRESHOLD and phase != MilitiaPhase.RETREATING:
		phase = MilitiaPhase.RETREATING
		villager.state = (villager.State.MILITIA_RETREATING) as Villager3D.State

		villager._target_pos = villager._camp_pos
		var gm = villager._gm
		if gm:
			gm.game_notification.emit(
				"🏃 %s se retira herido (❤️ %.0f)" % [villager.villager_name, villager.needs.health],
				"warning")
	
	match phase:
		MilitiaPhase.RALLYING:
			return _update_rallying(delta)
		MilitiaPhase.PATROLLING:
			return _update_patrolling(delta)
		MilitiaPhase.ENGAGING:
			return _update_engaging(delta)
		MilitiaPhase.FIGHTING:
			return _update_fighting(delta)
		MilitiaPhase.RETREATING:
			return _update_retreating(delta)
	
	return null

func _update_rallying(delta: float) -> VillagerState:
	villager._move_toward_target(delta, RALLY_SPEED)
	
	if villager._arrived():
		phase = MilitiaPhase.PATROLLING
		villager.state = (villager.State.MILITIA_PATROLLING) as Villager3D.State

		_patrol_timer = PATROL_WAIT
		var c := _company()
		if c.is_empty():
			_pick_patrol_point()
		else:
			villager._target_pos = _slot()
			_face_company(c)
	
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.5
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
			phase = MilitiaPhase.ENGAGING
			villager.state = (villager.State.MILITIA_ENGAGING) as Villager3D.State

			villager._target_pos = enemy.global_position
	
	return null

func _update_patrolling(delta: float) -> VillagerState:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.8
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
			phase = MilitiaPhase.ENGAGING
			villager.state = (villager.State.MILITIA_ENGAGING) as Villager3D.State

			villager._target_pos = enemy.global_position
			return null
	
	var comp := _company()
	if not comp.is_empty():
		# En formación: se queda en su lugar mirando al frente de la compañía; la
		# compañía la licencia el jugador (o el fin de la alarma, si ella la convocó).
		villager._target_pos = _slot()
		if villager.global_position.distance_to(villager._target_pos) > 0.8:
			villager._move_toward_target(delta, PATROL_SPEED)
		else:
			villager.velocity = Vector3.ZERO
			_face_company(comp)
		return null
	if not _is_alarm_active():
		villager.dismiss_militia()
		return IdleState.new(villager)
	
	villager._move_toward_target(delta, PATROL_SPEED)
	
	if villager._arrived():
		_patrol_timer -= delta
		if _patrol_timer <= 0.0:
			_patrol_timer = PATROL_WAIT
			_pick_patrol_point()
	
	return null

func _update_engaging(delta: float) -> VillagerState:
	if _leash_broken(_company()):
		_back_to_slot()
		return null
	if not _is_target_valid():
		combat_target = null
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
		else:
			phase = MilitiaPhase.PATROLLING
			villager.state = (villager.State.MILITIA_PATROLLING) as Villager3D.State

			_pick_patrol_point()
			return null
	
	if combat_target:
		villager._target_pos = combat_target.global_position
	
	villager._move_toward_target(delta, ENGAGE_SPEED)
	
	var weapon_range: float = CombatData.get_weapon_range(_weapon_id)
	if combat_target and villager.global_position.distance_to(combat_target.global_position) <= weapon_range:
		phase = MilitiaPhase.FIGHTING
		villager.state = (villager.State.MILITIA_FIGHTING) as Villager3D.State

		_attack_timer = 0.0
	
	return null

func _back_to_slot() -> void:
	combat_target = null
	phase = MilitiaPhase.RALLYING
	villager.state = (villager.State.MILITIA_RALLYING) as Villager3D.State
	villager._target_pos = _slot()

func _update_fighting(delta: float) -> VillagerState:
	if not _is_target_valid():
		combat_target = null
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
			phase = MilitiaPhase.ENGAGING
			villager.state = (villager.State.MILITIA_ENGAGING) as Villager3D.State

			villager._target_pos = enemy.global_position
		else:
			phase = MilitiaPhase.PATROLLING
			villager.state = (villager.State.MILITIA_PATROLLING) as Villager3D.State

			_pick_patrol_point()
			var gm = villager._gm
			if gm:
				gm.game_notification.emit(
					"⚔️ %s: enemigo eliminado" % villager.villager_name, "success")
		return null
	
	var dir: Vector3 = (combat_target.global_position - villager.global_position)
	dir.y = 0
	if dir.length() > 0.1:
		villager.rotation.y = atan2(dir.x, dir.z)   # de frente al enemigo (el modelo mira a +Z)
	
	var weapon_range: float = CombatData.get_weapon_range(_weapon_id)
	var dist: float = villager.global_position.distance_to(combat_target.global_position)
	if dist > weapon_range * 1.3:
		phase = MilitiaPhase.ENGAGING
		villager.state = (villager.State.MILITIA_ENGAGING) as Villager3D.State

		villager._target_pos = combat_target.global_position
		return null
	
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_do_attack()
		_attack_timer = CombatData.get_attack_cooldown(_weapon_id)
	
	villager.velocity = Vector3.ZERO
	
	return null

func _update_retreating(delta: float) -> VillagerState:
	villager._move_toward_target(delta, RETREAT_SPEED)
	
	if villager._arrived():
		villager.dismiss_militia()
		return IdleState.new(villager)
	
	if villager.needs.health > RETREAT_THRESHOLD + 20.0:
		phase = MilitiaPhase.RALLYING
		villager.state = (villager.State.MILITIA_RALLYING) as Villager3D.State

		villager._target_pos = rally_point
	
	return null

func _do_attack() -> void:
	if not _is_target_valid(): return
	
	var target_armor: String = "none"
	if "armor" in combat_target:
		target_armor = combat_target.armor
	
	var is_crit: bool = randf() < 0.10
	var damage: float = CombatData.calculate_damage(_weapon_id, target_armor, is_crit)
	# Flanco: de costado ×1,25, por la espalda ×1,5 (Army.flank_mult).
	if combat_target is Node3D and not CombatData.is_ranged(_weapon_id):
		var tf: Vector3 = Army.facing_of(combat_target as Node3D)
		var to_me: Vector3 = villager.global_position - (combat_target as Node3D).global_position
		damage *= Army.flank_mult(Vector2(tf.x, tf.z), Vector2(to_me.x, to_me.z))
	
	# Arcos: disparo a distancia con ArrowProjectile real
	if CombatData.is_ranged(_weapon_id):
		var bow_target = combat_target  # capturar para callable
		if villager._visual:
			villager._visual.play_shot_arrow(
				func():
					if is_instance_valid(bow_target) and (not ("is_alive" in bow_target) or bow_target.is_alive):
						ArrowShooter.shoot(villager, bow_target, damage, villager)
			)
		else:
			ArrowShooter.shoot(villager, combat_target, damage, villager)
	else:
		# Armas melee: daño directo
		if combat_target.has_method("take_damage"):
			var hit_pos: Vector3 = (combat_target as Node3D).global_position if combat_target is Node3D else villager.global_position
			combat_target.take_damage(damage)
			if combat_target.has_method("is_alive") and not combat_target.is_alive:
				combat_target = null
				if Army.current: Army.current.on_enemy_down_near(hit_pos)
			elif "is_alive" in combat_target and not combat_target.is_alive:
				combat_target = null
				if Army.current: Army.current.on_enemy_down_near(hit_pos)
		elif combat_target is Villager3D:
			pass
		
		# Animación del arma melee
		if _weapon_node and is_instance_valid(_weapon_node):
			if _active_tween and _active_tween.is_valid():
				_active_tween.kill()
			_active_tween = villager.create_tween()
			if _active_tween:
				_active_tween.tween_property(_weapon_node, "scale",
					Vector3.ONE * 1.3, ATTACK_ANIM_TIME * 0.3)
				_active_tween.tween_property(_weapon_node, "scale",
					Vector3.ONE, ATTACK_ANIM_TIME * 0.7)
	
	if is_crit:
		var gm = villager._gm
		if gm:
			gm.game_notification.emit(
				"💥 ¡%s golpe crítico! (%.0f daño)" % [villager.villager_name, damage],
				"success")


func _find_nearest_enemy() -> Node:
	"""Buscar el enemigo más cercano usando EntityTracker."""
	var tracker = villager._tracker
	var best: Node = null
	var best_dist: float = DETECT_RANGE
	# Compañías: en "mantener" solo lo que llega a su lugar (los arqueros, a tiro);
	# en "atacar", lo que esté cerca del estandarte.
	var comp := _company()
	var origin: Vector3 = villager.global_position
	if not comp.is_empty():
		if String(comp.stance) == "mantener":
			origin = _slot()
			best_dist = CombatData.get_weapon_range(_weapon_id) if CombatData.is_ranged(_weapon_id) else Army.HOLD_LEASH
		else:
			origin = comp.banner
			best_dist = Army.ATTACK_REACH
	
	for group_name in ["wolves", "bandits", "enemy_soldiers"]:
		var entities: Array = []
		if tracker:
			entities = tracker.get_nearby(origin, maxf(best_dist, DETECT_RANGE), group_name)
		else:
			entities = villager.get_tree().get_nodes_in_group(group_name)
		
		for entity in entities:
			if not is_instance_valid(entity): continue
			if "is_alive" in entity and not entity.is_alive: continue
			if entity.global_position.y < -10.0: continue
			var d: float = origin.distance_to(entity.global_position)
			if d < best_dist:
				best = entity
				best_dist = d
	
	# Salmar: los campamentos de bandidos también son objetivo (antes nadie los atacaba).
	if best == null:
		for camp in villager.get_tree().get_nodes_in_group("bandit_camps"):
			if not is_instance_valid(camp) or not camp.is_alive: continue
			var dc: float = villager.global_position.distance_to(camp.global_position)
			if dc < best_dist:
				best = camp
				best_dist = dc
	return best

func _is_target_valid() -> bool:
	if combat_target == null: return false
	if not is_instance_valid(combat_target): return false
	if "is_alive" in combat_target and not combat_target.is_alive:
		return false
	return true

func _is_alarm_active() -> bool:
	"""Consultar AlarmSystem real."""
	var alarm = get_alarm()
	if alarm and "is_alarm_active" in alarm:
		return alarm.is_alarm_active
	var enemy: Node = _find_nearest_enemy()
	return enemy != null

func _pick_patrol_point() -> void:
	"""Elegir un punto aleatorio dentro del radio de patrullaje."""
	var angle: float = randf() * TAU
	var radius: float = randf_range(4.0, PATROL_RADIUS)
	villager._target_pos = rally_point + Vector3(
		cos(angle) * radius,
		0,
		sin(angle) * radius
	)

func _equip_weapon() -> void:
	"""Crear y attachar el arma visual al aldeano."""
	if _weapon_id == "fists": return
	# Arte nuevo: el arma de bloques en la mano (y el escudo con los colores de Salmar);
	# el arco, el del vigía, cruzado en la espalda hasta disparar.
	if _weapon_id == "bow" and villager._visual and villager._visual.has_method("attach_bow"):
		villager._visual.attach_bow()
		return
	var held := WeaponMeshes.attach_blocky(villager._model, _weapon_id, VillagerOutfit.CLOTH["glasto"])
	if held:
		_weapon_node = held
		return
	
	_weapon_node = WeaponMeshes.create_weapon(_weapon_id)
	if _weapon_node == null: return
	
	_weapon_node.name = "MilitiaWeapon"
	
	_weapon_node.position = Vector3(0.2, 0.7, 0.0)
	_weapon_node.rotation = Vector3(-0.3, 0, 0.2)
	_weapon_node.scale = Vector3.ONE * 0.8
	
	villager.add_child(_weapon_node)

func _unequip_weapon() -> void:
	"""Quitar el arma visual."""
	WeaponMeshes.detach_blocky(villager._model)
	if _weapon_id == "bow" and villager._visual and not villager.job in ["hunter", "watchman"]:
		villager._visual.detach_bow()
	if _weapon_node and is_instance_valid(_weapon_node):
		_weapon_node.queue_free()
		_weapon_node = null
