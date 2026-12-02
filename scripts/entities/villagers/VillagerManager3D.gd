extends Node

signal population_changed(count: int)
signal villager_died(villager_name: String, cause: String)

var DEBUG_LOGS: bool = false

const LOD0_DIST_DEFAULT: float = 25.0
const LOD1_DIST_DEFAULT: float = 60.0
var _lod0_dist: float = LOD0_DIST_DEFAULT
var _lod1_dist: float = LOD1_DIST_DEFAULT
var _lod_timer: float = 0.0
const LOD_UPDATE_INTERVAL: float = 0.5

const LOD_BATCH_SIZE: int = 20
var _lod_batch_index: int = 0

const FPS_LOW_THRESHOLD: float = 30.0
const FPS_RECOVER_THRESHOLD: float = 45.0
const FPS_SAMPLE_WINDOW: float = 2.0
var _fps_accumulator: float = 0.0
var _fps_frame_count: int = 0
var _fps_average: float = 60.0
var _performance_mode: bool = false

var _villager_mm: Node = null

## Salmar: ocho supervivientes del naufragio.
const INITIAL_VILLAGERS: int = 8
## Nombres valdoreses (Salmar), separados por género para que concuerden.
const NAMES_FEMALE: Array[String] = [
	"Brisa", "Delfina", "Fermina", "Hortensia", "Jimena", "Marina", "Olalla",
	"Quiteria", "Sancha", "Urraca", "Ximena", "Zoila", "Benita", "Dorotea",
	"Guiomar", "Leonor", "Aldonza", "Mencía", "Elvira", "Teresa",
]
const NAMES_MALE: Array[String] = [
	"Aldo", "Caetano", "Elio", "Gaspar", "Íñigo", "Leandro", "Nuño",
	"Pelayo", "Rodrigo", "Tirso", "Velasco", "Yago", "Ciriaco", "Fabián",
	"Lope", "Bermudo", "Ordoño", "Sancho", "Martín", "Fruela",
]
var NAMES: Array[String] = NAMES_FEMALE + NAMES_MALE

var villagers: Array[CharacterBody3D] = []
var resources: Dictionary = {"wood": 0, "stone": 0, "berries": 0}

var _world: Node3D = null
var _gm: Node = null
var _bm: Node = null
var _camp_pos: Vector3 = Vector3.ZERO
var _used_names: Array[String] = []
var _villager_script: Script = preload("res://scripts/entities/villagers/Villager3D.gd")

func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager", "_bm": "building_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_bm = get_node_or_null("/root/Main/BuildingManager")
	if _gm:
		_gm.connect("day_changed", _on_day_changed)
		if "player_village" in _gm and _gm.player_village:
			_gm.player_village.villager_manager = self
	if _bm and _bm.has_signal("construction_completed"):
		_bm.connect("construction_completed", _on_construction_completed)
	
	var mm_script = load("res://scripts/entities/villagers/VillagerMultiMesh.gd")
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
const PILE_CLEANUP_INTERVAL: float = 30.0
const PILE_MAX_AGE: float = 300.0  ## (ya no se usa: ver PILE_MAX_GAME_HOURS)
## Una pila abandonada se lleva sola al almacén recién después de 3 días de juego,
## y solo si cabe. Antes eran 300 s reales, también con el juego en pausa.
const PILE_MAX_GAME_HOURS: float = 72.0

var _rehouse_timer: float = 5.0
const REHOUSE_INTERVAL: float = 30.0

var _fps_last_us: int = 0

func _process(delta: float) -> void:
	# Tiempo real con el reloj de pared: dividir delta por time_scale fallaba en el
	# cuadro en que se pausa (un cuadro normal dividido por 0,0001 contaba como
	# 160 s) y saltaba "Modo rendimiento (FPS: 0)" cada vez que se abría la pausa.
	var now_us: int = Time.get_ticks_usec()
	var real_delta: float = (now_us - _fps_last_us) / 1000000.0 if _fps_last_us > 0 else 0.0
	_fps_last_us = now_us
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
		# La gente lejana (LOD 2) la dibuja VillagerMultiMesh: camina en cuadros horneados
		# y con la posición suavizada (antes, estatuas que saltaban, y se habían apagado:
		# con la cámara alta la aldea quedaba vacía).
		if _villager_mm and _villager_mm.has_method("update_instances"):
			_villager_mm.update_instances(villagers)
	
	_pile_cleanup_timer -= delta
	if _pile_cleanup_timer <= 0.0:
		_pile_cleanup_timer = PILE_CLEANUP_INTERVAL
		_cleanup_old_piles()
	_jobfill_timer -= delta
	if _jobfill_timer <= 0.0:
		_jobfill_timer = JOBFILL_INTERVAL
		_fill_jobs()
	_rehouse_timer -= delta
	if _rehouse_timer <= 0.0:
		_rehouse_timer = REHOUSE_INTERVAL
		_rehouse_villagers()
	if Engine.get_frames_drawn() % 60 == 0:
		_process_contagion()

