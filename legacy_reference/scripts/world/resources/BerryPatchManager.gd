extends Node

signal berries_harvested(patch_index: int, amount: int)
signal season_changed(season: String)

var _BERRY_ICON: Texture2D = null
const _MarkerScene = preload("res://scripts/world/resources/ResourceMarker3D.gd")

enum Season {SPRING, SUMMER, FALL, WINTER}

const SEASON_NAMES: Dictionary = {
	Season.SPRING: "Primavera",
	Season.SUMMER: "Verano",
	Season.FALL: "Otoño",
	Season.WINTER: "Invierno"
}

const SEASON_YIELD: Dictionary = {
	Season.SPRING: 0.50,     # 0,25 dejaba la primavera sin comida al salir del invierno
	Season.SUMMER: 1.0,
	Season.FALL: 0.60,
	Season.WINTER: 0.0
}

const QUALITY_YIELD: Dictionary = {
	1: 8,
	2: 14,
	3: 22
}

const QUALITY_MAX_BERRIES: Dictionary = {
	1: 60,
	2: 120,
	3: 200
}

const SEASON_DURATION: float = 120.0
const REGROW_INTERVAL: float = 15.0

var current_season: Season = Season.SPRING
var _patches: Array[Dictionary] = []
var _berry_material: StandardMaterial3D
var _world: Node3D = null
var _initialized: bool = false
var _berry_markers: Array[Node3D] = []  # contiene ResourceMarker3D instances

func _ready() -> void:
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
	const _ICON_PATH := "res://assets/ui/icons/deposit_berry.png"
	if ResourceLoader.exists(_ICON_PATH, "Texture2D"):
		_BERRY_ICON = ResourceLoader.load(_ICON_PATH, "Texture2D", ResourceLoader.CACHE_MODE_REUSE)
		if not _BERRY_ICON and OS.is_debug_build():
			push_warning("[BerryPatchManager] Ícono no importado aún, usando fallback Label3D")

	
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_world": "world_generator"})
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world and _world.has_method("get_berry_patches"):
		_initialize_patches()
	
	var gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	if gm:
		current_season = gm.season as Season
		gm.connect("season_changed", _on_global_season_changed)
	# Una partida cargada antes de que existieran los parches se aplica ahora.
	if not _pending_save.is_empty():
		var pend := _pending_save
		_pending_save = []
		deserialize(pend)

func _initialize_patches() -> void:
	"""Tomar datos del WorldGenerator y agregar calidad + bayas visuales."""
	var raw_patches: Array[Dictionary] = _world.get_berry_patches()
	
	for i in raw_patches.size():
		var patch: Dictionary = raw_patches[i]
		
		var camp_center: Vector3 = Vector3.ZERO
		if _world and _world.has_method("get_center"):
			camp_center = _world.get_center()
		elif _world and "_center" in _world:
			camp_center = _world._center
		elif _world and "world_size" in _world:
			var wsize: float = _world.world_size
			camp_center = Vector3(wsize, 0, wsize)
		var dist_to_camp: float = Vector2(patch["center"].x, patch["center"].z).distance_to(
			Vector2(camp_center.x, camp_center.z))
		var quality: int = _roll_berry_quality_by_distance(dist_to_camp)
		
		patch["quality"] = quality
		patch["max_berries"] = QUALITY_MAX_BERRIES[quality]
		patch["berries"] = int(patch["max_berries"] * SEASON_YIELD[current_season])
		patch["berry_spheres"] = []
		
		_patches.append(patch)
		
		_create_berry_visuals(i)
	
	_update_all_berry_visuals()
	_create_berry_markers()
	
	var _q1: int = 0
	var _q2: int = 0
	var _q3: int = 0
	for p in _patches:
		match p["quality"]:
			1: _q1 += 1
			2: _q2 += 1
			3: _q3 += 1


