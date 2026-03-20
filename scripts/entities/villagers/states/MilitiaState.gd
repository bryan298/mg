class_name MilitiaState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  MilitiaState.gd — Estado de milicia (aldeano → soldado temporal)
##  Fase 2, Paso 2: 5 sub-estados dentro de un solo state
##
##  Flujo: RALLYING → PATROLLING → ENGAGING → FIGHTING → (RETREATING)
##  Al desactivar milicia o acabar la amenaza → vuelve a IDLE
## ═══════════════════════════════════════════════════════════

enum MilitiaPhase {
	RALLYING,      # Corriendo al punto de reunión
	PATROLLING,    # Patrullando el perímetro del rally point
	ENGAGING,      # Moviéndose hacia un enemigo detectado
	FIGHTING,      # En combate cuerpo a cuerpo (o disparando)
	RETREATING,    # Huyendo (salud baja)
}

const RALLY_SPEED: float = 2.2       # Correr al rally point
const PATROL_SPEED: float = 1.5      # Patrullar tranquilo
const ENGAGE_SPEED: float = 2.0      # Correr hacia enemigo
const RETREAT_SPEED: float = 2.5     # Huir rápido
const RETREAT_THRESHOLD: float = 25.0 # HP para retirarse
const PATROL_RADIUS: float = 12.0    # Radio de patrullaje alrededor del rally
const DETECT_RANGE: float = 20.0     # Rango de detección de enemigos
const PATROL_WAIT: float = 2.0       # Esperar entre puntos de patrullaje
const ATTACK_ANIM_TIME: float = 0.4  # Duración animación de golpe

var phase: MilitiaPhase = MilitiaPhase.RALLYING
var rally_point: Vector3 = Vector3.ZERO
var combat_target: Node = null       # Enemigo actual
var _attack_timer: float = 0.0       # Cooldown entre ataques
var _patrol_timer: float = 0.0       # Timer de patrullaje
var _scan_timer: float = 0.0         # Timer de escaneo de enemigos
var _weapon_node: Node3D = null      # Nodo visual del arma
var _weapon_id: String = "fists"
var _armor_id: String = "none"
var _threat_mgr: Node = null          # cache ThreatManager
var _active_tween: Tween = null       # H-08: referencia al tween de ataque


func _init(v: Villager3D, p_rally: Vector3 = Vector3.ZERO,
		p_weapon: String = "fists", p_armor: String = "none") -> void:
	super._init(v)
	rally_point = p_rally if p_rally != Vector3.ZERO else v._camp_pos
	_weapon_id = p_weapon
	_armor_id = p_armor
	_threat_mgr = v.get_node_or_null("/root/Main/ThreatManager")  # M2 fix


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


## ═══════════════════════════════════════════════════════════
##  ENTER — Equipar arma y correr al rally point
## ═══════════════════════════════════════════════════════════

func enter() -> void:
	phase = MilitiaPhase.RALLYING
	villager.state = villager.State.MILITIA_RALLYING
	villager._target_pos = rally_point
	_scan_timer = 0.0
	_attack_timer = 0.0
	_patrol_timer = 0.0
	
	# Equipar arma visual
	_equip_weapon()
	
	# Notificar
	var gm = villager._gm
	if gm:
		var weapon_data: Dictionary = CombatData.WEAPONS.get(_weapon_id, {})
		var icon: String = weapon_data.get("icon", "👊")
		gm.game_notification.emit(
			"%s %s se une a la milicia" % [icon, villager.villager_name], "info")


## ═══════════════════════════════════════════════════════════
##  EXIT — Desequipar arma
## ═══════════════════════════════════════════════════════════

func exit() -> void:
	# H-08 FIX: matar tween activo directamente (create_tween() no crea children)
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	_unequip_weapon()
	combat_target = null
	# NO setear is_militia = false aquí incondicionalmente.
	# Solo se pone false si el aldeano fue despedido (dismiss_militia)
	# o si sale del estado por necesidades urgentes (hambre/sueño).
	# El dismiss se maneja desde Villager3D.dismiss_militia() directamente.


