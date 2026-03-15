extends Node
## ═══════════════════════════════════════════════════════════
##  RockManager.gd — Sistema de rocas y depósitos minerales
##  Inspirado en Farthest Frontier:
##  - Depósitos de piedra, hierro y oro
##  - Recursos finitos que se agotan
##  - Calidad variable de depósitos
##  - Requieren mineros para extraer
## ═══════════════════════════════════════════════════════════

signal rock_mined(deposit_index: int, resource_type: String, amount: int)
signal deposit_depleted(deposit_index: int)

# ── Tipos de recurso mineral ─────────────────────────────
enum MineralType {STONE, IRON, GOLD}

const MINERAL_NAMES: Dictionary = {
	MineralType.STONE: "Piedra",
	MineralType.IRON: "Hierro",
	MineralType.GOLD: "Oro"
}

const MINERAL_COLORS: Dictionary = {
	MineralType.STONE: Color(0.6, 0.6, 0.6),
	MineralType.IRON: Color(0.55, 0.35, 0.25),
	MineralType.GOLD: Color(0.85, 0.75, 0.25)
}

# ── Depósitos ─────────────────────────────────────────────
# Capacidad base por tipo de depósito
const DEPOSIT_CAPACITY: Dictionary = {
	MineralType.STONE: {"min": 200, "max": 500},
	MineralType.IRON: {"min": 80, "max": 200},
	MineralType.GOLD: {"min": 30, "max": 80}
}

# Cuánto se extrae por ciclo de minería
const MINE_YIELD: Dictionary = {
	MineralType.STONE: 5, # Piedra: fácil de extraer
	MineralType.IRON: 2, # Hierro: más lento
	MineralType.GOLD: 1 # Oro: muy lento
}

# Probabilidad de aparición por tipo
const SPAWN_CHANCE: Dictionary = {
	MineralType.STONE: 0.70, # 70% de depósitos son piedra
	MineralType.IRON: 0.25, # 25% hierro
	MineralType.GOLD: 0.05 # 5% oro (muy raro)
}

# ── Estado ────────────────────────────────────────────────
var deposits: Array[Dictionary] = []
# Cada deposit: {
#   position: Vector3,
#   mineral_type: MineralType,
#   remaining: int,          # Recursos restantes
#   max_capacity: int,       # Capacidad total
#   quality: int,            # 1-3 estrellas
#   depleted: bool,          # Agotado?
#   rocks: Array[int],       # Índices de rocas visuales (mm_group, mm_instance)
# }

var _world: Node3D = null
var _initialized: bool = false
var _markers: Array[Node3D] = [] # Marcadores visuales 3D sobre cada depósito

const MINERAL_ICONS: Dictionary = {
	MineralType.STONE: "🪨",
	MineralType.IRON: "⚙️",
	MineralType.GOLD: "✨"
}

const QUALITY_LABELS: Dictionary = {
	1: "Pobre",
	2: "Normal",
	3: "Rico"
}


func _ready() -> void:
	pass # No hacer nada — esperar a que Main llame initialize()


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true
	
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator:
		_world = svc.world_generator
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_initialize_deposits()


