class_name OceanWaves
extends RefCounted

## ═══════════════════════════════════════════════════════════════════
##  OceanWaves — Gerstner waves CPU-side
##  SINCRONIZADO con ocean_water.gdshader versión RTS:
##   - Mismo cresting: sign(h) * pow(abs(h), 0.78)
##   - Amplitudes x6 para olas de mar abierto
##   - Shore wave contrib aproximada (no reproduce el shader exacto,
##     pero da suficiente fidelidad para física de barcos)
## ═══════════════════════════════════════════════════════════════════

const MAX_WAVES: int = 8

var wave_dirs:   Array[Vector2] = []
var wave_amps:   Array[float]   = []
var wave_freqs:  Array[float]   = []
var wave_speeds: Array[float]   = []
var wave_steeps: Array[float]   = []
var wave_count:  int            = 0

var intensity:       float   = 1.0
var wind_direction:  Vector2 = Vector2(1.0, 0.3).normalized()

func _init() -> void:
	_setup_default_waves()

func _setup_default_waves() -> void:
	wave_dirs.clear(); wave_amps.clear()
	wave_freqs.clear(); wave_speeds.clear(); wave_steeps.clear()

	# Mismas direcciones que el shader
	var wd := Vector2(0.85, 0.52).normalized()
	var d10 := wd
	var d20 := Vector2(wd.x*0.94-wd.y*0.34, wd.x*0.34+wd.y*0.94)
	var d35 := Vector2(wd.x*0.82+wd.y*0.57, -wd.x*0.57+wd.y*0.82)
	var d50 := Vector2(wd.x*0.64-wd.y*0.77, wd.x*0.77+wd.y*0.64)
	var d15 := Vector2(wd.x*0.97+wd.y*0.26, -wd.x*0.26+wd.y*0.97)

	_add_wave(d10,  0.50, 0.08, 1.4, 0.40)
	_add_wave(d15,  0.30, 0.12, 1.1, 0.35)
	_add_wave(d20,  0.18, 0.20, 1.8, 0.30)
	_add_wave(d35,  0.12, 0.28, 2.4, 0.25)
	_add_wave(d50,  0.08, 0.45, 3.2, 0.20)
	_add_wave(-d20, 0.05, 0.60, 4.0, 0.15)

func _add_wave(dir: Vector2, amp: float, freq: float, speed: float, steep: float) -> void:
	if wave_count >= MAX_WAVES: return
	wave_dirs.append(dir.normalized())
	wave_amps.append(amp)
	wave_freqs.append(freq)
	wave_speeds.append(speed)
	wave_steeps.append(steep)
	wave_count += 1

# ═══════════════════════════════════════════════════════════════
#  API Pública
# ═══════════════════════════════════════════════════════════════

func get_height(world_pos: Vector2, time: float) -> float:
	"""Altura desplazamiento Y (sin sea_level). Mismo cresting que shader."""
	var h: float = 0.0
	for i in range(wave_count):
		h += wave_amps[i] * intensity * sin(world_pos.dot(wave_dirs[i]) * wave_freqs[i] + time * wave_speeds[i])

	# FIX: aplicar mismo cresting que el shader (antes no se aplicaba aquí)
	# Esto garantiza que los barcos floten exactamente donde el agua se ve
	h = sign(h) * pow(abs(h), 0.78)

	# Escalar x6 igual que el shader (ocean_attenuation = 1.0 en mar abierto)
	return h * 6.0

func get_displacement(world_pos: Vector2, time: float) -> Vector3:
	"""Desplazamiento 3D Gerstner completo (X, Y, Z)."""
	var disp := Vector3.ZERO
	for i in range(wave_count):
		var d    := wave_dirs[i]
		var amp  := wave_amps[i] * intensity
		var freq := wave_freqs[i]
		var spd  := wave_speeds[i]
		var steep := wave_steeps[i]
		var phase := world_pos.dot(d) * freq + time * spd
		disp.x += d.x * steep * amp * cos(phase)
		disp.z += d.y * steep * amp * cos(phase)
		disp.y += amp * sin(phase)

	# Cresting en Y
	disp.y = sign(disp.y) * pow(abs(disp.y), 0.78) * 6.0
	return disp

func get_normal(world_pos: Vector2, time: float) -> Vector3:
	"""Normal de superficie para pitch/roll de barcos."""
	var nx: float = 0.0
	var ny: float = 1.0
	var nz: float = 0.0
	for i in range(wave_count):
		var d    := wave_dirs[i]
		var amp  := wave_amps[i] * intensity
		var freq := wave_freqs[i]
		var spd  := wave_speeds[i]
		var steep := wave_steeps[i]
		var phase := world_pos.dot(d) * freq + time * spd
		var cp := cos(phase); var sp := sin(phase)
		nx -= d.x * freq * amp * cp
		ny -= steep * freq * amp * sp
		nz -= d.y * freq * amp * cp
	return Vector3(nx, ny, nz).normalized()

func get_steepness_at(world_pos: Vector2, time: float) -> float:
	"""Steepness → >0.8 = cresta rompiendo (whitecaps)."""
	var total: float = 0.0
	for i in range(wave_count):
		var d    := wave_dirs[i]
		var amp  := wave_amps[i] * intensity
		var freq := wave_freqs[i]
		var spd  := wave_speeds[i]
		var steep := wave_steeps[i]
		var phase := world_pos.dot(d) * freq + time * spd
		total += steep * freq * amp * abs(cos(phase))
	return clampf(total, 0.0, 1.5)

# ═══════════════════════════════════════════════════════════════
#  Storm Control
# ═══════════════════════════════════════════════════════════════

func apply_sea_state(state_params: Dictionary) -> void:
	intensity = state_params.get("wave_scale", 1.0)
	var wind_angle: float = state_params.get("wind_angle", 0.0)
	if wind_angle != 0.0:
		_rotate_waves(wind_angle)

func _rotate_waves(angle_rad: float) -> void:
	var ca := cos(angle_rad); var sa := sin(angle_rad)
	for i in range(wave_count):
		var d := wave_dirs[i]
		wave_dirs[i] = Vector2(d.x*ca - d.y*sa, d.x*sa + d.y*ca).normalized()

# ═══════════════════════════════════════════════════════════════
#  Shader Sync
# ═══════════════════════════════════════════════════════════════

func get_shader_wave_dirs() -> PackedVector4Array:
	var arr := PackedVector4Array(); arr.resize(MAX_WAVES)
	for i in range(wave_count):
		arr[i] = Vector4(wave_dirs[i].x, wave_dirs[i].y, 0.0, 0.0)
	return arr

func get_shader_wave_params() -> PackedVector4Array:
	var arr := PackedVector4Array(); arr.resize(MAX_WAVES)
	for i in range(wave_count):
		arr[i] = Vector4(wave_amps[i]*intensity, wave_freqs[i], wave_speeds[i], wave_steeps[i])
	return arr
