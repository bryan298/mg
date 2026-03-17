extends Node
## ═══════════════════════════════════════════════════════════
##  VillagerManager3D.gd — Spawn y gestión de aldeanos
##  Adaptado del proyecto 2D
## ═══════════════════════════════════════════════════════════

signal population_changed(count: int)
signal villager_died(villager_name: String, cause: String)

var DEBUG_LOGS: bool = false

# ── LOD System (3 niveles optimizados) ────────────────────
# LOD 0: Full — Skeleton + AnimationPlayer + move_and_slide
# LOD 1: Simplified — Fake sway/walk bob, sin physics ni AnimationPlayer
# LOD 2: Logic-only — Invisible, IA cada 8 frames
const LOD0_DIST_DEFAULT: float = 25.0   # < 25m: full
const LOD1_DIST_DEFAULT: float = 60.0   # 25-60m: simplified + fake sway
# > 60m: LOD 2 invisible
var _lod0_dist: float = LOD0_DIST_DEFAULT
var _lod1_dist: float = LOD1_DIST_DEFAULT
var _lod_timer: float = 0.0
const LOD_UPDATE_INTERVAL: float = 0.5

# ── ESC-E1: Batch processing para LOD ─────────────
const LOD_BATCH_SIZE: int = 20  # Procesar 20 aldeanos por ciclo
var _lod_batch_index: int = 0   # Índice round-robin

# ── FPS Adaptativo ─────────────────────────────────
const FPS_LOW_THRESHOLD: float = 30.0 # Activar modo emergencia
const FPS_RECOVER_THRESHOLD: float = 45.0 # Desactivar modo emergencia
const FPS_SAMPLE_WINDOW: float = 2.0 # Ventana de muestreo en segundos
var _fps_accumulator: float = 0.0
var _fps_frame_count: int = 0
var _fps_average: float = 60.0
var _performance_mode: bool = false # true = modo emergencia activo

# ── MultiMesh para LOD 1 (batched rendering) ──────
var _villager_mm: Node = null

const INITIAL_VILLAGERS: int = 10
const NAMES: Array[String] = [
	"Aldric", "Brunhild", "Conrad", "Dagmar", "Erika",
	"Falk", "Greta", "Hans", "Ingrid", "Klaus",
	"Liesel", "Moritz", "Nora", "Otto", "Petra",
	"Rupert", "Sigrid", "Wilhelm", "Helga", "Fritz",
	"Ansel", "Bertha", "Dieter", "Elke", "Gerhard",
	"Heinrich", "Frieda", "Ludwig", "Mathilde", "Werner"
]

var villagers: Array[CharacterBody3D] = []
var resources: Dictionary = {"wood": 0, "stone": 0, "berries": 0}

var _world: Node3D = null
var _gm: Node = null
var _bm: Node = null  # Cache BuildingManager
var _camp_pos: Vector3 = Vector3.ZERO
var _used_names: Array[String] = []
var _villager_script: Script = preload("res://scripts/entities/Villager3D.gd")


func _ready() -> void:
	# Conectar al ciclo de días para envejecimiento y embarazos
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager", "_bm": "building_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_bm = get_node_or_null("/root/Main/BuildingManager")
	if _gm:
		_gm.connect("day_changed", _on_day_changed)
	# Reubicar aldeanos inmediatamente al completar una construcción
	if _bm and _bm.has_signal("construction_completed"):
		_bm.connect("construction_completed", _on_construction_completed)
	
	# Crear MultiMesh para LOD 1 (batched rendering)
	var mm_script = load("res://scripts/entities/VillagerMultiMesh.gd")
	_villager_mm = Node3D.new()
	_villager_mm.set_script(mm_script)
	_villager_mm.name = "VillagerMultiMesh"
	add_child(_villager_mm)


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator:
		_world = svc.world_generator
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
		if OS.is_debug_build():
			print("[VillagerMgr] 🏕️ camp_pos = %s" % _camp_pos)
		_spawn_initial_villagers()


var _pile_cleanup_timer: float = 0.0
const PILE_CLEANUP_INTERVAL: float = 30.0 # Cada 30 segundos de juego
const PILE_MAX_AGE: float = 300.0 # 5 minutos máximo de vida

