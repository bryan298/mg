extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_deer_data.gd — Tests de datos del ciervo
## ═══════════════════════════════════════════════════════════


func test_deer_script_exists() -> void:
	var script = load("res://scripts/entities/wildlife/Deer3D.gd")
	assert_not_null(script, "Deer3D.gd debe existir")


func test_deer_manager_script_exists() -> void:
	var script = load("res://scripts/entities/wildlife/DeerManager3D.gd")
	assert_not_null(script, "DeerManager3D.gd debe existir")


func test_wolf_manager_script_exists() -> void:
	var script = load("res://scripts/enemies/WolfManager3D.gd")
	assert_not_null(script, "WolfManager3D.gd debe existir")


func test_bandit_script_exists() -> void:
	var script = load("res://scripts/enemies/Bandit3D.gd")
	assert_not_null(script, "Bandit3D.gd debe existir")


func test_bandit_manager_script_exists() -> void:
	var script = load("res://scripts/enemies/BanditManager3D.gd")
	assert_not_null(script, "BanditManager3D.gd debe existir")


func test_threat_manager_script_exists() -> void:
	var script = load("res://scripts/combat/ThreatManager.gd")
	assert_not_null(script, "ThreatManager.gd debe existir")
