## BanditCamp3D — Campamento bandido en un cayo del archipiélago.
## Estructura:
##   - Tienda principal  (tent_detailedOpen.glb)
##   - Hoguera           (campfire_stones.glb)
##   - Poste vigía       (palisade_post.glb)  ← archer que dispara flechas
##   - 1-2 bandidos residentes (siempre respawnea desde el cayo)
##
## Destrucción:
##   Al recibir suficiente daño, notifica al BanditManager3D y se desactiva.
## Integración:
##   WorldGenerator3D lo instancia en _spawn_bandit_camps() tras la generación.
extends Node3D

# ── Assets ────────────────────────────────────────────────────────────────────
const TENT_MESH     = "res://assets/kenney/tent_detailedOpen.glb"
const CAMPFIRE_MESH = "res://assets/kenney/campfire_stones.glb"
const POST_MESH     = "res://assets/buildings/palisade_post.glb"
const BANDIT_SCRIPT = preload("res://scripts/enemies/Bandit3D.gd")
const ARROW_SHOOTER = preload("res://scripts/combat/ArrowShooter.gd")

# ── Parámetros configurables ──────────────────────────────────────────────────
@export var aggression: float = 0.7        ## 0-1, copiado del cayo
@export var cay_id: int = -1              ## ID del cayo en IslandGenerator
@export var max_health: float = 200.0     ## Salud total del campamento
@export var arrow_damage: float = 12.0    ## Daño de flechas del vigía
@export var detection_range: float = 35.0 ## Rango de detección del vigía
@export var attack_range: float = 28.0    ## Rango de disparo del vigía
@export var attack_cooldown: float = 3.5  ## Segundos entre disparos

# ── Estado ───────────────────────────────────────────────────────────────────
var health: float = 0.0
var is_active: bool = true
var _world: Node3D = null
var _bandit_manager: Node = null
var _residents: Array[CharacterBody3D] = []

# ── Nodos visuales ────────────────────────────────────────────────────────────
var _tent_node: Node3D = null
var _campfire_node: Node3D = null
var _post_node: Node3D = null   ## El poste es el origen del disparo

# ── Lógica del vigía ──────────────────────────────────────────────────────────
var _scan_timer: float = 0.0
var _attack_timer: float = 0.0
var _cached_target: Node3D = null

# ── Señales ───────────────────────────────────────────────────────────────────
signal camp_destroyed(camp: Node3D)

# ─────────────────────────────────────────────────────────────────────────────

func _ready() -> void:
	health = max_health
	# Escalonar scan_timer para que no todos los campamentos procesen en el mismo frame
	_scan_timer = randf_range(0.0, 2.0)
	_find_references()
	_build_visual()
	if OS.is_debug_build():
		print("[BanditCamp] 🏴 Campamento #%d spawneado en %s | agr=%.0f%%" % [
			cay_id, global_position, aggression * 100.0])

func _find_references() -> void:
	var svc := get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_world": "world_generator", "_bandit_manager": "bandit_manager"})
	else:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
		_bandit_manager = get_node_or_null("/root/Main/BanditManager")

# ── Construcción Visual ───────────────────────────────────────────────────────

func _build_visual() -> void:
	"""Instancia tienda, hoguera y poste del vigía alrededor del centro del cayo."""
	var h_base: float = global_position.y

	# Tienda — ligeramente desplazada del centro
	if ResourceLoader.exists(TENT_MESH):
		var tent_scene: PackedScene = load(TENT_MESH)
		_tent_node = tent_scene.instantiate()
		_tent_node.position = Vector3(-1.5, h_base, -1.0)
		_tent_node.rotation_degrees.y = randf_range(0, 360)
		_tent_node.scale = Vector3.ONE * 1.2
		add_child(_tent_node)

	# Hoguera — centro del campamento
	if ResourceLoader.exists(CAMPFIRE_MESH):
		var fire_scene: PackedScene = load(CAMPFIRE_MESH)
		_campfire_node = fire_scene.instantiate()
		_campfire_node.position = Vector3(0, h_base, 0)
		add_child(_campfire_node)

	# Poste vigía — desde aquí disparan las flechas
	if ResourceLoader.exists(POST_MESH):
		var post_scene: PackedScene = load(POST_MESH)
		_post_node = post_scene.instantiate()
		_post_node.position = Vector3(2.5, h_base, 1.5)
		_post_node.scale = Vector3.ONE * 1.1
		add_child(_post_node)
	else:
		# Fallback: nodo vacío como origen de flechas
		_post_node = Node3D.new()
		_post_node.position = Vector3(2.5, h_base + 2.0, 1.5)
		add_child(_post_node)