var _rehouse_timer: float = 5.0 # Primera revisión a los 5s (para casas ya construidas)
const REHOUSE_INTERVAL: float = 30.0 # Luego cada 30 segundos


func _process(delta: float) -> void:
	# ── FPS Adaptativo ──
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)
	_fps_accumulator += real_delta
	_fps_frame_count += 1
	if _fps_accumulator >= FPS_SAMPLE_WINDOW:
		_fps_average = _fps_frame_count / _fps_accumulator
		_fps_accumulator = 0.0
		_fps_frame_count = 0
		_update_performance_mode()
	
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = LOD_UPDATE_INTERVAL
		_update_lod_levels()
		if _villager_mm and _villager_mm.has_method("update_instances"):
			_villager_mm.update_instances(villagers)
	
	# limpieza periódica de pilas de recursos huérfanas
	_pile_cleanup_timer -= delta
	if _pile_cleanup_timer <= 0.0:
		_pile_cleanup_timer = PILE_CLEANUP_INTERVAL
		_cleanup_old_piles()
	# Reubicar aldeanos sin hogar periódicamente
	_rehouse_timer -= delta
	if _rehouse_timer <= 0.0:
		_rehouse_timer = REHOUSE_INTERVAL
		_rehouse_villagers()
	# Contagio — NO cada frame, cada 60 frames (~1 segundo)
	if Engine.get_frames_drawn() % 60 == 0:
		_process_contagion()

func _cleanup_old_piles() -> void:
	"""Eliminar pilas de recursos huérfanas después de PILE_MAX_AGE segundos."""
	var now: float = Time.get_ticks_msec() / 1000.0
	var piles = get_tree().get_nodes_in_group("resource_piles")
	var cleaned: int = 0
	for pile in piles:
		if not is_instance_valid(pile): continue
		var age: float = now - pile.get_meta("spawn_time", now)
		if age > PILE_MAX_AGE:
			# Devolver recurso al pool global
			var res_type: String = pile.get_meta("resource_type", "wood")
			var amount: int = pile.get_meta("resource_amount", 0)
			if amount > 0 and _gm:
				_gm.add_resource(res_type, amount)
			pile.queue_free()
			cleaned += 1
	if cleaned > 0 and OS.is_debug_build():
		print("[PileCleanup] 🧹 %d pilas antiguas eliminadas y recursos devueltos" % cleaned)


func _update_lod_levels() -> void:
	"""ESC-E1: Asignar LOD en batches (round-robin) para distribuir el costo."""
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam: return
	var cam_pos: Vector3 = cam.global_position
	var total: int = villagers.size()
	if total == 0: return
	
	# Procesar un batch desde _lod_batch_index
	var batch_end: int = mini(_lod_batch_index + LOD_BATCH_SIZE, total)
	
	for i in range(_lod_batch_index, batch_end):
		var v = villagers[i]
		if not is_instance_valid(v): continue
		if not v.is_alive: continue
		var dist: float = cam_pos.distance_to(v.global_position)
		var new_lod: int
		
		if dist < _lod0_dist:
			new_lod = 0  # Full
		elif dist < _lod1_dist:
			new_lod = 1  # Simplified + fake sway
		else:
			new_lod = 2  # Invisible, IA cada 8 frames
		
		if v._lod_level != new_lod:
			_apply_lod(v, new_lod)
	
	# Avanzar índice (wrap-around)
	_lod_batch_index = batch_end if batch_end < total else 0


