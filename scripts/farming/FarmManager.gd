extends Node
## ═══════════════════════════════════════════════════════════
##  FarmManager.gd — Coordinador del sistema agrícola
##  Hijo de Main (como BerryPatchManager, TreeManager)
##  Procesa TODAS las parcelas en un solo loop batch
##
##  Diseño: Farthest Frontier style
##  - Jugador elige qué sembrar por temporada
##  - Semillas son recurso finito
##  - Rotación de cultivos da bonus
##  - Lluvia determinística por seed (sin randf())
## ═══════════════════════════════════════════════════════════

signal crop_ready(farm_idx: int, plot_idx: int, crop_type: String)
signal crop_rotted(farm_idx: int, plot_idx: int, crop_type: String)
signal farm_created(farm_idx: int)

## ═══ CONSTANTES DE BALANCE ═══
const MOISTURE_DECAY_PER_DAY: int = 12       # Humedad base que se pierde por día
const RAIN_MOISTURE_BONUS: int = 35           # Humedad que da la lluvia
const FERTILITY_REGEN_FALLOW: int = 2         # Fertilidad que regenera en barbecho/día
const MIN_FERTILITY_TO_PLANT: int = 15        # Mínimo de fertilidad para sembrar
const PLOT_SPACING: float = 1.2               # Separación entre parcelas (metros)
const ROTTEN_AUTO_CLEAR_DAYS: int = 2         # Días extra antes de limpieza auto
const WATERING_AMOUNT: int = 30               # Humedad que da regar manualmente

## Sommelier de humedad estacional (modificador)
const SEASON_MOISTURE_DECAY: Dictionary = {
	0: 1.0,    # SPRING: normal
	1: 1.5,    # SUMMER: más evaporación
	2: 0.8,    # AUTUMN: menos evaporación
	3: 0.6,    # WINTER: mínima evaporación
}

## ═══ ESTADOS DE PARCELA ═══
## Replicado aquí para evitar dependencia circular con FarmVisuals
enum PlotState {
	FALLOW,      # Sin preparar (tierra virgen o en descanso)
	TILLED,      # Arada, lista para sembrar
	PLANTED,     # Semilla plantada
	GROWING,     # Cultivo creciendo activamente
	READY,       # Listo para cosechar
	ROTTEN,      # Se pudrió
}

## ═══ ESTADO ═══
var farms: Array = []  # Array[FarmInstance]
var seeds: Dictionary = {}     # Inventario de semillas: {"wheat": 8, "carrot": 6, ...}
var _world: Node3D = null
var _gm: Node = null
var _ws: Node = null
var _initialized: bool = false
var _deserializing: bool = false
var _visual_timer: float = 0.0
var _reserved_plots: Dictionary = {}  # "farm_idx-plot_idx" -> {"villager": ref, "time": msec}
const VISUAL_UPDATE_INTERVAL: float = 0.5
const RESERVE_TIMEOUT_MS: int = 30000  # Reserva expira en 30s (si granjero muere/pierde)


func _ready() -> void:
	# Inicializar semillas
	seeds = CropDatabase.STARTING_SEEDS.duplicate()


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true
	
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_world": "world_generator", "_gm": "game_manager", "_ws": "weather_system"})
	else:
		_world = get_tree().get_first_node_in_group("world")
		if not _world: _world = get_node_or_null("/root/Main/WorldGenerator")
		_gm = get_node_or_null("/root/GameManager3D")
		_ws = get_node_or_null("/root/Main/WeatherSystem")
	
	# Conectar al GameManager
	if _gm:
		_gm.connect("day_changed", _on_day_changed)
		_gm.connect("season_changed", _on_season_changed)
	
	# Conectar al BuildingManager
	var bm = svc.building_manager if svc else get_node_or_null("/root/Main/BuildingManager")
	if bm:
		bm.connect("building_placed", _on_building_placed)
	
	# if OS.is_debug_build():
	# 	print("[Farm] 🌾 FarmManager inicializado — Semillas: %s" % str(seeds))


func _process(delta: float) -> void:
	if farms.is_empty(): return
	
	# Actualizar visuals con dirty flag (throttled)
	_visual_timer += delta
	if _visual_timer >= VISUAL_UPDATE_INTERVAL:
		_visual_timer = 0.0
		_update_dirty_visuals()


## ═══════════════════════════════════════════════════════════
##  TICK DIARIO — El corazón del sistema
## ═══════════════════════════════════════════════════════════

