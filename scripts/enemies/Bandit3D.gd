extends CharacterBody3D
## ═══════════════════════════════════════════════════════════
##  Bandit3D.gd — Enemigo humano que asalta la aldea
##  Fase 2, Paso 5: Basado en patrón de Wolf3D simplificado
## ═══════════════════════════════════════════════════════════

enum BanditState {
	APPROACHING,   # Caminando hacia la aldea desde el borde
	RAIDING,       # Buscando almacén/granero para robar
	FIGHTING,      # En combate con milicia u otro defensor
	FLEEING,       # Huyendo herido
	DEAD,          # Muerto en el suelo
}

var state: BanditState = BanditState.APPROACHING
var health: float = 50.0
var max_health: float = 50.0
var speed: float = 1.8
var damage: float = 8.0
var attack_range: float = 2.0
var is_alive: bool = true

# Equipo
var weapon: String = "club"
var armor: String = "none"
var loot: Dictionary = {}  # Lo que ha robado

# IA
var _target: Node = null
var _target_pos: Vector3 = Vector3.ZERO
var _target_building = {}
var _attack_cooldown: float = 0.0
var _state_timer: float = 0.0
var _flee_target: Vector3 = Vector3.ZERO
var _scan_defender_timer: float = 0.0  # Throttle búsqueda de defensores

# Referencias
var _world: Node3D = null
var _gm: Node = null
var _bm: Node = null
var _tracker: Node = null
var _model: Node3D = null
var _weapon_node: Node3D = null
var spawn_edge: Vector3 = Vector3.ZERO  # De dónde vino (para huir)


func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager", "_tracker": "entity_tracker",
			"_bm": "building_manager", "_world": "world_generator"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_tracker = get_node_or_null("/root/EntityTracker")
	
	collision_layer = 8  # Layer 4 (bandidos)
	collision_mask = 1   # Solo terreno
	add_to_group("bandits")
	
	floor_max_angle = deg_to_rad(75.0)
	floor_snap_length = 0.5
	
	await get_tree().process_frame
	_build_visual()
	_equip_weapon()
	
	# Determinar objetivo inicial: target pos = campamento
	if _bm:
		_target_pos = _bm.get_camp_pos()


## ═══════════════════════════════════════════════════════════
##  VISUAL — Modelo procedural de bandido
## ═══════════════════════════════════════════════════════════

