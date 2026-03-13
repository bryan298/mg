extends Node
## ═══════════════════════════════════════════════════════════
##  BerryPatchManager.gd — Sistema de arbustos de bayas
##  Calidad ⭐-⭐⭐⭐, producción estacional, bayas visuales
## ═══════════════════════════════════════════════════════════

signal berries_harvested(patch_index: int, amount: int)
signal season_changed(season: String)

# ── Estaciones ────────────────────────────────────────────
enum Season {SPRING, SUMMER, FALL, WINTER}

const SEASON_NAMES: Dictionary = {
	Season.SPRING: "Primavera",
	Season.SUMMER: "Verano",
	Season.FALL: "Otoño",
	Season.WINTER: "Invierno"
}

# Multiplicador de producción por estación
const SEASON_YIELD: Dictionary = {
	Season.SPRING: 0.25, # Empezando a brotar
	Season.SUMMER: 1.0, # Producción máxima
	Season.FALL: 0.60, # Cosecha tardía
	Season.WINTER: 0.0 # Sin producción
}

# Producción base por calidad (por ciclo de recolección)
const QUALITY_YIELD: Dictionary = {
	1: 8, # ⭐ Pobre
	2: 14, # ⭐⭐ Bueno
	3: 22 # ⭐⭐⭐ Excelente
}

const QUALITY_MAX_BERRIES: Dictionary = {
	1: 40, # ⭐
	2: 75, # ⭐⭐
	3: 120 # ⭐⭐⭐
}

const SEASON_DURATION: float = 120.0 # Segundos por estación (2 min)
const REGROW_INTERVAL: float = 15.0 # Segundos entre regeneraciones

# ── Estado ────────────────────────────────────────────────
var current_season: Season = Season.SPRING
var _regrow_timer: float = 0.0
var _patches: Array[Dictionary] = []
var _berry_material: StandardMaterial3D
var _world: Node3D = null
var _initialized: bool = false


func _ready() -> void:
	# Solo crear material — NO buscar mundo aún
	_berry_material = StandardMaterial3D.new()
	_berry_material.albedo_color = Color(0.55, 0.15, 0.60)
	_berry_material.roughness = 0.7
	_berry_material.emission_enabled = true
	_berry_material.emission = Color(0.4, 0.1, 0.45)
	_berry_material.emission_energy_multiplier = 0.3


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true
	
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world and _world.has_method("get_berry_patches"):
		_initialize_patches()
	
	# Conectar al GameManager para sincronizar estaciones
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		current_season = gm.season as Season
		gm.connect("season_changed", _on_global_season_changed)


func _initialize_patches() -> void:
	"""Tomar datos del WorldGenerator y agregar calidad + bayas visuales."""
	var raw_patches: Array[Dictionary] = _world.get_berry_patches()
	
	for i in raw_patches.size():
		var patch: Dictionary = raw_patches[i]
		
		# Asignar calidad aleatoria (más comunes los de 1-2 estrellas)
		var roll: float = randf()
		var quality: int
		if roll < 0.45:
			quality = 1 # 45% chance ⭐
		elif roll < 0.85:
			quality = 2 # 40% chance ⭐⭐
		else:
			quality = 3 # 15% chance ⭐⭐⭐
		
		# Actualizar datos del parche
		patch["quality"] = quality
		patch["max_berries"] = QUALITY_MAX_BERRIES[quality]
		patch["berries"] = int(patch["max_berries"] * 0.7) # Empieza con 70%
		patch["berry_spheres"] = [] # Nodos visuales
		
		_patches.append(patch)
		
		# Crear bayas visuales
		_create_berry_visuals(i)
	
	# Actualizar visibilidad de bayas
	_update_all_berry_visuals()
	
	var q1: int = 0; var q2: int = 0; var q3: int = 0
	for p in _patches:
		match p["quality"]:
			1: q1 += 1
			2: q2 += 1
			3: q3 += 1
	if OS.is_debug_build():
		print("[Bayas] 🫐 Parches: ⭐×%d  ⭐⭐×%d  ⭐⭐⭐×%d  | Estación: %s" % [
		q1, q2, q3, SEASON_NAMES[current_season]])


func _create_berry_visuals(patch_idx: int) -> void:
	"""Crear esferitas moradas dentro de cada arbusto del parche."""
	var patch: Dictionary = _patches[patch_idx]
	var bushes: Array = patch["bushes"]
	var quality: int = patch["quality"]
	
	# Más bayas visuales según calidad
	var berries_per_bush: int = 4 + quality * 2 # 6, 8, 10 bayas por arbusto
	
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 0.035
	sphere_mesh.height = 0.07
	sphere_mesh.radial_segments = 5
	sphere_mesh.rings = 3
	
	for bush in bushes:
		if not is_instance_valid(bush): continue
		for _b in range(berries_per_bush):
			var berry := MeshInstance3D.new()
			berry.mesh = sphere_mesh
			berry.material_override = _berry_material
			berry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			
			# Posición DENTRO del arbusto — entre las hojas
			var angle: float = randf() * TAU
			var dist: float = randf_range(0.05, 0.2)
			berry.position = Vector3(
				cos(angle) * dist,
				randf_range(0.02, 0.12), # Pegadas al arbusto
				sin(angle) * dist
			)
			berry.scale = Vector3.ONE * randf_range(0.7, 1.2)
			
			bush.add_child(berry)
			patch["berry_spheres"].append(berry)


func _process(delta: float) -> void:
	if _patches.is_empty(): return
	
	# (Estaciones ahora se manejan por señal global)
	
	# ── Regeneración de bayas ──
	_regrow_timer += delta
	if _regrow_timer >= REGROW_INTERVAL:
		_regrow_timer = 0.0
		_regrow_berries()