func _cleanup_old_piles() -> void:
	"""Eliminar pilas de recursos huérfanas después de PILE_MAX_AGE segundos."""
	if _gm == null or _gm.game_speed <= 0.0: return
	var now: float = float(_gm.day) * 24.0 + float(_gm.hour)
	var piles = get_tree().get_nodes_in_group("resource_piles")
	var cleaned: int = 0
	for pile in piles:
		if not is_instance_valid(pile): continue
		if not pile.has_meta("spawn_game_hour"):
			pile.set_meta("spawn_game_hour", now)
			continue
		var age: float = now - float(pile.get_meta("spawn_game_hour"))
		if age > PILE_MAX_GAME_HOURS:
			var res_type: String = pile.get_meta("resource_type", "wood")
			var amount: int = pile.get_meta("resource_amount", 0)
			var left: int = _gm.add_resource(res_type, amount) if amount > 0 else 0
			if left > 0:
				pile.set_meta("resource_amount", left)
				continue
			pile.queue_free()
			cleaned += 1
	if cleaned > 0 and _gm:
		_gm.add_resource("wood", 0)  # trigger recalc

## Los desocupados se suman solos a los oficios con lugar (JobFill).
const JOBFILL_INTERVAL: float = 20.0
var _jobfill_timer: float = JOBFILL_INTERVAL

func _fill_jobs() -> void:
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if bm == null: return
	var idle := 0
	for v in villagers:
		if is_instance_valid(v) and v.is_alive and v.job == "idle" and not v.is_child() \
				and v.needs.age_category == "adult" and v.workplace_ref == null:
			idle += 1
	if idle <= JobFill.RESERVE: return
	var bs: Array = []
	var cands: Array = []
	for b in bm.placed_buildings:
		if b == null or not b.active: continue
		var mx: int = int(b.data.get("max_workers", 0))
		if mx <= 1 or b.data.get("job_type", "") == "": continue
		bs.append(b)
		cands.append({"type": b.type, "cap": bm.get_max_workers(b), "max": mx, "by_player": b.has_meta("workers_by_player")})
	for i in JobFill.plan(cands, idle):
		var b = bs[i]
		bm.set_max_workers(b, bm.get_max_workers(b) + 1, false)

func _update_lod_levels() -> void:
	"""ESC-E1: Asignar LOD en batches (round-robin) para distribuir el costo."""
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam: return
	var cam_pos: Vector3 = cam.global_position
	var total: int = villagers.size()
	if total == 0: return
	
	var batch_end: int = mini(_lod_batch_index + LOD_BATCH_SIZE, total)
	
	for i in range(_lod_batch_index, batch_end):
		var v = villagers[i]
		if not is_instance_valid(v): continue
		if not v.is_alive: continue
		var dist: float = cam_pos.distance_to(v.global_position)
		var new_lod: int
		
		if dist < _lod0_dist:
			new_lod = 0
		elif dist < _lod1_dist:
			new_lod = 1
		else:
			new_lod = 2
		
		if v._lod_level != new_lod:
			_apply_lod(v, new_lod)
	
	_lod_batch_index = batch_end if batch_end < total else 0