func _on_day_changed(_day: int) -> void:
	"""TICK DIARIO batch — procesa TODAS las parcelas.
	ORDEN: 1) humedad  2) lluvia  3) crecimiento  4) pudrición  5) fertilidad  6) auto-clear"""
	if not _gm: return
	var current_day: int = _gm.day
	var current_season: int = _gm.season
	
	# Usar WeatherSystem real para saber si llueve
	var is_raining: bool = false
	if _ws and _ws.has_method("will_rain_today"):
		is_raining = _ws.will_rain_today()
	else:
		is_raining = _check_rain(current_day)
	
	var season_decay_mult: float = SEASON_MOISTURE_DECAY.get(current_season, 1.0)
	
	for farm in farms:
		for plot in farm.plots:
			_tick_plot(plot, current_day, current_season, is_raining, season_decay_mult, farm)
	
	if OS.is_debug_build() and not farms.is_empty():
		var total_plots: int = 0
		var fallow: int = 0; var tilled: int = 0; var planted: int = 0
		var growing: int = 0; var ready_count: int = 0; var rotten: int = 0
		for f in farms:
			for p in f.plots:
				total_plots += 1
				match p.state:
					PlotState.FALLOW: fallow += 1
					PlotState.TILLED: tilled += 1
					PlotState.PLANTED: planted += 1
					PlotState.GROWING: growing += 1
					PlotState.READY: ready_count += 1
					PlotState.ROTTEN: rotten += 1
		print("[Farm] 📊 Día %d: %d parcelas | barbecho:%d aradas:%d sembradas:%d creciendo:%d listas:%d podridas:%d | lluvia:%s" % [
			_gm.day if _gm else -1, total_plots,
			fallow, tilled, planted, growing, ready_count, rotten,
			"SÍ" if is_raining else "NO"])
		# Detalle de cultivos en crecimiento
		for f in farms:
			var crop_str: String = farms[f.farm_idx].selected_crop
			for i in f.plots.size():
				var p = f.plots[i]
				if p.state in [PlotState.PLANTED, PlotState.GROWING, PlotState.READY]:
					var crop: Dictionary = CropDatabase.get_crop(p.crop_type)
					var grow_days: int = crop.get("grow_days", 0) if not crop.is_empty() else 0
					print("[Farm]   parcela %d: %s día %d/%d hum:%d fert:%d %s" % [
						i, p.crop_type, p.growth_day, grow_days, p.moisture, p.fertility,
						"✅LISTA" if p.state == PlotState.READY else "🌱"])


func _tick_plot(plot, _current_day: int, current_season: int, 
		is_raining: bool, season_decay_mult: float, farm) -> void:
	"""Procesar una parcela individual en el tick diario."""
	
	# ── 1. Decaimiento de humedad ──
	var decay: int = int(MOISTURE_DECAY_PER_DAY * season_decay_mult)
	plot.moisture = maxi(plot.moisture - decay, 0)
	
	# ── 2. Lluvia (determinística, NO aleatoria) ──
	if is_raining:
		plot.moisture = mini(plot.moisture + RAIN_MOISTURE_BONUS, 100)
	
	# Variable de crop compartida entre ramas (evita re-declaración en if/elif)
	var crop: Dictionary = {}
	if plot.crop_type != "":
		crop = CropDatabase.get_crop(plot.crop_type)
	
	# ── 3. Crecimiento ──
	if plot.state == PlotState.PLANTED or plot.state == PlotState.GROWING:
		if crop.is_empty():
			plot.state = PlotState.FALLOW
			plot.dirty = true
			return
		
		# Validar temporada
		var valid_season: bool = current_season in crop["seasons"]
		
		# ❄️ HELADA: si la estación NO es válida, el cultivo MUERE
		if not valid_season:
			var crop_name: String = crop.get("name", "Cultivo")
			var crop_icon: String = crop.get("icon", "🌱")
			plot.state = PlotState.FALLOW
			plot.crop_type = ""
			plot.growth_day = 0
			plot.drought_days = 0
			plot.dirty = true
			if _gm:
				_gm.game_notification.emit("❄️ %s %s murió por helada" % [crop_icon, crop_name], "danger")
			return
		
		# Validar humedad — si no hay suficiente agua, penaliza rendimiento
		var enough_water: bool = plot.moisture >= crop["water_need"]
		
		# 🐛 PLAGAS: probabilidad diaria de perder el cultivo
		var pest_chance: float = CropDatabase.get_pest_chance(plot.crop_type)
		if randf() < pest_chance:
			var crop_icon: String = crop.get("icon", "🌱")
			var crop_name: String = crop.get("name", "Cultivo")
			plot.state = PlotState.FALLOW
			plot.crop_type = ""
			plot.growth_day = 0
			plot.drought_days = 0
			plot.dirty = true
			if _gm:
				_gm.game_notification.emit("🐛 %s %s perdido por plaga" % [crop_icon, crop_name], "warning")
			return
		
		# Crecimiento SIEMPRE avanza si es temporada válida
		plot.growth_day += 1
		if plot.state == PlotState.PLANTED:
			plot.state = PlotState.GROWING
		
		# Penalización por sequía (acumulativa) — reduce rendimiento en cosecha
		if not enough_water:
			plot.drought_days += 1
		
		# ¿Listo para cosechar?
		if plot.growth_day >= crop["grow_days"]:
			plot.state = PlotState.READY
			plot.days_ready = 0
			var farm_idx: int = farm.farm_idx
			var plot_idx: int = farm.plots.find(plot)
			crop_ready.emit(farm_idx, plot_idx, plot.crop_type)
			if _gm:
				_gm.game_notification.emit("%s %s listo para cosechar" % [
						crop.get("icon", "🌱"), crop.get("name", "Cultivo")], "success")
		
		plot.dirty = true
	
	# ── 4. Pudrición ──
	elif plot.state == PlotState.READY:
		# ❄️ HELADA: cultivos listos también mueren fuera de temporada
		if not crop.is_empty():
			var valid_season_ready: bool = current_season in crop["seasons"]
			if not valid_season_ready:
				plot.state = PlotState.ROTTEN
				plot.dirty = true
				if _gm:
					_gm.game_notification.emit("❄️ %s %s se congeló sin cosechar" % [
							crop.get("icon", "🌱"), crop.get("name", "Cultivo")], "danger")
				return
		
		plot.days_ready += 1
		if not crop.is_empty():
			# Advertencia antes de pudrirse
			var days_left: int = crop["rot_days"] - plot.days_ready
			if days_left == 1 and _gm:
				_gm.game_notification.emit("⚠️ %s %s se pudrirá mañana!" % [
						crop.get("icon", "🌱"), crop.get("name", "Cultivo")], "warning")
			
			if plot.days_ready >= crop["rot_days"]:
				plot.state = PlotState.ROTTEN
				var farm_idx: int = farm.farm_idx
				var plot_idx: int = farm.plots.find(plot)
				crop_rotted.emit(farm_idx, plot_idx, plot.crop_type)
				if _gm:
					_gm.game_notification.emit("💀 %s %s se ha podrido" % [
							crop.get("icon", "🌱"), crop.get("name", "Cultivo")], "danger")
		
		plot.dirty = true
	
	# ── 5. Regeneración de fertilidad (barbecho) ──
	elif plot.state == PlotState.FALLOW:
		if plot.fertility < 100:
			plot.fertility = mini(plot.fertility + FERTILITY_REGEN_FALLOW, 100)
			plot.dirty = true
	
	# ── 6. Auto-clear de cultivos podridos ──
	elif plot.state == PlotState.ROTTEN:
		plot.days_ready += 1
		var rot_days: int = crop.get("rot_days", 3) if not crop.is_empty() else 3
		if plot.days_ready >= rot_days + ROTTEN_AUTO_CLEAR_DAYS:
			plot.state = PlotState.FALLOW
			plot.crop_type = ""
			plot.growth_day = 0
			plot.days_ready = 0
			plot.dirty = true