func _build_visual() -> void:
	_model = Node3D.new()
	_model.name = "BanditModel"
	add_child(_model)
	
	# ── Variación visual por arma ──
	var body_color: Color
	var hood_color: Color
	var scale_mult: float = 0.9
	var label_str: String = "🏴 Bandido"
	
	match weapon:
		"club":
			body_color = Color(0.30, 0.22, 0.12)  # Marrón — campesino
			hood_color = Color(0.35, 0.20, 0.10)
			scale_mult = 0.85
			label_str = "🏴 Asaltante"
		"spear":
			body_color = Color(0.15, 0.25, 0.15)  # Verde oscuro — soldado
			hood_color = Color(0.20, 0.30, 0.15)
			scale_mult = 0.92
			label_str = "🏴 Lancero"
		"sword":
			body_color = Color(0.35, 0.12, 0.10)  # Rojo oscuro — guerrero
			hood_color = Color(0.40, 0.15, 0.10)
			scale_mult = 0.98
			label_str = "🏴 Espadachín"
		"bow":
			body_color = Color(0.18, 0.15, 0.28)  # Púrpura oscuro — arquero
			hood_color = Color(0.25, 0.18, 0.35)
			scale_mult = 0.88
			label_str = "🏴 Arquero"
		_:
			body_color = Color(0.25, 0.20, 0.15)
			hood_color = Color(0.30, 0.15, 0.10)
	
	# Cuerpo (cilindro con ropa)
	var body := MeshInstance3D.new()
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 0.12
	b_mesh.bottom_radius = 0.14
	b_mesh.height = 0.7
	b_mesh.radial_segments = 6
	body.mesh = b_mesh
	body.position.y = 0.35
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = body_color
	body.material_override = b_mat
	_model.add_child(body)
	
	# Armadura visible (placa en el pecho)
	if armor in ["leather", "chainmail"]:
		var chest := MeshInstance3D.new()
		var c_mesh := BoxMesh.new()
		c_mesh.size = Vector3(0.22, 0.25, 0.16)
		chest.mesh = c_mesh
		chest.position.y = 0.42
		var c_mat := StandardMaterial3D.new()
		if armor == "chainmail":
			c_mat.albedo_color = Color(0.5, 0.5, 0.52)  # Gris metálico
			c_mat.metallic = 0.6
		else:
			c_mat.albedo_color = Color(0.4, 0.28, 0.15)  # Cuero marrón
		chest.material_override = c_mat
		_model.add_child(chest)
	
	# Cabeza
	var head := MeshInstance3D.new()
	var h_mesh := SphereMesh.new()
	h_mesh.radius = 0.08
	h_mesh.height = 0.16
	h_mesh.radial_segments = 6
	h_mesh.rings = 4
	head.mesh = h_mesh
	head.position.y = 0.78
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Color(0.65, 0.52, 0.40)  # Piel
	head.material_override = h_mat
	_model.add_child(head)
	
	# Capucha/trapo (cono pequeño en la cabeza)
	var hood := MeshInstance3D.new()
	var hood_mesh := CylinderMesh.new()
	hood_mesh.top_radius = 0.0
	hood_mesh.bottom_radius = 0.10
	hood_mesh.height = 0.10
	hood_mesh.radial_segments = 5
	hood.mesh = hood_mesh
	hood.position.y = 0.88
	var hood_mat := StandardMaterial3D.new()
	hood_mat.albedo_color = hood_color
	hood.material_override = hood_mat
	_model.add_child(hood)
	
	# Label
	var lbl := Label3D.new()
	lbl.text = label_str
	lbl.position.y = 1.1
	lbl.font_size = 18
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 0.4, 0.3, 0.9)
	_model.add_child(lbl)
	
	# Colisión
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.15
	shape.height = 0.6
	col.shape = shape
	col.position.y = 0.30
	add_child(col)
	
	_model.scale = Vector3.ONE * scale_mult


func _equip_weapon() -> void:
	_weapon_node = WeaponMeshes.create_weapon(weapon)
	if _weapon_node:
		_weapon_node.position = Vector3(0.18, 0.5, 0.0)
		_weapon_node.rotation = Vector3(-0.3, 0, 0.2)
		_weapon_node.scale = Vector3.ONE * 0.7
		add_child(_weapon_node)


## ═══════════════════════════════════════════════════════════
##  PHYSICS PROCESS
## ═══════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	if not is_alive: return
	if _gm and _gm.game_speed <= 0.0: return
	
	_attack_cooldown -= delta
	_state_timer -= delta
	
	# Staggered AI: cada 2 frames
	var frame: int = Engine.get_physics_frames()
	var is_ai_frame: bool = (frame % 2) == (get_instance_id() % 2)
	if is_ai_frame:
		_run_state(delta * 2.0)
	
	# Terreno
	if _world:
		var ty: float = _world.get_height_cached(global_position.x, global_position.z)
		if is_finite(ty):
			global_position.y = lerp(global_position.y, ty, 10.0 * delta)
	
	# Rotación hacia movimiento
	var spd: float = Vector2(velocity.x, velocity.z).length()
	if spd > 0.15 and _model:
		var dir := velocity.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 6.0)
	
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	

	if is_ai_frame:
		move_and_slide()
	else:
		velocity.x = 0
		velocity.z = 0
		move_and_slide()


