extends Node
## ═══════════════════════════════════════════════════════════
##  VillagerManager3D.gd — Spawn y gestión de aldeanos
##  Adaptado del proyecto 2D
## ═══════════════════════════════════════════════════════════

signal population_changed(count: int)
signal villager_died(villager_name: String, cause: String)

var DEBUG_LOGS: bool = false

# ── LOD System para 500+ aldeanos ─────────────────
const LOD_FULL_DIST_DEFAULT: float = 15.0
const LOD_SIMPLIFIED_DIST_DEFAULT: float = 60.0
var _lod_full_dist: float = LOD_FULL_DIST_DEFAULT
var _lod_simplified_dist: float = LOD_SIMPLIFIED_DIST_DEFAULT
var _lod_timer: float = 0.0
const LOD_UPDATE_INTERVAL: float = 1.0

# ── FPS Adaptativo ─────────────────────────────────
const FPS_LOW_THRESHOLD: float = 30.0 # Activar modo emergencia
const FPS_RECOVER_THRESHOLD: float = 45.0 # Desactivar modo emergencia
const FPS_SAMPLE_WINDOW: float = 2.0 # Ventana de muestreo en segundos
var _fps_accumulator: float = 0.0
var _fps_frame_count: int = 0
var _fps_average: float = 60.0
var _performance_mode: bool = false # true = modo emergencia activo

# ── MultiMesh para LOD 1 (batched rendering) ──────
var _villager_mm: Node = null # VillagerMultiMesh instance

const INITIAL_VILLAGERS: int = 3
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
var _camp_pos: Vector3 = Vector3.ZERO
var _used_names: Array[String] = []
var _villager_script: Script = preload("res://scripts/entities/Villager3D.gd")


func _ready() -> void:
	# Conectar al ciclo de días para envejecimiento y embarazos
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		_gm.connect("day_changed", _on_day_changed)
	
	# Crear MultiMesh para LOD 1 (batched rendering)
	var mm_script = load("res://scripts/entities/VillagerMultiMesh.gd")
	_villager_mm = Node3D.new()
	_villager_mm.set_script(mm_script)
	_villager_mm.name = "VillagerMultiMesh"
	add_child(_villager_mm)


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
		if OS.is_debug_build():
			print("[VillagerMgr] 🏕️ camp_pos = %s" % _camp_pos)
		_spawn_initial_villagers()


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
	_process_contagion()


func _update_lod_levels() -> void:
	"""Asignar nivel de LOD a cada aldeano según distancia a la cámara."""
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam: return
	var cam_pos: Vector3 = cam.global_position
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		var dist: float = cam_pos.distance_to(v.global_position)
		var new_lod: int
		
		if dist < _lod_full_dist:
			new_lod = 0 # Full: físicas + visual
		elif dist < _lod_simplified_dist:
			new_lod = 1 # Simplified: posición directa
		else:
			new_lod = 2 # Logic-only: invisible
		
		if v._lod_level != new_lod:
			_apply_lod(v, new_lod)


func _apply_lod(v: CharacterBody3D, new_lod: int) -> void:
	"""Aplicar cambios visuales y de físicas al cambiar LOD."""
	v._lod_level = new_lod
	
	# NavigationAgent3D: desactivar para LOD 1+ (ahorra queries)
	if v._nav_agent:
		v._nav_agent.set_physics_process(new_lod == 0)
	
	var is_hidden_state: bool = v.state in [v.State.SLEEPING, v.State.HIDING]
	
	if new_lod == 0:
		# Full: modelo visible, animaciones activas, físicas completas
		if v._model: v._model.visible = not is_hidden_state
		if v._anim_player: v._anim_player.active = not is_hidden_state
		if v._name_label: v._name_label.visible = not is_hidden_state
		v.collision_layer = 0 if is_hidden_state else 2
	elif new_lod == 1:
		# Simplified: modelo VISIBLE pero animación congelada, sin físicas
		if v._model: v._model.visible = not is_hidden_state
		if v._anim_player: v._anim_player.active = false # Sin animación = gran ahorro
		if v._name_label: v._name_label.visible = false
		v.collision_layer = 0
	else:
		# Logic-only: invisible, sin físicas
		if v._model: v._model.visible = false
		if v._anim_player: v._anim_player.active = false
		if v._name_label: v._name_label.visible = false
		v.collision_layer = 0