## ═══════════════════════════════════════════════════════════
##  LLUVIA — Delegada al WeatherSystem real
## ═══════════════════════════════════════════════════════════

func _check_rain(day: int) -> bool:
	"""Fallback: lluvia determinística si WeatherSystem no existe.
	En condiciones normales, se usa WeatherSystem.will_rain_today()."""
	var world_seed: int = 0
	if _world and "master_seed" in _world:
		world_seed = _world.master_seed
	var hash_val: int = hash(world_seed * 31 + day * 7)
	var rain_chance: float = 0.3
	if _gm:
		match _gm.season:
			0: rain_chance = 0.4
			1: rain_chance = 0.15
			2: rain_chance = 0.35
			3: rain_chance = 0.10
	return (abs(hash_val) % 100) < int(rain_chance * 100)


func is_raining_today() -> bool:
	"""¿Está lloviendo ahora mismo? (pregunta al WeatherSystem real)."""
	if _ws and _ws.has_method("is_raining_now"):
		return _ws.is_raining_now()
	# Fallback
	if not _gm: return false
	return _check_rain(_gm.day)


func _get_rain_hours_info() -> Dictionary:
	"""Horas de lluvia programadas para hoy (del WeatherSystem)."""
	if _ws and _ws.has_method("get_rain_hours"):
		return _ws.get_rain_hours()
	return {}

## ═══════════════════════════════════════════════════════════
##  CREAR GRANJA (cuando BuildingManager coloca una)
## ═══════════════════════════════════════════════════════════

func _on_building_placed(building) -> void:
	"""Detectar cuando se construye un edificio tipo 'farm'."""
	if building.type != "farm": return
	if not building.active: return
	if _deserializing: return  # No crear granjas duplicadas durante load
	
	# Evitar duplicados: si ya existe una granja para este building, no crear otra
	if get_farm_for_building(building) >= 0: return
	
	create_farm(building)