func _run_state(delta: float) -> void:
	match state:
		BanditState.APPROACHING:
			# Verificar empalizada en el camino
			var wall = _find_palisade_blocking()
			if not wall.is_empty():
				_target_pos = wall.position
				_move_toward(_target_pos, delta, speed)
				if global_position.distance_to(_target_pos) < attack_range:
					# Atacar empalizada
					if _attack_cooldown <= 0.0:
						_attack_palisade(wall)
						_attack_cooldown = 1.2
				return
			
			_move_toward(_target_pos, delta, speed)
			if _arrived():
				# Llegó a la aldea → buscar qué robar
				state = BanditState.RAIDING
				_find_raid_target()
			# Si detecta milicia en el camino, pelear (throttled)
			_scan_defender_timer -= delta
			if _scan_defender_timer <= 0.0:
				_scan_defender_timer = 0.8
				var defender: Node = _find_nearest_defender()
				if defender and global_position.distance_to(defender.global_position) < 8.0:
					_target = defender
					state = BanditState.FIGHTING
		
		BanditState.RAIDING:
			if not _target_building.is_empty():
				_target_pos = _target_building.position
				_move_toward(_target_pos, delta, speed * 0.8)
				if _arrived():
					# Robar recursos del edificio
					_steal_from_building()
					# Después de robar, huir con el botín
					state = BanditState.FLEEING
					_flee_target = spawn_edge
					_target_pos = _flee_target
					return  # Ya cambió de estado, no seguir evaluando
			else:
				# No encontró edificio → atacar aldeanos
				var target: Node = _find_nearest_villager()
				if target:
					_target = target
					state = BanditState.FIGHTING
					return
				else:
					# Nada que hacer → huir
					state = BanditState.FLEEING
					_flee_target = spawn_edge
					_target_pos = _flee_target
					return
			
			# Si detecta milicia, pelear (throttled)
			_scan_defender_timer -= delta
			if _scan_defender_timer <= 0.0:
				_scan_defender_timer = 0.8
				var raid_defender: Node = _find_nearest_defender()
				if raid_defender and global_position.distance_to(raid_defender.global_position) < 6.0:
					_target = raid_defender
					state = BanditState.FIGHTING
		
		BanditState.FIGHTING:
			if not _is_target_valid():
				_target = null
				var next_target: Node = _find_nearest_defender()
				if next_target:
					_target = next_target
				else:
					state = BanditState.RAIDING
					_find_raid_target()
				return
			
			var dist: float = global_position.distance_to(_target.global_position)
			
			if dist > attack_range:
				# Acercarse al objetivo
				_move_toward(_target.global_position, delta, speed * 1.2)
			else:
				velocity = Vector3.ZERO
				# Mirar al objetivo
				var dir: Vector3 = (_target.global_position - global_position)
				dir.y = 0
				if dir.length() > 0.1:
					look_at(global_position + dir, Vector3.UP)
				
				# Atacar
				if _attack_cooldown <= 0.0:
					_do_attack()
					_attack_cooldown = CombatData.get_attack_cooldown(weapon)
			
			# ¿Debe huir?
			if health / max_health < 0.30:
				state = BanditState.FLEEING
				_flee_target = spawn_edge
				_target_pos = _flee_target
				_target = null
		
		BanditState.FLEEING:
			_move_toward(_flee_target, delta, speed * 1.4)
			# Si llegó al borde → desaparecer
			if _arrived() or global_position.distance_to(spawn_edge) < 5.0:
				_escape()
		
		BanditState.DEAD:
			velocity = Vector3.ZERO


## ═══════════════════════════════════════════════════════════
##  COMBATE
## ═══════════════════════════════════════════════════════════

func _do_attack() -> void:
	if not _is_target_valid(): return
	
	var target_armor: String = "none"
	if _target is Villager3D:
		target_armor = _target.get("armor") if "armor" in _target else "none"
	
	var is_crit: bool = randf() < 0.08
	var dmg: float = CombatData.calculate_damage(weapon, target_armor, is_crit)
	
	if _target.has_method("take_damage"):
		_target.take_damage(dmg)
	elif _target is Villager3D:

		_target.needs.health = maxf(_target.needs.health - dmg, 0.0)
		if _target.needs.health <= 0:
			if _target.has_method("_die"):
				_target._die()
	
	# Efecto visual
	if _weapon_node:
		var tween := create_tween()
		if tween:
			tween.tween_property(_weapon_node, "scale",
				Vector3.ONE * 1.2, 0.15)
			tween.tween_property(_weapon_node, "scale",
				Vector3.ONE * 0.7, 0.25)


func take_damage(amount: float) -> void:
	if not is_alive: return
	# Reducir por armadura propia
	var armor_def: float = CombatData.ARMORS.get(armor, {}).get("defense", 0)
	var final_dmg: float = maxf(amount - armor_def, 1.0)
	health -= final_dmg
	
	if health <= 0:
		health = 0
		_die()
	elif health / max_health < 0.30 and state != BanditState.FLEEING:
		state = BanditState.FLEEING
		_flee_target = spawn_edge
		_target_pos = _flee_target
		_target = null


