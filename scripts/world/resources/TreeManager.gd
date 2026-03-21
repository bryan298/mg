extends Node
## ═══════════════════════════════════════════════════════════
##  TreeManager.gd — Sistema de árboles / Forestería
##  - Tipos de madera con diferentes valores
##  - Tala con animación de caída + tocón
##  - Regeneración natural del bosque
##  - Integrado con MultiMesh del WorldGenerator
## ═══════════════════════════════════════════════════════════

signal tree_harvested(tree_index: int, wood_type: String, logs: int, hardwood: int)
signal tree_regrown(tree_index: int)

# ── Tipos de madera ──────────────────────────────────────
enum WoodType {OAK, PINE, BIRCH}

const WOOD_NAMES: Dictionary = {
	WoodType.OAK: "Roble",
	WoodType.PINE: "Pino",
	WoodType.BIRCH: "Abedul"
}

const WOOD_YIELD: Dictionary = {
	WoodType.OAK: {"logs": 3, "hardwood": 1},
	WoodType.PINE: {"logs": 2, "hardwood": 0},
	WoodType.BIRCH: {"logs": 2, "hardwood": 1}
}

const REGROW_TIME: Dictionary = {
	WoodType.OAK: 360.0, # 3 días (1 día = 120s)
	WoodType.PINE: 360.0, # 3 días
	WoodType.BIRCH: 360.0 # 3 días
}

const FALL_DURATION: float = 1.2 # Segundos de animación de caída

# ── Estado ────────────────────────────────────────────────
var trees: Array[Dictionary] = []
# Cada tree: {
#   position: Vector3,        — Posición en el mundo
#   wood_type: WoodType,      — Tipo de madera
#   size: float,              — Escala (afecta yield)
#   status: String,           — "alive" | "falling" | "stump" | "regrowing"
#   original_xform: Transform3D,  — Transform original en MultiMesh
#   mm_node: MultiMeshInstance3D,  — Referencia al MultiMesh
#   mm_instance: int,         — Índice de instancia en el MultiMesh
#   fall_timer: float,        — Timer de animación de caída
#   fall_direction: float,    — Dirección de caída (radianes)
#   regrow_timer: float,      — Timer de regeneración
#   stump_node: Node3D,       — Referencia al tocón visual
# }

var _world: Node3D = null
var _stump_scenes: Array[PackedScene] = []
var _falling_trees: Array[int] = [] # Índices de árboles cayendo
var _regrowing_stumps: Array[int] = [] # Índices de tocones regenerándose
var _reserved_trees: Dictionary = {} # tree_index -> true (árboles reservados por leñadores)

# Spatial hash grid para búsquedas O(1) de árboles
const TREE_GRID_CELL: float = 20.0  # Tamaño de celda del grid
var _tree_grid: Dictionary = {}  # Vector2i -> Array[int] (índices de árboles vivos)

var _initialized: bool = false


func _ready() -> void:
	# Solo cargar assets — NO inicializar datos del mundo aún
	_load_stump_assets()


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
		# El nuevo sistema TreeDecoration es asíncrono y espera ~4 frames para generar la malla.
		# Esperamos aquí 8 frames para garantizar que todos los árboles existan antes de mapearlos.
		for i in range(8):
			await get_tree().process_frame
		_initialize_tree_data()


func _load_stump_assets() -> void:
	# TODO: Agregar modelos de tocón (tree_stump.glb) al proyecto para que
	#       aparezca un tocón visual después de talar un árbol.
	#       Mientras no existan, _stump_scenes queda vacío y el sistema
	#       funciona correctamente sin visual de tocón.
	var kp: String = "res://assets/kenney/"
	for asset_name in ["tree_stump.glb", "tree_stumpOld.glb"]:
		var path: String = kp + asset_name
		if ResourceLoader.exists(path):
			_stump_scenes.append(load(path))