func create_farm(building) -> int:
	"""Crear una granja nueva asociada a un edificio.
	Retorna el farm_idx."""
	var size_x: int = building.data.get("farm_size_x", 4)
	var size_z: int = building.data.get("farm_size_z", 4)
	var pos: Vector3 = building.position
	
	# Offset del campo: detrás del edificio
	var field_center: Vector3 = pos + Vector3(0, 0, size_z * PLOT_SPACING * 0.5 + 2.0)
	if _world and _world.has_method("get_height"):
		field_center.y = _world.get_height(field_center.x, field_center.z)
	
	var farm_idx: int = farms.size()
	var farm := FarmInstance.new()
	farm.building_ref = building
	farm.position = field_center
	farm.size_x = size_x
	farm.size_z = size_z
	farm.spacing = PLOT_SPACING
	farm.farm_idx = farm_idx
	
	# Crear parcelas en grid
	var half_x: float = (size_x - 1) * PLOT_SPACING * 0.5
	var half_z: float = (size_z - 1) * PLOT_SPACING * 0.5
	for gz in range(size_z):
		for gx in range(size_x):
			var local_pos := Vector3(
				gx * PLOT_SPACING - half_x,
				0,
				gz * PLOT_SPACING - half_z
			)
			var world_pos: Vector3 = field_center + local_pos
			if _world and _world.has_method("get_height"):
				world_pos.y = _world.get_height(world_pos.x, world_pos.z)
				local_pos.y = world_pos.y - field_center.y
			
			var plot := FarmPlot.new()
			plot.grid_x = gx
			plot.grid_z = gz
			plot.world_pos = world_pos
			plot.local_pos = local_pos
			plot.state = PlotState.FALLOW
			plot.moisture = 50
			plot.fertility = 100
			plot.dirty = true
			farm.plots.append(plot)
	
	farms.append(farm)
	
	# Crear visual
	var farm_node: Node3D = FarmVisuals.create_farm_node(farm, _world)
	add_child(farm_node)
	farm.node = farm_node
	
	farm_created.emit(farm_idx)
	
	if OS.is_debug_build():
		print("[Farm] 🌾 Granja #%d creada (%dx%d = %d parcelas) en %s" % [
			farm_idx, size_x, size_z, size_x * size_z, field_center])
	
	return farm_idx


## ═══════════════════════════════════════════════════════════
##  ACCIONES DEL JUGADOR / GRANJERO
## ═══════════════════════════════════════════════════════════

func till_plot(farm_idx: int, plot_idx: int) -> bool:
	"""Arar una parcela (FALLOW → TILLED)."""
	var plot = _get_plot(farm_idx, plot_idx)
	if plot.is_empty(): return false
	if plot.state != PlotState.FALLOW and plot.state != PlotState.ROTTEN: return false
	
	plot.state = PlotState.TILLED
	plot.crop_type = ""
	plot.growth_day = 0
	plot.days_ready = 0
	plot.dirty = true
	return true


func plant_crop(farm_idx: int, plot_idx: int, crop_type: String) -> bool:
	"""Sembrar un cultivo (TILLED → PLANTED). Consume semillas."""
	var plot = _get_plot(farm_idx, plot_idx)
	if plot.is_empty(): return false
	if plot.state != PlotState.TILLED: return false
	
	var crop: Dictionary = CropDatabase.get_crop(crop_type)
	if crop.is_empty(): return false
	
	# Validar temporada
	if _gm and not CropDatabase.is_valid_season(crop_type, _gm.season):
		if _gm:
			_gm.game_notification.emit("❌ %s no crece en %s" % [crop.get("name", ""), _gm.get_season_name()], "danger")
		return false
	
	# Validar fertilidad
	if plot.fertility < MIN_FERTILITY_TO_PLANT:
		if _gm:
			_gm.game_notification.emit("❌ Suelo agotado — deja en barbecho para regenerar", "danger")
		return false
	
	# Validar y consumir semillas
	var seed_cost: int = crop.get("seed_cost", 1)
	if seeds.get(crop_type, 0) < seed_cost:
		if _gm:
			_gm.game_notification.emit("❌ No hay semillas de %s" % crop.get("name", ""), "danger")
		return false
	
	seeds[crop_type] -= seed_cost
	
	# Consumir fertilidad
	plot.fertility = maxi(plot.fertility - crop.get("fertility_cost", 5), 0)
	
	# Plantar
	plot.state = PlotState.PLANTED
	plot.crop_type = crop_type
	plot.growth_day = 0
	plot.days_ready = 0
	plot.drought_days = 0
	plot.moisture = maxi(plot.moisture, 30)  # Humedad mínima al plantar
	plot.planted_season = _gm.season if _gm else 0
	plot.planted_day = _gm.day if _gm else 1
	plot.dirty = true
	
	return true


func water_plot(farm_idx: int, plot_idx: int) -> bool:
	"""Regar una parcela manualmente."""
	var plot = _get_plot(farm_idx, plot_idx)
	if plot.is_empty(): return false
	if plot.state == PlotState.FALLOW: return false
	
	# Prevenir doble riego en el mismo día
	var today: int = _gm.day if _gm else 0
	if plot.last_watered_day == today: return false
	
	plot.moisture = mini(plot.moisture + WATERING_AMOUNT, 100)
	plot.last_watered_day = today
	plot.dirty = true
	return true


