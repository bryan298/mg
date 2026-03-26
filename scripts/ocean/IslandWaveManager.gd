class_name IslandWaveManager
extends RefCounted

## ═══════════════════════════════════════════════════════════════════
##  IslandWaveManager — Realistic wave instance system
##
##  Manages 100-150 individual wave instances per island.
##  Each wave spawns at a distance, travels toward shore, optionally
##  breaks (only if large enough), and dies.
##
##  Wave physics based on real oceanography:
##   - Shoaling: waves grow taller in shallow water
##   - Breaking: only when height > 0.8 × depth
##   - Wave sets: groups of 3-7 waves with similar angles
##   - Size distribution: 70% small, 20% medium, 10% large
## ═══════════════════════════════════════════════════════════════════

# ── Configuration ─────────────────────────────────────────────────
var target_wave_count: int = 120
var spawn_radius_min: float = 35.0
var spawn_radius_max: float = 55.0
var breaking_ratio: float = 0.78     # H > ratio × depth → break

# ── Island data (set by OceanManager) ────────────────────────────
var island_centers: Array[Vector2] = []  # world coords
var grid_size: float = 1000.0
var sea_level: float = 0.0

# ── Wave field texture ────────────────────────────────────────────
const FIELD_RES: int = 256
var field_image: Image = null
var field_texture: ImageTexture = null
var _update_counter: int = 0
const UPDATE_INTERVAL: int = 3  # update every 3 physics frames

# ── Active waves ──────────────────────────────────────────────────
var _waves: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0

# Wave set tracking
var _set_cooldown: float = 0.0
var _current_set_angle: float = 0.0
var _current_set_remaining: int = 0
var _current_set_base_amp: float = 0.0

# Height callback
var _get_height_fn: Callable

func _init() -> void:
	_rng.randomize()
	field_image = Image.create(FIELD_RES, FIELD_RES, false, Image.FORMAT_RG8)
	field_image.fill(Color(0, 0, 0, 1))
	field_texture = ImageTexture.create_from_image(field_image)

# ═══════════════════════════════════════════════════════════════════
#  Setup
# ═══════════════════════════════════════════════════════════════════

func setup(centers: Array[Vector2], gs: float, sl: float, height_fn: Callable) -> void:
	island_centers = centers
	grid_size = gs
	sea_level = sl
	_get_height_fn = height_fn
	# Pre-populate with waves at various stages of life
	for _i in range(target_wave_count):
		_spawn_wave(true)  # randomize age for initial fill

# ═══════════════════════════════════════════════════════════════════
#  Update (called from OceanManager._physics_process)
# ═══════════════════════════════════════════════════════════════════

func update(delta: float) -> void:
	_time += delta

	# ── Update existing waves ─────────────────────────────────
	var i: int = _waves.size() - 1
	while i >= 0:
		var w: Dictionary = _waves[i]
		w["age"] = w["age"] + delta
		w["distance"] = w["distance"] - w["speed"] * delta

		# Shoaling: amplitude grows as wave approaches shore
		var progress: float = 1.0 - clampf(w["distance"] / w["spawn_dist"], 0.0, 1.0)
		var shoal_factor: float = 1.0 + progress * progress * 0.8
		w["current_amp"] = w["base_amp"] * shoal_factor

		# Breaking check: large enough waves break near shore
		var depth_proxy: float = maxf(w["distance"] * 0.15, 0.1)
		if w["current_amp"] > breaking_ratio * depth_proxy and w["distance"] < 12.0:
			if not w["is_breaking"]:
				w["is_breaking"] = true
				w["break_timer"] = 0.0
		if w["is_breaking"]:
			w["break_timer"] = w["break_timer"] + delta

		# Kill wave
		var should_die: bool = false
		if w["distance"] < 0.3:
			should_die = true
		elif w["age"] > w["lifetime"]:
			should_die = true
		elif w["is_breaking"] and w["break_timer"] > 2.5:
			should_die = true

		if should_die:
			_waves.remove_at(i)
		i -= 1

	# ── Spawn new waves to maintain count ─────────────────────
	_set_cooldown -= delta
	var deficit: int = target_wave_count - _waves.size()
	if deficit > 0:
		var to_spawn: int = mini(deficit, 5)  # max 5 per frame
		for _s in range(to_spawn):
			_spawn_wave(false)

	# ── Encode wave field texture ─────────────────────────────
	_update_counter += 1
	if _update_counter >= UPDATE_INTERVAL:
		_update_counter = 0
		_encode_wave_field()

