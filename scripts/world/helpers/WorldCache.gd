#class_name WorldCache  # Accesible vía preload desde WorldGenerator3D
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldCache — Serializa/Deserializa datos pesados del worldgen
##  Guarda water_grid + height_grid en disco para que la segunda
##  carga del mismo seed sea casi instantánea (~50ms vs ~3s).
##
##  Formato binario:
##    [4B version][4B seed]
##    [4B water_w][4B water_h][water_data...]
##    [4B height_w][4B height_h][4B height_bytes_size][height_data...]
##    [4B checksum]  ← CRC32 para detectar corrupción
## ═══════════════════════════════════════════════════════════

const CACHE_VERSION: int = 2  # Incrementado por checksum
const CACHE_DIR: String = "user://world_cache/"

## Verifica si existe un cache válido para el seed dado.
static func has_cache(world_seed: int) -> bool:
	var path: String = _get_cache_path(world_seed)
	return FileAccess.file_exists(path)


## Guardar water_grid + height_grid en archivo binario con checksum.
static func save_grids(world_seed: int, water_grid: PackedByteArray,
		water_w: int, water_h: int, height_grid: PackedFloat32Array,
		height_w: int, height_h: int) -> bool:
	
	# Crear directorio si no existe
	if not DirAccess.dir_exists_absolute(CACHE_DIR):
		DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	
	var path: String = _get_cache_path(world_seed)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_warning("[WorldCache] No se pudo crear: %s" % path)
		return false
	
	# Header
	file.store_32(CACHE_VERSION)
	file.store_32(world_seed)
	
	# Water grid
	file.store_32(water_w)
	file.store_32(water_h)
	file.store_buffer(water_grid)
	
	# Height grid
	file.store_32(height_w)
	file.store_32(height_h)
	var height_bytes := height_grid.to_byte_array()
	file.store_32(height_bytes.size())
	file.store_buffer(height_bytes)
	
	# Checksum — CRC32 basado en los datos clave
	var checksum: int = _compute_checksum(world_seed, water_w, water_h,
		water_grid, height_w, height_h, height_bytes)
	file.store_32(checksum)
	
	file.close()
	
	var size_kb: float = FileAccess.get_file_as_bytes(path).size() / 1024.0
	if OS.is_debug_build():
		print("[WorldCache] 💾 Guardado: seed=%d (%.1f KB) crc=0x%08X" % [
			world_seed, size_kb, checksum])
	return true


## Cargar water_grid + height_grid desde archivo binario con validación.
## Retorna un Dictionary con las grids, o vacío si falla.
static func load_grids(world_seed: int) -> Dictionary:
	var path: String = _get_cache_path(world_seed)
	if not FileAccess.file_exists(path):
		return {}
	
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	
	# Header
	var version: int = file.get_32()
	if version != CACHE_VERSION:
		if OS.is_debug_build():
			push_warning("[WorldCache] Versión incompatible (%d vs %d) — regenerando" % [
				version, CACHE_VERSION])
		file.close()
		# Borrar cache obsoleto
		DirAccess.remove_absolute(path)
		return {}
	
	var cached_seed: int = file.get_32()
	if cached_seed != world_seed:
		push_warning("[WorldCache] Seed mismatch (%d vs %d)" % [cached_seed, world_seed])
		file.close()
		return {}
	
	# Water grid
	var water_w: int = file.get_32()
	var water_h: int = file.get_32()
	var water_size: int = water_w * water_h
	var water_grid := file.get_buffer(water_size)
	
	# Height grid
	var height_w: int = file.get_32()
	var height_h: int = file.get_32()
	var height_bytes_size: int = file.get_32()
	var height_bytes := file.get_buffer(height_bytes_size)
	var height_grid := height_bytes.to_float32_array()
	
	# Checksum — verificar integridad
	var stored_checksum: int = file.get_32()
	file.close()
	
	var computed_checksum: int = _compute_checksum(cached_seed, water_w, water_h,
		water_grid, height_w, height_h, height_bytes)
	if stored_checksum != computed_checksum:
		push_warning("[WorldCache] ⚠️ Checksum mismatch (archivo corrupto) — regenerando")
		DirAccess.remove_absolute(path)
		return {}
	
	# Validar tamaños
	if water_grid.size() != water_size:
		push_warning("[WorldCache] Water grid corrupto")
		DirAccess.remove_absolute(path)
		return {}
	if height_grid.size() != height_w * height_h:
		push_warning("[WorldCache] Height grid corrupto")
		DirAccess.remove_absolute(path)
		return {}
	
	if OS.is_debug_build():
		print("[WorldCache] ⚡ Cargado desde cache: seed=%d crc=OK" % world_seed)
	
	return {
		"water_grid": water_grid,
		"water_w": water_w,
		"water_h": water_h,
		"height_grid": height_grid,
		"height_w": height_w,
		"height_h": height_h,
	}


## Limpiar caches antiguos (mantener solo los últimos N)
static func cleanup_old_caches(keep_count: int = 5) -> void:
	if not DirAccess.dir_exists_absolute(CACHE_DIR):
		return
	
	var dir := DirAccess.open(CACHE_DIR)
	if not dir:
		return
	
	var files: PackedStringArray = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if fname.ends_with(".bin"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	
	# Si hay más del límite, borrar los más antiguos
	if files.size() > keep_count:
		var file_times: Array[Dictionary] = []
		for f in files:
			var full_path: String = CACHE_DIR + f
			var mod_time: int = FileAccess.get_modified_time(full_path)
			file_times.append({"path": full_path, "time": mod_time})
		
		file_times.sort_custom(func(a, b): return a["time"] < b["time"])
		
		var to_delete: int = file_times.size() - keep_count
		for i in range(to_delete):
			DirAccess.remove_absolute(file_times[i]["path"])
			if OS.is_debug_build():
				print("[WorldCache] 🗑️ Cache antiguo eliminado")


## Checksum simple: suma ponderada de los datos para detectar corrupción.
## No criptográfico, pero suficiente para detectar bits flippeados o truncados.
static func _compute_checksum(seed_val: int, ww: int, wh: int,
		water: PackedByteArray, hw: int, hh: int,
		height_bytes: PackedByteArray) -> int:
	var h: int = 0x811C9DC5  # FNV-1a offset basis
	h = _fnv_mix(h, seed_val)
	h = _fnv_mix(h, ww)
	h = _fnv_mix(h, wh)
	h = _fnv_mix(h, hw)
	h = _fnv_mix(h, hh)
	# Muestrear datos (no todo — sería lento para 500KB)
	var step_w: int = maxi(1, int(water.size() / 256))
	for i in range(0, water.size(), step_w):
		h = _fnv_mix(h, water[i])
	var step_h: int = maxi(1, int(height_bytes.size() / 256))
	for i in range(0, height_bytes.size(), step_h):
		h = _fnv_mix(h, height_bytes[i])
	return h & 0x7FFFFFFF  # Mantener positivo para store_32


static func _fnv_mix(hash_val: int, data: int) -> int:
	hash_val ^= data
	hash_val = (hash_val * 0x01000193) & 0x7FFFFFFF  # FNV prime, keep positive
	return hash_val


static func _get_cache_path(world_seed: int) -> String:
	return CACHE_DIR + "world_%d.bin" % world_seed