## ═══════════════════════════════════════════════════════════
##  PHYSICS UPDATE — Router principal
## ═══════════════════════════════════════════════════════════

func physics_update(delta: float) -> VillagerState:
	if not is_villager_valid(): return null
	# Verificar si ya no es milicia (fue despedido)
	if not villager.is_militia:
		return IdleState.new(villager)
	
	# Necesidades críticas — miliciano sale a comer/descansar
	if villager.needs.hunger < 10.0 or villager.needs.energy < 10.0:
		villager.is_militia = false
		if OS.is_debug_build():
			print("[⚔️ %s] Miliciano sale por necesidades críticas (H:%.0f E:%.0f)" % [
				villager.villager_name, villager.needs.hunger, villager.needs.energy])
		return IdleState.new(villager)
	
	# Verificar salud para retreat
	if villager.needs.health < RETREAT_THRESHOLD and phase != MilitiaPhase.RETREATING:
		phase = MilitiaPhase.RETREATING
		villager.state = villager.State.MILITIA_RETREATING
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


## ═══════════════════════════════════════════════════════════
##  FASE 1: RALLYING — Correr al punto de reunión
## ═══════════════════════════════════════════════════════════

func _update_rallying(delta: float) -> VillagerState:
	villager._move_toward_target(delta, RALLY_SPEED)
	
	if villager._arrived():
		# Llegó al rally point → patrullar
		phase = MilitiaPhase.PATROLLING
		villager.state = villager.State.MILITIA_PATROLLING
		_patrol_timer = PATROL_WAIT
		_pick_patrol_point()
	
	# Mientras corre al rally, si ve enemigo cerca, ir directo a pelear
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.5
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
			phase = MilitiaPhase.ENGAGING
			villager.state = villager.State.MILITIA_ENGAGING
			villager._target_pos = enemy.global_position
	
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 2: PATROLLING — Patrullar alrededor del rally point
## ═══════════════════════════════════════════════════════════

func _update_patrolling(delta: float) -> VillagerState:
	# Escanear enemigos
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.8  # Escanear cada 0.8s
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
			phase = MilitiaPhase.ENGAGING
			villager.state = villager.State.MILITIA_ENGAGING
			villager._target_pos = enemy.global_position
			return null
	
	# Verificar si la alarma se desactivó → volver a trabajo
	if not _is_alarm_active():
		# Desactivar milicia para evitar loop Idle→Militia→Idle
		villager.is_militia = false
		return IdleState.new(villager)
	
	# Moverse entre puntos de patrullaje
	villager._move_toward_target(delta, PATROL_SPEED)
	
	if villager._arrived():
		_patrol_timer -= delta
		if _patrol_timer <= 0.0:
			_patrol_timer = PATROL_WAIT
			_pick_patrol_point()
	
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 3: ENGAGING — Acercándose al enemigo
## ═══════════════════════════════════════════════════════════

func _update_engaging(delta: float) -> VillagerState:
	# Validar target
	if not _is_target_valid():
		combat_target = null
		# Buscar otro enemigo
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
		else:
			# Sin enemigos → patrullar
			phase = MilitiaPhase.PATROLLING
			villager.state = villager.State.MILITIA_PATROLLING
			_pick_patrol_point()
			return null
	
	if combat_target:
		villager._target_pos = combat_target.global_position
	
	villager._move_toward_target(delta, ENGAGE_SPEED)
	
	# ¿Estamos en rango de ataque?
	var weapon_range: float = CombatData.get_weapon_range(_weapon_id)
	if combat_target and villager.global_position.distance_to(combat_target.global_position) <= weapon_range:
		phase = MilitiaPhase.FIGHTING
		villager.state = villager.State.MILITIA_FIGHTING
		_attack_timer = 0.0  # Primer ataque inmediato
	
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 4: FIGHTING — Combate cuerpo a cuerpo
## ═══════════════════════════════════════════════════════════