func _initialize_deposits() -> void:
	"""Convertir grupos de rocas del mundo en depósitos minerales."""
	var rocks_node: Node3D = _world.get_node_or_null("Rocks")
	if not rocks_node: return
	
	# Cada MultiMeshInstance3D en Rocks es un grupo de rocas del mismo modelo
	# Agrupamos por proximidad para crear "depósitos"
	var all_positions: Array[Vector3] = []
	
	for child in rocks_node.get_children():
		if child is MultiMeshInstance3D and child.multimesh:
			var mm: MultiMesh = child.multimesh
			for i in mm.instance_count:
				var xform: Transform3D = mm.get_instance_transform(i)
				all_positions.append(xform.origin)
	
	# Agrupar rocas cercanas en depósitos (radio de 15 unidades)
	var assigned: Array[bool] = []
	assigned.resize(all_positions.size())
	assigned.fill(false)
	
	for i in all_positions.size():
		if assigned[i]: continue
		
		# Nueva zona de depósito
		var cluster_positions: Array[Vector3] = [all_positions[i]]
		assigned[i] = true
		
		# Buscar rocas cercanas
		for j in range(i + 1, all_positions.size()):
			if assigned[j]: continue
			if all_positions[j].distance_to(all_positions[i]) < 15.0:
				cluster_positions.append(all_positions[j])
				assigned[j] = true
		
		# Solo crear depósito si tiene al menos 2 rocas
		if cluster_positions.size() < 2: continue
		
		# Calcular centro del cluster
		var center := Vector3.ZERO
		for pos in cluster_positions:
			center += pos
		center /= float(cluster_positions.size())
		
		# ── Distancia al campamento (centro del mapa) ──
		var camp_center: Vector3 = Vector3.ZERO
		if _world and "world_size" in _world:
			var ws: float = _world.world_size
			camp_center = Vector3(ws, 0, ws)  # _center del WorldGenerator
		var dist_to_camp: float = Vector2(center.x, center.z).distance_to(
			Vector2(camp_center.x, camp_center.z))
		
		# Determinar tipo de mineral basado en DISTANCIA
		var mineral_type: MineralType = _roll_mineral_type_by_distance(dist_to_camp)
		
		# Calidad basada en DISTANCIA (lejos = mejor)
		var quality: int = _roll_quality_by_distance(dist_to_camp)
		
		# Capacidad según tipo y calidad
		var cap_range: Dictionary = DEPOSIT_CAPACITY[mineral_type]
		var base_cap: int = randi_range(cap_range.min, cap_range.max)
		var capacity: int = int(base_cap * (0.7 + quality * 0.3))
		
		deposits.append({
			"position": center,
			"mineral_type": mineral_type,
			"remaining": capacity,
			"max_capacity": capacity,
			"quality": quality,
			"depleted": false,
			"rock_count": cluster_positions.size()
		})
	
	_print_summary()
	_create_markers()


func _create_markers() -> void:
	"""Crear marcadores visuales 3D con iconos Sprite3D sobre cada depósito."""
	for marker in _markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_markers.clear()
	
	# Precargar texturas de iconos
	var icon_textures: Dictionary = {}
	var stone_tex = load("res://assets/ui/icons/deposit_stone.png")
	var iron_tex = load("res://assets/ui/icons/deposit_iron.png")
	var gold_tex = load("res://assets/ui/icons/deposit_gold.png")
	if stone_tex: icon_textures[MineralType.STONE] = stone_tex
	if iron_tex: icon_textures[MineralType.IRON] = iron_tex
	if gold_tex: icon_textures[MineralType.GOLD] = gold_tex
	
	for i in deposits.size():
		var dep: Dictionary = deposits[i]
		if dep.depleted: continue
		
		var marker := Node3D.new()
		marker.name = "DepositMarker_%d" % i
		marker.set_meta("deposit_index", i)
		marker.set_meta("deposit_pos", dep.position + Vector3(0, 4.0, 0))
		marker.add_to_group("deposit_markers")
		
		# Sprite3D con icono PNG — mucho más visible que emojis
		var sprite := Sprite3D.new()
		sprite.name = "Icon"
		if icon_textures.has(dep.mineral_type):
			sprite.texture = icon_textures[dep.mineral_type]
		sprite.pixel_size = 0.001
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.no_depth_test = true
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.position = Vector3.ZERO
		
		# Escala y tint según calidad (1024px * 0.001 = ~1 unidad)
		match dep.quality:
			3:
				sprite.pixel_size = 0.0012
				sprite.modulate = Color(1.0, 0.95, 0.7, 1.0)
			2:
				sprite.pixel_size = 0.001
				sprite.modulate = Color(1.0, 1.0, 1.0, 0.95)
			1:
				sprite.pixel_size = 0.0008
				sprite.modulate = Color(0.85, 0.85, 0.85, 0.85)
		marker.add_child(sprite)
		
		# Sub-etiqueta: calidad estrellas
		var quality_label := Label3D.new()
		quality_label.name = "Quality"
		var stars: String = ""
		for _s in dep.quality: stars += "⭐"
		quality_label.text = stars
		quality_label.font_size = 32
		quality_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		quality_label.no_depth_test = true
		quality_label.pixel_size = 0.008
		quality_label.position = Vector3(0, -0.55, 0)
		quality_label.modulate = Color(1, 1, 1, 0.9)
		marker.add_child(quality_label)
		
		# Agregar al árbol PRIMERO, luego posicionar
		add_child(marker)
		marker.global_position = dep.position + Vector3(0, 4.0, 0)
		_markers.append(marker)