func _update_performance_mode() -> void:
	"""Ajuste dinámico de LOD basado en FPS promedio."""
	if _fps_average < FPS_LOW_THRESHOLD and not _performance_mode:
		# ── ACTIVAR modo emergencia ──
		_performance_mode = true
		_lod_full_dist = 5.0 # Solo animar aldeanos MUY cerca
		_lod_simplified_dist = 20.0 # Congelar la mayoría
		
		# Forzar re-evaluación inmediata de todos los aldeanos
		for v in villagers:
			if is_instance_valid(v) and v.is_alive:
				_apply_lod(v, v._lod_level) # Recalcular con nuevos umbrales
		_update_lod_levels()
		
		var gm_ref = _gm
		if gm_ref:
			gm_ref.emit_signal("notification", "⚡ Modo rendimiento: animaciones reducidas (FPS: %d)" % int(_fps_average), "warning")
		print("[Performance] ⚡ Modo emergencia ON — FPS: %.0f | LOD Full: %.0f → 5 | LOD Simplified: %.0f → 20" % [_fps_average, LOD_FULL_DIST_DEFAULT, LOD_SIMPLIFIED_DIST_DEFAULT])
	
	elif _fps_average > FPS_RECOVER_THRESHOLD and _performance_mode:
		# ── DESACTIVAR modo emergencia (gradual) ──
		_performance_mode = false
		_lod_full_dist = LOD_FULL_DIST_DEFAULT
		_lod_simplified_dist = LOD_SIMPLIFIED_DIST_DEFAULT
		
		# Restaurar LOD con valores normales
		_update_lod_levels()
		
		var gm_ref = _gm
		if gm_ref:
			gm_ref.emit_signal("notification", "✅ Rendimiento restaurado (FPS: %d)" % int(_fps_average), "success")
		print("[Performance] ✅ Modo emergencia OFF — FPS: %.0f | LOD restaurado a valores normales" % _fps_average)