func harvest_plot(farm_idx: int, plot_idx: int) -> Dictionary:
	"""Cosechar una parcela (READY → FALLOW). Retorna info de cosecha."""
	var plot = _get_plot(farm_idx, plot_idx)
	if plot.is_empty(): return {}
	if plot.state != PlotState.READY: return {}
	
	var crop: Dictionary = CropDatabase.get_crop(plot.crop_type)
	if crop.is_empty(): return {}
	
	# Calcular rendimiento
	var base_yield: int = randi_range(crop["yield_min"], crop["yield_max"])
	
	# Bonus de fertilidad (0-100% escala linealmente)
	var fertility_mult: float = clampf(float(plot.fertility) / 100.0, 0.5, 1.5)
	
	# Bonus de rotación (acumulativo si monocultivo)
	var current_crop_category: String = crop.get("rotation_category", "")
	var rotation_mult: float = CropDatabase.calculate_rotation_bonus(
		current_crop_category,
		plot.last_crop_category,
		plot.monoculture_count)
	
	# Bonus de humedad promedio (0-100 → 0.7-1.3)
	var moisture_mult: float = clampf(float(plot.moisture) / 100.0 * 0.6 + 0.7, 0.7, 1.3)
	
	# Penalización por sequía (-15% por cada día sin agua suficiente)
	var drought_mult: float = 1.0
	if plot.drought_days > 0:
		drought_mult = maxf(0.3, 1.0 - plot.drought_days * 0.15)
	
	# Bonus/penalización por estación (estación ideal = 1.0, suboptimal = 0.8-0.9)
	var current_season: int = _gm.season if _gm else 0
	var season_mult: float = CropDatabase.get_season_bonus(plot.crop_type, current_season)
	
	var final_yield: int = maxi(1, int(base_yield * fertility_mult * rotation_mult * moisture_mult * drought_mult * season_mult))
	
	# Semillas de vuelta (30% de la cosecha se convierte en semillas)
	var seed_return: int = maxi(1, int(final_yield * 0.3))
	seeds[plot.crop_type] = seeds.get(plot.crop_type, 0) + seed_return
	
	# Guardar valores para log ANTES de resetear
	var _log_drought: int = plot.drought_days
	var _log_mono: int = plot.monoculture_count
	
	# Guardar categoría de rotación y actualizar contador monocultivo
	if current_crop_category == plot.last_crop_category and not plot.last_crop_category.is_empty():
		plot.monoculture_count += 1
	else:
		plot.monoculture_count = 0
	plot.last_crop_category = current_crop_category
	
	# Resetear parcela
	plot.state = PlotState.FALLOW
	var harvested_type: String = plot.crop_type
	plot.crop_type = ""
	plot.growth_day = 0
	plot.days_ready = 0
	plot.drought_days = 0
	plot.dirty = true
	
	var result: Dictionary = {
		"crop_type": harvested_type,
		"food_type": crop.get("food_type", "vegetable"),
		"amount": final_yield,
		"seed_return": seed_return,
		"rotation_bonus": rotation_mult != 1.0,
		"crop_name": crop.get("name", ""),
		"crop_icon": crop.get("icon", "🌱"),
	}
	
	if OS.is_debug_build():
		var extras: String = ""
		if drought_mult < 1.0:
			extras += " 💧drought=%d(×%.0f%%)" % [_log_drought, drought_mult * 100]
		if season_mult < 1.0:
			extras += " 🌦️season=%.0f%%" % (season_mult * 100)
		if rotation_mult < 1.0:
			extras += " 🔄mono=%d(×%.0f%%)" % [_log_mono, rotation_mult * 100]
		elif rotation_mult > 1.0:
			extras += " 🔄rotación+15%%"
		print("[Farm] 🌾 Cosecha: %s ×%d (base:%d fert:%.0f%% moist:%.0f%%%s)" % [
			result["crop_name"], final_yield, base_yield, fertility_mult * 100, moisture_mult * 100, extras])
	
	return result


func clear_rotten(farm_idx: int, plot_idx: int) -> bool:
	"""Limpiar parcela podrida manualmente (ROTTEN → FALLOW)."""
	var plot = _get_plot(farm_idx, plot_idx)
	if plot.is_empty(): return false
	if plot.state != PlotState.ROTTEN: return false
	
	plot.state = PlotState.FALLOW
	plot.crop_type = ""
	plot.growth_day = 0
	plot.days_ready = 0
	plot.dirty = true
	return true


func set_farm_crop(farm_idx: int, crop_type: String) -> void:
	"""Elegir qué cultivo se siembra en esta granja (decisión del jugador)."""
	if farm_idx < 0 or farm_idx >= farms.size(): return
	farms[farm_idx].selected_crop = crop_type
	
	if OS.is_debug_build():
		var crop_name_str: String = CropDatabase.get_crop_name(crop_type) if crop_type != "" else "Ninguno"
		print("[Farm] 🌾 Granja #%d: cultivo seleccionado = %s" % [farm_idx, crop_name_str])


## ═══════════════════════════════════════════════════════════
##  QUERIES (para IA del granjero)
## ═══════════════════════════════════════════════════════════

func get_plot_needing_harvest(farm_idx: int) -> int:
	"""Encontrar parcela lista para cosechar. Retorna plot_idx o -1."""
	if farm_idx < 0 or farm_idx >= farms.size(): return -1
	var plots: Array = farms[farm_idx].plots
	for i in plots.size():
		if plots[i].state == PlotState.READY and not _is_reserved(farm_idx, i):
			return i
	return -1


