extends Node
## ═══════════════════════════════════════════════════════════
##  WolfManager3D.gd — Spawner y gestor de lobos
##  Genera guaridas en el mapa, spawna lobos periódicamente
## ═══════════════════════════════════════════════════════════

const WOLF_SCRIPT = preload("res://scripts/enemies/Wolf3D.gd")

var dens: Array[Dictionary] = []  # {position, wolves: Array, max_wolves}
var _world: Node3D = null
var _spawn_timer: float = 30.0  # Primer spawn a los 30 seg
var _max_dens: int = 3

const DEN_MIN_DIST_FROM_CAMP: float = 40.0
const DEN_MAX_DIST_FROM_CAMP: float = 80.0
const WOLVES_PER_DEN_MIN: int = 4
const WOLVES_PER_DEN_MAX: int = 6
const SPAWN_INTERVAL: float = 60.0


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_create_dens()


func _create_dens() -> void:
	var camp_pos: Vector3 = _world.get_center()
	
	for _i in range(_max_dens):
		for _attempt in range(20):
			var angle: float = randf() * TAU
			var dist: float = randf_range(DEN_MIN_DIST_FROM_CAMP, DEN_MAX_DIST_FROM_CAMP)
			var pos := Vector3(
				camp_pos.x + cos(angle) * dist,
				0,
				camp_pos.z + sin(angle) * dist
			)
			
			# Evitar agua
			if _world._is_water(pos.x, pos.z):
				continue
			
			pos.y = _world.get_height(pos.x, pos.z)
			
			# Verificar distancia de otras guaridas
			var too_close: bool = false
			for den in dens:
				if den["position"].distance_to(pos) < 20.0:
					too_close = true
					break
			if too_close: continue
			
			dens.append({
				"position": pos,
				"wolves": [] as Array[CharacterBody3D],
				"max_wolves": randi_range(WOLVES_PER_DEN_MIN, WOLVES_PER_DEN_MAX),
			})
			
			# Visual de la guarida (piedras oscuras)
			_create_den_visual(pos)
			break
	
	print("[Lobos] 🐺 %d guaridas creadas" % dens.size())
	
	# Spawn inicial: crear la manada completa
	for den in dens:
		_spawn_initial_pack(den)


func _create_den_visual(pos: Vector3) -> void:
	var den_node := Node3D.new()
	den_node.position = pos
	
	# Piedras oscuras formando la guarida
	for j in range(4):
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = randf_range(0.3, 0.5)
		rock.mesh = mesh
		var angle: float = j * TAU / 4.0
		rock.position = Vector3(cos(angle) * 0.6, mesh.radius * 0.5, sin(angle) * 0.6)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.22, 0.2)
		rock.material_override = mat
		den_node.add_child(rock)
	
	# Etiqueta
	var lbl := Label3D.new()
	lbl.text = "🐺 Guarida"
	lbl.position.y = 1.2
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1, 0.6, 0.6, 0.7)
	lbl.no_depth_test = true
	den_node.add_child(lbl)
	
	add_child(den_node)


func _spawn_wolf_at_den(den: Dictionary, wolf_type: String = "normal") -> void:
	if den["wolves"].size() >= den["max_wolves"]: return
	
	var wolf := CharacterBody3D.new()
	wolf.set_script(WOLF_SCRIPT)
	wolf.set("wolf_type", wolf_type)  # Asignar tipo ANTES del _ready
	wolf.den_pos = den["position"]
	
	add_child(wolf)
	wolf.global_position = den["position"] + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	if _world:
		wolf.global_position.y = _world.get_height(wolf.global_position.x, wolf.global_position.z)
	
	den["wolves"].append(wolf)


func _spawn_initial_pack(den: Dictionary) -> void:
	"""Crear la manada inicial: 1 alfa + normales + 1-2 cachorros."""
	var pack_size: int = den["max_wolves"]
	var types: Array[String] = []
	
	# 1 alfa siempre
	types.append("alpha")
	
	# 1-2 cachorros
	var pup_count: int = randi_range(1, 2)
	for _i in range(pup_count):
		types.append("pup")
	
	# El resto son normales
	while types.size() < pack_size:
		types.append("normal")
	
	# Spawnar todos
	for wtype in types:
		_spawn_wolf_at_den(den, wtype)
	
	print("[Lobos] 🐺 Manada: %s" % str(types))


func _process(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		_respawn_dead_wolves()
	
	# Limpiar lobos muertos
	for den in dens:
		var alive: Array[CharacterBody3D] = []
		for w in den["wolves"]:
			if is_instance_valid(w) and w.is_alive:
				alive.append(w)
		den["wolves"] = alive


func _respawn_dead_wolves() -> void:
	for den in dens:
		if den["wolves"].size() < den["max_wolves"]:
			var gm = get_node_or_null("/root/GameManager3D")
			var extra_chance: float = 0.3
			if gm and gm.season == 3: extra_chance = 0.7  # Invierno
			if randf() < extra_chance:
				# Tipo aleatorio para respawn
				var roll: float = randf()
				var wtype: String = "normal"
				if roll < 0.15: wtype = "alpha"
				elif roll < 0.35: wtype = "pup"
				_spawn_wolf_at_den(den, wtype)


func get_wolf_count() -> int:
	var total: int = 0
	for den in dens:
		total += den["wolves"].size()
	return total