func _on_global_season_changed(new_season_idx: int, _old_season: int) -> void:
	"""Sincronizar cuando el GameManager cambia de estación."""
	current_season = new_season_idx as Season
	season_changed.emit(SEASON_NAMES[current_season])
	if OS.is_debug_build():
		print("[Bayas] 🌿 Estación: %s (producción: %d%%)" % [
		SEASON_NAMES[current_season],
		int(SEASON_YIELD[current_season] * 100)])
	
	# En invierno, las bayas se reducen drásticamente
	if current_season == Season.WINTER:
		for patch in _patches:
			patch["berries"] = max(0, patch["berries"] - int(patch["max_berries"] * 0.5))
	
	_update_all_berry_visuals()


func _regrow_berries() -> void:
	"""Regenerar bayas según estación y calidad."""
	var yield_mult: float = SEASON_YIELD[current_season]
	if yield_mult <= 0.0: return # Invierno = nada crece
	
	for patch in _patches:
		if patch["berries"] >= patch["max_berries"]: continue
		
		var base_regrow: int = QUALITY_YIELD[patch["quality"]]
		var regrow: int = int(base_regrow * yield_mult)
		patch["berries"] = mini(patch["berries"] + regrow, patch["max_berries"])
	
	_update_all_berry_visuals()


func _update_all_berry_visuals() -> void:
	"""Mostrar/ocultar bolitas según cantidad de bayas."""
	for i in _patches.size():
		_update_patch_visuals(i)


func _update_patch_visuals(patch_idx: int) -> void:
	"""Actualizar visuals de un solo parche."""
	if patch_idx < 0 or patch_idx >= _patches.size(): return
	var patch: Dictionary = _patches[patch_idx]
	var total_spheres: int = patch["berry_spheres"].size()
	if total_spheres == 0: return
	var fill_ratio: float = float(patch["berries"]) / float(patch["max_berries"])
	var visible_count: int = int(fill_ratio * total_spheres)
	for i in total_spheres:
		var sphere: MeshInstance3D = patch["berry_spheres"][i]
		if is_instance_valid(sphere):
			sphere.visible = i < visible_count


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA — Para aldeanos y UI
## ═══════════════════════════════════════════════════════════

func harvest_berries(patch_index: int, amount: int = 5) -> int:
	"""Recolectar bayas de un parche. Retorna cuántas se recolectaron."""
	if patch_index < 0 or patch_index >= _patches.size(): return 0
	
	var patch: Dictionary = _patches[patch_index]
	var available: int = patch["berries"]
	var harvested: int = mini(amount, available)
	
	patch["berries"] -= harvested
	_update_patch_visuals(patch_index)
	berries_harvested.emit(patch_index, harvested)
	
	return harvested

func get_patch_info(patch_index: int) -> Dictionary:
	"""Obtener info de un parche para la UI."""
	if patch_index < 0 or patch_index >= _patches.size(): return {}
	var p: Dictionary = _patches[patch_index]
	return {
		"quality": p["quality"],
		"quality_stars": "⭐".repeat(p["quality"]),
		"berries": p["berries"],
		"max_berries": p["max_berries"],
		"center": p["center"],
		"fill_percent": int(float(p["berries"]) / float(p["max_berries"]) * 100),
		"season": SEASON_NAMES[current_season],
		"season_yield": int(SEASON_YIELD[current_season] * 100)
	}

func get_nearest_patch(world_pos: Vector3) -> int:
	"""Encontrar el parche más cercano a una posición. Retorna el índice."""
	var best_idx: int = -1
	var best_dist: float = INF
	for i in _patches.size():
		var d: float = _patches[i]["center"].distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx

func get_patch_count() -> int:
	return _patches.size()

func get_season_name() -> String:
	return SEASON_NAMES[current_season]

func get_season_yield_percent() -> int:
	return int(SEASON_YIELD[current_season] * 100)


func harvest_nearest(world_pos: Vector3, max_dist: float = 5.0) -> int:
	"""Recolectar bayas del parche más cercano. Retorna cuántas se recolectaron."""
	var best_idx: int = -1
	var best_dist: float = max_dist
	for i in _patches.size():
		var d: float = _patches[i]["center"].distance_to(world_pos)
		if d < best_dist and _patches[i]["berries"] > 0:
			best_dist = d
			best_idx = i
	if best_idx < 0: return 0
	return harvest_berries(best_idx, randi_range(3, 8))


func get_nearest_patch_pos(world_pos: Vector3, max_dist: float = 30.0) -> Vector3:
	"""Retorna la posición del parche más cercano con bayas."""
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = max_dist
	for patch in _patches:
		if patch["berries"] <= 0: continue
		var d: float = patch["center"].distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best_pos = patch["center"]
	return best_pos


## ═══════════════════════════════════════════════════════════
##  SAVE / LOAD
## ═══════════════════════════════════════════════════════════

func serialize() -> Array:
	"""Guardar bayas actuales de cada parche."""
	var result: Array = []
	for p in _patches:
		result.append({"berries": p["berries"]})
	return result


func deserialize(data: Array) -> void:
	"""Restaurar bayas desde save y actualizar visuales."""
	if not _initialized: return
	var count: int = mini(data.size(), _patches.size())
	for i in count:
		var entry: Dictionary = data[i]
		_patches[i]["berries"] = entry.get("berries", _patches[i]["berries"])
	_update_all_berry_visuals()
	if OS.is_debug_build():
		var total_berries: int = 0
		for p in _patches:
			total_berries += p["berries"]
		print("[Bayas] 🔄 Restaurados %d parches (total bayas: %d)" % [count, total_berries])