func update_marker(deposit_index: int) -> void:
	"""Actualizar marcador tras minar un depósito."""
	if deposit_index < 0 or deposit_index >= deposits.size(): return
	var dep: Dictionary = deposits[deposit_index]
	
	# Buscar el marcador correspondiente
	for marker in _markers:
		if not is_instance_valid(marker): continue
		if marker.get_meta("deposit_index", -1) == deposit_index:
			if dep.depleted:
				marker.queue_free()
				_markers.erase(marker)
			break


func _roll_mineral_type() -> MineralType:
	"""Determinar tipo de mineral aleatorio basado en probabilidades."""
	var roll: float = randf()
	if roll < SPAWN_CHANCE[MineralType.GOLD]:
		return MineralType.GOLD
	elif roll < SPAWN_CHANCE[MineralType.GOLD] + SPAWN_CHANCE[MineralType.IRON]:
		return MineralType.IRON
	else:
		return MineralType.STONE


func _roll_mineral_type_by_distance(dist: float) -> MineralType:
	"""Tipo de mineral según distancia al campamento.
	Cerca = piedra, Lejos = hierro/oro."""
	var roll: float = randf()
	if dist < 40.0:
		# Zona cercana: 90% piedra, 10% hierro, 0% oro
		if roll < 0.10: return MineralType.IRON
		return MineralType.STONE
	elif dist < 80.0:
		# Zona media: 55% piedra, 35% hierro, 10% oro
		if roll < 0.10: return MineralType.GOLD
		elif roll < 0.45: return MineralType.IRON
		return MineralType.STONE
	else:
		# Zona lejana: 30% piedra, 45% hierro, 25% oro
		if roll < 0.25: return MineralType.GOLD
		elif roll < 0.70: return MineralType.IRON
		return MineralType.STONE


func _roll_quality_by_distance(dist: float) -> int:
	"""Calidad del depósito según distancia al campamento.
	Cerca = pobre, Lejos = rico."""
	var roll: float = randf()
	if dist < 30.0:
		# Zona muy cercana: 80% pobre, 20% normal
		if roll < 0.80: return 1
		return 2
	elif dist < 60.0:
		# Zona cercana: 50% pobre, 40% normal, 10% rico
		if roll < 0.50: return 1
		elif roll < 0.90: return 2
		return 3
	elif dist < 100.0:
		# Zona media: 10% pobre, 50% normal, 40% rico
		if roll < 0.10: return 1
		elif roll < 0.60: return 2
		return 3
	else:
		# Zona lejana: 5% pobre, 30% normal, 65% rico
		if roll < 0.05: return 1
		elif roll < 0.35: return 2
		return 3


func _print_summary() -> void:
	var stone: int = 0; var iron: int = 0; var gold: int = 0
	for d in deposits:
		match d.mineral_type:
			MineralType.STONE: stone += 1
			MineralType.IRON: iron += 1
			MineralType.GOLD: gold += 1
	if OS.is_debug_build():
		print("[Minerales] ⛏️ Depósitos: %d (Piedra:%d Hierro:%d Oro:%d)" % [
		deposits.size(), stone, iron, gold])


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA — Para mineros y UI
## ═══════════════════════════════════════════════════════════

func mine_deposit(deposit_index: int, cycles: int = 1) -> Dictionary:
	"""Extraer recursos de un depósito. Retorna lo obtenido."""
	if deposit_index < 0 or deposit_index >= deposits.size():
		return {"type": "", "amount": 0}
	
	var dep: Dictionary = deposits[deposit_index]
	if dep.depleted:
		return {"type": MINERAL_NAMES[dep.mineral_type], "amount": 0}
	
	var yield_per_cycle: int = MINE_YIELD[dep.mineral_type]
	var total_yield: int = yield_per_cycle * cycles
	var extracted: int = mini(total_yield, dep.remaining)
	
	dep.remaining -= extracted
	
	if dep.remaining <= 0:
		dep.depleted = true
		dep.remaining = 0
		deposit_depleted.emit(deposit_index)
		if OS.is_debug_build():
			print("[Minerales] ⛏️ Depósito #%d agotado (%s)" % [
			deposit_index, MINERAL_NAMES[dep.mineral_type]])
	
	rock_mined.emit(deposit_index, MINERAL_NAMES[dep.mineral_type], extracted)
	
	return {
		"type": MINERAL_NAMES[dep.mineral_type],
		"amount": extracted
	}