func _apply_lod(v: CharacterBody3D, new_lod: int) -> void:
	"""Aplicar cambios por LOD (0-2)."""
	var old_lod: int = v._lod_level
	v._lod_level = new_lod
	
	# NavigationAgent3D: solo activo en LOD 0
	if v._nav_agent:
		v._nav_agent.set_physics_process(new_lod == 0)
	
	var is_hidden_state: bool = v.state in [v.State.SLEEPING, v.State.HIDING]
	
	# Pre-positioning: snap terreno al transicionar a visible
	if old_lod == 2 and new_lod <= 1:
		if v._world:
			var ty: float = v._world.get_height_cached(v.global_position.x, v.global_position.z)
			if is_finite(ty):
				v.global_position.y = ty
	
	# Reset fake transforms al volver a LOD 0
	if old_lod >= 1 and new_lod == 0 and v._model:
		v._model.scale = Vector3.ONE * 0.5
		v._model.rotation.z = 0.0
		v._model.position.y = 0.0
	
	if new_lod == 0:
		if v._model: v._model.visible = not is_hidden_state
		if v._anim_player: v._anim_player.active = not is_hidden_state
		if v._name_label: v._name_label.visible = not is_hidden_state
		v.collision_layer = 0 if is_hidden_state else 2
	elif new_lod == 1:
		if v._model: v._model.visible = not is_hidden_state
		if v._anim_player: v._anim_player.active = false
		if v._name_label: v._name_label.visible = false
		v.collision_layer = 0
	else:
		if v._model: v._model.visible = false
		if v._anim_player: v._anim_player.active = false
		if v._name_label: v._name_label.visible = false
		v.collision_layer = 0


func _update_performance_mode() -> void:
	"""Ajuste dinámico de LOD basado en FPS promedio."""
	if _fps_average < FPS_LOW_THRESHOLD and not _performance_mode:
		_performance_mode = true
		_lod0_dist = 8.0
		_lod1_dist = 25.0
		_update_lod_levels()
		var gm_ref = _gm
		if gm_ref:
			gm_ref.game_notification.emit( "⚡ Modo rendimiento (FPS: %d)" % int(_fps_average), "warning")
		if OS.is_debug_build():
			print("[Performance] ⚡ Emergencia ON — FPS: %.0f" % _fps_average)
	
	elif _fps_average > FPS_RECOVER_THRESHOLD and _performance_mode:
		_performance_mode = false
		_lod0_dist = LOD0_DIST_DEFAULT
		_lod1_dist = LOD1_DIST_DEFAULT
		_update_lod_levels()
		var gm_ref = _gm
		if gm_ref:
			gm_ref.game_notification.emit( "✅ Rendimiento restaurado (FPS: %d)" % int(_fps_average), "success")
		if OS.is_debug_build():
			print("[Performance] ✅ Emergencia OFF — FPS: %.0f" % _fps_average)

func _on_day_changed(_day: int) -> void:
	"""Procesar envejecimiento, embarazos y nacimientos diarios."""
	var births_pending: Array = []
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		
		# Envejecer un día
		var death_cause: String = v.needs.age_one_day()
		if death_cause != "" and not v.needs.is_alive:
			if _gm:
				_gm.game_notification.emit(
					"💀 %s falleció por %s" % [v.villager_name, death_cause], "danger")
			continue
		
		# Verificar nacimientos
		if v.needs.gave_birth:
			v.needs.gave_birth = false
			births_pending.append(v)
		
		# Intentar embarazo (solo mujeres adultas)
		if v.gender == "female" and not v.needs.is_pregnant:
			if v.needs.try_pregnancy():
				if _gm:
					_gm.game_notification.emit(
						"🤰 %s está embarazada" % v.villager_name, "info")
	
	# Procesar nacimientos
	for mother in births_pending:
		if not is_instance_valid(mother) or not mother.is_alive: continue
		var baby_pos: Vector3 = mother.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		if _world:
			baby_pos.y = _world.get_height(baby_pos.x, baby_pos.z)
		var baby = spawn_villager(baby_pos)
		if baby:
			baby.needs.age = 0.5 # Recién nacido
			baby.home_pos = mother.home_pos
			# Verificar capacidad antes de asignar casa
			if mother.home_ref != null and "occupants" in mother.home_ref:
				var capacity: int = mother.home_ref.data.get("max_occupants", 4) if "data" in mother.home_ref else 4
				if mother.home_ref.occupants.size() < capacity:
					baby.home_ref = mother.home_ref
					mother.home_ref.occupants.append(baby)
				else:
					# Casa llena — _rehouse_villagers lo colocará después
					baby.home_ref = null
	# Reubicar aldeanos a mejores casas si hay espacio
	_rehouse_villagers()