func _die() -> void:
	is_alive = false
	state = BanditState.DEAD
	collision_layer = 0
	velocity = Vector3.ZERO
	
	# Soltar loot
	_drop_loot()
	
	# Animación de muerte
	if _model:
		var tween := create_tween()
		tween.tween_property(_model, "rotation:z", PI * 0.5, 0.4)
		tween.tween_property(_model, "position:y", -0.2, 0.8)
		tween.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.5)
		tween.tween_callback(func(): visible = false)
	
	if _gm:
		_gm.game_notification.emit(
			"💀 Bandido eliminado", "success")


func _escape() -> void:
	"""Bandido escapó con botín."""
	is_alive = false
	state = BanditState.DEAD
	collision_layer = 0
	velocity = Vector3.ZERO
	visible = false
	
	if not loot.is_empty() and _gm:
		var stolen_str: String = ""
		for res in loot:
			stolen_str += "%s×%d " % [res, loot[res]]
		_gm.game_notification.emit(
			"🏴 ¡Bandido escapó con: %s!" % stolen_str.strip_edges(), "danger")


## ═══════════════════════════════════════════════════════════
##  ROBO DE RECURSOS
## ═══════════════════════════════════════════════════════════

func _find_raid_target() -> void:
	"""Buscar edificio con recursos para robar."""
	_target_building = {}
	if not _bm: return
	
	var best = {}
	var best_dist: float = INF
	
	for b in _bm.placed_buildings:
		if not b.active: continue
		var btype: String = b.type
		if btype in ["camp", "road"]: continue
		
		# Priorizar almacenes y graneros
		var priority: float = 0.0
		match btype:
			"storehouse": priority = 3.0
			"granary": priority = 2.5
			"house", "stone_house": priority = 1.0
			_: priority = 0.5
		
		var d: float = global_position.distance_to(b.position) / maxf(priority, 0.1)
		if d < best_dist:
			best = b
			best_dist = d
	
	_target_building = best


func _steal_from_building() -> void:
	"""Robar recursos del edificio y del pool global si es almacén."""
	if _target_building.is_empty(): return
	if not _bm: return
	
	var stored: Dictionary = _target_building.stored
	var stolen: int = 0
	var max_steal: int = 5  # Máximo items a robar
	
	for res in stored:
		if stolen >= max_steal: break
		if str(res).begins_with("reserved"): continue
		var available: int = stored.get(res, 0)
		if available > 0:
			var take: int = mini(available, max_steal - stolen)
			stored[res] -= take
			loot[res] = loot.get(res, 0) + take
			stolen += take
	
	# Si es un almacén, también robar del pool global
	var btype: String = _target_building.type
	if btype in ["storehouse", "granary"] and _gm and stolen < max_steal:
		for res_key in ["wood", "stone", "food"]:
			if stolen >= max_steal: break
			var global_avail: int = _gm.resources.get(res_key, 0)
			if global_avail > 0:
				var take: int = mini(global_avail, max_steal - stolen)
				_gm.spend_resource(res_key, take)
				loot[res_key] = loot.get(res_key, 0) + take
				stolen += take
	
	if stolen > 0 and _gm:
		var icon: String = _target_building.data.get("icon", "🏠")
		_gm.game_notification.emit(
			"🏴 ¡Bandido robando del %s!" % icon, "danger")


func _drop_loot() -> void:
	"""Al morir, soltar lo robado como recursos globales."""
	if loot.is_empty(): return
	if not _gm: return
	for res in loot:
		_gm.add_resource(res, loot[res])
	loot.clear()


## ═══════════════════════════════════════════════════════════
##  DETECCIÓN
## ═══════════════════════════════════════════════════════════

