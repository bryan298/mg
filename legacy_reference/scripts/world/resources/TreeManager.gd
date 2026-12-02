extends Node

signal tree_harvested(tree_index: int, wood_type: String, logs: int, hardwood: int)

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
	WoodType.OAK: 360.0,
	WoodType.PINE: 360.0,
	WoodType.BIRCH: 360.0
}

const FALL_DURATION: float = 1.2
## Un plantín tarda tres días de juego en ser árbol talable (ForestrySystem los planta).
const SAPLING_GROW_SECONDS: float = 3.0 * 370.0
const SAPLING_START_SCALE: float = 0.15

var trees: Array[Dictionary] = []

var _world: Node3D = null
var _stump_scenes: Array[PackedScene] = []
var _falling_trees: Array[int] = []
var _regrowing_stumps: Array[int] = []
var _growing: Array[int] = []      ## plantines creciendo
var _reserved_trees: Dictionary = {}

const TREE_GRID_CELL: float = 20.0
var _tree_grid: Dictionary = {}

var _initialized: bool = false

func _ready() -> void:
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
		# Esperar activamente hasta que TreeDecoration tenga MultiMeshes creados
		var max_wait: int = 120  # ~2 segundos máximo
		var found: bool = false
		for _i in range(max_wait):
			await get_tree().process_frame
			var main_scene = get_tree().current_scene
			if main_scene:
				var tree_dec = main_scene.find_child("TreeDecoration", true, false)
				if tree_dec:
					var has_mm: bool = false
					for c in tree_dec.get_children():
						if c is MultiMeshInstance3D and c.multimesh and c.multimesh.instance_count > 0:
							has_mm = true
							break
					if has_mm:
						found = true

						break
			# También verificar Forest
			var forest = _world.get_node_or_null("Forest")
			if forest:
				for c in forest.get_children():
					if c is MultiMeshInstance3D and c.multimesh and c.multimesh.instance_count > 0:
						found = true
						break
				if found:

					break
		
		if not found:
			pass
		_initialize_tree_data()
		if not _pending_save_data.is_empty():
			var pending: Dictionary = _pending_save_data
			_pending_save_data = {}
			deserialize(pending)
		_connect_clearing()

func _load_stump_assets() -> void:
	var kp: String = "res://assets/kenney/"
	for asset_name in ["tree_stump.glb", "tree_stumpOld.glb"]:
		var path: String = kp + asset_name
		if ResourceLoader.exists(path):
			_stump_scenes.append(load(path))