func _on_day_changed(_day: int) -> void:
	"""Procesar envejecimiento, embarazos y nacimientos diarios."""
	var births_pending: Array = []
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		
		# Envejecer un día
		var death_cause: String = v.needs.age_one_day()
		if death_cause != "" and not v.needs.is_alive:
			if _gm:
				_gm.emit_signal("notification",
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
					_gm.emit_signal("notification",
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
			baby.home_ref = mother.home_ref
			if not mother.home_ref.is_empty() and mother.home_ref.has("occupants"):
				mother.home_ref["occupants"].append(baby)
	# Reubicar aldeanos a mejores casas si hay espacio
	_rehouse_villagers()


func _rehouse_villagers() -> void:
	"""Muda a los aldeanos de hogares llenos o del campamento a casas vacías."""
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if not bm: return
	
	# Obtener lista de casas disponibles (excluyendo camp si es posible)
	var available_houses: Array = []
	for b in bm.placed_buildings:
		if b.get("type", "") in ["house", "stone_house"] and b.get("active", false):
			# Bug #65 fix: usar housing_total si existe (parcelas con bonus)
			var max_cap: int = b.get("housing_total", 0)
			if max_cap <= 0:
				max_cap = b.get("data", {}).get("provides", {}).get("housing", 4)
			var current_occ: int = b.get("occupants", []).size()
			if current_occ < max_cap:
				available_houses.append({"building": b, "space": max_cap - current_occ})
	
	if available_houses.is_empty(): return
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if available_houses.is_empty(): break
		
		var current_home: Dictionary = v.home_ref
		var move_reason: String = ""
		
		# Decidir si debe mudarse
		if current_home.is_empty():
			move_reason = "no tenía hogar"
		elif current_home.get("type", "") == "camp":
			move_reason = "dejó el campamento"
		elif current_home.has("occupants") and current_home.has("data"):
			# Bug #94 fix: usar housing_total (incluye bonus de parcela)
			var max_c: int = current_home.get("housing_total", 0)
			if max_c <= 0:
				max_c = current_home["data"].get("provides", {}).get("housing", 4)
			if current_home["occupants"].size() > max_c:
				move_reason = "su casa estaba saturada"
				
		if move_reason != "":
			# Tomar la primera casa disponible
			var target = available_houses[0]
			var house: Dictionary = target["building"]
			
			# Quitar de la casa vieja
			if not current_home.is_empty() and current_home.has("occupants"):
				var old_occ: Array = current_home["occupants"]
				if v in old_occ: old_occ.erase(v)
			
			# Asignar a la nueva
			v.home_pos = house["position"] + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			if _world: v.home_pos.y = _world.get_height(v.home_pos.x, v.home_pos.z)
			v.home_ref = house
			house["occupants"].append(v)
			
			# Actualizar espacio
			target["space"] -= 1
			if target["space"] <= 0:
				available_houses.pop_front()
				
			if _gm:
				_gm.emit_signal("notification", "🏘️ %s se mudó a una nueva casa (%s)" % [v.villager_name, move_reason], "info")


func _spawn_initial_villagers() -> void:
	"""Crear la familia inicial (5 aldeanos) y asignarlos al campamento."""
	# Buscar el camp building
	var bm = get_node_or_null("/root/Main/BuildingManager")
	var camp_building: Dictionary = {}
	if bm:
		for b in bm.placed_buildings:
			if b["type"] == "camp" and b["active"]:
				camp_building = b
				break
	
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
					
				# Bug #20 fix: verificar get_height de forma explícita (no usar and como expresión de valor)
				var h: float = 0.0
				if _world.has_method("get_height"):
					h = _world.get_height(spawn_pos.x, spawn_pos.z)
				if is_finite(h):
					spawn_pos.y = h
					# Verificar que no está bajo tierra artificial (\<-5.0) o volando
					if spawn_pos.y > -5.0:
						valid_spawn = true
						break
			else:
				valid_spawn = true
				break
				
		if not valid_spawn:
			# Fallback absoluto de emergencia si el camp_pos está glitcheado
			spawn_pos = _camp_pos
			spawn_pos.y = 1.0
			
		var v = spawn_villager(spawn_pos)
		
		# Asignar al camp como hogar
		if not camp_building.is_empty() and v:
			v.home_pos = _camp_pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			v.home_ref = camp_building
			camp_building["occupants"].append(v)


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
	
	return villager


func _get_unique_name() -> String:
	"""Obtener un nombre no repetido."""
	var available: Array[String] = []
	for n in NAMES:
		if n not in _used_names:
			available.append(n)
	
	if available.is_empty():
		_used_names.clear()
		available = NAMES.duplicate()
	
	var vname: String = available[randi() % available.size()]
	_used_names.append(vname)
	return vname

func _on_villager_before_death(v: CharacterBody3D) -> void:
	"""Limpieza segura de memoria antes de morir y ser borrado de la escena."""
	if not is_instance_valid(v): return
	
	if v in villagers:
		villagers.erase(v)
		population_changed.emit(villagers.size())
		
	var cause: String = v.needs.cause_of_death if v.needs else "desconocida"
	villager_died.emit(v.villager_name, cause)
		
	# Bug #101 fix: NO queue_free inmediatamente — dejar que la animación de muerte termine
	# La animación en _die() toma ~2.1s (rotate 0.4 + drop 1.2 + shrink 0.5)
	# Esperamos el tween completo antes de eliminar el nodo
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_callback(v.queue_free)


func _process_contagion() -> void:
	# Contagio de enfermedades — distribuido uniformemente (Staggered AI)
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
	# Limpiar aldeanos actuales
	for v in villagers:
		if is_instance_valid(v):
			v.queue_free()
	villagers.clear()
	_used_names.clear()
	
	# Esperar a que se eliminen
	await get_tree().process_frame
	
	# Buscar campamento para asignarlos
	var bm = get_node_or_null("/root/Main/BuildingManager")
	var camp_building: Dictionary = {}
	if bm:
		for b in bm.placed_buildings:
			if b["type"] == "camp" and b["active"]:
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
		
		# Bug #69 fix: inyectar valores ANTES de add_child (igual que spawn_villager)
		villager._camp_pos = _camp_pos
		villager._world = _world
		villager.home_pos = _camp_pos
		
		add_child(villager)
		villager.global_position = pos
		villagers.append(villager)
		
		_used_names.append(villager.villager_name)
		
		# Esperar para que _ready() se ejecute
		await get_tree().process_frame
		
		# Deserializar estado
		if villager.has_method("deserialize"):
			villager.deserialize(vdata)
		
		# Bug #17 fix: Solo asignar al campamento si el aldeano NO tiene casa después del deserialize
		# Bug #73: deserialize ya reconecta home_ref via home_building_idx
		if villager.home_ref.is_empty() and not camp_building.is_empty():
			villager.home_pos = _camp_pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			villager.home_ref = camp_building
			if villager not in camp_building.get("occupants", []): # Bug #93 fix: era 'self'
				camp_building["occupants"].append(villager)
	
	# Actualizar display de población
	if _gm:
		var housing_cap: int = bm.get_housing_cap() if bm else 10
		_gm.update_population(villagers.size(), housing_cap)