func _find_nearest_defender() -> Node:
	"""Buscar miliciano más cercano."""
	var best: Node = null
	var best_dist: float = 15.0  # Rango de detección
	
	var villagers: Array = []
	if _tracker:
		villagers = _tracker.get_nearby(global_position, 15.0, "villagers")
	else:
		villagers = get_tree().get_nodes_in_group("villagers")
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if not v.is_militia: continue  # Solo pelear con milicianos
		var d: float = global_position.distance_to(v.global_position)
		if d < best_dist:
			best = v
			best_dist = d
	return best


func _find_nearest_villager() -> Node:
	"""Buscar cualquier aldeano (si no hay milicia, atacar civiles)."""
	var best: Node = null
	var best_dist: float = 12.0
	
	var villagers: Array = []
	if _tracker:
		villagers = _tracker.get_nearby(global_position, 12.0, "villagers")
	else:
		villagers = get_tree().get_nodes_in_group("villagers")
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue

		if v.state in [v.State.HIDING, v.State.SLEEPING,
				v.State.MILITIA_RETREATING, v.State.WALKING_HOME]: continue
		var d: float = global_position.distance_to(v.global_position)
		if d < best_dist:
			best = v
			best_dist = d
	return best


func _is_target_valid() -> bool:
	if _target == null: return false
	if not is_instance_valid(_target): return false
	if "is_alive" in _target and not _target.is_alive: return false
	if _target is Villager3D:
		if _target.state in [_target.State.HIDING, _target.State.SLEEPING]:
			return false
	return true


## ═══════════════════════════════════════════════════════════
##  MOVIMIENTO
## ═══════════════════════════════════════════════════════════

func _move_toward(target: Vector3, _delta: float, spd: float) -> void:
	var dir: Vector3 = target - global_position
	dir.y = 0
	if dir.length() > 1.0:
		velocity = dir.normalized() * spd
	else:
		velocity = Vector3.ZERO

func _arrived() -> bool:
	return Vector2(global_position.x, global_position.z).distance_to(
		Vector2(_target_pos.x, _target_pos.z)) < 3.0


## ═══════════════════════════════════════════════════════════
##  EMPALIZADAS — Detección y destrucción
## ═══════════════════════════════════════════════════════════

func _find_palisade_blocking():
	"""Buscar empalizada cercana en la dirección de movimiento.
	OPT-3: usa distancia cuadrática para evitar sqrt por cada edificio."""
	if not _bm: return {}
	var px: float = global_position.x
	var pz: float = global_position.z
	var detect_sq: float = 36.0  # 6.0^2
	for b in _bm.placed_buildings:
		if b.type != "palisade" and b.type != "palisade_post": continue
		if not b.active: continue
		var bpos: Vector3 = b.position
		var dx: float = bpos.x - px
		var dz: float = bpos.z - pz
		if dx * dx + dz * dz < detect_sq:
			return b
	return {}


func _attack_palisade(wall: Dictionary) -> void:
	"""Atacar empalizada — reducir su HP."""
	var wall_hp: float = wall.get("wall_hp", 80.0)
	var weapon_dmg: float = CombatData.WEAPONS.get(weapon, {}).get("damage", 5)
	wall_hp -= weapon_dmg
	wall["wall_hp"] = wall_hp
	
	# Efecto visual de golpe
	if _weapon_node:
		var hit_tween := create_tween()
		if hit_tween:
			hit_tween.tween_property(_weapon_node, "scale",
				Vector3.ONE * 1.3, 0.1)
			hit_tween.tween_property(_weapon_node, "scale",
				Vector3.ONE * 0.7, 0.2)
	
	if wall_hp <= 0:
		# Destruir empalizada
		wall["active"] = false
		var wall_node = wall.get("node")
		if wall_node and is_instance_valid(wall_node):
			# Animación de colapso
			var collapse_tween = wall_node.create_tween()
			collapse_tween.tween_property(wall_node, "rotation:z", PI * 0.4, 0.5)
			collapse_tween.tween_property(wall_node, "scale", Vector3.ONE * 0.01, 0.8)
			collapse_tween.tween_callback(func(): wall_node.queue_free())
		

		if _bm:
			if _bm.has_method("_index_remove"):
				_bm._index_remove(wall)
			_bm.placed_buildings.erase(wall)
		
		if _gm:
			_gm.game_notification.emit(
				"🪵💥 ¡Empalizada destruida por bandidos!", "danger")