func _apply_lod(v: CharacterBody3D, new_lod: int) -> void:
	"""Aplicar cambios por LOD (0-2)."""
	var old_lod: int = v._lod_level
	v._lod_level = new_lod
	
	if v._nav_agent:
		# FIX LOD-NAV: Mantener NavAgent activo siempre.
		# Desactivarlo congelaba aldeanos caminando fuera del rango de cámara
		# (ej. hauling a mina lejana → LOD 2 → nav off → se quedan parados).
		v._nav_agent.set_physics_process(true)
	
	var is_hidden_state: bool = v.state in [v.State.SLEEPING, v.State.HIDING]
	
	if old_lod == 2 and new_lod <= 1:
		# Usar flag centralizado: si está elevado (torre vigía), no tocar Y
		if not v.is_elevated:
			if v._world:
				var ty: float = v._world.get_height_cached(v.global_position.x, v.global_position.z)
				if is_finite(ty):
					v.global_position.y = ty
		# Limpiar anim stale al volver de LOD 2 (donde AnimPlayer estaba inactivo)
		v.current_anim = ""
	
	if old_lod >= 1 and new_lod == 0 and v._model:
		v._model.scale = v.body_scale_vec()
		v._model.rotation.z = 0.0
		v._model.position.y = 0.0
		# Limpiar current_anim stale — evita que el bloqueo one-shot
		# congele al aldeano al volver del LOD procedural
		v.current_anim = ""

	if new_lod == 0:
		if v._model: v._model.visible = not is_hidden_state
		if v.anim_player: v.anim_player.active = not is_hidden_state
		if v.name_label: v.name_label.visible = not is_hidden_state
		v.collision_layer = 0 if is_hidden_state else 2
	elif new_lod == 1:
		if v._model: v._model.visible = not is_hidden_state
		if v.anim_player: v.anim_player.active = not is_hidden_state  # animaciones activas en LOD 1
		if v.name_label: v.name_label.visible = false
		v.collision_layer = 0
	else:
		if v._model: v._model.visible = false
		if v.anim_player: v.anim_player.active = false
		if v.name_label: v.name_label.visible = false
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

	
	elif _fps_average > FPS_RECOVER_THRESHOLD and _performance_mode:
		_performance_mode = false
		_lod0_dist = LOD0_DIST_DEFAULT
		_lod1_dist = LOD1_DIST_DEFAULT
		_update_lod_levels()
		var gm_ref = _gm
		if gm_ref:
			gm_ref.game_notification.emit( "✅ Rendimiento restaurado (FPS: %d)" % int(_fps_average), "success")
func _home_has_room(v) -> bool:
	var h = v.home_ref
	if h == null or not "occupants" in h: return false
	if h.type not in ["hut", "house", "stone_house"]: return false
	var cap: int = h.data.get("provides", {}).get("housing", 4)
	return h.occupants.size() < cap

func _on_day_changed(_day: int) -> void:
	"""Procesar envejecimiento, embarazos y nacimientos diarios."""
	var births_pending: Array = []
	# En hambruna no hay embarazos (WinterForecast.births_allowed: 3 días de comida por
	# persona). Sin esto la aldea se llenaba de bocas que tardan 14 años en trabajar.
	var _births_allowed: bool = true
	if _gm:
		_gm.recalc_resources()
		_births_allowed = WinterForecast.births_allowed(int(_gm.resources.get("food", 0)), villagers.size())
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		
		var death_cause: String = v.needs.age_one_day()
		if v.needs.age < Villager3D.ADULT_AGE + 0.1:
			v.apply_body_scale()   # los chicos crecen día a día
		if death_cause != "" and not v.needs.is_alive:
			if _gm:
				_gm.game_notification.emit(
					"💀 %s falleció por %s" % [v.villager_name, death_cause], "danger")
			continue
		
		if v.needs.gave_birth:
			v.needs.gave_birth = false
			births_pending.append(v)
		
		# Sin lugar en su casa no hay embarazo: los bebés nacían sin techo (las llegadas
		# ya exigían dos lugares libres; los nacimientos no miraban nada).
		# Hace falta pareja (Bonds): antes cualquier mujer, sola, quedaba embarazada.
		if v.gender == "female" and not v.needs.is_pregnant and _home_has_room(v) and _births_allowed and Bonds.has_partner(v):
			if v.needs.try_pregnancy():
				if _gm:
					_gm.game_notification.emit(
						"🤰 %s está embarazada" % v.villager_name, "info")
	
	for mother in births_pending:
		if not is_instance_valid(mother) or not mother.is_alive: continue
		var baby_pos: Vector3 = mother.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		if _world:
			baby_pos.y = _world.get_height(baby_pos.x, baby_pos.z)
		var baby = spawn_villager(baby_pos)
		if baby:
			baby.needs.age = 0.5
			baby.apply_body_scale()
			baby.mother_name = mother.villager_name
			var father := Bonds.partner_of(mother.villager_name)
			Chronicle.write("nacimiento", "Nació %s, %s de %s%s." % [baby.villager_name,
				"hija" if baby.gender == "female" else "hijo", mother.villager_name, (" y " + father) if father != "" else ""],
				[baby.villager_name, mother.villager_name] + ([father] if father != "" else []))
			baby.home_pos = mother.home_pos
			if mother.home_ref != null and "occupants" in mother.home_ref:
				# Solo agregar a occupants si es vivienda
				if mother.home_ref.type in ["hut", "house", "stone_house"]:
					var capacity: int = mother.home_ref.data.get("provides", {}).get("housing", 4)
					if mother.home_ref.occupants.size() < capacity:
						baby.home_ref = mother.home_ref
						mother.home_ref.occupants.append(baby)
					else:
						baby.home_ref = null
				else:
					baby.home_ref = null
	_rehouse_villagers()