func _initialize_tree_data() -> void:
	"""Escanear los MultiMesh del Forest node y registrar cada árbol."""
	var forest_node: Node3D = _world.get_node_or_null("Forest")
	
	var multimeshes: Array[Node] = []
	if forest_node:
		_find_multimeshes_recursive(forest_node, multimeshes)
		
	var main_scene = get_tree().current_scene
	if main_scene:
		var tree_dec = main_scene.find_child("TreeDecoration", true, false)
		if tree_dec:
			_find_multimeshes_recursive(tree_dec, multimeshes)
			
	if multimeshes.is_empty():

		return
	
	for child in multimeshes:
		var mm: MultiMesh = child.multimesh
		for i in mm.instance_count:
			var xform: Transform3D = mm.get_instance_transform(i)
			var global_xform: Transform3D = child.global_transform * xform
			var pos: Vector3 = global_xform.origin
			
			var scale: float = xform.basis.x.length()
			
			# Detectar tipo de madera por nombre del MultiMesh
			# Nombres viejos: "Pines", "Trees"
			# Nombres nuevos: "I0_P_S" (Pine Small), "I0_T_M" (Tree Medium), etc.
			var wood_type: WoodType
			var n: String = child.name
			if "Pines" in n or "_P_" in n:
				wood_type = WoodType.PINE
			elif "_B_" in n:
				wood_type = WoodType.BIRCH
			elif "_T_" in n:
				wood_type = WoodType.OAK
			elif "Trees" in n:
				wood_type = WoodType.OAK if randf() > 0.3 else WoodType.BIRCH
			else:
				wood_type = [WoodType.OAK, WoodType.PINE, WoodType.BIRCH][randi() % 3]
			
			trees.append({
				"position": pos,
				"wood_type": wood_type,
				"size": clampf(scale, 0.5, 2.5),
				"status": "alive",
				"original_xform": xform,
				"mm_node": child,
				"mm_instance": i,
				"fall_timer": 0.0,
				"fall_direction": 0.0,
				"regrow_timer": 0.0,
				"stump_node": null,
			})
			
	_rebuild_tree_grid()
	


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
	var finished_falling: Array[int] = []
	for idx in _falling_trees:
		var tree: Dictionary = trees[idx]
		tree.fall_timer += delta
		
		var progress: float = clampf(tree.fall_timer / FALL_DURATION, 0.0, 1.0)
		var eased: float = progress * progress
		
		var angle: float = eased * (PI * 0.5)
		var base_xform: Transform3D = tree.original_xform
		var fall_rot := Basis(Vector3(
			cos(tree.fall_direction), 0, sin(tree.fall_direction)
		).normalized(), angle)
		
		var new_basis: Basis = fall_rot * base_xform.basis
		var new_xform := Transform3D(new_basis, base_xform.origin)
		
		if new_xform.origin.is_finite() and new_xform.basis.x.is_finite():
			tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, new_xform)
		
		if progress >= 1.0:
			finished_falling.append(idx)
	
	for idx in finished_falling:
		_falling_trees.erase(idx)
		_finish_harvest(idx)
	
	var regrown: Array[int] = []
	for idx in _regrowing_stumps:
		var tree: Dictionary = trees[idx]
		tree.regrow_timer -= delta
		if tree.regrow_timer <= 0.0:
			regrown.append(idx)
	for idx in regrown:
		_regrowing_stumps.erase(idx)
		_regrow_tree(idx)

	# Plantines: crecen hasta la escala original y vuelven a ser talables
	var grown: Array[int] = []
	for idx in _growing:
		var t: Dictionary = trees[idx]
		var g: float = minf(float(t.get("grow", 0.0)) + delta / SAPLING_GROW_SECONDS, 1.0)
		t["grow"] = g
		if g - float(t.get("grow_drawn", 0.0)) >= 0.02 or g >= 1.0:
			t["grow_drawn"] = g
			_draw_sapling(idx)
		if g >= 1.0:
			grown.append(idx)
	for idx in grown:
		_growing.erase(idx)
		var t: Dictionary = trees[idx]
		t.status = "alive"
		t.erase("grow"); t.erase("grow_drawn")
		if is_instance_valid(t.get("mm_node")):
			t.mm_node.multimesh.set_instance_transform(t.mm_instance, t.original_xform)
		_update_grid_for_tree(idx, true)

## Semilla de cada especie (la que suelta al talarlo y la que hace falta para plantarlo)
static func seed_key_for(wood_type: int) -> String:
	match wood_type:
		WoodType.PINE: return "pine_seed"
		WoodType.OAK: return "oak_seed"
		WoodType.BIRCH: return "birch_seed"
	return ""

## Claros donde se puede plantar: el tocón ya se pudrió ("dead").
func dead_spots_near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	var r2 := radius * radius
	for i in trees.size():
		var t: Dictionary = trees[i]
		if t.status != "dead": continue
		var d2 := Vector2(t.position.x - pos.x, t.position.z - pos.z).length_squared()
		if d2 <= r2:
			out.append({"idx": i, "seed": seed_key_for(t.wood_type), "dist": sqrt(d2)})
	return out

## Plantar un plantín en un claro muerto. Devuelve false si no se puede.
func plant_tree(idx: int) -> bool:
	if idx < 0 or idx >= trees.size(): return false
	var t: Dictionary = trees[idx]
	if t.status != "dead": return false
	t.status = "sapling"
	t["grow"] = 0.0
	t["grow_drawn"] = 0.0
	_draw_sapling(idx)
	if idx not in _growing:
		_growing.append(idx)
	return true