# ── Proceso ───────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not is_active:
		return
	_update_archer(delta)
	_update_residents()

func _update_archer(delta: float) -> void:
	"""Vigía del poste: escanea, detecta y dispara flechas a enemigos."""
	_scan_timer -= delta
	_attack_timer -= delta

	if _scan_timer <= 0.0:
		_scan_timer = 2.0
		_cached_target = _find_nearest_target()

	if _cached_target == null or not is_instance_valid(_cached_target):
		_cached_target = null
		return

	var dist: float = global_position.distance_to(_cached_target.global_position)
	if dist > detection_range:
		_cached_target = null
		return

	if dist <= attack_range and _attack_timer <= 0.0:
		_attack_timer = attack_cooldown
		_shoot_at(_cached_target)

func _find_nearest_target() -> Node3D:
	"""Busca jugador o aldeanos dentro del rango de detección."""
	var best_dist: float = detection_range
	var best: Node3D = null

	# Jugador
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player and is_instance_valid(player):
		var d := global_position.distance_to(player.global_position)
		if d < best_dist:
			best_dist = d
			best = player

	# Aldeanos en el rango (poco probable desde el cayo, pero por completitud)
	for v in get_tree().get_nodes_in_group("villagers"):
		if not is_instance_valid(v): continue
		var d := global_position.distance_to(v.global_position)
		if d < best_dist:
			best_dist = d
			best = v

	return best

func _shoot_at(target: Node3D) -> void:
	"""Dispara una flecha desde el poste hacia el objetivo."""
	if not is_instance_valid(target): return
	if not is_instance_valid(_post_node): return

	# Probabilidad de fallo según distancia (más lejos = más fallas)
	var dist: float = _post_node.global_position.distance_to(target.global_position)
	var hit_chance: float = clampf(1.0 - (dist / attack_range) * 0.4, 0.55, 0.95)

	if randf() < hit_chance:
		ArrowShooter.shoot(_post_node, target, arrow_damage * aggression, self)
	# else: flecha fallada — no dispara nada (simplificado)

	if OS.is_debug_build():
		print("[BanditCamp] 🏹 Cayo %d → disparo a %s (dist=%.0fm, hit=%.0f%%)" % [
			cay_id, target.name, dist, hit_chance * 100.0])

# ── Residentes ────────────────────────────────────────────────────────────────

func _update_residents() -> void:
	"""Limpia residentes muertos (el respawn lo maneja BanditManager en la siguiente oleada)."""
	_residents = _residents.filter(func(b): return is_instance_valid(b) and b.get("is_alive") == true)

func register_resident(bandit: CharacterBody3D) -> void:
	"""BanditManager llama esto para registrar bandidos residentes del cayo."""
	if not _residents.has(bandit):
		_residents.append(bandit)

# ── Daño y Destrucción ────────────────────────────────────────────────────────

func take_damage(damage: float, _attacker: Node = null) -> void:
	"""El campamento puede recibir daño del jugador para destruirlo."""
	if not is_active: return
	health -= damage
	if OS.is_debug_build():
		print("[BanditCamp] 💥 Cayo %d recibe %.0f daño → salud: %.0f/%.0f" % [
			cay_id, damage, health, max_health])
	if health <= 0.0:
		_destroy()

func _destroy() -> void:
	"""Destruye el campamento: notifica al BanditManager y desactiva el nodo."""
	is_active = false

	# Notificar al BanditManager para poner el cayo en cooldown
	if is_instance_valid(_bandit_manager) and _bandit_manager.has_method("notify_camp_destroyed"):
		_bandit_manager.notify_camp_destroyed(global_position)

	# Expulsar residentes (los hace flee/huir)
	for b in _residents:
		if is_instance_valid(b) and b.has_method("set"):
			b.set("state", 3)  # Estado flee si existe

	emit_signal("camp_destroyed", self)

	# Pequeño delay antes de eliminar el nodo visual
	await get_tree().create_timer(2.0).timeout
	queue_free()

# ── Serialización ─────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {
		"cay_id":    cay_id,
		"health":    health,
		"active":    is_active,
		"px": global_position.x,
		"py": global_position.y,
		"pz": global_position.z,
	}