func _update_fighting(delta: float) -> VillagerState:
	if not _is_target_valid():
		combat_target = null
		# Buscar siguiente enemigo o patrullar
		var enemy: Node = _find_nearest_enemy()
		if enemy:
			combat_target = enemy
			phase = MilitiaPhase.ENGAGING
			villager.state = villager.State.MILITIA_ENGAGING
			villager._target_pos = enemy.global_position
		else:
			phase = MilitiaPhase.PATROLLING
			villager.state = villager.State.MILITIA_PATROLLING
			_pick_patrol_point()
			var gm = villager._gm
			if gm:
				gm.game_notification.emit(
					"⚔️ %s: enemigo eliminado" % villager.villager_name, "success")
		return null
	
	# Mirar al enemigo
	var dir: Vector3 = (combat_target.global_position - villager.global_position)
	dir.y = 0
	if dir.length() > 0.1:
		villager.look_at(villager.global_position + dir, Vector3.UP)
	
	# ¿Sigue en rango?
	var weapon_range: float = CombatData.get_weapon_range(_weapon_id)
	var dist: float = villager.global_position.distance_to(combat_target.global_position)
	if dist > weapon_range * 1.3:
		# Enemigo se alejó → perseguir
		phase = MilitiaPhase.ENGAGING
		villager.state = villager.State.MILITIA_ENGAGING
		villager._target_pos = combat_target.global_position
		return null
	
	# Atacar con cooldown
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_do_attack()
		_attack_timer = CombatData.get_attack_cooldown(_weapon_id)
	
	# Mantenerse quieto mientras pelea
	villager.velocity = Vector3.ZERO
	
	return null


## ═══════════════════════════════════════════════════════════
##  FASE 5: RETREATING — Huyendo por salud baja
## ═══════════════════════════════════════════════════════════

func _update_retreating(delta: float) -> VillagerState:
	villager._move_toward_target(delta, RETREAT_SPEED)
	
	if villager._arrived():
		# Llegó a casa → salir de milicia, descansar
		villager.is_militia = false
		return IdleState.new(villager)
	
	# Si se recuperó salud (pociones futuras), volver a pelear
	if villager.needs.health > RETREAT_THRESHOLD + 20.0:
		phase = MilitiaPhase.RALLYING
		villager.state = villager.State.MILITIA_RALLYING
		villager._target_pos = rally_point
	
	return null


## ═══════════════════════════════════════════════════════════
##  COMBATE — Aplicar daño al enemigo
## ═══════════════════════════════════════════════════════════

func _do_attack() -> void:
	if not _is_target_valid(): return
	
	# Determinar armadura del objetivo (bandidos tienen armor, lobos no)
	var target_armor: String = "none"
	if "armor" in combat_target:
		target_armor = combat_target.armor
	
	# Calcular daño
	var is_crit: bool = randf() < 0.10  # 10% de crítico
	var damage: float = CombatData.calculate_damage(_weapon_id, target_armor, is_crit)
	
	# Aplicar daño según tipo de objetivo
	if combat_target.has_method("take_damage"):
		# Lobos, ciervos, bandidos (futuro)
		combat_target.take_damage(damage)
		# Verificar muerte
		if combat_target.has_method("is_alive") and not combat_target.is_alive:
			combat_target = null
		elif "is_alive" in combat_target and not combat_target.is_alive:
			combat_target = null
	elif combat_target is Villager3D:
		# No debería atacar a otros aldeanos, pero por seguridad
		pass
	
	# H-08 FIX: Efecto visual de golpe (reusar tween en vez de crear nuevos)
	if _weapon_node and is_instance_valid(_weapon_node):
		if _active_tween and _active_tween.is_valid():
			_active_tween.kill()
		_active_tween = villager.create_tween()
		if _active_tween:
			_active_tween.tween_property(_weapon_node, "scale",
				Vector3.ONE * 1.3, ATTACK_ANIM_TIME * 0.3)
			_active_tween.tween_property(_weapon_node, "scale",
				Vector3.ONE, ATTACK_ANIM_TIME * 0.7)
	
	# Notificación de crítico
	if is_crit:
		var gm = villager._gm
		if gm:
			gm.game_notification.emit(
				"💥 ¡%s golpe crítico! (%.0f daño)" % [villager.villager_name, damage],
				"success")