func _draw_sapling(idx: int) -> void:
	var t: Dictionary = trees[idx]
	if not is_instance_valid(t.get("mm_node")): return
	var s: float = lerpf(SAPLING_START_SCALE, 1.0, float(t.get("grow", 0.0)))
	var x: Transform3D = t.original_xform
	t.mm_node.multimesh.set_instance_transform(t.mm_instance, Transform3D(x.basis.scaled(Vector3.ONE * s), x.origin))

func harvest_tree(tree_index: int) -> Dictionary:
	"""Iniciar la tala de un árbol. Retorna estimado de recursos."""
	if tree_index < 0 or tree_index >= trees.size():
		return {"logs": 0, "hardwood": 0}
	
	var tree: Dictionary = trees[tree_index]
	if tree.status != "alive":
		return {"logs": 0, "hardwood": 0}
	
	tree.status = "falling"
	tree.fall_timer = 0.0
	tree.fall_direction = randf() * TAU
	_falling_trees.append(tree_index)
	_update_grid_for_tree(tree_index, false)
	_reserved_trees.erase(tree_index)
	
	## Rendimiento real según el tipo de madera y el tamaño del árbol.
	## Usa WOOD_YIELD como fuente de verdad (ver constante en cabecera).
	var base: Dictionary = WOOD_YIELD[tree.wood_type]
	var sm: float = clampf(tree.size, 0.5, 2.0)
	var yield_logs: int = randi_range(1, maxi(1, int(base.logs * sm)))
	var yield_hardwood: int = randi_range(0, int(base.hardwood * sm)) if base.hardwood > 0 else 0
	tree["yield_logs"]    = yield_logs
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
	
	var hidden_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
	tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, hidden_xform)
	
	if not _stump_scenes.is_empty():
		var stump: Node3D = _stump_scenes[randi() % _stump_scenes.size()].instantiate()
		stump.position = tree.position
		var rot_y: float = randf() * TAU
		stump.rotation.y = rot_y
		tree["stump_rotation_y"] = rot_y  ## se persiste en serialize() para carga consistente
		stump.scale = Vector3.ONE * clampf(tree.size * 0.5, 0.4, 1.2)
		_world.get_node("Forest").add_child(stump)
		tree.stump_node = stump
	
	tree.status = "stump"
	tree.regrow_timer = REGROW_TIME[tree.wood_type]
	if tree_index not in _regrowing_stumps:
		_regrowing_stumps.append(tree_index)
	
	var logs: int = tree.get("yield_logs", 0)
	var hardwood: int = tree.get("yield_hardwood", 0)
	
	tree_harvested.emit(tree_index, WOOD_NAMES[tree.wood_type], logs, hardwood)

func _regrow_tree(tree_index: int) -> void:
	"""El tocón se pudre y desaparece. Ya no re-spawnean mágicamente."""
	if tree_index < 0: return
	var tree: Dictionary = trees[tree_index]
	
	if tree.stump_node and is_instance_valid(tree.stump_node):
		tree.stump_node.queue_free()
		tree.stump_node = null
	
	tree.status = "dead"
	_update_grid_for_tree(tree_index, false)

func get_nearest_tree(world_pos: Vector3, max_distance: float = 50.0) -> int:
	"""Encontrar el árbol vivo más cercano no reservado usando spatial hash O(1)."""
	var best_idx: int = -1
	var best_dist_sq: float = max_distance * max_distance
	var wx: float = world_pos.x
	var wz: float = world_pos.z
	var cell_radius: int = ceili(max_distance / TREE_GRID_CELL)
	var center_cx: int = int(floorf(wx / TREE_GRID_CELL))
	var center_cz: int = int(floorf(wz / TREE_GRID_CELL))
	for cx_off in range(-cell_radius, cell_radius + 1):
		for cz_off in range(-cell_radius, cell_radius + 1):
			var key := Vector2i(center_cx + cx_off, center_cz + cz_off)
			if not _tree_grid.has(key): continue
			for i in _tree_grid[key]:
				if trees[i].status != "alive": continue
				if _reserved_trees.has(i): continue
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
	## Alias de unreserve_tree() — unreserve_tree es el nombre canónico.
	## TODO: migrar callers a unreserve_tree() y eliminar este alias.
	unreserve_tree(tree_index)