func _create_berry_visuals(patch_idx: int) -> void:
	"""Crear esferitas moradas dentro de cada arbusto del parche."""
	var patch: Dictionary = _patches[patch_idx]
	var bushes: Array = patch["bushes"]
	var quality: int = patch["quality"]
	
	var berries_per_bush: int = 4 + quality * 2
	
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
			
			var angle: float = randf() * TAU
			var dist: float = randf_range(0.05, 0.2)
			berry.position = Vector3(
				cos(angle) * dist,
				randf_range(0.02, 0.12),
				sin(angle) * dist
			)
			berry.scale = Vector3.ONE * randf_range(0.7, 1.2)
			
			bush.add_child(berry)
			patch["berry_spheres"].append(berry)

func _on_global_season_changed(new_season_idx: int, _old_season: int) -> void:
	"""Al cambiar de estación, resetear bayas al máximo de la temporada."""
	current_season = new_season_idx as Season
	season_changed.emit(SEASON_NAMES[current_season])
	
	var yield_mult: float = SEASON_YIELD[current_season]
	
	for patch in _patches:
		var season_max: int = int(patch["max_berries"] * yield_mult)
		patch["berries"] = season_max
	
	_update_all_berry_visuals()
	
	if OS.is_debug_build():
		var _total: int = 0
		for p in _patches: _total += p["berries"]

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
	var season_max: int = int(p["max_berries"] * SEASON_YIELD[current_season])
	var fill_pct: int = 0
	if season_max > 0:
		fill_pct = int(float(p["berries"]) / float(season_max) * 100)
	return {
		"quality": p["quality"],
		"quality_stars": "⭐".repeat(p["quality"]),
		"berries": p["berries"],
		"max_berries": p["max_berries"],
		"season_max": season_max,
		"center": p["center"],
		"fill_percent": fill_pct,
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
	return harvest_berries(best_idx, randi_range(1, 3))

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

func _roll_berry_quality_by_distance(dist: float) -> int:
	"""Calidad del parche de bayas según distancia al campamento."""
	var roll: float = randf()
	if dist < 30.0:
		if roll < 0.70: return 1
		return 2
	elif dist < 60.0:
		if roll < 0.40: return 1
		elif roll < 0.85: return 2
		return 3
	else:
		if roll < 0.10: return 1
		elif roll < 0.50: return 2
		return 3

func _create_berry_markers() -> void:
	"""Crear marcadores con tamaño constante en pantalla (ResourceMarker3D)."""
	for marker in _berry_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_berry_markers.clear()
	
	var berry_tex: Texture2D = _BERRY_ICON
	if not berry_tex: return
	
	for i in _patches.size():
		var patch: Dictionary = _patches[i]
		var quality: int = patch["quality"]
		
		var stars: String = ""
		for _s in quality: stars += "⭐"
		
		var marker: Node3D = _MarkerScene.build(
			berry_tex,
			quality,
			stars,
			patch["center"],
			3.0
		)
		marker.name = "BerryMarker_%d" % i
		marker.add_to_group("berry_markers")
		add_child(marker)
		_berry_markers.append(marker)

func serialize() -> Array:
	"""Guardar bayas actuales de cada parche."""
	var result: Array = []
	for p in _patches:
		result.append({"berries": p["berries"], "quality": p.get("quality", 1)})
	return result

var _pending_save: Array = []

func deserialize(data: Array) -> void:
	"""Restaurar bayas desde save y actualizar visuales."""
	# La partida puede cargarse antes de que existan los parches: se guarda y se aplica
	# al inicializar (antes se descartaba y las matas recolectadas volvían llenas).
	if not _initialized:
		_pending_save = data.duplicate(true)
		return
	var count: int = mini(data.size(), _patches.size())
	for i in count:
		var entry: Dictionary = data[i]
		# La calidad se guarda: antes se sorteaba de nuevo en cada carga.
		if entry.has("quality") and QUALITY_MAX_BERRIES.has(int(entry["quality"])):
			_patches[i]["quality"] = int(entry["quality"])
			_patches[i]["max_berries"] = QUALITY_MAX_BERRIES[int(entry["quality"])]
		_patches[i]["berries"] = entry.get("berries", _patches[i]["berries"])
	_update_all_berry_visuals()
	if OS.is_debug_build():
		var _total_berries: int = 0
		for p in _patches:
			_total_berries += p["berries"]
