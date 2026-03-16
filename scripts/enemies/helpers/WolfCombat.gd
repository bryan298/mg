class_name WolfCombat
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WolfCombat.gd — Combate, detección, manada del lobo
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia al Wolf3D
var _tracker: Node = null

func _init(wolf) -> void:
	w = wolf
	# PERF-E1 fix: was triple get_node_or_null in one line
	if w.is_inside_tree():
		var svc = w.get_node_or_null("/root/Services")
		_tracker = svc.entity_tracker if svc and "entity_tracker" in svc else w.get_node_or_null("/root/EntityTracker")


## ═══════════════════════════════════════════════════════════
##  DETECCIÓN DE PRESAS (mejorada)
## ═══════════════════════════════════════════════════════════

func detect_prey() -> Node:
	var gm = w._gm
	var detect_range: float = w.DETECTION_RANGE
	if gm and (gm.is_night() or gm.season == 3):
		detect_range = w.DETECTION_RANGE_NIGHT
	if w.wolf_type == "alpha":
		detect_range *= 1.5
	var best: Node = null
	var best_score: float = -1.0
	
	if not _tracker and w.is_inside_tree():
		_tracker = w.get_node_or_null("/root/EntityTracker")
	
	# ── Buscar aldeanos ──
	var villager_list: Array = []
	if _tracker:
		villager_list = _tracker.get_nearby(w.global_position, detect_range, "villagers")
	else:
		var vm = w._vm
		if vm:
			villager_list = vm.villagers
	
	for v in villager_list:
		if not is_instance_valid(v): continue
		if not v.needs.is_alive: continue
		# BUG-2 fix: sincronizar exclusiones con Wolf3D._is_target_valid()
		if v.state in [v.State.HIDING, v.State.MILITIA_RETREATING]: continue
		# Durmiendo en casa → seguro. Durmiendo en camp → presa válida
		if v.state == v.State.SLEEPING:
			if v.home_ref != null:
				var ht: String = v.home_ref.type
				if ht in ["hut", "house", "stone_house"]: continue
		
		var d: float = w.global_position.distance_to(v.global_position)
		if d >= detect_range: continue
		
		# Evitar atacar grupos — más inteligente
		var nearby_count: int = count_nearby_villagers(v.global_position)
		if nearby_count >= w.GROUP_SCARE_COUNT:
			continue
		
		var score: float = (detect_range - d) / detect_range
		
		# Prioridad: aldeanos heridos (presa fácil)
		var health_pct: float = v.needs.health / 100.0
		score += (1.0 - health_pct) * 0.6
		
		# Prioridad: aldeanos solos (más fácil de cazar)
		if nearby_count <= 1:
			score += 0.3
		
		# Prioridad: aldeanos ya huyendo (depredador instinto)
		if v.state == v.State.FLEEING_WOLF:
			score += 0.2 # Perseguir al que ya corre
		
		if score > best_score:
			best = v
			best_score = score
	
	# ── Buscar ciervos (generalmente más fáciles) ──
	var deer_list: Array = []
	if _tracker:
		deer_list = _tracker.get_nearby(w.global_position, detect_range, "deer")
	else:
		deer_list = w.get_tree().get_nodes_in_group("deer")
	
	for deer in deer_list:
		if not is_instance_valid(deer): continue
		if not deer.is_alive: continue
		var d: float = w.global_position.distance_to(deer.global_position)
		if d >= detect_range: continue
		var score: float = (detect_range - d) / detect_range
		score += 0.35 # Los ciervos son presa preferida (más seguro)
		if deer.health < 20.0: score += 0.5 # Herido = presa muy fácil
		if score > best_score:
			best = deer
			best_score = score
	
	return best


## ═══════════════════════════════════════════════════════════
##  CONTEO DE ALDEANOS Y HUIDA
## ═══════════════════════════════════════════════════════════