func _on_construction_completed(_site) -> void:
	"""Cuando se completa una casa, mudar aldeanos sin hogar inmediatamente."""
	_rehouse_villagers()

func _rehouse_villagers() -> void:
	"""Muda a los aldeanos de hogares llenos o del campamento a casas vacías."""
	var bm = _bm
	if not bm: return
	
	# ── LIMPIEZA: limpiar occupants de edificios NO de vivienda ──
	for b in bm.placed_buildings:
		if b.type not in ["camp", "hut", "house", "stone_house"] and not b.occupants.is_empty():
			if OS.is_debug_build():
				var occ_names: Array = []
				for o in b.occupants:
					occ_names.append(o.villager_name if is_instance_valid(o) else "<inválido>")
				print("[🔧 Rehouse] ⚠️ Limpiando %d occupants de %s (no es vivienda): %s" % [
					b.occupants.size(), b.data.get("name", b.type), str(occ_names)])
			# Resetear home_ref de los villagers que apuntaban aquí
			for occ in b.occupants:
				if is_instance_valid(occ) and occ.home_ref == b:
					occ.home_ref = null
					occ.home_pos = _camp_pos
			b.occupants.clear()
	
	var available_houses: Array = []
	for b in bm.placed_buildings:
		if b.type in ["hut", "house", "stone_house"] and b.active:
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
		
		if current_home == null:
			move_reason = "no tenía hogar"
		elif current_home is BuildingInstance:
			var max_c: int = current_home.housing_total
			if max_c <= 0:
				max_c = current_home.data.get("provides", {}).get("housing", 4)
			if current_home.occupants.size() > max_c:
				move_reason = "su casa estaba saturada"
				
		if move_reason != "":
			var target = available_houses[0]
			var house = target["building"]
			
			if current_home != null and current_home is BuildingInstance:
				if v in current_home.occupants:
					current_home.occupants.erase(v)
			
			v.home_pos = house.position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			if _world: v.home_pos.y = _world.get_height(v.home_pos.x, v.home_pos.z)
			v.home_ref = house
			house.occupants.append(v)
			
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
		
		for attempt in range(10):
			safe_offset = Vector3(
				randf_range(-6, 6), 0, randf_range(-6, 6)
			)
			spawn_pos = _camp_pos + safe_offset
			if _world:
				if _world.has_method("is_water_at") and _world.is_water_at(spawn_pos.x, spawn_pos.z):
					continue
					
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
		
		if v:
			v.home_pos = _camp_pos
	


func spawn_villager(pos: Vector3) -> CharacterBody3D:
	"""Crear un nuevo aldeano en la posición dada."""
	var villager := CharacterBody3D.new()
	villager.set_script(_villager_script)
	var g: String = "female" if randf() < 0.5 else "male"
	villager.set_meta("gender_preset", g)
	villager.villager_name = _get_unique_name(g)
	villager.connect("before_death", _on_villager_before_death)
	
	villager._camp_pos = _camp_pos
	villager._world = _world
	villager.home_pos = _camp_pos
	
	add_child(villager)
	villager.global_position = pos
	villagers.append(villager)
	
	
	population_changed.emit(villagers.size())
	_sync_population()
	
	return villager

