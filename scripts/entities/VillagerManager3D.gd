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


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame  # Esperar a que todo se inicialice
	
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_camp_pos = _world.get_center()
		_camp_pos.y = _world.get_height(_camp_pos.x, _camp_pos.z)
		_spawn_initial_villagers()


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
	if _cleanup_timer > 0.0: return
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