func _initialize_tree_data() -> void:
	"""Escanear los MultiMesh del Forest node y registrar cada árbol."""
	var forest_node: Node3D = _world.get_node_or_null("Forest")
	
	# Buscar de forma recursiva (para agarrar multimeshes bajo TreeDecoration o Forest)
	var multimeshes: Array[Node] = []
	if forest_node:
		_find_multimeshes_recursive(forest_node, multimeshes)
		
	# En la nueva arquitectura, TreeDecoration puede estar a nivel de Main (hermano de WorldGenerator)
	var main_scene = get_tree().current_scene
	if main_scene:
		var tree_dec = main_scene.find_child("TreeDecoration", true, false)
		if tree_dec:
			_find_multimeshes_recursive(tree_dec, multimeshes)
			
	if multimeshes.is_empty():
		if OS.is_debug_build():
			print("[Árboles] ⚠️ No se encontró Forest ni TreeDecoration con MultiMeshes")
		return
	
	for child in multimeshes:
		var mm: MultiMesh = child.multimesh
		for i in mm.instance_count:
			var xform: Transform3D = mm.get_instance_transform(i)
			# Aplicar global_transform del padre para tener coordenadas de mundo reales
			var global_xform: Transform3D = child.global_transform * xform
			var pos: Vector3 = global_xform.origin
			
			# Extraer escala de forma segura (sin invert/get_scale que causa det==0)
			var scale: float = xform.basis.x.length()
			
			# Determinar tipo según qué MultiMeshInstance3D lo generó (para match visual exacto)
			var wood_type: WoodType
			if "Pines" in child.name:
				wood_type = WoodType.PINE
			elif "Trees" in child.name:
				wood_type = WoodType.OAK if randf() > 0.3 else WoodType.BIRCH
			else:
				# Fallback por si existe biome fallback map u otro mesh custom
				wood_type = [WoodType.OAK, WoodType.PINE, WoodType.BIRCH][randi() % 3]
			
			trees.append({
				"position": pos,
				"wood_type": wood_type,
				"size": clampf(scale, 0.5, 2.5),
				"status": "alive",
				"original_xform": xform, # Guardado relativo para animaciones
				"mm_node": child,
				"mm_instance": i,
				"fall_timer": 0.0,
				"fall_direction": 0.0,
				"regrow_timer": 0.0,
				"stump_node": null,
			})
			
	# Construir grid spatial una vez
	_rebuild_tree_grid()
	
	if OS.is_debug_build():
		var oaks: int = 0; var pines: int = 0; var birch: int = 0
		for t in trees:
			match t.wood_type:
				WoodType.OAK: oaks += 1
				WoodType.PINE: pines += 1
				WoodType.BIRCH: birch += 1
		print("[Árboles] 🌳 Total: %d (Roble:%d Pino:%d Abedul:%d) Grid: %d celdas" % [
			trees.size(), oaks, pines, birch, _tree_grid.size()])

func _find_multimeshes_recursive(node: Node, result: Array[Node]) -> void:
	if node is MultiMeshInstance3D and node.multimesh:
		result.append(node)
	for c in node.get_children():
		_find_multimeshes_recursive(c, result)


func _rebuild_tree_grid() -> void:
	"""OPT-1: Construir spatial hash grid completo para búsquedas O(1)."""
	_tree_grid.clear()
	for i in trees.size():
		if trees[i].status == "alive":
			var key: Vector2i = _grid_key(trees[i].position)
			if not _tree_grid.has(key):
				_tree_grid[key] = []
			_tree_grid[key].append(i)


func _grid_key(pos: Vector3) -> Vector2i:
	return Vector2i(int(floorf(pos.x / TREE_GRID_CELL)), int(floorf(pos.z / TREE_GRID_CELL)))


func _update_grid_for_tree(tree_index: int, add: bool) -> void:
	"""Actualizar grid al talar (add=false) o regenerar (add=true) un árbol."""
	var pos: Vector3 = trees[tree_index].position
	var key: Vector2i = _grid_key(pos)
	if add:
		if not _tree_grid.has(key):
			_tree_grid[key] = []
		if tree_index not in _tree_grid[key]:
			_tree_grid[key].append(tree_index)
	else:
		if _tree_grid.has(key):
			_tree_grid[key].erase(tree_index)