func _on_construction_completed(_site) -> void:
	"""Cuando se completa una casa, mudar aldeanos sin hogar inmediatamente."""
	_rehouse_villagers()


func _rehouse_villagers() -> void:
	"""Muda a los aldeanos de hogares llenos o del campamento a casas vacías."""
	var bm = _bm
	if not bm: return
	
	# Obtener lista de casas disponibles (excluyendo camp si es posible)
	var available_houses: Array = []
	for b in bm.placed_buildings:
		if b.type in ["hut", "house", "stone_house"] and b.active:
			# Usar housing_total si existe (parcelas con bonus)
			var max_cap: int = b.housing_total
			if max_cap <= 0:
				max_cap = b.data.get("provides", {}).get("housing", 4)
			var current_occ: int = b.occupants.size()
			if current_occ < max_cap:
				available_houses.append({"building": b, "space": max_cap - current_occ})
	
	if available_houses.is_empty(): return
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if available_houses.is_empty(): break
		
		var current_home = v.home_ref
		var move_reason: String = ""
		
		# Decidir si debe mudarse
		if current_home == null:
			move_reason = "no tenía hogar"
		elif current_home is BuildingInstance:
			# Usar housing_total (incluye bonus de parcela)
			var max_c: int = current_home.housing_total
			if max_c <= 0:
				max_c = current_home.data.get("provides", {}).get("housing", 4)
			if current_home.occupants.size() > max_c:
				move_reason = "su casa estaba saturada"
				
		if move_reason != "":
			# Tomar la primera casa disponible
			var target = available_houses[0]
			var house = target["building"]
			
			# Quitar de la casa vieja
			if current_home != null and current_home is BuildingInstance:
				if v in current_home.occupants:
					current_home.occupants.erase(v)
			
			# Asignar a la nueva
			v.home_pos = house.position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			if _world: v.home_pos.y = _world.get_height(v.home_pos.x, v.home_pos.z)
			v.home_ref = house
			house.occupants.append(v)
			
			# Actualizar espacio
			target["space"] -= 1
			if target["space"] <= 0:
				available_houses.pop_front()
				
			if _gm:
				_gm.game_notification.emit("🏘️ %s se mudó a una nueva casa (%s)" % [v.villager_name, move_reason], "info")


func _spawn_initial_villagers() -> void:
	"""Crear la familia inicial (todos comienzan sin hogar)."""
	
	for i in range(INITIAL_VILLAGERS):
		var safe_offset := Vector3.ZERO
		var spawn_pos := _camp_pos
		var valid_spawn := false
		
		# Intentar buscar una posición segura (hasta 10 veces)
		for attempt in range(10):
			safe_offset = Vector3(
				randf_range(-6, 6), 0, randf_range(-6, 6)
			)
			spawn_pos = _camp_pos + safe_offset
			if _world:
				if _world.has_method("is_water_at") and _world.is_water_at(spawn_pos.x, spawn_pos.z):
					continue # Caímos en agua, reintentar
					
				var h: float = 0.0
				if _world.has_method("get_height"):
					h = _world.get_height(spawn_pos.x, spawn_pos.z)
				if is_finite(h):
					spawn_pos.y = h
					if spawn_pos.y > -5.0:
						valid_spawn = true
						break
			else:
				valid_spawn = true
				break
				
		if not valid_spawn:
			spawn_pos = _camp_pos
			spawn_pos.y = 1.0
			
		var v = spawn_villager(spawn_pos)
		
		# El camp NO es vivienda — todos empiezan sin hogar
		# home_ref queda null → HomelessRestingState de noche (visibles en fogata)
		if v:
			v.home_pos = _camp_pos


