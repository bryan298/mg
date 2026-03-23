class_name IslandGenerator
extends RefCounted

var islands: Array[Dictionary] = []

func generate(seed_val: int, count: int = 3) -> void:
	islands.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	
	islands.append({
		"id": 0,
		"center": Vector2(0.5, 0.7),
		"radius": 0.35,
		"type": "player"
	})
	
	var attempts := 0
	while islands.size() < count and attempts < 100:
		attempts += 1
		var cx: float = rng.randf_range(0.2, 0.8)
		var cz: float = rng.randf_range(0.15, 0.45)
		var pos := Vector2(cx, cz)
		
		var too_close := false
		for island in islands:
			if island.center.distance_to(pos) < 0.35:
				too_close = true
				break
				
		if not too_close:
			islands.append({
				"id": islands.size(),
				"center": pos,
				"radius": rng.randf_range(0.25, 0.35),
				"type": "ai"
			})

func get_island_mask(nx: float, nz: float, coast_noise_a: float, coast_noise_b: float) -> float:
	var max_mask: float = 0.0
	for island in islands:
		var cx: float = nx - island.center.x
		var cz: float = nz - island.center.y
		
		var dist := sqrt(cx * cx * 1.3 + cz * cz * 0.9) * 2.0
		var island_radius: float = (island.radius * 2.0) + coast_noise_a + coast_noise_b
		
		var mask := clampf((island_radius - dist) / 0.28, 0.0, 1.0)
		mask = mask * mask * (3.0 - 2.0 * mask)
		max_mask = maxf(max_mask, mask)
		
	return max_mask

func get_nearest_island_center_dist(nx: float, nz: float) -> float:
	var min_dist := 999.0
	for island in islands:
		var d := Vector2(nx, nz).distance_to(island.center)
		min_dist = minf(min_dist, d)
	return min_dist * 2.0
