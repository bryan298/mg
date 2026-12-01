class_name SoundScape
extends Node
## Paisaje sonoro de Salmar (los sonidos salen de tools/audio/salmar_sonidos.py).
##
## Ambientes en bucle que se mezclan según lo que mira la cámara:
##   - mar: cuanto más agua hay alrededor del punto que mira la cámara;
##   - viento: sube con la altura de la cámara y con la tormenta;
##   - aves: de día, en primavera y verano (menos en otoño, nada en invierno ni con lluvia);
##   - grillos: de noche en la época cálida;
##   - lluvia: lo que diga WeatherSystem.
## Efectos 3D (se oyen desde donde ocurren): play_at("canon" | "campana" | "martillo" |
## "hacha" | "arbol_cae" | "pico" | "chapoteo", pos). Lo que pasa fuera del alcance de la
## cámara no suena, y un mismo sonido no se repite más de MAX_SAME_SOUND veces a la vez.
## Interfaz: play_ui("clic"). Dos buses propios (Ambiente, Efectos) bajo Master: el
## volumen general del menú sigue mandando.

const DIR := "res://assets/audio/salmar/"
const AMBIENTS: Array[String] = ["mar", "viento", "aves", "grillos", "lluvia"]
const MIX_INTERVAL: float = 0.25
const MAX_SAME_SOUND: int = 3

var _amb: Dictionary = {}        ## nombre → AudioStreamPlayer
var _target: Dictionary = {}     ## nombre → volumen lineal buscado
var _level: Dictionary = {}      ## nombre → volumen lineal actual
var _streams: Dictionary = {}
var _mix_timer: float = 0.0
var _pool: Array[AudioStreamPlayer3D] = []
var _ui: AudioStreamPlayer = null
var _world: Node = null

func _ready() -> void:
	add_to_group("soundscape")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg = get_node_or_null("/root/GraphicsConfig")
	if cfg and cfg.has_method("ensure_audio_buses"):
		cfg.ensure_audio_buses()   # crea Ambiente y Efectos con el volumen que eligió el jugador
	else:
		_ensure_bus("Ambiente", -4.0)
		_ensure_bus("Efectos", -2.0)
	for n in AMBIENTS:
		var st := _load(n, true)
		if st == null: continue
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Ambiente"
		p.volume_db = -80.0
		add_child(p)
		p.play(randf() * 5.0)
		_amb[n] = p
		_target[n] = 0.0
		_level[n] = 0.0
	_ui = AudioStreamPlayer.new()
	_ui.bus = "Efectos"
	add_child(_ui)
	for i in 8:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Efectos"
		p3.unit_size = 18.0
		p3.max_distance = 320.0
		add_child(p3)
		_pool.append(p3)

func _ensure_bus(bus_name: String, db: float) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0: return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, db)

func _load(n: String, loop: bool) -> AudioStream:
	if _streams.has(n): return _streams[n]
	var path := DIR + n + ".ogg"
	var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = loop
	_streams[n] = st
	return st

# ── Mezcla de ambientes ─────────────────────────────────────────────────────

func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.0001)
	_mix_timer -= real_delta
	if _mix_timer <= 0.0:
		_mix_timer = MIX_INTERVAL
		_compute_targets()
	for n in _amb:
		# 1,5 s para cruzar de un ambiente a otro
		_level[n] = move_toward(_level[n], _target[n], real_delta / 1.5)
		var p: AudioStreamPlayer = _amb[n]
		p.volume_db = linear_to_db(maxf(_level[n], 0.0001))

func _compute_targets() -> void:
	var cam := get_viewport().get_camera_3d()
	var gm = get_node_or_null("/root/GameManager3D")
	var weather = get_node_or_null("/root/Main/WeatherSystem")
	if _world == null:
		_world = get_tree().get_first_node_in_group("world")
	var hour: float = gm.get_precise_hour() if gm and gm.has_method("get_precise_hour") else 12.0
	var season: int = int(gm.season) if gm and "season" in gm else 0
	var rain: float = clampf(float(weather._rain_intensity), 0.0, 1.0) if weather and "_rain_intensity" in weather else 0.0
	var wind: float = 0.12
	if weather and "_wind_strength" in weather:
		wind = float(weather._wind_strength)

	var cam_h := 40.0
	var water := 0.3
	if cam:
		var focus: Vector3 = cam.global_position + (-cam.global_transform.basis.z) * 40.0
		if _world and _world.has_method("get_height"):
			cam_h = cam.global_position.y - _world.get_height(cam.global_position.x, cam.global_position.z)
			var sea: float = float(_world.get("sea_level")) if _world.get("sea_level") != null else 0.0
			var wet := 0
			for k in 12:
				var a := TAU * float(k) / 12.0
				var px := focus.x + cos(a) * 70.0
				var pz := focus.z + sin(a) * 70.0
				if _world.get_height(px, pz) < sea: wet += 1
			if _world.get_height(focus.x, focus.z) < sea: wet += 3
			water = float(wet) / 15.0
	var high := clampf((cam_h - 20.0) / 160.0, 0.0, 1.0)     # cámara alta: menos detalle, más viento

	var day := hour >= 5.5 and hour < 19.5
	var warm := 1.0 if season <= 1 else (0.45 if season == 2 else 0.0)
	_target["mar"] = clampf(0.15 + water * 0.85, 0.0, 1.0) * lerpf(1.0, 0.7, high)
	_target["viento"] = clampf(0.18 + high * 0.45 + clampf((wind - 0.12) / 0.43, 0.0, 1.0) * 0.5 + (0.25 if season == 3 else 0.0), 0.0, 1.0)
	_target["aves"] = (0.75 * warm if day else 0.0) * (1.0 - rain) * (1.0 - high * 0.8) * (1.0 - water * 0.6)
	var night := hour >= 20.5 or hour < 5.0
	_target["grillos"] = (0.55 * warm if night else 0.0) * (1.0 - rain) * (1.0 - high * 0.8)
	_target["lluvia"] = rain * 0.9

# ── Efectos ─────────────────────────────────────────────────────────────────

## Un efecto en un punto del mundo (se atenúa con la distancia a la cámara).
func play_at(sound: String, pos: Vector3, volume_db: float = 0.0, pitch_jitter: float = 0.08) -> void:
	var st := _load(sound, false)
	if st == null: return
	# Lejos de la cámara no se oiría: no ocupa una de las 8 voces.
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(pos) > _pool[0].max_distance * 0.85:
		return
	# Con muchos leñadores a la vez, a lo sumo 3 hachazos sonando: el resto es ruido.
	var same := 0
	var p: AudioStreamPlayer3D = null
	for c in _pool:
		if c.playing:
			if c.stream == st: same += 1
		elif p == null:
			p = c
	if same >= MAX_SAME_SOUND: return
	if p == null: p = _pool[0]
	p.stream = st
	p.global_position = pos
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

func play_ui(sound: String, volume_db: float = -6.0) -> void:
	var st := _load(sound, false)
	if st == null or _ui == null: return
	_ui.stream = st
	_ui.volume_db = volume_db
	_ui.play()

## Atajo para el resto del juego: SoundScape.at(self, "canon", pos)
static func at(from: Node, sound: String, pos: Vector3, volume_db: float = 0.0) -> void:
	if from == null or not from.is_inside_tree(): return
	var s = from.get_tree().get_first_node_in_group("soundscape")
	if s: s.play_at(sound, pos, volume_db)

static func ui(from: Node, sound: String) -> void:
	if from == null or not from.is_inside_tree(): return
	var s = from.get_tree().get_first_node_in_group("soundscape")
	if s: s.play_ui(sound)
