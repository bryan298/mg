extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_iron_ore.gd — Tests del hierro crudo como recurso
## ═══════════════════════════════════════════════════════════


# ═══ STOREHOUSE ═══

func test_storehouse_stores_iron_ore() -> void:
	var data: Dictionary = BuildingData3D.get_building("storehouse")
	assert_has(data["storage"], "iron_ore")
	assert_eq(data["storage"]["iron_ore"], 300)


func test_storehouse_accepts_iron_ore() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.active = true
	b.data = BuildingData3D.CATALOG["storehouse"]
	b.stored = {}
	assert_true(rm._building_accepts(b, "iron_ore"),
		"Almacén debe aceptar hierro crudo")


func test_camp_does_not_accept_iron_ore() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "camp"
	b.active = true
	b.data = BuildingData3D.CATALOG["camp"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "iron_ore"),
		"Camp NO debe aceptar hierro crudo")


func test_granary_does_not_accept_iron_ore() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "granary"
	b.active = true
	b.data = BuildingData3D.CATALOG["granary"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "iron_ore"))


# ═══ MINER HUT ═══

func test_miner_hut_stores_iron_ore() -> void:
	var data: Dictionary = BuildingData3D.get_building("miner_hut")
	assert_has(data["storage"], "iron_ore")
	assert_eq(data["storage"]["iron_ore"], 15)


func test_miner_hut_still_stores_stone() -> void:
	var data: Dictionary = BuildingData3D.get_building("miner_hut")
	assert_has(data["storage"], "stone")
	assert_eq(data["storage"]["stone"], 30)


# ═══ ROCK MANAGER MINERAL TYPES ═══

func test_iron_mineral_type_exists() -> void:
	# Verificar que RockManager tiene tipo IRON definido
	var script = load("res://scripts/world/resources/RockManager.gd")
	assert_not_null(script)
	assert_eq(script.MineralType.IRON, 1)


func test_iron_deposits_have_capacity() -> void:
	var script = load("res://scripts/world/resources/RockManager.gd")
	var cap: Dictionary = script.DEPOSIT_CAPACITY[script.MineralType.IRON]
	assert_gt(cap["min"], 0)
	assert_gt(cap["max"], cap["min"])


func test_iron_mine_yield_defined() -> void:
	var script = load("res://scripts/world/resources/RockManager.gd")
	var yield_val: int = script.MINE_YIELD[script.MineralType.IRON]
	assert_eq(yield_val, 2, "Hierro: 2 por ciclo de minería")