# ═══════════════════════════════════════════════════════════════════
#  Spawning
# ═══════════════════════════════════════════════════════════════════

func _spawn_wave(randomize_age: bool) -> void:
	if island_centers.is_empty():
		return

	# Pick a random island (weighted toward player island)
	var island_idx: int = 0
	if island_centers.size() > 1:
		island_idx = _rng.randi() % island_centers.size()

	var center: Vector2 = island_centers[island_idx]

	# ── Wave set logic ────────────────────────────────────────
	# 40% chance to start a new set if cooldown expired
	var angle: float
	var base_amp: float

	if _current_set_remaining > 0:
		# Continue current set
		angle = _current_set_angle + _rng.randf_range(-0.15, 0.15)
		# Waves in a set decrease in amplitude
		var set_decay: float = 0.85 + _rng.randf_range(-0.05, 0.05)
		_current_set_base_amp *= set_decay
		base_amp = _current_set_base_amp + _rng.randf_range(-0.1, 0.1)
		_current_set_remaining -= 1
	elif _set_cooldown <= 0.0 and _rng.randf() < 0.40:
		# Start new wave set (group of 3-7 waves)
		_current_set_remaining = _rng.randi_range(2, 6)  # remaining after this one
		_current_set_angle = _rng.randf() * TAU
		angle = _current_set_angle
		# Set waves tend to be larger
		base_amp = _random_amplitude() * 1.3
		_current_set_base_amp = base_amp
		_set_cooldown = _rng.randf_range(0.3, 1.2)
	else:
		# Independent wave
		angle = _rng.randf() * TAU
		base_amp = _random_amplitude()

	base_amp = maxf(base_amp, 0.2)

	var spawn_dist: float = _rng.randf_range(spawn_radius_min, spawn_radius_max)
	var speed: float = _rng.randf_range(2.0, 6.5)
	# Larger waves travel slightly slower
	speed *= lerpf(1.2, 0.7, clampf((base_amp - 0.3) / 3.7, 0.0, 1.0))

	var lifetime: float = (spawn_dist / speed) + _rng.randf_range(1.0, 3.0)
	var width: float = _rng.randf_range(0.15, 0.65)
	var freq: float = _rng.randf_range(0.3, 1.2)
	var phase: float = _rng.randf() * TAU

	var wave := {
		"island_idx": island_idx,
		"angle": angle,
		"distance": spawn_dist if not randomize_age else _rng.randf_range(1.0, spawn_dist),
		"spawn_dist": spawn_dist,
		"base_amp": base_amp,
		"current_amp": base_amp,
		"speed": speed,
		"frequency": freq,
		"width": width,
		"phase": phase,
		"age": 0.0 if not randomize_age else _rng.randf_range(0.0, lifetime * 0.8),
		"lifetime": lifetime,
		"is_breaking": false,
		"break_timer": 0.0,
	}
	_waves.append(wave)

func _random_amplitude() -> float:
	var roll: float = _rng.randf()
	if roll < 0.70:
		# Small wave (70%)
		return _rng.randf_range(0.3, 1.2)
	elif roll < 0.90:
		# Medium wave (20%)
		return _rng.randf_range(1.2, 2.5)
	else:
		# Large wave (10%)
		return _rng.randf_range(2.5, 4.0)

# ═══════════════════════════════════════════════════════════════════
#  Wave Field Texture Encoding
# ═══════════════════════════════════════════════════════════════════

