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
var _notified: bool = false
var _sit_timer: float = 0.0

# ── Penalizaciones ──
const WARMTH_LOSS_PER_SEC: float = 0.004  # ~-15/hora  (15/3600)
const HAPPINESS_LOSS_PER_SEC: float = 0.002  # ~-8/noche de 4000s
const ENERGY_RECOVERY_RATE: float = 0.003  # 30% de la tasa normal (~0.01)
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
	
	# Notificación al jugador (solo la primera vez esta noche)
	if not _notified:
		_notified = true
		var gm = villager._gm
		if gm and gm.has_signal("game_notification"):
			gm.game_notification.emit(
				"🏚️ %s no tiene hogar — ¡necesita una vivienda!" % villager.villager_name,
				"danger")


func exit() -> void:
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
			
			# ── Aplicar penalizaciones ──
			var needs = villager.needs
			if needs:
				# Calor: pierde rápido (sin techo)
				needs.warmth -= WARMTH_LOSS_PER_SEC * delta
				needs.warmth = maxf(needs.warmth, 0.0)
				
				# Bonus de fogata si está cerca
				var dist_to_camp: float = villager.global_position.distance_to(villager._camp_pos)
				if dist_to_camp < 5.0:
					needs.warmth += CAMPFIRE_WARMTH_BONUS * delta
					needs.warmth = minf(needs.warmth, 100.0)
				
				# Felicidad: baja
				needs.happiness -= HAPPINESS_LOSS_PER_SEC * delta
				needs.happiness = maxf(needs.happiness, 0.0)
				
				# Energía: se recupera MUY lento (30% de lo normal)
				needs.energy += ENERGY_RECOVERY_RATE * delta
				needs.energy = minf(needs.energy, 100.0)
				
				# Hipotermia: si calor muy bajo, pierde salud
				if needs.warmth < 20.0:
					needs.health -= COLD_HEALTH_LOSS * delta
					needs.health = maxf(needs.health, 0.0)
			
			# Parpadeo del icono homeless
			_blink_timer += delta
			if _homeless_icon and is_instance_valid(_homeless_icon):
				# Parpadeo suave con seno
				var alpha: float = 0.6 + 0.4 * sin(_blink_timer * 3.0)
				_homeless_icon.modulate.a = alpha
	
	# BUG-9 fix: usar is_bed_time() para respetar traits EARLY_BIRD/NIGHT_OWL
	if not villager.is_bed_time():
		return IdleState.new(villager)
	
	return null


func _create_homeless_icon() -> void:
	"""Crear icono Sprite3D de 'sin hogar' sobre la cabeza."""
	if _homeless_icon and is_instance_valid(_homeless_icon): return
	
	var tex = load("res://assets/ui/icons/homeless.png")
	if not tex: return
	
	_homeless_icon = Sprite3D.new()
	_homeless_icon.name = "HomelessIcon"
	_homeless_icon.texture = tex
	_homeless_icon.pixel_size = 0.0012
	_homeless_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_homeless_icon.no_depth_test = true
	_homeless_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_homeless_icon.position = Vector3(0, 2.8, 0)  # Sobre la cabeza
	_homeless_icon.modulate = Color(1.0, 0.6, 0.4, 1.0)  # Tinte rojo-naranja
	
	villager.add_child(_homeless_icon)


func _remove_homeless_icon() -> void:
	"""Quitar icono de sin hogar."""
	if _homeless_icon and is_instance_valid(_homeless_icon):
		_homeless_icon.queue_free()
	_homeless_icon = null
