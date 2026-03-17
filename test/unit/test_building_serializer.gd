extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_building_serializer.gd — Tests de serialización de edificios
##  BuildingSerializer: plot_data Vector3 ↔ Dict conversion
## ═══════════════════════════════════════════════════════════


# ═══ PLOT DATA SERIALIZATION ═══

func test_serialize_plot_data_corners() -> void:
	var pd: Dictionary = {
		"corners": [Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(10, 0, 10), Vector3(0, 0, 10)],
		"size": 10
	}
	var serialized: Dictionary = BuildingSerializer._serialize_plot_data(pd)
	assert_eq(serialized["corners"].size(), 4, "Debe serializar 4 esquinas")
	assert_eq(serialized["corners"][0]["x"], 0.0)
	assert_eq(serialized["corners"][1]["x"], 10.0)
	assert_eq(serialized["size"], 10, "Campos simples se copian")


func test_serialize_plot_data_house_pos() -> void:
	var pd: Dictionary = {
		"house_pos": Vector3(5, 0, 5),
	}
	var serialized: Dictionary = BuildingSerializer._serialize_plot_data(pd)
	assert_eq(serialized["house_pos"]["x"], 5.0)
	assert_eq(serialized["house_pos"]["z"], 5.0)


func test_serialize_plot_data_front_dir() -> void:
	var pd: Dictionary = {
		"front_dir": Vector3(0, 0, 1),
	}
	var serialized: Dictionary = BuildingSerializer._serialize_plot_data(pd)
	assert_eq(serialized["front_dir"]["z"], 1.0)


func test_deserialize_plot_data_corners() -> void:
	var sd: Dictionary = {
		"corners": [
			{"x": 0, "y": 0, "z": 0},
			{"x": 10, "y": 0, "z": 0},
		],
		"size": 10,
	}
	var pd: Dictionary = BuildingSerializer._deserialize_plot_data(sd)
	assert_eq(pd["corners"].size(), 2)
	assert_true(pd["corners"][0] is Vector3, "Corners deben ser Vector3")
	assert_eq(pd["corners"][1], Vector3(10, 0, 0))
	assert_eq(pd["size"], 10)


func test_deserialize_plot_data_house_pos() -> void:
	var sd: Dictionary = {
		"house_pos": {"x": 5, "y": 1, "z": 5},
	}
	var pd: Dictionary = BuildingSerializer._deserialize_plot_data(sd)
	assert_true(pd["house_pos"] is Vector3)
	assert_eq(pd["house_pos"], Vector3(5, 1, 5))


func test_serialize_deserialize_roundtrip() -> void:
	var original: Dictionary = {
		"corners": [Vector3(0,0,0), Vector3(5,0,0), Vector3(5,0,5), Vector3(0,0,5)],
		"house_pos": Vector3(2.5, 0, 2.5),
		"front_dir": Vector3(0, 0, -1),
		"house_type": "stone_house",
		"fence_style": "wood",
	}
	var serialized: Dictionary = BuildingSerializer._serialize_plot_data(original)
	var restored: Dictionary = BuildingSerializer._deserialize_plot_data(serialized)

	assert_eq(restored["corners"].size(), 4)
	assert_eq(restored["house_pos"], Vector3(2.5, 0, 2.5))
	assert_eq(restored["front_dir"], Vector3(0, 0, -1))
	assert_eq(restored["house_type"], "stone_house")
	assert_eq(restored["fence_style"], "wood")


func test_empty_plot_data() -> void:
	var result: Dictionary = BuildingSerializer._serialize_plot_data({})
	assert_eq(result.size(), 0)
	var restored: Dictionary = BuildingSerializer._deserialize_plot_data({})
	assert_eq(restored.size(), 0)