## ═══════════════════════════════════════════════════════════
##  DETECCIÓN DE ENEMIGOS
## ═══════════════════════════════════════════════════════════

func _find_nearest_enemy() -> Node:
	"""Buscar el enemigo más cercano usando ThreatManager (ESC-E3) o EntityTracker."""
	# usar cache en vez de get_node_or_null cada scan
	if _threat_mgr and _threat_mgr.has_method("get_nearest_threat"):
		var result = _threat_mgr.get_nearest_threat(villager.global_position, DETECT_RANGE)
		# M-10: verificar is_alive del resultado
		if result and is_instance_valid(result):
			if "is_alive" in result and not result.is_alive:
				return null
		return result
	
	# M-08: Fallback consolidado (un solo loop para ambos grupos)
	var tracker = villager._tracker
	var best: Node = null
	var best_dist: float = DETECT_RANGE
	
	for group_name in ["wolves", "bandits"]:
		var entities: Array = []
		if tracker:
			entities = tracker.get_nearby(villager.global_position, DETECT_RANGE, group_name)
		else:
			entities = villager.get_tree().get_nodes_in_group(group_name)
		
		for entity in entities:
			if not is_instance_valid(entity): continue
			if "is_alive" in entity and not entity.is_alive: continue
			if entity.global_position.y < -10.0: continue  # H-09
			var d: float = villager.global_position.distance_to(entity.global_position)
			if d < best_dist:
				best = entity
				best_dist = d
	
	return best


func _is_target_valid() -> bool:
	if combat_target == null: return false
	if not is_instance_valid(combat_target): return false
	# Un solo check limpio en vez de dos formas distintas
	if "is_alive" in combat_target and not combat_target.is_alive:
		return false
	return true


func _is_alarm_active() -> bool:
	"""Consultar AlarmSystem real."""
	var alarm = get_alarm()  # Usar helper centralizado
	if alarm and "is_alarm_active" in alarm:
		return alarm.is_alarm_active
	# Fallback: si hay enemigos cerca, la alarma sigue activa
	var enemy: Node = _find_nearest_enemy()
	return enemy != null


## ═══════════════════════════════════════════════════════════
##  PATRULLAJE
## ═══════════════════════════════════════════════════════════

func _pick_patrol_point() -> void:
	"""Elegir un punto aleatorio dentro del radio de patrullaje."""
	var angle: float = randf() * TAU
	var radius: float = randf_range(4.0, PATROL_RADIUS)
	villager._target_pos = rally_point + Vector3(
		cos(angle) * radius,
		0,
		sin(angle) * radius
	)


## ═══════════════════════════════════════════════════════════
##  ARMA VISUAL — Attach/Detach
## ═══════════════════════════════════════════════════════════

func _equip_weapon() -> void:
	"""Crear y attachar el arma visual al aldeano."""
	if _weapon_id == "fists": return
	
	_weapon_node = WeaponMeshes.create_weapon(_weapon_id)
	if _weapon_node == null: return
	
	# Nombre canónico para que _die() lo limpie como fallback
	_weapon_node.name = "MilitiaWeapon"
	
	# Posicionar en la mano derecha (offset relativo al modelo)
	_weapon_node.position = Vector3(0.2, 0.7, 0.0)
	_weapon_node.rotation = Vector3(-0.3, 0, 0.2)
	_weapon_node.scale = Vector3.ONE * 0.8
	
	villager.add_child(_weapon_node)


func _unequip_weapon() -> void:
	"""Quitar el arma visual."""
	if _weapon_node and is_instance_valid(_weapon_node):
		_weapon_node.queue_free()
		_weapon_node = null