func _encode_wave_field() -> void:
	# Clear field to zero
	field_image.fill(Color(0.5, 0.0, 0.0, 1.0))  # R=0.5 = neutral (no displacement)

	var inv_gs: float = 1.0 / grid_size
	var half_res: float = float(FIELD_RES) * 0.5
	var px_to_world: float = grid_size / float(FIELD_RES)

	for w in _waves:
		if w["island_idx"] >= island_centers.size():
			continue

		var center: Vector2 = island_centers[w["island_idx"]]
		var angle: float = w["angle"]
		var dist: float = w["distance"]
		var amp: float = w["current_amp"]
		var width: float = w["width"]
		var freq: float = w["frequency"]
		var phase: float = w["phase"]
		var is_breaking: bool = w["is_breaking"]
		var break_timer: float = w["break_timer"]

		# Wave position in world space (on the arc around island center)
		var wave_center_x: float = center.x + cos(angle) * dist
		var wave_center_z: float = center.y + sin(angle) * dist

		# Wave "line" perpendicular to the approach direction
		# The wave crest is perpendicular to the radial direction
		var radial_dir := Vector2(cos(angle), sin(angle))
		var tangent_dir := Vector2(-radial_dir.y, radial_dir.x)

		# How much of the texture to affect (based on wave width + amplitude)
		var influence_radius: float = width * dist * 0.5 + amp * 2.0
		influence_radius = clampf(influence_radius, 3.0, 40.0)

		# Convert to pixel space
		var cx_px: int = int(wave_center_x / grid_size * float(FIELD_RES))
		var cz_px: int = int(wave_center_z / grid_size * float(FIELD_RES))
		var rad_px: int = int(influence_radius / px_to_world) + 1

		# Envelope: wave fades in from spawn, peaks midway, fades near shore
		var life_progress: float = clampf(w["age"] / w["lifetime"], 0.0, 1.0)
		var envelope: float = sin(life_progress * PI)  # bell curve: 0→1→0
		envelope *= clampf(dist / 5.0, 0.0, 1.0)  # fade close to shore

		# Breaking fade out
		if is_breaking:
			envelope *= clampf(1.0 - break_timer / 2.5, 0.0, 1.0)

		if envelope < 0.01:
			continue

		# Wave height at crest
		var wave_val: float = sin(_time * freq * 3.0 + phase)
		var crest_h: float = amp * envelope * (wave_val * 0.5 + 0.5)

		# Foam value (breaking waves only)
		var foam_val: float = 0.0
		if is_breaking:
			foam_val = clampf(1.0 - break_timer / 2.0, 0.0, 1.0) * 0.9
		elif amp > 1.5:
			# Subtle crest foam on medium/large waves (non-breaking)
			foam_val = clampf((amp - 1.5) / 2.5, 0.0, 0.25) * maxf(wave_val, 0.0)

		# Paint into texture
		var px_min_x: int = maxi(cx_px - rad_px, 0)
		var px_max_x: int = mini(cx_px + rad_px, FIELD_RES - 1)
		var px_min_z: int = maxi(cz_px - rad_px, 0)
		var px_max_z: int = mini(cz_px + rad_px, FIELD_RES - 1)

		for pz in range(px_min_z, px_max_z + 1):
			for px in range(px_min_x, px_max_x + 1):
				var wx: float = float(px) * px_to_world
				var wz: float = float(pz) * px_to_world
				var delta_v := Vector2(wx - wave_center_x, wz - wave_center_z)

				# Distance along radial direction (wave thickness)
				var along_radial: float = delta_v.dot(radial_dir)
				# Distance along tangent (wave width)
				var along_tangent: float = delta_v.dot(tangent_dir)

				# Wave shape: thin along radial, wide along tangent
				var radial_fade: float = 1.0 - clampf(absf(along_radial) / (amp * 1.5 + 1.0), 0.0, 1.0)
				radial_fade *= radial_fade  # sharper falloff

				var tangent_fade: float = 1.0 - clampf(absf(along_tangent) / influence_radius, 0.0, 1.0)
				tangent_fade = tangent_fade * tangent_fade * (3.0 - 2.0 * tangent_fade)  # smoothstep

				var pixel_weight: float = radial_fade * tangent_fade

				if pixel_weight < 0.01:
					continue

				var old_color: Color = field_image.get_pixel(px, pz)
				# R channel: height (0.5 = neutral, >0.5 = up, <0.5 = down)
				var new_r: float = old_color.r + (crest_h * pixel_weight * 0.03)
				new_r = clampf(new_r, 0.0, 1.0)
				# G channel: foam (max blending)
				var new_g: float = maxf(old_color.g, foam_val * pixel_weight)

				field_image.set_pixel(px, pz, Color(new_r, new_g, 0, 1))

	field_texture.update(field_image)

# ═══════════════════════════════════════════════════════════════════
#  Debug
# ═══════════════════════════════════════════════════════════════════

func get_wave_count() -> int:
	return _waves.size()

func get_breaking_count() -> int:
	var count: int = 0
	for w in _waves:
		if w["is_breaking"]:
			count += 1
	return count

func get_stats() -> String:
	var small: int = 0
	var med: int = 0
	var large: int = 0
	var breaking: int = 0
	for w in _waves:
		if w["is_breaking"]: breaking += 1
		if w["base_amp"] < 1.2: small += 1
		elif w["base_amp"] < 2.5: med += 1
		else: large += 1
	return "Waves: %d (S:%d M:%d L:%d Break:%d)" % [_waves.size(), small, med, large, breaking]