func count_nearby_villagers(pos: Vector3) -> int:
	if not _tracker and w.is_inside_tree():
		_tracker = w.get_node_or_null("/root/EntityTracker")
	if _tracker:
		var nearby: Array = _tracker.get_nearby(pos, w.GROUP_SCARE_RANGE, "villagers")
		var count: int = 0
		for v in nearby:
			if is_instance_valid(v) and v.needs.is_alive:
				count += 1
		return count
	
	# Fallback sin tracker
	var vm = w._vm
	if vm == null: return 0
	var fallback_count: int = 0
	for v in vm.villagers:
		if not is_instance_valid(v): continue
		if v.needs.is_alive:
			if pos.distance_to(v.global_position) < w.GROUP_SCARE_RANGE:
				fallback_count += 1
	return fallback_count


func should_flee_from_group() -> bool:
	var count: int = count_nearby_villagers(w.global_position)
	# Los alfa son más valientes: necesitan más aldeanos para huir
	var scare_threshold: int = w.GROUP_SCARE_COUNT
	if w.wolf_type == "alpha": scare_threshold += 1
	if w.wolf_type == "pup": scare_threshold -= 1
	return count >= maxi(scare_threshold, 1)


## ═══════════════════════════════════════════════════════════
##  MANADA
## ═══════════════════════════════════════════════════════════

func howl_pack_attack(prey: Node) -> void:
	if w.wolf_type == "pup": return
	if w._howl_cooldown > 0.0: return
	w._howl_cooldown = 15.0
	
	var call_range: float = w.PACK_CALL_RANGE
	if w.wolf_type == "alpha": call_range *= 1.5
	
	var wolves_nearby: Array = []
	if _tracker:
		wolves_nearby = _tracker.get_nearby(w.global_position, call_range, "wolves")
	else:
		wolves_nearby = w.get_tree().get_nodes_in_group("wolves")
	var recruited: int = 0
	for other_wolf in wolves_nearby:
		if other_wolf == w: continue
		if not is_instance_valid(other_wolf): continue
		if not other_wolf.is_alive: continue
		if other_wolf.state in [w.WolfState.CHASING, w.WolfState.ATTACKING,
				w.WolfState.STALKING, w.WolfState.CIRCLING, w.WolfState.FLEEING]:
			continue
		if not _tracker and w.global_position.distance_to(other_wolf.global_position) > call_range:
			continue
		other_wolf._join_pack_hunt(prey)
		recruited += 1
	
	if recruited > 0 and w._gm:
		w._gm.game_notification.emit("🐺🌙 Manada de lobos aullando (%d lobos cazando)" % (recruited + 1), "danger")


func notify_alpha_fleeing() -> void:
	if w.wolf_type != "alpha": return
	var wolves_nearby: Array = []
	if _tracker:
		wolves_nearby = _tracker.get_nearby(w.global_position, w.PACK_CALL_RANGE, "wolves")
	else:
		wolves_nearby = w.get_tree().get_nodes_in_group("wolves")
	for other_wolf in wolves_nearby:
		if other_wolf == w: continue
		if not is_instance_valid(other_wolf): continue
		if not other_wolf.is_alive: continue
		if not _tracker and w.global_position.distance_to(other_wolf.global_position) > w.PACK_CALL_RANGE:
			continue
		if other_wolf.state in [w.WolfState.CHASING, w.WolfState.ATTACKING,
				w.WolfState.STALKING, w.WolfState.CIRCLING]:
			other_wolf._flee_to_den()


## ═══════════════════════════════════════════════════════════
##  COMBATE (mejorado)
## ═══════════════════════════════════════════════════════════