func get_trees_in_area(center: Vector3, radius: float) -> Array[int]:
	"""Árboles vivos en un área circular (PERF-W1: usa spatial grid O(k))."""
	var result: Array[int] = []
	var r_sq: float = radius * radius
	var cx: float = center.x
	var cz: float = center.z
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

# ── Desmonte al construir ──────────────────────────────────────────────────
# Antes construir no talaba: las casas quedaban atravesadas por árboles. Ahora la
# planta de cada obra se desmonta al planificarla y la madera queda en el suelo.
## El campamento abre un claro de 14 m: con 6, un pino quedaba en medio de la carpa
## y las pilas, y la cámara del naufragio arrancaba mirando ramas.
const CLEAR_RADIUS: Dictionary = {
	"camp": 14.0, "hut": 3.0, "house": 4.0, "stone_house": 4.5, "storehouse": 5.0,
	"granary": 4.5, "lighthouse": 6.5, "farm": 5.0, "barracks": 5.0, "saltworks": 5.0,
	"palisade": 1.2, "palisade_post": 1.0, "palisade_gate": 1.6, "latrine": 1.6,
	"road": 0.0, "dock": 0.0,
}
const WOOD_PER_CLEARED_TREE: int = 3

## Tala (sin tocón) los árboles vivos dentro del radio. Devuelve cuántos.
func clear_area(center: Vector3, radius: float) -> int:
	if radius <= 0.0 or trees.is_empty(): return 0
	var n := 0
	for i in get_trees_in_area(center, radius):
		var t: Dictionary = trees[i]
		if is_instance_valid(t.get("mm_node")):
			t.mm_node.multimesh.set_instance_transform(t.mm_instance, Transform3D(Basis().scaled(Vector3.ONE * 0.01), t.position))
		t.status = "dead"
		_reserved_trees.erase(i)
		_update_grid_for_tree(i, false)
		n += 1
	return n

func _clear_for(btype: String, pos: Vector3, give_wood: bool) -> void:
	var r: float = float(CLEAR_RADIUS.get(btype, 3.5))
	var n := clear_area(pos, r)
	if n <= 0 or not give_wood: return
	var main := get_tree().current_scene
	if main and main.has_method("create_pile"):
		main.create_pile("🪵", "wood", n * WOOD_PER_CLEARED_TREE, pos + Vector3(r + 1.5, 0, 0))
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.game_notification.emit("🪓 Se desmontaron %d árboles para la obra: %d de madera en el suelo." % [n, n * WOOD_PER_CLEARED_TREE], "info")

func _connect_clearing() -> void:
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else get_node_or_null("/root/Main/BuildingManager")
	if bm == null: return
	if bm.has_signal("construction_started") and not bm.construction_started.is_connected(_on_site_started):
		bm.construction_started.connect(_on_site_started)
	if bm.has_signal("building_placed") and not bm.building_placed.is_connected(_on_building_placed_clear):
		bm.building_placed.connect(_on_building_placed_clear)
	# Lo que ya existe al cargar el mundo (campamento, almacén inicial, obras).
	for b in bm.placed_buildings:
		_clear_for(b.type, b.position, false)
	if "construction_sites" in bm:
		for s in bm.construction_sites:
			_clear_for(s.type, s.position, false)

func _on_site_started(site) -> void:
	if site: _clear_for(site.type, site.position, true)

func _on_building_placed_clear(b) -> void:
	if b: _clear_for(b.type, b.position, false)

func remove_tree(tree_index: int) -> void:
	## Alias de harvest_tree() expuesto para Villager3D.
	## API canónica: harvest_tree(). Este alias existe para no romper el call-site en Villager3D.
	if tree_index < 0 or tree_index >= trees.size(): return
	if trees[tree_index].status != "alive": return
	harvest_tree(tree_index)