func get_plot_needing_water(farm_idx: int) -> int:
	"""Encontrar parcela que necesita agua. Riego proactivo: umbral 60%."""
	if farm_idx < 0 or farm_idx >= farms.size(): return -1
	var today: int = _gm.day if _gm else 0
	var plots: Array = farms[farm_idx].plots
	const PROACTIVE_WATER_THRESHOLD: int = 60  # Regar antes de que afecte crecimiento
	for i in plots.size():
		var p = plots[i]
		if p.state in [PlotState.PLANTED, PlotState.GROWING]:
			if p.moisture < PROACTIVE_WATER_THRESHOLD:
				if p.last_watered_day != today and not _is_reserved(farm_idx, i):
					return i
	return -1


func get_plot_needing_till(farm_idx: int) -> int:
	"""Encontrar parcela en barbecho. Retorna plot_idx o -1."""
	if farm_idx < 0 or farm_idx >= farms.size(): return -1
	var plots: Array = farms[farm_idx].plots
	for i in plots.size():
		if plots[i].state == PlotState.FALLOW and not _is_reserved(farm_idx, i):
			return i
	return -1


func get_plot_needing_plant(farm_idx: int) -> int:
	"""Encontrar parcela arada sin sembrar. Retorna plot_idx o -1."""
	if farm_idx < 0 or farm_idx >= farms.size(): return -1
	var selected_crop: String = farms[farm_idx].selected_crop
	if selected_crop.is_empty(): return -1
	if seeds.get(selected_crop, 0) <= 0: return -1
	
	# Validar temporada
	if _gm and not CropDatabase.is_valid_season(selected_crop, _gm.season):
		return -1
	
	var plots: Array = farms[farm_idx].plots
	for i in plots.size():
		if plots[i].state == PlotState.TILLED:
			if plots[i].fertility >= MIN_FERTILITY_TO_PLANT and not _is_reserved(farm_idx, i):
				return i
	return -1


func get_plot_needing_clear(farm_idx: int) -> int:
	"""Encontrar parcela podrida que necesita limpieza."""
	if farm_idx < 0 or farm_idx >= farms.size(): return -1
	var plots: Array = farms[farm_idx].plots
	for i in plots.size():
		if plots[i].state == PlotState.ROTTEN and not _is_reserved(farm_idx, i):
			return i
	return -1


func get_plot_world_pos(farm_idx: int, plot_idx: int) -> Vector3:
	"""Posición mundo de una parcela."""
	var plot = _get_plot(farm_idx, plot_idx)
	if plot.is_empty(): return Vector3.ZERO
	return plot.world_pos


func get_farm_for_building(building) -> int:
	"""Encontrar farm_idx asociado a un building."""
	for i in farms.size():
		if farms[i].building_ref == building:
			return i
	return -1


func get_farm_info(farm_idx: int) -> Dictionary:
	"""Info de la granja para UI."""
	if farm_idx < 0 or farm_idx >= farms.size(): return {}
	var farm = farms[farm_idx]
	var total: int = farm.plots.size()
	var fallow: int = 0; var tilled: int = 0; var planted: int = 0
	var growing: int = 0; var ready_count: int = 0; var rotten: int = 0
	var avg_moisture: float = 0.0; var avg_fertility: float = 0.0
	
	for p in farm.plots:
		match p.state:
			PlotState.FALLOW: fallow += 1
			PlotState.TILLED: tilled += 1
			PlotState.PLANTED: planted += 1
			PlotState.GROWING: growing += 1
			PlotState.READY: ready_count += 1
			PlotState.ROTTEN: rotten += 1
		avg_moisture += p.moisture
		avg_fertility += p.fertility
	
	avg_moisture /= maxf(total, 1)
	avg_fertility /= maxf(total, 1)
	
	var selected: String = farm.selected_crop
	return {
		"farm_idx": farm_idx,
		"total_plots": total,
		"fallow": fallow, "tilled": tilled, "planted": planted,
		"growing": growing, "ready": ready_count, "rotten": rotten,
		"avg_moisture": int(avg_moisture),
		"avg_fertility": int(avg_fertility),
		"selected_crop": selected,
		"selected_crop_name": CropDatabase.get_crop_name(selected) if selected != "" else "Sin seleccionar",
		"selected_crop_icon": CropDatabase.get_crop_icon(selected) if selected != "" else "❓",
		"is_raining": is_raining_today(),
		"rain_hours": _get_rain_hours_info(),
	}


## ═══════════════════════════════════════════════════════════
##  EVENTOS DE TEMPORADA
## ═══════════════════════════════════════════════════════════

