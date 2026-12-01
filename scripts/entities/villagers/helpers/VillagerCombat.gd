class_name VillagerCombat
extends RefCounted

@warning_ignore("shadowed_global_identifier")
const CombatData = preload("res://scripts/combat/CombatData.gd")

var v: Villager3D

func _init(villager: Villager3D) -> void:
	v = villager

func detect_wolves(delta: float) -> void:
	if v.state in [v.State.FLEEING_WOLF, v.State.HIDING,
		v.State.WATCHMAN_CLIMBING, v.State.WATCHMAN_GUARDING]:
		return
	if v.state == v.State.SLEEPING:
		if v.home_ref != null:
			var ht: String = v.home_ref.type
			if ht in ["hut", "house", "stone_house"]:
				return
	
	v.wolf_detect_timer -= delta
	if v.wolf_detect_timer > 0.0: return
	v.wolf_detect_timer = v.WOLF_DETECT_INTERVAL
	
	var nearest_wolf: Node = null
	var tracker = v._tracker
	if tracker:
		var nearby_wolves: Array = tracker.get_nearby(v.global_position, v.WOLF_DETECT_RANGE, "wolves")
		var nearest_dist: float = v.WOLF_DETECT_RANGE
		for wolf in nearby_wolves:
			if not is_instance_valid(wolf) or not wolf.is_alive: continue
			if wolf.state in [wolf.WolfState.STALKING, wolf.WolfState.CIRCLING, wolf.WolfState.CHASING, wolf.WolfState.ATTACKING]:
				var dist: float = v.global_position.distance_to(wolf.global_position)
				if dist < nearest_dist:
					nearest_wolf = wolf
					nearest_dist = dist
	else:
		var wolves = v.get_tree().get_nodes_in_group("wolves")
		var nearest_dist: float = v.WOLF_DETECT_RANGE
		for wolf in wolves:
			if not is_instance_valid(wolf) or not wolf.is_alive: continue
			if wolf.state in [wolf.WolfState.STALKING, wolf.WolfState.CIRCLING, wolf.WolfState.CHASING, wolf.WolfState.ATTACKING]:
				var dist: float = v.global_position.distance_to(wolf.global_position)
				if dist < nearest_dist:
					nearest_wolf = wolf
					nearest_dist = dist
	
	if nearest_wolf:
		if v.is_militia:
			if v.state in [v.State.MILITIA_RALLYING, v.State.MILITIA_PATROLLING,
				v.State.MILITIA_ENGAGING, v.State.MILITIA_FIGHTING, v.State.MILITIA_RETREATING]:
				return
			var rally: Vector3 = v._camp_pos
			v._change_state(MilitiaState.new(v, rally, v.weapon, v.armor))
		else:
			v._target_pos = v._camp_pos
			v._change_state(FleeingWolfState.new(v, nearest_wolf))

func recruit_militia(rally_point: Vector3 = Vector3.ZERO) -> bool:
	"""Reclutar a este aldeano como miliciano. Requiere cuartel con slots."""
	if v.is_militia: return false
	if not v.needs.is_alive: return false
	if v.state == v.State.SLEEPING: return false
	
	if not v._bm: return false
	var barracks: BuildingInstance = null
	var total_slots: int = 0
	var current_militia: int = 0
	
	var barracks_list: Array = v._bm.get_buildings_of_type("barracks") if v._bm.has_method("get_buildings_of_type") else []
	if barracks_list.is_empty():
		for b in v._bm.placed_buildings:
			if b.type == "barracks" and b.active:
				barracks_list.append(b)
	
	for b in barracks_list:
		if b.active:
			total_slots += b.data.get("provides", {}).get("militia_slots", 6)
			if barracks == null:
				barracks = b
	
	if barracks == null:
		if v._gm:
			v._gm.game_notification.emit(
				"🏰 Se necesita un Cuartel para reclutar milicia", "warning")
		return false
	
	if v._vm:
		for vil in v._vm.villagers:
			if is_instance_valid(vil) and vil.is_militia:
				current_militia += 1
	
	if current_militia >= total_slots:
		if v._gm:
			v._gm.game_notification.emit(
				"🏰 Cuartel lleno (%d/%d milicianos)" % [current_militia, total_slots], "warning")
		return false
	
	v.is_militia = true
	
	v.prev_job = v.job
	v.prev_workplace = v.workplace_ref
	if v.workplace_ref != null:
		var wlist: Array = v.workplace_ref.workers
		if v in wlist:
			wlist.erase(v)
	
	var built: Array[String] = []
	if v._bm.has_method("get_built_types"):
		built = v._bm.get_built_types()
	# Salmar: si hay acero de sal en los almacenes, este miliciano se lleva una espada de sal.
	if v._gm and v._gm.has_method("spend_resource") and v._gm.spend_resource("salt_steel", 1):
		built.append("salt_steel")
	v.weapon = CombatData.get_best_weapon(built)
	v.armor = CombatData.get_best_armor(built)
	
	var rally: Vector3 = rally_point if rally_point != Vector3.ZERO else barracks.position
	v._change_state(MilitiaState.new(v, rally, v.weapon, v.armor))
	
	return true

