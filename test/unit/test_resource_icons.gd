extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_resource_icons.gd — Tests de iconos de recursos
##  Verifica que todos los iconos existen y las tablas están
##  sincronizadas para evitar regresiones visuales.
## ═══════════════════════════════════════════════════════════


# ═══ ICON FILES EXIST ═══

func test_all_icon_files_exist() -> void:
	for res_key in HUDPanelHelper.RESOURCE_ICON_FILES:
		var file_name: String = HUDPanelHelper.RESOURCE_ICON_FILES[res_key]
		var path: String = HUDPanelHelper.ICON_DIR + file_name
		assert_true(ResourceLoader.exists(path),
			"Icono para '%s' no encontrado en: %s" % [res_key, path])


func test_icon_dir_constant() -> void:
	assert_eq(HUDPanelHelper.ICON_DIR, "res://assets/ui/icons/resources/",
		"ICON_DIR debe apuntar a assets/ui/icons/resources/")


# ═══ MATERIAL ICONS ═══

func test_wood_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_wood_resource.png"),
		"Icono de madera debe existir")

func test_stone_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_stone_resource.png"),
		"Icono de piedra debe existir")

func test_charcoal_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_charcoal_resource.png"),
		"Icono de carbón debe existir")

func test_planks_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_planks_resource.png"),
		"Icono de tablas debe existir")

func test_iron_ore_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_iron_ore_resource.png"),
		"Icono de mineral de hierro debe existir")

func test_iron_ingot_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_iron_ingot_resource.png"),
		"Icono de lingote de hierro debe existir")

func test_water_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_water_resource.png"),
		"Icono de agua debe existir")


# ═══ FOOD ICONS ═══

func test_berries_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_berries_resource.png"),
		"Icono de bayas debe existir")

func test_apple_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_apple_resource.png"),
		"Icono de manzana debe existir")

func test_raw_meat_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_raw_meat_resource.png"),
		"Icono de carne cruda debe existir")

func test_cooked_meat_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_cooked_meat_resource.png"),
		"Icono de carne cocida debe existir")

func test_bread_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_bread_resource.png"),
		"Icono de pan debe existir")

func test_vegetable_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_vegetable_resource.png"),
		"Icono de verduras debe existir")

func test_fish_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_fish_resource.png"),
		"Icono de pescado debe existir")

func test_smoked_meat_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_smoked_meat_resource.png"),
		"Icono de carne ahumada debe existir")

func test_stew_icon_exists() -> void:
	assert_true(ResourceLoader.exists(HUDPanelHelper.ICON_DIR + "icon_stew_resource.png"),
		"Icono de estofado debe existir")


# ═══ DICTIONARY CONSISTENCY ═══

func test_all_icon_files_have_name() -> void:
	for res_key in HUDPanelHelper.RESOURCE_ICON_FILES:
		assert_has(HUDPanelHelper.RESOURCE_NAMES, res_key,
			"'%s' tiene icono pero no tiene nombre en RESOURCE_NAMES" % res_key)


func test_all_icon_files_have_emoji_fallback() -> void:
	for res_key in HUDPanelHelper.RESOURCE_ICON_FILES:
		assert_has(HUDPanelHelper.RESOURCE_EMOJI, res_key,
			"'%s' tiene icono pero no tiene emoji fallback" % res_key)


func test_all_names_have_icon_file() -> void:
	for res_key in HUDPanelHelper.RESOURCE_NAMES:
		assert_has(HUDPanelHelper.RESOURCE_ICON_FILES, res_key,
			"'%s' tiene nombre pero no tiene icono en RESOURCE_ICON_FILES" % res_key)


func test_resource_names_not_empty() -> void:
	for res_key in HUDPanelHelper.RESOURCE_NAMES:
		var res_name: String = HUDPanelHelper.RESOURCE_NAMES[res_key]
		assert_gt(res_name.length(), 0,
			"Nombre de '%s' no debe estar vacío" % res_key)


func test_resource_emoji_not_empty() -> void:
	for res_key in HUDPanelHelper.RESOURCE_EMOJI:
		var emoji: String = HUDPanelHelper.RESOURCE_EMOJI[res_key]
		assert_gt(emoji.length(), 0,
			"Emoji de '%s' no debe estar vacío" % res_key)


# ═══ ICON LOADING (via _get_icon cache) ═══

func test_get_icon_returns_texture_for_wood() -> void:
	var tex: Texture2D = HUDPanelHelper._get_icon("wood")
	assert_not_null(tex, "_get_icon('wood') debe retornar una textura válida")


func test_get_icon_returns_texture_for_stone() -> void:
	var tex: Texture2D = HUDPanelHelper._get_icon("stone")
	assert_not_null(tex, "_get_icon('stone') debe retornar una textura válida")


func test_get_icon_returns_null_for_unknown() -> void:
	var tex: Texture2D = HUDPanelHelper._get_icon("recurso_inventado")
	assert_null(tex, "_get_icon con clave inválida debe retornar null")


func test_get_icon_all_resources_loadable() -> void:
	for res_key in HUDPanelHelper.RESOURCE_ICON_FILES:
		var tex: Texture2D = HUDPanelHelper._get_icon(res_key)
		assert_not_null(tex,
			"_get_icon('%s') debe retornar textura válida" % res_key)


# ═══ STOREHOUSE/GRANARY RESOURCE COVERAGE ═══

func test_storehouse_resources_have_icons() -> void:
	var storage: Dictionary = BuildingData3D.CATALOG["storehouse"].get("storage", {})
	for res_key in storage:
		if res_key == "food": continue  # food es categoría, no recurso
		assert_has(HUDPanelHelper.RESOURCE_ICON_FILES, res_key,
			"Recurso '%s' del almacén debe tener icono" % res_key)


func test_granary_food_types_have_icons() -> void:
	for ft in ResourceManager.FOOD_TYPES:
		assert_has(HUDPanelHelper.RESOURCE_ICON_FILES, ft,
			"Tipo de comida '%s' del granero debe tener icono" % ft)


func test_camp_resources_have_icons() -> void:
	var storage: Dictionary = BuildingData3D.CATALOG["camp"].get("storage", {})
	for res_key in storage:
		if res_key == "food": continue
		assert_has(HUDPanelHelper.RESOURCE_ICON_FILES, res_key,
			"Recurso '%s' del camp debe tener icono" % res_key)


# ═══ EXPECTED RESOURCE COUNT ═══

func test_minimum_icon_count() -> void:
	assert_gte(HUDPanelHelper.RESOURCE_ICON_FILES.size(), 16,
		"Deben haber al menos 16 iconos de recursos definidos")


func test_minimum_name_count() -> void:
	assert_gte(HUDPanelHelper.RESOURCE_NAMES.size(), 16,
		"Deben haber al menos 16 nombres de recursos definidos")