func do_attack() -> void:
	if not w._is_target_valid(): return
	var v = w._target
	if not is_instance_valid(v): return
	var gm = w._gm
	
	# Daño base con variación
	var actual_damage: float = w.damage * randf_range(0.8, 1.2)
	if gm and gm.season == 3: actual_damage *= 1.3 # Invierno: lobos desesperados
	if w.wolf_type == "alpha": actual_damage *= 1.2
	
	# ── Atacar ciervo ──
	if v.has_method("take_damage"):
		v.take_damage(actual_damage)
		if w._attack_cooldown <= 0.1 and gm:
			gm.game_notification.emit("🐺 ¡Lobo cazando un ciervo!", "warning")
		if not v.is_alive:
			w._target = null
			w.state = w.WolfState.EATING
			w._state_timer = randf_range(3.0, 5.0)
			# Curar al comer
			w.health = minf(w.health + 15.0, w.max_health)
		return
	
	# ── Atacar aldeano ──
	# Safety: no atacar aldeanos refugiados
	if v is Villager3D and v.state in [v.State.HIDING, v.State.SLEEPING]:
		w._target = null
		w._start_roaming()
		return
	
	v.needs.health = maxf(v.needs.health - actual_damage, 0.0) # Bug #113 fix: clamp a 0
	
	# Chance de rabia (más baja que antes, pero acumulativa)
	if randf() < 0.03 and not v.needs.is_sick:
		v.needs.is_sick = true
		v.needs.sickness_type = "rabies"
		v.needs.sickness_timer = randf_range(5.0, 10.0)
		if gm: gm.game_notification.emit("🦠 ¡%s fue infectado con rabia!" % v.villager_name, "danger")
	
	if w._attack_cooldown <= 0.1 and gm:
		gm.game_notification.emit("🐺 ¡Un lobo ataca a %s! (❤️ %.0f)" % [v.villager_name, v.needs.health], "danger")
	
	if v.needs.health <= 0.0:
		v.needs.cause_of_death = "lobo"
		# Bug #76 fix: llamar _die() para limpieza completa (home, buildings, visual, signals)
		v._die()
		w._target = null
		w.state = w.WolfState.EATING
		w._state_timer = randf_range(3.0, 5.0)
		w.health = minf(w.health + 20.0, w.max_health)


## ═══════════════════════════════════════════════════════════
##  MUERTE
## ═══════════════════════════════════════════════════════════

func die() -> void:
	if not w.is_alive: return # Bug #91 fix: guard contra doble muerte
	w.is_alive = false
	w.velocity = Vector3.ZERO
	# Spawnear carne en el suelo (NO teletransportar al almacén)
	var main = w.get_node_or_null("/root/Main")
	if main:
		var pile := Node3D.new()
		pile.name = "Pile_food_raw_wolf_meat"
		pile.position = w.global_position + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		pile.set_meta("resource_pile", true)
		pile.add_to_group("resource_piles")
		pile.set_meta("resource_type", "raw_wolf_meat")
		pile.set_meta("resource_amount", 2)
		pile.set_meta("pile_icon", "🍖")
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.25, 0.12, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.06
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.2, 0.2)
		mesh_inst.material_override = mat
		pile.add_child(mesh_inst)
		var lbl := Label3D.new()
		lbl.name = "Label"
		lbl.text = "🍖 ×2"
		lbl.position.y = 0.4
		lbl.font_size = 20
		lbl.pixel_size = 0.004
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.modulate = Color(1, 1, 1, 0.85)
		pile.add_child(lbl)
		main.add_child(pile)
		# BUG-4 fix: agregar spawn_time y pile_version para cleanup e invalidar cache
		pile.set_meta("spawn_time", Time.get_ticks_msec() / 1000.0)
		VillagerWork.pile_version += 1
	var gm = w._gm
	if gm:
		gm.game_notification.emit("🐺☠️ Lobo eliminado (+🍖 en el suelo)", "success")
	var tween: Tween = w.create_tween()
	if not tween: return
	tween.tween_property(w, "scale", Vector3.ONE * 0.01, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(Callable(w, "_on_death_tween_done"))


## ═══════════════════════════════════════════════════════════
##  COOPERACIÓN DE MANADA
## ═══════════════════════════════════════════════════════════


