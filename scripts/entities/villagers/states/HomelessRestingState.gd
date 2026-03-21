class_name HomelessRestingState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  HomelessRestingState.gd — Aldeano sin hogar descansa junto a la fogata
##  Penalizaciones: calor, felicidad, energía reducida, vulnerable a lobos
## ═══════════════════════════════════════════════════════════

enum Phase {WALKING, SITTING}

var _phase: Phase = Phase.WALKING
var _homeless_icon: Sprite3D = null
var _blink_timer: float = 0.0
var _sit_timer: float = 0.0
static var _homeless_tex_cache: Texture2D = null

# Debug: capturar necesidades iniciales
var _entry_energy: float = 0.0
var _entry_hunger: float = 0.0
var _entry_thirst: float = 0.0
var _entry_time: float = 0.0

# ── Penalizaciones ──
const WARMTH_LOSS_PER_SEC: float = 0.004  # ~-15/hora  (15/3600)
const HAPPINESS_LOSS_PER_SEC: float = 0.002  # ~-8/noche de 4000s
const ENERGY_RECOVERY_RATE: float = 0.02  # Recupera ~30 en una noche (~1500s game)
const COLD_HEALTH_LOSS: float = 0.0006  # -2/hora cuando calor < 20
const CAMPFIRE_WARMTH_BONUS: float = 0.001  # +3/hora si cerca de fogata


func get_state_name() -> String: return "HOMELESS_RESTING"
func get_state_enum() -> int: return villager.State.HOMELESS_RESTING
func is_long_duration() -> bool: return true


func enter() -> void:
	_phase = Phase.WALKING
	
	# Buscar posición de la fogata (camp) + offset aleatorio
	var camp_pos: Vector3 = villager._camp_pos
	var angle: float = randf() * TAU
	var offset: float = randf_range(2.0, 4.0)
	villager._target_pos = camp_pos + Vector3(cos(angle), 0, sin(angle)) * offset
	
	# Ajustar altura del terreno
	if villager._world and villager._world.has_method("get_height"):
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	
	# Crear icono de sin hogar sobre la cabeza
	_create_homeless_icon()
	
	# Capturar needs al entrar para el resumen de salida
	_entry_energy = villager.needs.energy
	_entry_hunger = villager.needs.hunger
	_entry_thirst = villager.needs.thirst
	var gm = villager._gm
	_entry_time = gm.hour if gm else 0.0
	var current_day: int = gm.day if gm else -1
	var last_notified_day: int = villager.get_meta("homeless_notif_day", -1)
	if current_day != last_notified_day:
		villager.set_meta("homeless_notif_day", current_day)
		if gm and gm.has_signal("game_notification"):
			gm.game_notification.emit(
				"🏚️ %s no tiene hogar — ¡necesita una vivienda!" % villager.villager_name,
				"danger")


func exit() -> void:
	# Resumen al salir
	if villager.AI_DEBUG:
		var gm = villager._gm
		var exit_hour: float = gm.hour if gm else 0.0
		print("[🏚️ %s] Salió de HOMELESS_RESTING — durmió h:%.0f→%.0f | E:%.0f→%.0f H:%.0f→%.0f T:%.0f→%.0f" % [
			villager.villager_name, _entry_time, exit_hour,
			_entry_energy, villager.needs.energy,
			_entry_hunger, villager.needs.hunger,
			_entry_thirst, villager.needs.thirst])
	# revertir postura visual de sentado
	if villager._visual and villager._visual.has_method("set_sitting"):
		villager._visual.set_sitting(false)
	# Quitar icono
	_remove_homeless_icon()


func physics_update(delta: float) -> VillagerState:
	match _phase:
		Phase.WALKING:
			villager._move_toward_target(delta, villager.BASE_SPEED * 0.8)
			if villager._arrived():
				villager.velocity = Vector3.ZERO
				_phase = Phase.SITTING
				# Poner al aldeano en postura baja (sentado)
				if villager._visual and villager._visual.has_method("set_sitting"):
					villager._visual.set_sitting(true)
		
		Phase.SITTING:
			villager.velocity = Vector3.ZERO
			_sit_timer += delta
			
			# ── intentar comer del almacén mientras descansa ──
			if villager.needs.hunger < 20.0 and villager._eat_cooldown <= 0.0:
				var eat_st = villager._try_eat()
				if eat_st != null:
					if villager.AI_DEBUG:
						print("[🏚️ %s] Come mientras duerme en fogata (H:%.0f)" % [
							villager.villager_name, villager.needs.hunger])
					return eat_st
				villager._eat_cooldown = 30.0  # Evitar chequear cada frame
			
			# ── Aplicar penalizaciones usando API de needs (H-06) ──
			var needs = villager.needs
			if needs:
				# Calor: pierde rápido (sin techo)
				if needs.has_method("modify_warmth"):
					needs.modify_warmth(-WARMTH_LOSS_PER_SEC * delta)
				else:
					needs.warmth = maxf(needs.warmth - WARMTH_LOSS_PER_SEC * delta, 0.0)
				
				# Bonus de fogata si está cerca
				var dist_to_camp: float = villager.global_position.distance_to(villager._camp_pos)
				if dist_to_camp < 5.0:
					if needs.has_method("modify_warmth"):
						needs.modify_warmth(CAMPFIRE_WARMTH_BONUS * delta)
					else:
						needs.warmth = minf(needs.warmth + CAMPFIRE_WARMTH_BONUS * delta, 100.0)
				
				# Felicidad: baja
				if needs.has_method("modify_happiness"):
					needs.modify_happiness(-HAPPINESS_LOSS_PER_SEC * delta)
				else:
					needs.happiness = maxf(needs.happiness - HAPPINESS_LOSS_PER_SEC * delta, 0.0)
				
				# Energía: se recupera MUY lento (30% de lo normal)
				if needs.has_method("modify_energy"):
					needs.modify_energy(ENERGY_RECOVERY_RATE * delta)
				else:
					needs.energy = minf(needs.energy + ENERGY_RECOVERY_RATE * delta, 100.0)
				
				# Hipotermia: si calor muy bajo, pierde salud
				if needs.warmth < 20.0:
					if needs.has_method("modify_health"):
						needs.modify_health(-COLD_HEALTH_LOSS * delta)
					else:
						needs.health = maxf(needs.health - COLD_HEALTH_LOSS * delta, 0.0)
			
			# Parpadeo del icono homeless
			_blink_timer += delta
			if _homeless_icon and is_instance_valid(_homeless_icon):
				# Parpadeo suave con seno
				var alpha: float = 0.6 + 0.4 * sin(_blink_timer * 3.0)
				_homeless_icon.modulate.a = alpha
	
	# Salir solo cuando llega la hora de trabajar (mañana)
	# is_work_done_time() = true desde las 18:00 hasta las 07:00
	# Cuando is_work_done_time() sea false = es hora de trabajar → salir
	if not villager.is_work_done_time() and not villager.is_bed_time():
		if villager.AI_DEBUG:
			print("[🏚️ %s] Es hora de trabajar → saliendo de fogata (E:%.0f H:%.0f T:%.0f)" % [
				villager.villager_name, villager.needs.energy, villager.needs.hunger, villager.needs.thirst])
		return IdleState.new(villager)
	
	return null


func _create_homeless_icon() -> void:
	"""Crear icono de 'sin hogar' sobre la cabeza (casita low poly tachada)."""
	if _homeless_icon and is_instance_valid(_homeless_icon): return
	
	# Cache estático para evitar load() síncrono cada vez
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