func spawn_villager(pos: Vector3) -> CharacterBody3D:
	"""Crear un nuevo aldeano en la posición dada."""
	var villager := CharacterBody3D.new()
	villager.set_script(_villager_script)
	villager.villager_name = _get_unique_name()
	villager.connect("before_death", _on_villager_before_death)
	
	# Inyectar valores ANTES de add_child (para que estén disponibles desde el primer frame)
	villager._camp_pos = _camp_pos
	villager._world = _world
	villager.home_pos = _camp_pos
	
	add_child(villager)
	villager.global_position = pos # Después de add_child
	villagers.append(villager)
	
	if DEBUG_LOGS:
		if OS.is_debug_build():
			print("[Aldeanos] 🧑 Nació: %s en %s" % [villager.villager_name, pos])
	
	population_changed.emit(villagers.size())
	_sync_population()
	
	return villager


func debug_spawn_many(count: int = 100) -> void:
	"""🐛 DEBUG: Spawnear N aldeanos en círculo alrededor del campamento."""
	if OS.is_debug_build():
		print("[DEBUG] 🧪 Spawneando %d aldeanos de prueba..." % count)
	for i in count:
		var angle: float = (float(i) / count) * TAU
		var radius: float = randf_range(5.0, 30.0)
		var pos := Vector3(
			_camp_pos.x + cos(angle) * radius,
			_camp_pos.y,
			_camp_pos.z + sin(angle) * radius
		)
		if _world:
			pos.y = _world.get_height(pos.x, pos.z)
		spawn_villager(pos)
	if OS.is_debug_build():
		print("[DEBUG] ✅ %d aldeanos spawneados (total: %d)" % [count, villagers.size()])


func debug_lod_stats() -> void:
	"""🐛 DEBUG: Imprimir estadísticas de LOD."""
	var counts: Array[int] = [0, 0, 0]
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		var lod: int = clampi(v._lod_level, 0, 2)
		counts[lod] += 1
	if OS.is_debug_build():
		print("[LOD Stats] 📊 LOD0(full): %d | LOD1(sway): %d | LOD2(invis): %d | Total: %d | FPS: %.0f" % [
			counts[0], counts[1], counts[2], villagers.size(), _fps_average])


func _get_unique_name() -> String:
	"""Obtener un nombre no repetido, con sufijo numérico si se agotan."""
	var available: Array[String] = []
	for n in NAMES:
		if n not in _used_names:
			available.append(n)
	
	var vname: String = ""
	if available.is_empty():
		# Generar nombres con sufijo cuando se agotan los base
		var suffix_num: int = (_used_names.size() / NAMES.size()) + 1
		var suffixes: Array[String] = ["II", "III", "IV", "V", "VI", "VII", "VIII"]
		var suffix: String = suffixes[mini(suffix_num - 1, suffixes.size() - 1)]
		var base_name: String = NAMES[randi() % NAMES.size()]
		vname = "%s %s" % [base_name, suffix]
	else:
		vname = available[randi() % available.size()]
	
	_used_names.append(vname)
	return vname

func _on_villager_before_death(v: CharacterBody3D) -> void:
	"""Limpieza segura de memoria antes de morir y ser borrado de la escena."""
	if not is_instance_valid(v): return
	if v in villagers:
		villagers.erase(v)
		population_changed.emit(villagers.size())
		_sync_population()
		
	var cause: String = v.needs.cause_of_death if v.needs else "desconocida"
	villager_died.emit(v.villager_name, cause)
		
	# Crear tween en el villager (no en el manager) para evitar memory leak
	if v.is_inside_tree():
		var tween := v.create_tween()
		tween.tween_interval(2.5)
		tween.tween_callback(v.queue_free)
	else:
		v.queue_free()


func _process_contagion() -> void:
	# Contagio de enfermedades — distribuido uniformemente
	# 300 frames = ~5 segundos a 60 FPS
	var frame: int = Engine.get_frames_drawn()
	var tracker = get_node_or_null("/root/EntityTracker")
	if not tracker: return
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if not v.needs.is_sick or not v.needs.is_contagious: continue
		
		# Solo este aldeano buscará a quién contagiar EN ESTE frame, los demás esperan su turno
		var my_offset: int = v.get_instance_id() % 300
		if (frame % 300) == my_offset:
			# Buscar aldeanos cercanos al enfermo (radio 5u)
			var nearby: Array = tracker.get_nearby(v.global_position, 5.0, "villagers")
			for other in nearby:
				if other == v: continue
				if not is_instance_valid(other) or not other.is_alive: continue
				if other.needs.is_sick: continue # Ya enfermo
				other.needs.try_contagion(other.global_position, tracker)


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA
## ═══════════════════════════════════════════════════════════