func dismiss_militia() -> void:
	"""Despedir a este aldeano de la milicia. Vuelve a su trabajo."""
	if not v.is_militia: return
	v.is_militia = false
	if v.prev_job != "" and v.prev_job != "idle":
		v.job = v.prev_job
		v.workplace_ref = v.prev_workplace
		if v.workplace_ref != null and "active" in v.workplace_ref and v.workplace_ref.active:
			if "workers" in v.workplace_ref:
				var workers: Array = v.workplace_ref.workers
				if v not in workers:
					workers.append(v)
					if OS.is_debug_build():
						print("[🔧 DismissMilitia] %s re-agregado a workers de %s (ahora %d workers)" % [
							v.villager_name, v.workplace_ref.data.get("name", v.workplace_ref.type), workers.size()])
				else:
					if OS.is_debug_build():
						print("[🔧 DismissMilitia] %s YA estaba en workers de %s" % [
							v.villager_name, v.workplace_ref.data.get("name", v.workplace_ref.type)])
	v.prev_job = ""
	v.prev_workplace = null

func take_damage(amount: float) -> void:
	"""Recibir daño de enemigos. Centraliza lógica de damage."""
	if not v.is_alive: return
	var armor_def: float = CombatData.ARMORS.get(v.armor, {}).get("defense", 0)
	var final_dmg: float = maxf(amount - armor_def, 1.0)
	v.needs.health -= final_dmg
	if v.needs.health <= 0:
		v.needs.health = 0
		v.needs.is_alive = false
		v._die()

func die() -> void:
	if not v.is_alive: return
	v.is_alive = false
	v.needs.is_alive = false
	v.set_physics_process(false)
	v.before_death.emit(v)
	v.velocity = Vector3.ZERO
	if v.current_state:
		v.current_state.exit()
		v.current_state = null
	
	if v._food:
		v._food.unreserve_home_ration()
	if v._work:
		v._work.unreserve_pile()
		
	var gm = v._gm
	var cod: String = v.needs.cause_of_death if v.needs.cause_of_death else "desconocida"
	if gm:
		gm.register_death(v.villager_name)
		gm.game_notification.emit("☠️ %s ha fallecido (%s)." % [v.villager_name, cod], "danger")
		
	if v.home_ref != null:
		var occ: Array = v.home_ref.occupants
		if v in occ:
			occ.erase(v)
			
	if v._bm and "placed_buildings" in v._bm:
		for b in v._bm.placed_buildings:
			if b.has("workers"):
				var workers: Array = b.workers
				if v in workers:
					if OS.is_debug_build():
						print("[🔧 VillagerDie] %s removido de workers de %s (quedan %d)" % [
							v.villager_name, b.data.get("name", b.type), workers.size() - 1])
					workers.erase(v)
					var b_data: Dictionary = b.data
					if b_data.get("job_type", "") != "" and v._bm._construction:
						if OS.is_debug_build():
							print("[🔧 VillagerDie] Disparando auto_assign_worker para %s" % b.data.get("name", b.type))
						v._bm._construction.auto_assign_worker(b)
	
	if v._bm and "construction_sites" in v._bm:
		for site in v._bm.construction_sites:
			if site.has("haulers"):
				var haulers: Array = site.haulers
				if v in haulers:
					haulers.erase(v)
			if site.has("builders"):
				var builders: Array = site.builders
				if v in builders:
					builders.erase(v)
	
	if v._work:
		for res_key in v.inventory:
			var amount: int = v.inventory.get(res_key, 0)
			if amount > 0:
				v._work.spawn_resource_pile(v.global_position, res_key, amount)
		v.inventory.clear()

	v.workplace_ref = null
	
	if v._visual:
		v._visual.detach_axe()
	
	var militia_weapon = v.get_node_or_null("MilitiaWeapon")
	if militia_weapon:
		militia_weapon.queue_free()
				
	v._set_visible(true)
	if v.is_inside_tree():
		var tween := v.create_tween()
		tween.tween_property(v, "rotation:x", -PI / 2, 0.4)
		tween.tween_property(v, "position:y", v.position.y - 0.5, 1.2)
		tween.tween_property(v, "scale", Vector3.ONE * 0.01, 0.5)
		tween.finished.connect(func():
			if is_instance_valid(v):
				v.set_process(false)
		)
	else:
		v.set_process(false)
