class_name HomelessRestingState
extends VillagerState

enum Phase {WALKING, SITTING}

var _phase: Phase = Phase.WALKING
var _homeless_icon: Sprite3D = null
var _blink_timer: float = 0.0
var _sit_timer: float = 0.0
static var _homeless_tex_cache: Texture2D = null

var _entry_energy: float = 0.0
var _entry_hunger: float = 0.0
var _entry_thirst: float = 0.0
var _entry_time: float = 0.0

const WARMTH_LOSS_PER_SEC: float = 0.004
const HAPPINESS_LOSS_PER_SEC: float = 0.002
const ENERGY_RECOVERY_RATE: float = 0.02
const COLD_HEALTH_LOSS: float = 0.0006
## Calor de la fogata del campamento, por segundo, en la MISMA escala que el frío del
## C++ (villager_needs.cpp: invierno de noche −2,0/s a la intemperie). Con 0,001 los
## que no tenían casa se morían de frío al lado del fuego. Con 2,2 una noche de
## invierno junto a la fogata se aguanta; bajo la lluvia (−3,3/s) igual se pierde calor.
const CAMPFIRE_WARMTH_BONUS: float = 2.2
const CAMPFIRE_RADIUS: float = 7.0

func get_state_name() -> String: return "HOMELESS_RESTING"
func get_state_enum() -> int: return villager.State.HOMELESS_RESTING
func is_long_duration() -> bool: return true

func enter() -> void:
	_phase = Phase.WALKING
	
	var camp_pos: Vector3 = villager._camp_pos
	var angle: float = randf() * TAU
	var offset: float = randf_range(2.0, 4.0)
	villager._target_pos = camp_pos + Vector3(cos(angle), 0, sin(angle)) * offset
	
	if villager._world and villager._world.has_method("get_height"):
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	
	_create_homeless_icon()
	
	_entry_energy = villager.needs.energy
	_entry_hunger = villager.needs.hunger
	_entry_thirst = villager.needs.thirst
	var gm = villager._gm
	_entry_time = gm.hour if gm else 0.0
	# Un solo aviso por noche para toda la aldea (antes, uno por aldeano: 8 seguidos).
	var current_day: int = gm.day if gm else -1
	if gm and int(gm.get_meta("homeless_notif_day", -1)) != current_day:
		gm.set_meta("homeless_notif_day", current_day)
		var sin_casa := 0
		var vm = villager._vm
		if vm and "villagers" in vm:
			for other in vm.villagers:
				if is_instance_valid(other) and other.is_alive and other.home_ref == null:
					sin_casa += 1
		if gm.has_signal("game_notification"):
			gm.game_notification.emit(
				"🏚️ %d aldeanos duermen a la intemperie: construí chozas antes del frío." % maxi(sin_casa, 1),
				"danger")

func exit() -> void:
	if villager._visual and villager._visual.has_method("set_sitting"):
		villager._visual.set_sitting(false)
	_remove_homeless_icon()

func physics_update(delta: float) -> VillagerState:
	match _phase:
		Phase.WALKING:
			villager._move_toward_target(delta, villager.BASE_SPEED * 0.8)
			if villager._arrived():
				villager.velocity = Vector3.ZERO
				_phase = Phase.SITTING
				if villager._visual and villager._visual.has_method("set_sitting"):
					villager._visual.set_sitting(true)
		
		Phase.SITTING:
			villager.velocity = Vector3.ZERO
			_sit_timer += delta
			
			# Sed crítica — SALIR a beber inmediatamente
			if villager.needs.thirst < Villager3D.THIRST_CRITICAL:
				var water_pos: Vector3 = villager._find_water_pos()
				if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
					water_pos = villager.home_ref.position
				villager._target_pos = water_pos
				return WaterState.new(villager)
			
			# Hambre crítica — intentar comer
			if villager.needs.hunger < Villager3D.HUNGER_CRITICAL and villager._eat_cooldown <= 0.0:
				var eat_st = villager._try_eat()
				if eat_st != null:
					return eat_st
				villager._eat_cooldown = 30.0
			
			var needs = villager.needs
			if needs:
				if needs.has_method("modify_warmth"):
					needs.modify_warmth(-WARMTH_LOSS_PER_SEC * delta)
				else:
					needs.warmth = maxf(needs.warmth - WARMTH_LOSS_PER_SEC * delta, 0.0)
				
				var dist_to_camp: float = villager.global_position.distance_to(villager._camp_pos)
				if dist_to_camp < CAMPFIRE_RADIUS:
					if needs.has_method("modify_warmth"):
						needs.modify_warmth(CAMPFIRE_WARMTH_BONUS * delta)
					else:
						needs.warmth = minf(needs.warmth + CAMPFIRE_WARMTH_BONUS * delta, 100.0)
				
				if needs.has_method("modify_happiness"):
					needs.modify_happiness(-HAPPINESS_LOSS_PER_SEC * delta)
				else:
					needs.happiness = maxf(needs.happiness - HAPPINESS_LOSS_PER_SEC * delta, 0.0)
				
				if needs.has_method("modify_energy"):
					needs.modify_energy(ENERGY_RECOVERY_RATE * delta)
				else:
					needs.energy = minf(needs.energy + ENERGY_RECOVERY_RATE * delta, 100.0)
				
				if needs.warmth < 20.0:
					if needs.has_method("modify_health"):
						needs.modify_health(-COLD_HEALTH_LOSS * delta)
					else:
						needs.health = maxf(needs.health - COLD_HEALTH_LOSS * delta, 0.0)
			
			_blink_timer += delta
			if _homeless_icon and is_instance_valid(_homeless_icon):
				var alpha: float = 0.6 + 0.4 * sin(_blink_timer * 3.0)
				_homeless_icon.modulate.a = alpha
	
	var is_night_guard: bool = villager.job == "watchman" and villager.workplace_ref != null and "night_guard" in villager.workplace_ref and villager.workplace_ref.night_guard
	if (not villager.is_work_done_time() and not villager.is_bed_time()) or (is_night_guard and villager.needs.energy >= 30.0):
		return IdleState.new(villager)
	
	return null

func _create_homeless_icon() -> void:
	"""Crear icono de 'sin hogar' sobre la cabeza (casita low poly tachada)."""
	if _homeless_icon and is_instance_valid(_homeless_icon): return
	
	if _homeless_tex_cache == null:
		var path: String = "res://assets/ui/icons/homeless.png"
		if ResourceLoader.exists(path):
			_homeless_tex_cache = load(path)
	var tex = _homeless_tex_cache
	if not tex: return
	
	_homeless_icon = Sprite3D.new()
	_homeless_icon.name = "HomelessIcon"
	_homeless_icon.texture = tex
	_homeless_icon.pixel_size = 0.0015
	_homeless_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_homeless_icon.no_depth_test = true
	_homeless_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_homeless_icon.position = Vector3(0, 2.5, 0)
	_homeless_icon.modulate = Color(1.0, 1.0, 1.0, 0.9)
	
	villager.add_child(_homeless_icon)

func _remove_homeless_icon() -> void:
	"""Quitar icono de sin hogar."""
	if _homeless_icon and is_instance_valid(_homeless_icon):
		_homeless_icon.queue_free()
	_homeless_icon = null