func add_resource(type: String, amount: int) -> void:
	resources[type] = resources.get(type, 0) + amount

func get_resource(type: String) -> int:
	return resources.get(type, 0)

func get_population() -> int:
	return villagers.size()


func _sync_population() -> void:
	"""Sincronizar gm.population con el conteo real de aldeanos (para saves)."""
	if _gm:
		var housing_cap: int = _bm.get_housing_cap() if _bm else 10
		_gm.update_population(villagers.size(), housing_cap)

func get_villager_list() -> Array[Dictionary]:
	"""Lista de aldeanos para la UI."""
	var list: Array[Dictionary] = []
	for v in villagers:
		if not is_instance_valid(v): continue
		list.append({
			"name": v.villager_name,
			"hunger": int(v.needs.hunger),
			"energy": int(v.needs.energy),
			"state": v.State.keys()[v.state],
			"inventory": v.inventory.duplicate(),
			"position": v.global_position,
		})
	return list


# ═══ Serialización (Save/Load) ═══

func serialize_all() -> Array:
	"""Exportar todos los aldeanos vivos para guardar partida."""
	var result: Array = []
	for v in villagers:
		if not is_instance_valid(v): continue
		if v.has_method("serialize"):
			result.append(v.serialize())
	return result


func load_villagers(data: Array) -> void:
	"""Restaurar aldeanos desde partida cargada. Limpia los existentes."""
	# Inicializar _world y _camp_pos aquí si load() no llamó initialize()
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	if _world and _camp_pos == Vector3.ZERO:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
	
	# Limpiar aldeanos actuales
	for v in villagers:
		if is_instance_valid(v):
			v.queue_free()
	villagers.clear()
	_used_names.clear()
	
	# Esperar a que se eliminen
	await get_tree().process_frame
	
	# Buscar campamento para asignarlos
	if not _bm: _bm = get_node_or_null("/root/Main/BuildingManager")
	var bm = _bm
	var camp_building = null
	if bm:
		# SCALE-4: use index for O(1) camp lookup
		var camps: Array = bm.get_buildings_of_type("camp") if bm.has_method("get_buildings_of_type") else []
		for b in camps:
			if b.active:
				camp_building = b
				break
		if (camp_building == null):
			# Fallback for backwards compat
			for b in bm.placed_buildings:
				if b.type == "camp" and b.active:
					camp_building = b
					break
	
	# Crear aldeanos desde datos serializados
	for vdata in data:
		var pos_d: Dictionary = vdata.get("position", {})
		var pos: Vector3 = Vector3(pos_d.get("x", _camp_pos.x), pos_d.get("y", 0), pos_d.get("z", _camp_pos.z))
		
		# Usar el mismo patrón de spawn que spawn_villager()
		var villager := CharacterBody3D.new()
		villager.set_script(_villager_script)
		villager.villager_name = vdata.get("name", _get_unique_name())
		villager.connect("before_death", _on_villager_before_death)
		
		# Inyectar valores ANTES de add_child (igual que spawn_villager)
		villager._camp_pos = _camp_pos
		villager._world = _world
		villager.home_pos = _camp_pos
		
		add_child(villager)
		villager.global_position = pos
		villagers.append(villager)
		
		_used_names.append(villager.villager_name)
		
		# add_child() calls _ready() synchronously inside Godot 4 when parent is in tree.
		
		# Deserializar estado
		if villager.has_method("deserialize"):
			villager.deserialize(vdata)
		
		# El camp NO es vivienda — aldeanos sin casa quedan homeless
		# deserialize ya reconecta home_ref via home_building_idx
		if villager.home_ref == null:
			villager.home_pos = _camp_pos
	
	# Actualizar display de población
	if _gm:
		var housing_cap: int = bm.get_housing_cap() if bm else 10
		_gm.update_population(villagers.size(), housing_cap)
