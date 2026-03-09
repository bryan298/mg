class_name WolfCombat
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WolfCombat.gd — Combate, detección, manada del lobo
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia al Wolf3D

func _init(wolf) -> void:
	w = wolf


func detect_prey() -> Node:
	var gm = w._gm
	var detect_range: float = w.DETECTION_RANGE
	if gm and (gm.is_night() or gm.season == 3):
		detect_range = w.DETECTION_RANGE_NIGHT
	if w.wolf_type == "alpha":
		detect_range *= 1.5
	var best: Node = null
	var best_score: float = -1.0
	
	var tracker = w.get_node_or_null("/root/EntityTracker")
	
	# Buscar aldeanos (usar tracker si disponible)
	var villager_list: Array = []
	if tracker:
		villager_list = tracker.get_nearby(w.global_position, detect_range, "villagers")
	else:
		var vm = w._vm
		if vm:
			villager_list = vm.villagers
	
	for v in villager_list:
		if not is_instance_valid(v): continue
		if not v.needs.is_alive: continue
		if v.state == v.State.HIDING: continue
		if v.state == v.State.FLEEING_WOLF:
			if randf() < 0.5: continue
		var d: float = w.global_position.distance_to(v.global_position)
		if d >= detect_range: continue
		if count_nearby_villagers(v.global_position) >= w.GROUP_SCARE_COUNT:
			continue
		var score: float = (detect_range - d) / detect_range
		var health_pct: float = v.needs.health / 100.0
		score += (1.0 - health_pct) * 0.5
		if score > best_score:
			best = v
			best_score = score
	
	# Buscar ciervos (usar tracker si disponible)
	var deer_list: Array = []
	if tracker:
		deer_list = tracker.get_nearby(w.global_position, detect_range, "deer")
	else:
		deer_list = w.get_tree().get_nodes_in_group("deer")
	
	for deer in deer_list:
		if not is_instance_valid(deer): continue
		if not deer.is_alive: continue
		var d: float = w.global_position.distance_to(deer.global_position)
		if d >= detect_range: continue
		var score: float = (detect_range - d) / detect_range
		score += 0.3
		if deer.health < 20.0: score += 0.4
		if score > best_score:
			best = deer
			best_score = score
	
	return best


func count_nearby_villagers(pos: Vector3) -> int:
	var tracker = w.get_node_or_null("/root/EntityTracker")
	if tracker:
		var nearby: Array = tracker.get_nearby(pos, w.GROUP_SCARE_RANGE, "villagers")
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
		if is_instance_valid(v) and v.needs.is_alive:
			if pos.distance_to(v.global_position) < w.GROUP_SCARE_RANGE:
				fallback_count += 1
	return fallback_count


func should_flee_from_group() -> bool:
	return count_nearby_villagers(w.global_position) >= w.GROUP_SCARE_COUNT


# ═══ MANADA ═══

func howl_pack_attack(prey: Node) -> void:
	if w.wolf_type == "pup": return
	if w._howl_cooldown > 0.0: return
	w._howl_cooldown = 15.0
	
	var call_range: float = w.PACK_CALL_RANGE
	if w.wolf_type == "alpha": call_range *= 1.5
	
	var wolves_in_group = w.get_tree().get_nodes_in_group("wolves")
	var recruited: int = 0
	for other_wolf in wolves_in_group:
		if other_wolf == w: continue
		if not is_instance_valid(other_wolf): continue
		if not other_wolf.is_alive: continue
		if other_wolf.state != w.WolfState.ROAMING and other_wolf.state != w.WolfState.IDLE_AT_DEN:
			continue
		if w.global_position.distance_to(other_wolf.global_position) > call_range:
			continue
		other_wolf._join_pack_hunt(prey)
		recruited += 1
	
	if recruited > 0 and w._gm:
		w._gm.emit_signal("notification", "🐺🌙 Manada de lobos aullando (%d lobos cazando)" % (recruited + 1), "danger")


func notify_alpha_fleeing() -> void:
	if w.wolf_type != "alpha": return
	var wolves_in_group = w.get_tree().get_nodes_in_group("wolves")
	for other_wolf in wolves_in_group:
		if other_wolf == w: continue
		if not is_instance_valid(other_wolf): continue
		if not other_wolf.is_alive: continue
		if w.global_position.distance_to(other_wolf.global_position) > w.PACK_CALL_RANGE:
			continue
		if other_wolf.state in [w.WolfState.CHASING, w.WolfState.ATTACKING, w.WolfState.STALKING]:
			other_wolf._flee_to_den()


# ═══ COMBATE ═══

func do_attack() -> void:
	if not w._is_target_valid(): return
	var v = w._target
	if not is_instance_valid(v): return
	var gm = w._gm
	var actual_damage: float = w.damage
	if gm and gm.season == 3: actual_damage *= 1.3
	
	if v.has_method("take_damage"):
		v.take_damage(actual_damage)
		if w._attack_cooldown <= 0.1 and gm:
			gm.emit_signal("notification", "🐺 ¡Lobos cazando un ciervo!", "warning")
		if not v.is_alive:
			w._target = null
			w.state = w.WolfState.EATING
			w._state_timer = randf_range(3.0, 5.0)
		return
	
	v.needs.health -= actual_damage
	if randf() < 0.05 and not v.needs.is_sick:
		v.needs.is_sick = true
		v.needs.sickness_type = "rabies"
		v.needs.sickness_timer = randf_range(5.0, 10.0)
		if gm: gm.emit_signal("notification",
			"🦠 ¡%s fue infectado con rabia!" % v.villager_name, "danger")
	if w._attack_cooldown <= 0.1 and gm:
		gm.emit_signal("notification",
			"🐺 ¡Un lobo está atacando a %s!" % v.villager_name, "danger")
	if v.needs.health <= 0.0:
		v.needs.is_alive = false
		v.needs.cause_of_death = "lobo"
		w._target = null
		w.state = w.WolfState.EATING
		w._state_timer = randf_range(3.0, 5.0)


func die() -> void:
	w.is_alive = false
	w.velocity = Vector3.ZERO
	var fm = w._fm
	if fm and fm.has_method("add_wolf_meat_drop"):
		fm.add_wolf_meat_drop()
	var gm = w._gm
	if gm:
		gm.emit_signal("notification", "🐺☠️ Lobo eliminado (+🥩)", "success")
	var tween: Tween = w.create_tween()
	if not tween: return
	tween.tween_property(w, "scale", Vector3.ZERO, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func():
		if not is_instance_valid(w): return
		# No queue_free — dejar que WolfManager lo recicle al pool
		w.visible = false
		w.set_physics_process(false)
		w.set_process(false)
		w.collision_layer = 0
	)
