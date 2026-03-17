extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_save_manager.gd — Tests del sistema de guardado
##  Serialización de pilas, versiones, migración, slots
## ═══════════════════════════════════════════════════════════

var _sm: Node


func before_each() -> void:
	var SMScript = load("res://scripts/autoload/SaveManager.gd")
	_sm = autofree(Node.new())
	_sm.set_script(SMScript)
	add_child(_sm)
	await wait_physics_frames(1)


# ═══ CONSTANTS ═══

func test_save_version_is_2() -> void:
	assert_eq(_sm.SAVE_VERSION, 2, "Save version actual debe ser 2")


func test_compatible_versions() -> void:
	assert_has(_sm.COMPATIBLE_VERSIONS, 1, "v1 debe ser compatible")
	assert_has(_sm.COMPATIBLE_VERSIONS, 2, "v2 debe ser compatible")


func test_autosave_interval() -> void:
	assert_eq(_sm.AUTOSAVE_INTERVAL, 600.0, "Autosave cada 10 minutos")


func test_autosave_slot_is_0() -> void:
	assert_eq(_sm.AUTOSAVE_SLOT, 0, "Autosave usa slot 0")


func test_save_dir() -> void:
	assert_eq(_sm.SAVE_DIR, "user://saves/", "Directorio de saves")


# ═══ SAVE FILE PATHS ═══

func test_slot_path_format() -> void:
	var path: String = _sm.SAVE_DIR + "slot_%d.json" % 3
	assert_eq(path, "user://saves/slot_3.json")


# ═══ MIGRATION ═══

func test_migrate_v1_adds_water() -> void:
	var data: Dictionary = {
		"save_version": 1,
		"game_manager": {
			"resources": {"wood": 50, "stone": 30, "gold": 0, "food": 10, "berries": 0},
		}
	}
	_sm._migrate_save_data(data, 1)
	var resources: Dictionary = data["game_manager"]["resources"]
	assert_has(resources, "water", "Migración v1→v2 debe agregar water")
	assert_eq(resources["water"], 0, "Water debe iniciar en 0")
	assert_eq(data["save_version"], 2, "Versión debe actualizarse a 2")


func test_migrate_v1_does_not_overwrite_existing_water() -> void:
	var data: Dictionary = {
		"save_version": 1,
		"game_manager": {
			"resources": {"wood": 50, "water": 25},  # Ya tiene water
		}
	}
	_sm._migrate_save_data(data, 1)
	assert_eq(data["game_manager"]["resources"]["water"], 25,
		"No debe sobreescribir water existente")


# ═══ RESOURCE PILE SERIALIZATION ═══

func test_serialize_resource_piles_format() -> void:
	# Crear una pila mock en el tree
	var pile := Node3D.new()
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", "wood")
	pile.set_meta("resource_amount", 5)
	pile.set_meta("pile_icon", "🪵")
	pile.position = Vector3(10, 0, 20)
	add_child_autofree(pile)

	var serialized: Array = _sm._serialize_resource_piles()
	assert_eq(serialized.size(), 1, "Debe serializar 1 pila")
	assert_eq(serialized[0]["type"], "wood")
	assert_eq(serialized[0]["amount"], 5)
	assert_eq(serialized[0]["icon"], "🪵")
	assert_eq(serialized[0]["position"]["x"], 10.0)
	assert_eq(serialized[0]["position"]["z"], 20.0)


func test_serialize_skips_empty_piles() -> void:
	var pile := Node3D.new()
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", "stone")
	pile.set_meta("resource_amount", 0)  # Vacía
	add_child_autofree(pile)

	var serialized: Array = _sm._serialize_resource_piles()
	assert_eq(serialized.size(), 0, "No debe serializar pilas vacías")


func test_serialize_multiple_piles() -> void:
	for i in range(3):
		var pile := Node3D.new()
		pile.add_to_group("resource_piles")
		pile.set_meta("resource_type", "wood")
		pile.set_meta("resource_amount", i + 1)
		pile.set_meta("pile_icon", "🪵")
		pile.position = Vector3(i * 5, 0, 0)
		add_child_autofree(pile)

	var serialized: Array = _sm._serialize_resource_piles()
	assert_eq(serialized.size(), 3, "Debe serializar 3 pilas")


# ═══ QUEUE LOAD ═══

func test_queue_load_sets_pending() -> void:
	_sm.queue_load_after_scene(3)
	assert_eq(_sm._pending_load_slot, 3)
	assert_almost_eq(_sm._pending_load_timer, _sm.PENDING_LOAD_DELAY, 0.1)


# ═══ GET SAVE SEED ═══

func test_get_save_seed_nonexistent_returns_zero() -> void:
	var seed_val: int = _sm.get_save_seed(99)
	assert_eq(seed_val, 0, "Slot inexistente debe retornar seed 0")


func test_get_save_center_nonexistent_returns_zero() -> void:
	var center: Vector3 = _sm.get_save_center(99)
	assert_eq(center, Vector3.ZERO, "Slot inexistente debe retornar Vector3.ZERO")