func serialize() -> Dictionary:
	"""Guardar árboles no-alive (talados/tocones). Los alive se regeneran del seed."""
	var modified: Array = []
	for i in trees.size():
		var t: Dictionary = trees[i]
		if t.status != "alive":
			modified.append({
				"idx":          i,
				"pos":          [t.position.x, t.position.z],   ## el índice cambia si cambian los modelos
				"status":        t.status,
				"regrow_timer":  t.regrow_timer,
				"grow":          t.get("grow", 0.0),
				"rotation_y":    t.get("stump_rotation_y", 0.0),  ## rotación visual del tocón
			})
	return {"modified_trees": modified}

var _pending_save_data: Dictionary = {}

## Un guardado viejo (o hecho con otro reparto de especies) apunta a otro árbol con el
## mismo índice: si la posición guardada no coincide, se busca el árbol que está ahí.
func _resolve_saved_index(entry: Dictionary) -> int:
	var idx: int = entry.get("idx", -1)
	var saved = entry.get("pos", null)
	if not (saved is Array) or saved.size() < 2:
		return idx
	var p := Vector2(float(saved[0]), float(saved[1]))
	if idx >= 0 and idx < trees.size():
		var tp: Vector3 = trees[idx].position
		if Vector2(tp.x, tp.z).distance_to(p) < 0.5:
			return idx
	var best := -1
	var best_d := 0.6
	for i in trees.size():
		var q: Vector3 = trees[i].position
		var d := Vector2(q.x, q.z).distance_to(p)
		if d < best_d:
			best_d = d; best = i
	return best

func deserialize(data: Dictionary) -> void:
	"""Restaurar árboles talados/tocones desde save.
	La partida se carga ANTES de que initialize() termine de leer los MultiMesh: en ese
	caso los datos se guardan y se aplican al final de initialize(). Antes se descartaban
	y todo bosque talado volvía a aparecer entero al cargar."""
	if not _initialized or trees.is_empty():
		_pending_save_data = data
		return
	var modified: Array = data.get("modified_trees", [])
	for entry in modified:
		var idx: int = _resolve_saved_index(entry)
		if idx < 0 or idx >= trees.size(): continue
		var tree: Dictionary = trees[idx]
		var saved_status: String = entry.get("status", "alive")
		
		if saved_status == "stump" or saved_status == "regrowing":
			var hidden_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
			if is_instance_valid(tree.get("mm_node")):
				tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, hidden_xform)
			
			tree.status = "stump"
			tree.regrow_timer = entry.get("regrow_timer", 60.0)
			
			if not _stump_scenes.is_empty() and _world:
				var forest_node: Node3D = _world.get_node_or_null("Forest")
				if forest_node:
					var stump: Node3D = _stump_scenes[randi() % _stump_scenes.size()].instantiate()
					stump.position = tree.position
					stump.rotation.y = entry.get("rotation_y", randf() * TAU)
					stump.scale = Vector3.ONE * clampf(tree.size * 0.5, 0.4, 1.2)
					forest_node.add_child(stump)
					tree.stump_node = stump
			
			if idx not in _regrowing_stumps:
				_regrowing_stumps.append(idx)
		
		elif saved_status == "dead":
			var gone_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
			if is_instance_valid(tree.get("mm_node")):
				tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, gone_xform)
			tree.status = "dead"
			_update_grid_for_tree(idx, false)

		elif saved_status == "sapling":
			tree.status = "sapling"
			tree["grow"] = float(entry.get("grow", 0.0))
			tree["grow_drawn"] = tree["grow"]
			_update_grid_for_tree(idx, false)
			_draw_sapling(idx)
			if idx not in _growing:
				_growing.append(idx)

		elif saved_status == "falling":
			var hidden_xform := Transform3D(Basis().scaled(Vector3.ONE * 0.01), tree.position)
			if is_instance_valid(tree.get("mm_node")):
				tree.mm_node.multimesh.set_instance_transform(tree.mm_instance, hidden_xform)
			tree.status = "stump"
			tree.regrow_timer = REGROW_TIME[tree.wood_type]
			if idx not in _regrowing_stumps:
				_regrowing_stumps.append(idx)
	