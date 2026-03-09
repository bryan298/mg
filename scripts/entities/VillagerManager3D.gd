extends Node
## ═══════════════════════════════════════════════════════════
##  VillagerManager3D.gd — Spawn y gestión de aldeanos
##  Adaptado del proyecto 2D
## ═══════════════════════════════════════════════════════════

signal population_changed(count: int)
signal villager_died(villager_name: String, cause: String)

const INITIAL_VILLAGERS: int = 5
const NAMES: Array[String] = [
	"Aldric", "Brunhild", "Conrad", "Dagmar", "Erika",
	"Falk", "Greta", "Hans", "Ingrid", "Klaus",
	"Liesel", "Moritz", "Nora", "Otto", "Petra",
	"Rupert", "Sigrid", "Wilhelm", "Helga", "Fritz",
	"Ansel", "Bertha", "Dieter", "Elke", "Gerhard",
	"Heinrich", "Frieda", "Ludwig", "Mathilde", "Werner"
]

var villagers: Array[CharacterBody3D] = []
var resources: Dictionary = { "wood": 0, "stone": 0, "berries": 0 }

var _world: Node3D = null
var _camp_pos: Vector3 = Vector3.ZERO
var _used_names: Array[String] = []
var _villager_script: Script = preload("res://scripts/entities/Villager3D.gd")


var _contagion_timer: float = 0.0

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame  # Esperar a que todo se inicialice
	
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	# Conectar al ciclo de días para envejecimiento y embarazos
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.connect("day_changed", _on_day_changed)
	
	if _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
		_spawn_initial_villagers()


func _on_day_changed(_day: int) -> void:
	"""Procesar envejecimiento, embarazos y nacimientos diarios."""
	var gm = get_node_or_null("/root/GameManager3D")
	var births_pending: Array = []
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		
		# Envejecer un día
		var death_cause: String = v.needs.age_one_day()
		if death_cause != "" and not v.needs.is_alive:
			if gm:
				gm.emit_signal("notification",
					"💀 %s falleció por %s" % [v.villager_name, death_cause], "danger")
			continue
		
		# Verificar nacimientos
		if v.needs.gave_birth:
			v.needs.gave_birth = false
			births_pending.append(v)
		
		# Intentar embarazo (solo mujeres adultas)
		if v.gender == "female" and not v.needs.is_pregnant:
			if v.needs.try_pregnancy():
				if gm:
					gm.emit_signal("notification",
						"🤰 %s está embarazada" % v.villager_name, "info")
	
	# Procesar nacimientos
	for mother in births_pending:
		if not is_instance_valid(mother) or not mother.is_alive: continue
		var baby_pos: Vector3 = mother.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		if _world:
			baby_pos.y = _world.get_height(baby_pos.x, baby_pos.z)
		var baby = spawn_villager(baby_pos)
		if baby:
			baby.needs.age = 0.5  # Recién nacido
			baby.home_pos = mother.home_pos
			baby.home_ref = mother.home_ref
			if not mother.home_ref.is_empty() and mother.home_ref.has("occupants"):
				mother.home_ref["occupants"].append(baby)
	# Reubicar aldeanos a mejores casas si hay espacio
	_rehouse_villagers(gm)


func _rehouse_villagers(gm: Node) -> void:
	"""Muda a los aldeanos de hogares llenos o del campamento a casas vacías."""
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if not bm: return
	
	# Obtener lista de casas disponibles (excluyendo camp si es posible)
	var available_houses: Array = []
	for b in bm.placed_buildings:
		if b.get("type", "") == "house" and b.get("active", false):
			var max_cap: int = b.get("data", {}).get("provides", {}).get("housing", 4)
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
			var max_c: int = current_home["data"].get("provides", {}).get("housing", 4)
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
				
			if gm:
				gm.emit_signal("notification", "🏘️ %s se mudó a una nueva casa (%s)" % [v.villager_name, move_reason], "info")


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
		var offset := Vector3(
			randf_range(-4, 4), 0, randf_range(-4, 4)
		)
		var spawn_pos := _camp_pos + offset
		if _world:
			spawn_pos.y = _world.get_height(spawn_pos.x, spawn_pos.z)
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
	
	add_child(villager)
	villager.global_position = pos  # Después de add_child
	villagers.append(villager)
	
	print("[Aldeanos] 🧑 Nació: %s" % villager.villager_name)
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

var _cleanup_timer: float = 0.0

func _process(delta: float) -> void:
	# Limpieza throttled — cada 1 segundo, no cada frame
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = 1.0
		
		var alive: Array[CharacterBody3D] = []
		for v in villagers:
			if is_instance_valid(v) and v.is_alive:
				alive.append(v)
			elif is_instance_valid(v) and not v.is_alive:
				var cause: String = v.needs.cause_of_death if v.needs else "desconocida"
				villager_died.emit(v.villager_name, cause)
				var gm = get_node_or_null("/root/GameManager3D")
				if gm:
					gm.register_death(v.villager_name)
					gm.emit_signal("notification",
						"💀 %s murió de %s" % [v.villager_name, cause], "danger")
				v.queue_free()
		
		if alive.size() != villagers.size():
			villagers = alive
			population_changed.emit(villagers.size())
	
	# Contagio de enfermedades — cada 5 segundos
	_contagion_timer -= delta
	if _contagion_timer <= 0.0:
		_contagion_timer = 5.0
		_process_contagion()


func _process_contagion() -> void:
	"""Propagar enfermedades entre aldeanos cercanos."""
	var tracker = get_node_or_null("/root/EntityTracker")
	if not tracker: return
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if not v.needs.is_sick or not v.needs.is_contagious: continue
		
		# Buscar aldeanos cercanos al enfermo (radio 5u)
		var nearby: Array = tracker.get_nearby(v.global_position, 5.0, "villagers")
		for other in nearby:
			if other == v: continue
			if not is_instance_valid(other) or not other.is_alive: continue
			if other.needs.is_sick: continue  # Ya enfermo
			other.needs.try_contagion()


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