func _on_season_changed(new_season: int, _old_season: int) -> void:
	"""Alertas al cambio de estación."""
	if not _gm or farms.is_empty(): return
	
	var plantable: Array = CropDatabase.get_plantable_crops(new_season)
	if plantable.size() > 0:
		var names: String = ""
		for ct in plantable:
			var crop: Dictionary = CropDatabase.get_crop(ct)
			names += crop.get("icon", "") + crop.get("name", "") + " "
		_gm.game_notification.emit("🌱 Se pueden sembrar: %s" % names.strip_edges(), "info")
	else:
		_gm.game_notification.emit("❄️ Invierno — los cultivos no crecen", "warning")


## ═══════════════════════════════════════════════════════════
##  VISUALS UPDATE (dirty flag pattern)
## ═══════════════════════════════════════════════════════════

func _update_dirty_visuals() -> void:
	"""Solo actualizar parcelas que cambiaron de estado + LOD por distancia."""
	# SCALE-3: LOD para granjas por distancia a cámara
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	var cam_pos: Vector3 = cam.global_position if cam else Vector3.ZERO
	const FARM_LOD_HIDE_CROPS: float = 80.0  # > 80m: ocultar crops, solo suelo
	const FARM_LOD_INVISIBLE: float = 120.0  # > 120m: ocultar granja completa
	
	for farm in farms:
		var farm_node: Node3D = farm.node
		if not is_instance_valid(farm_node): continue
		
		# Distancia al farm
		var farm_dist: float = cam_pos.distance_to(farm_node.global_position) if cam else 0.0
		
		# LOD: invisible si muy lejos
		if farm_dist > FARM_LOD_INVISIBLE:
			if farm_node.visible:
				farm_node.visible = false
			continue
		elif not farm_node.visible:
			farm_node.visible = true
		
		var plots: Array = farm.plots
		var hide_crops: bool = farm_dist > FARM_LOD_HIDE_CROPS
		
		for i in plots.size():
			var plot_node: Node3D = farm_node.get_node_or_null("Plot_%d" % i)
			if not plot_node: continue
			
			# LOD: ocultar crops en distancia media
			var crop_vis: Node3D = plot_node.get_node_or_null("CropVisual")
			if crop_vis:
				crop_vis.visible = not hide_crops
			
			if not plots[i].dirty: continue
			if hide_crops: continue  # No gastar CPU en visuals ocultos
			plots[i].dirty = false
			FarmVisuals.update_plot_visual(plot_node, plots[i])
		
		# Actualizar label de granja (solo si visible y cerca)
		if farm_dist < FARM_LOD_HIDE_CROPS:
			var lbl: Label3D = farm_node.get_node_or_null("FarmLabel")
			if lbl:
				var info: Dictionary = get_farm_info(farm.farm_idx)
				var crop_name: String = info.get("selected_crop_name", "Sin seleccionar")
				lbl.text = "🌾 Granja — %s\n💧%d%% 🌿%d%%" % [
					crop_name, info.get("avg_moisture", 0), info.get("avg_fertility", 0)]


## ═══════════════════════════════════════════════════════════
##  RESERVAS DE PARCELAS (evitar que 2 granjeros trabajen la misma)
## ═══════════════════════════════════════════════════════════

func reserve_plot(farm_idx: int, plot_idx: int, villager: Node = null) -> void:
	"""Reservar una parcela para un granjero específico."""
	var key: String = "%d-%d" % [farm_idx, plot_idx]
	_reserved_plots[key] = {"villager": villager, "time": Time.get_ticks_msec()}

func unreserve_plot(farm_idx: int, plot_idx: int) -> void:
	"""Liberar reserva de una parcela."""
	var key: String = "%d-%d" % [farm_idx, plot_idx]
	_reserved_plots.erase(key)

func unreserve_all_for_villager(villager: Node) -> void:
	"""Liberar TODAS las reservas de un granjero (al morir, cambiar job, etc.)."""
	var to_erase: Array = []
	for key in _reserved_plots:
		var res: Dictionary = _reserved_plots[key]
		if res.get("villager") == villager:
			to_erase.append(key)
	for key in to_erase:
		_reserved_plots.erase(key)

func _is_reserved(farm_idx: int, plot_idx: int) -> bool:
	"""Verificar si una parcela está reservada (con timeout de 30s)."""
	var key: String = "%d-%d" % [farm_idx, plot_idx]
	if not _reserved_plots.has(key): return false
	var res: Dictionary = _reserved_plots[key]
	# Expirar reservas viejas (granjero murió o se quedó stuck)
	if Time.get_ticks_msec() - res.get("time", 0) > RESERVE_TIMEOUT_MS:
		_reserved_plots.erase(key)
		return false
	# Verificar que el villager siga vivo
	var v = res.get("villager")
	if v and not is_instance_valid(v):
		_reserved_plots.erase(key)
		return false
	return true


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _get_plot(farm_idx: int, plot_idx: int):
	if farm_idx < 0 or farm_idx >= farms.size(): return {}
	var plots: Array = farms[farm_idx].plots
	if plot_idx < 0 or plot_idx >= plots.size(): return {}
	return plots[plot_idx]


## ═══════════════════════════════════════════════════════════
##  SERIALIZACIÓN (Save/Load)
## ═══════════════════════════════════════════════════════════