func _get_unique_name(gender: String = "") -> String:
	"""Obtener un nombre no repetido, con sufijo numérico si se agotan."""
	var pool: Array[String] = NAMES_FEMALE if gender == "female" else (NAMES_MALE if gender == "male" else NAMES)
	var available: Array[String] = []
	for n in pool:
		if n not in _used_names:
			available.append(n)
	
	var vname: String = ""
	if available.is_empty():
		var suffix_num: int = int(float(_used_names.size()) / float(pool.size())) + 1
		var suffixes: Array[String] = ["II", "III", "IV", "V", "VI", "VII", "VIII"]
		var suffix: String = suffixes[mini(suffix_num - 1, suffixes.size() - 1)]
		var base_name: String = pool[randi() % pool.size()]
		vname = "%s %s" % [base_name, suffix]
	else:
		vname = available[randi() % available.size()]
	
	_used_names.append(vname)
	return vname

func _on_villager_before_death(v: CharacterBody3D) -> void:
	"""Limpieza segura de memoria antes de morir y ser borrado de la escena."""
	if not is_instance_valid(v): return
	# Duelo, funeral y Crónica: antes de sacarlo de la lista, mientras se sabe con quién vivía.
	if Mourning.current and v in villagers:
		Mourning.current.on_death(v, v.needs.cause_of_death if v.needs else "")
	if v in villagers:
		villagers.erase(v)
		population_changed.emit(villagers.size())
		_sync_population()
		
	var cause: String = v.needs.cause_of_death if v.needs else "desconocida"
	villager_died.emit(v.villager_name, cause)
		
	if v.is_inside_tree():
		var tween := v.create_tween()
		tween.tween_interval(2.5)
		tween.tween_callback(v.queue_free)
	else:
		v.queue_free()

func _process_contagion() -> void:
	var frame: int = Engine.get_frames_drawn()
	var tracker = get_node_or_null("/root/EntityTracker")
	if not tracker: return
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if not v.needs.is_sick or not v.needs.is_contagious: continue
		
		# _process_contagion corre cada 60 cuadros: cada enfermo intenta contagiar
		# una vez cada 5 llamadas (~5 s), repartidos por id para no hacerlo todos juntos.
		var my_offset: int = v.get_instance_id() % 5
		if ((frame / 60) % 5) == my_offset:
			# El enfermo contagia a los sanos cercanos (el C++ recorre los vecinos).
			v.needs.try_contagion(v.global_position, tracker)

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
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	if _world and _camp_pos == Vector3.ZERO:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
	
	for v in villagers:
		if is_instance_valid(v):
			v.queue_free()
	villagers.clear()
	_used_names.clear()
	
	await get_tree().process_frame
	
	if not _bm: _bm = get_node_or_null("/root/Main/BuildingManager")
	var bm = _bm
	var camp_building = null
	if bm:
		var camps: Array = bm.get_buildings_of_type("camp") if bm.has_method("get_buildings_of_type") else []
		for b in camps:
			if b.active:
				camp_building = b
				break
		if (camp_building == null):
			for b in bm.placed_buildings:
				if b.type == "camp" and b.active:
					camp_building = b
					break
	
	for vdata in data:
		var pos_d: Dictionary = vdata.get("position", {})
		var pos: Vector3 = Vector3(pos_d.get("x", _camp_pos.x), pos_d.get("y", 0), pos_d.get("z", _camp_pos.z))
		
		var villager := CharacterBody3D.new()
		villager.set_script(_villager_script)
		villager.villager_name = vdata.get("name", _get_unique_name())
		villager.connect("before_death", _on_villager_before_death)
		
		villager._camp_pos = _camp_pos
		villager._world = _world
		villager.home_pos = _camp_pos
		
		add_child(villager)
		villager.global_position = pos
		villagers.append(villager)
		
		_used_names.append(villager.villager_name)
		
		if villager.has_method("deserialize"):
			villager.deserialize(vdata)
		
		if villager.home_ref == null:
			villager.home_pos = _camp_pos
	
	if _gm:
		var housing_cap: int = bm.get_housing_cap() if bm else 10
		_gm.update_population(villagers.size(), housing_cap)