func _process(delta: float) -> void:
	# ── Animar árboles cayendo ──
	var finished_falling: Array[int] = []
	for idx in _falling_trees:
		var tree: Dictionary = trees[idx]
		tree.fall_timer += delta
		
		var progress: float = clampf(tree.fall_timer / FALL_DURATION, 0.0, 1.0)
		# Easing: empieza lento, acelera (como gravedad)
		var eased: float = progress * progress
		
		# Rotar el árbol alrededor de su base
		var angle: float = eased * (PI * 0.5) # 0 a 90 grados
		var base_xform: Transform3D = tree.original_xform
		var fall_rot := Basis(Vector3(
			cos(tree.fall_direction), 0, sin(tree.fall_direction)
		).normalized(), angle)
		
		var new_basis: Basis = fall_rot * base_xform.basis
		var new_xform := Transform3D(new_basis, base_xform.origin)
		
		# Safety: verificar que el transform sea finito
		if new_xform.origin.is_finite() and new_xform.basis.x.is_finite():
			tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, new_xform)
		
		if progress >= 1.0:
			finished_falling.append(idx)
	
	# ── Finalizar caída ──
	for idx in finished_falling:
		_falling_trees.erase(idx)
		_finish_harvest(idx)
	
	# ── Regeneración (solo tocones registrados, no itera TODOS los árboles) ──
	var regrown: Array[int] = []
	for idx in _regrowing_stumps:
		var tree: Dictionary = trees[idx]
		tree.regrow_timer -= delta
		if tree.regrow_timer <= 0.0:
			regrown.append(idx)
	for idx in regrown:
		_regrowing_stumps.erase(idx)
		_regrow_tree(idx)


## ═══════════════════════════════════════════════════════════
##  TALA — Animación + resultado
## ═══════════════════════════════════════════════════════════

func harvest_tree(tree_index: int) -> Dictionary:
	"""Iniciar la tala de un árbol. Retorna estimado de recursos."""
	if tree_index < 0 or tree_index >= trees.size():
		return {"logs": 0, "hardwood": 0}
	
	var tree: Dictionary = trees[tree_index]
	if tree.status != "alive":
		return {"logs": 0, "hardwood": 0}
	
	# Iniciar caída
	tree.status = "falling"
	tree.fall_timer = 0.0
	tree.fall_direction = randf() * TAU # Dirección aleatoria
	_falling_trees.append(tree_index)
	# Remover del grid y liberar reserva al talar
	_update_grid_for_tree(tree_index, false)
	_reserved_trees.erase(tree_index)
	
	# Calcular yield: 1-3 logs al azar (balanceado, sin importar tipo/tamaño)
	var yield_logs: int = randi_range(1, 3)
	var yield_hardwood: int = 0
	tree["yield_logs"] = yield_logs
	tree["yield_hardwood"] = yield_hardwood
	
	var seed_key: String = ""
	if tree.wood_type == WoodType.PINE: seed_key = "pine_seed"
	elif tree.wood_type == WoodType.OAK: seed_key = "oak_seed"
	elif tree.wood_type == WoodType.BIRCH: seed_key = "birch_seed"
	
	var seeds_qty: int = randi_range(1, 3)
	tree["seed_type"] = seed_key
	tree["yield_seeds"] = seeds_qty
	
	return {
		"logs": yield_logs,
		"hardwood": yield_hardwood,
		"seed_type": seed_key,
		"seeds": seeds_qty
	}


