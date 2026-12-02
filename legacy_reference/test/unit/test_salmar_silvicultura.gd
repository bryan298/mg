extends GutTest
## Silvicultura (ForestrySystem.pick): qué claros se replantan.

func _spots() -> Array:
	return [
		{"idx": 1, "seed": "pine_seed", "dist": 20.0},
		{"idx": 2, "seed": "oak_seed", "dist": 5.0},
		{"idx": 3, "seed": "pine_seed", "dist": 8.0},
		{"idx": 4, "seed": "birch_seed", "dist": 3.0},
	]

func test_los_mas_cercanos_primero_y_solo_con_semilla_de_esa_especie() -> void:
	var seeds := {"pine_seed": 5, "oak_seed": 1}
	var got := ForestrySystem.pick(_spots(), seeds, 3)
	var ids: Array = got.map(func(s): return s.idx)
	assert_eq(ids, [2, 3, 1], "el abedul no: no hay semilla de abedul")
	assert_eq(seeds.oak_seed, 0, "las semillas se descuentan")

func test_el_cupo_de_la_leñeria() -> void:
	var got := ForestrySystem.pick(_spots(), {"pine_seed": 9, "oak_seed": 9, "birch_seed": 9}, 2)
	assert_eq(got.size(), 2)

func test_sin_semillas_no_planta() -> void:
	assert_true(ForestrySystem.pick(_spots(), {}, 4).is_empty())