func serialize() -> Dictionary:
	var farms_data: Array = []
	for farm in farms:
		var plots_data: Array = []
		for p in farm.plots:
			plots_data.append({
				"grid_x": p.grid_x,
				"grid_z": p.grid_z,
				"state": p.state,
				"crop_type": p.crop_type,
				"growth_day": p.growth_day,
				"moisture": p.moisture,
				"fertility": p.fertility,
				"days_ready": p.days_ready,
				"planted_season": p.planted_season,
				"planted_day": p.planted_day,
				"last_watered_day": p.last_watered_day,
				"last_crop_category": p.last_crop_category,
			})
		farms_data.append({
			"position": {"x": farm.position.x, "y": farm.position.y, "z": farm.position.z},
			"size_x": farm.size_x,
			"size_z": farm.size_z,
			"selected_crop": farm.selected_crop,
			"last_rotation_category": farm.last_rotation_category,
			"plots": plots_data,
		})
	return {
		"farms": farms_data,
		"seeds": seeds.duplicate(),
	}


func deserialize(data: Dictionary) -> void:
	_deserializing = true
	# Limpiar granjas existentes
	for farm in farms:
		var node = farm.node
		if is_instance_valid(node):
			node.queue_free()
	farms.clear()
	
	# Restaurar semillas
	seeds = data.get("seeds", CropDatabase.STARTING_SEEDS.duplicate())
	
	# Restaurar granjas
	var farms_data: Array = data.get("farms", [])
	var _svc2 = get_node_or_null("/root/Services")
	var bm = _svc2.building_manager if _svc2 else get_node_or_null("/root/Main/BuildingManager")
	
	for fd in farms_data:
		var pos_d: Dictionary = fd.get("position", {})
		var pos := Vector3(pos_d.get("x", 0), pos_d.get("y", 0), pos_d.get("z", 0))
		var size_x: int = fd.get("size_x", 4)
		var size_z: int = fd.get("size_z", 4)
		
		var farm_idx: int = farms.size()
		var farm := FarmInstance.new()
		farm.position = pos
		farm.size_x = size_x
		farm.size_z = size_z
		farm.spacing = PLOT_SPACING
		farm.selected_crop = fd.get("selected_crop", "")
		farm.last_rotation_category = fd.get("last_rotation_category", "")
		farm.farm_idx = farm_idx
		
		# Reconectar building_ref
		if bm:
			for b in bm.placed_buildings:
				if b.type == "farm" and b.active:
					if b.position.distance_to(pos) < 15.0:
						farm.building_ref = b
						break
		
		# Restaurar parcelas
		var plots_data: Array = fd.get("plots", [])
		var half_x: float = (size_x - 1) * PLOT_SPACING * 0.5
		var half_z: float = (size_z - 1) * PLOT_SPACING * 0.5
		
		for pd in plots_data:
			var gx: int = pd.get("grid_x", 0)
			var gz: int = pd.get("grid_z", 0)
			var local_pos := Vector3(
				gx * PLOT_SPACING - half_x,
				0,
				gz * PLOT_SPACING - half_z
			)
			var world_pos: Vector3 = pos + local_pos
			if _world and _world.has_method("get_height"):
				world_pos.y = _world.get_height(world_pos.x, world_pos.z)
				local_pos.y = world_pos.y - pos.y
			
			# Validar estado al deserializar
			var saved_state: int = pd.get("state", PlotState.FALLOW)
			if saved_state < 0 or saved_state > PlotState.ROTTEN:
				saved_state = PlotState.FALLOW
			
			var plot := FarmPlot.new()
			plot.grid_x = gx
			plot.grid_z = gz
			plot.world_pos = world_pos
			plot.local_pos = local_pos
			plot.state = saved_state
			plot.crop_type = pd.get("crop_type", "")
			plot.growth_day = pd.get("growth_day", 0)
			plot.moisture = clampi(pd.get("moisture", 50), 0, 100)
			plot.fertility = clampi(pd.get("fertility", 100), 0, 100)
			plot.days_ready = pd.get("days_ready", 0)
			plot.planted_season = pd.get("planted_season", -1)
			plot.planted_day = pd.get("planted_day", -1)
			plot.last_watered_day = pd.get("last_watered_day", -1)
			plot.last_crop_category = pd.get("last_crop_category", "")
			plot.dirty = true
			
			# Validar: si tiene cultivo pero estado es FALLOW, resetear
			if plot.crop_type != "" and plot.state == PlotState.FALLOW:
				plot.crop_type = ""
				plot.growth_day = 0
			
			farm.plots.append(plot)
		
		farms.append(farm)
		
		# Crear visual
		var farm_node: Node3D = FarmVisuals.create_farm_node(farm, _world)
		add_child(farm_node)
		farm.node = farm_node
	
	if OS.is_debug_build():
		print("[Farm] 🔄 Deserializado: %d granjas, semillas=%s" % [farms.size(), str(seeds)])
	_deserializing = false