func _finish_harvest(tree_index: int) -> void:
	"""Árbol terminó de caer — ocultar, crear tocón, emitir recursos."""
	var tree: Dictionary = trees[tree_index]
	
	# Ocultar árbol en el MultiMesh (escala pequeña pero no tan baja para evitar det==0)
	var hidden_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
	tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, hidden_xform)
	
	# Crear tocón visual
	if not _stump_scenes.is_empty():
		var stump: Node3D = _stump_scenes[randi() % _stump_scenes.size()].instantiate()
		stump.position = tree.position
		stump.rotation.y = randf() * TAU
		stump.scale = Vector3.ONE * clampf(tree.size * 0.5, 0.4, 1.2)
		_world.get_node("Forest").add_child(stump)
		tree.stump_node = stump
	
	# Cambiar estado y programar regeneración
	tree.status = "stump"
	tree.regrow_timer = REGROW_TIME[tree.wood_type]
	if tree_index not in _regrowing_stumps:
		_regrowing_stumps.append(tree_index)
	
	# Leer yield pre-calculado por harvest_tree (sin duplicar fórmula)
	var logs: int = tree.get("yield_logs", 0)
	var hardwood: int = tree.get("yield_hardwood", 0)
	
	tree_harvested.emit(tree_index, WOOD_NAMES[tree.wood_type], logs, hardwood)


func _regrow_tree(tree_index: int) -> void:
	"""El tocón se pudre y desaparece. Ya no re-spawnean mágicamente."""
	if tree_index < 0: return
	var tree: Dictionary = trees[tree_index]
	
	# Quitar tocón
	if tree.stump_node and is_instance_valid(tree.stump_node):
		tree.stump_node.queue_free()
		tree.stump_node = null
	
	# El árbol muere de forma permanente
	tree.status = "dead"
	_update_grid_for_tree(tree_index, false)


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA
## ═══════════════════════════════════════════════════════════

func get_nearest_tree(world_pos: Vector3, max_distance: float = 50.0) -> int:
	"""Encontrar el árbol vivo más cercano no reservado usando spatial hash O(1)."""
	var best_idx: int = -1
	var best_dist_sq: float = max_distance * max_distance
	var wx: float = world_pos.x
	var wz: float = world_pos.z
	# OPT-1: solo buscar en celdas cercanas del grid
	var cell_radius: int = ceili(max_distance / TREE_GRID_CELL)
	var center_cx: int = int(floorf(wx / TREE_GRID_CELL))
	var center_cz: int = int(floorf(wz / TREE_GRID_CELL))
	for cx_off in range(-cell_radius, cell_radius + 1):
		for cz_off in range(-cell_radius, cell_radius + 1):
			var key := Vector2i(center_cx + cx_off, center_cz + cz_off)
			if not _tree_grid.has(key): continue
			for i in _tree_grid[key]:
				if trees[i].status != "alive": continue
				if _reserved_trees.has(i): continue  # Saltar árboles reservados
				var tx: float = trees[i].position.x
				var tz: float = trees[i].position.z
				var dx: float = tx - wx
				var dz: float = tz - wz
				var d_sq: float = dx * dx + dz * dz
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_idx = i
	return best_idx


func reserve_tree(tree_index: int) -> void:
	"""Reservar un árbol para un leñador. Otros lo saltarán en get_nearest_tree."""
	if tree_index >= 0:
		_reserved_trees[tree_index] = true


func unreserve_tree(tree_index: int) -> void:
	"""Liberar la reserva de un árbol."""
	_reserved_trees.erase(tree_index)


func release_tree(tree_index: int) -> void:
	"""Alias de unreserve_tree para compatibilidad."""
	unreserve_tree(tree_index)


func get_trees_in_area(center: Vector3, radius: float) -> Array[int]:
	"""Árboles vivos en un área circular (PERF-W1: usa spatial grid O(k))."""
	var result: Array[int] = []
	var r_sq: float = radius * radius
	var cx: float = center.x
	var cz: float = center.z
	# OPT: solo buscar en celdas cercanas del grid
	var cell_radius: int = ceili(radius / TREE_GRID_CELL)
	var center_cx: int = int(floorf(cx / TREE_GRID_CELL))
	var center_cz: int = int(floorf(cz / TREE_GRID_CELL))
	for cx_off in range(-cell_radius, cell_radius + 1):
		for cz_off in range(-cell_radius, cell_radius + 1):
			var key := Vector2i(center_cx + cx_off, center_cz + cz_off)
			if not _tree_grid.has(key): continue
			for i in _tree_grid[key]:
				if trees[i].status != "alive": continue
				var dx: float = trees[i].position.x - cx
				var dz: float = trees[i].position.z - cz
				if dx * dx + dz * dz <= r_sq:
					result.append(i)
	return result