func get_nearest_deposit(world_pos: Vector3, mineral_filter: int = -1, max_dist: float = 100.0) -> int:
	"""Encontrar el depósito más cercano (opcionalmente filtrado por tipo)."""
	var best_idx: int = -1
	var best_dist: float = max_dist
	
	for i in deposits.size():
		if deposits[i].depleted: continue
		if mineral_filter >= 0 and deposits[i].mineral_type != mineral_filter: continue
		
		var d: float = deposits[i].position.distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best_idx = i
	
	return best_idx


func get_deposits_in_area(center: Vector3, radius: float) -> Array[int]:
	"""Obtener depósitos no agotados en un área."""
	var result: Array[int] = []
	for i in deposits.size():
		if deposits[i].depleted: continue
		if deposits[i].position.distance_to(center) <= radius:
			result.append(i)
	return result


func get_deposit_info(deposit_index: int) -> Dictionary:
	"""Info de un depósito para la UI."""
	if deposit_index < 0 or deposit_index >= deposits.size(): return {}
	var d: Dictionary = deposits[deposit_index]
	return {
		"mineral": MINERAL_NAMES[d.mineral_type],
		"type_name": MINERAL_NAMES[d.mineral_type],
		"icon": MINERAL_ICONS[d.mineral_type],
		"mineral_type": d.mineral_type,
		"quality": d.quality,
		"quality_name": QUALITY_LABELS.get(d.quality, ""),
		"quality_stars": "⭐".repeat(d.quality),
		"remaining": d.remaining,
		"max_capacity": d.max_capacity,
		"fill_percent": int(float(d.remaining) / float(d.max_capacity) * 100),
		"depleted": d.depleted,
		"rock_count": d.rock_count,
		"position": d.position,
		"yield_per_cycle": MINE_YIELD[d.mineral_type],
		"color": MINERAL_COLORS[d.mineral_type]
	}


func get_total_deposits() -> int:
	return deposits.size()

func get_active_deposits() -> int:
	var count: int = 0
	for d in deposits:
		if not d.depleted: count += 1
	return count

func get_total_resource(mineral_type: MineralType) -> int:
	"""Total de recurso disponible en todo el mapa."""
	var total: int = 0
	for d in deposits:
		if d.mineral_type == mineral_type and not d.depleted:
			total += d.remaining
	return total


## ═══════════════════════════════════════════════════════════
##  SAVE / LOAD
## ═══════════════════════════════════════════════════════════

func serialize() -> Array:
	"""Guardar estado COMPLETO de cada depósito."""
	var result: Array = []
	for d in deposits:
		result.append({
			"px": d.position.x,
			"py": d.position.y,
			"pz": d.position.z,
			"mineral_type": d.mineral_type,
			"remaining": d.remaining,
			"max_capacity": d.max_capacity,
			"quality": d.quality,
			"depleted": d.depleted,
			"rock_count": d.get("rock_count", 3),
		})
	return result


func deserialize(data: Array) -> void:
	"""Restaurar depósitos COMPLETOS desde datos guardados."""
	# Inicializar mundo si no está listo
	if not _world:
		var svc = get_node_or_null("/root/Services")
		if svc and svc.world_generator:
			_world = svc.world_generator
		if not _world:
			_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	
	# Reemplazar depósitos generados con los guardados
	deposits.clear()
	for entry in data:
		var pos := Vector3(
			entry.get("px", 0.0),
			entry.get("py", 0.0),
			entry.get("pz", 0.0)
		)
		deposits.append({
			"position": pos,
			"mineral_type": entry.get("mineral_type", MineralType.STONE),
			"remaining": entry.get("remaining", 100),
			"max_capacity": entry.get("max_capacity", 100),
			"quality": entry.get("quality", 1),
			"depleted": entry.get("depleted", false),
			"rock_count": entry.get("rock_count", 3),
		})
	
	_initialized = true
	# Recrear marcadores visuales con los datos correctos
	_create_markers()
	
	if OS.is_debug_build():
		var depleted_count: int = 0
		for d in deposits:
			if d.depleted: depleted_count += 1
		print("[Minerales] 🔄 Restaurados %d depósitos (%d agotados)" % [deposits.size(), depleted_count])