func get_tree_info(tree_index: int) -> Dictionary:
	if tree_index < 0 or tree_index >= trees.size(): return {}
	var t: Dictionary = trees[tree_index]
	var base: Dictionary = WOOD_YIELD[t.wood_type]
	var sm: float = clampf(t.size, 0.5, 2.0)
	return {
		"wood_type": WOOD_NAMES[t.wood_type],
		"status": t.status,
		"estimated_logs": int(base.logs * sm),
		"estimated_hardwood": int(base.hardwood * sm),
		"regrow_time_left": t.regrow_timer if t.status == "stump" else 0.0,
		"position": t.position
	}


func get_total_alive() -> int:
	var count: int = 0
	for t in trees:
		if t.status == "alive": count += 1
	return count

func get_total_stumps() -> int:
	var count: int = 0
	for t in trees:
		if t.status == "stump": count += 1
	return count

func is_harvestable(tree_index: int) -> bool:
	if tree_index < 0 or tree_index >= trees.size(): return false
	return trees[tree_index].status == "alive"


func get_tree_position(tree_index: int) -> Vector3:
	"""Obtener la posición de un árbol por su índice."""
	if tree_index < 0 or tree_index >= trees.size(): return Vector3.ZERO
	return trees[tree_index].position


func remove_tree(tree_index: int) -> void:
	"""Talar un árbol (usado por Villager3D)."""
	if tree_index < 0 or tree_index >= trees.size(): return
	if trees[tree_index].status != "alive": return
	harvest_tree(tree_index)


## ═══════════════════════════════════════════════════════════
##  SAVE / LOAD
## ═══════════════════════════════════════════════════════════

func serialize() -> Dictionary:
	"""Guardar árboles no-alive (talados/tocones). Los alive se regeneran del seed."""
	var modified: Array = []
	for i in trees.size():
		var t: Dictionary = trees[i]
		if t.status != "alive":
			modified.append({
				"idx": i,
				"status": t.status,
				"regrow_timer": t.regrow_timer,
			})
	return {"modified_trees": modified}


func deserialize(data: Dictionary) -> void:
	"""Restaurar árboles talados/tocones desde save."""
	if not _initialized: return
	var modified: Array = data.get("modified_trees", [])
	for entry in modified:
		var idx: int = entry.get("idx", -1)
		if idx < 0 or idx >= trees.size(): continue
		var tree: Dictionary = trees[idx]
		var saved_status: String = entry.get("status", "alive")
		
		if saved_status == "stump" or saved_status == "regrowing":
			# Ocultar el árbol en el MultiMesh
			var hidden_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
			if is_instance_valid(tree.get("mm_node")):
				tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, hidden_xform)
			
			tree.status = "stump"
			tree.regrow_timer = entry.get("regrow_timer", 60.0)
			
			# Crear tocón visual
			if not _stump_scenes.is_empty() and _world:
				var forest_node: Node3D = _world.get_node_or_null("Forest")
				if forest_node:
					var stump: Node3D = _stump_scenes[randi() % _stump_scenes.size()].instantiate()
					stump.position = tree.position
					stump.rotation.y = randf() * TAU
					stump.scale = Vector3.ONE * clampf(tree.size * 0.5, 0.4, 1.2)
					forest_node.add_child(stump)
					tree.stump_node = stump
			
			if idx not in _regrowing_stumps:
				_regrowing_stumps.append(idx)
		
		elif saved_status == "falling":
			# Simplificar: un árbol "falling" al cargar → ya cayó → stump
			var hidden_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
			if is_instance_valid(tree.get("mm_node")):
				tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, hidden_xform)
			tree.status = "stump"
			tree.regrow_timer = REGROW_TIME[tree.wood_type]
			if idx not in _regrowing_stumps:
				_regrowing_stumps.append(idx)
	
	if OS.is_debug_build():
		print("[Árboles] 🔄 Restaurados %d árboles talados/tocones" % modified.size())
