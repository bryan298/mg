class_name MusicManager
extends Node
## Ejecuta lo que decide MusicDirector: dos reproductores en el bus "Musica" para
## pasar de una pieza a otra con fundido cruzado. Los temas salen de
## tools/audio/salmar_musica.py (assets/audio/salmar/musica/).
##
## La amenaza se lee del juego: velas negras avisadas (hasta que zarpan y unos
## minutos más), barcos enemigos en el mar y la alarma de la aldea.

const DIR := "res://assets/audio/salmar/musica/"
const RAID_WARNING_HOLD := 240.0     ## s reales de tensión desde el aviso de velas negras

var director: MusicDirector
var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _fade_tw: Array = [null, null]
var _streams: Dictionary = {}
var _warned_until: float = 0.0
var _clock: float = 0.0
var _finished: bool = false

func _ready() -> void:
	add_to_group("music_manager")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg = get_node_or_null("/root/GraphicsConfig")
	if cfg and cfg.has_method("ensure_audio_buses"):
		cfg.ensure_audio_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musica" if AudioServer.get_bus_index("Musica") >= 0 else "Master"
		p.volume_db = -80.0
		p.finished.connect(_on_finished.bind(i))
		add_child(p)
		_players.append(p)
	director = MusicDirector.new()
	var bm = get_node_or_null("/root/Main/BoatManager")
	if bm and bm.has_signal("raid_warned"):
		bm.raid_warned.connect(func(_id): _warned_until = _clock + RAID_WARNING_HOLD)

func _load(track: String, loop: bool) -> AudioStream:
	if _streams.has(track): return _streams[track]
	var st: AudioStream = null
	for ext in [".ogg", ".wav"]:
		if ResourceLoader.exists(DIR + track + ext):
			st = load(DIR + track + ext)
			break
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = loop
	elif st is AudioStreamWAV:
		st = st.duplicate()
		var w := st as AudioStreamWAV
		if loop:
			# El bucle termina justo en la última muestra: sin costura.
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(round(w.get_length() * w.mix_rate))
		else:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_streams[track] = st
	return st

func _on_finished(i: int) -> void:
	if i == _active:
		_finished = true

func has_threat() -> bool:
	if _clock < _warned_until: return true
	var bm = get_node_or_null("/root/Main/BoatManager")
	if bm and bm.has_method("get_enemy_boats") and not bm.get_enemy_boats().is_empty():
		return true
	var alarm = get_node_or_null("/root/Main/AlarmSystem")
	return alarm != null and "is_alarm_active" in alarm and alarm.is_alarm_active

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	_clock += real
	var gm = get_node_or_null("/root/GameManager3D")
	var season: int = int(gm.season) if gm and "season" in gm else 0
	var cmds := director.tick(real, season, has_threat(), _finished)
	_finished = false
	for c in cmds:
		if c.cmd == "play":
			_play(String(c.track), float(c.fade), bool(c.loop))
		elif c.cmd == "stop":
			_fade(_active, -80.0, float(c.fade), true)

func _play(track: String, fade: float, loop: bool) -> void:
	var st := _load(track, loop)
	if st == null: return
	var old := _active
	_active = 1 - _active
	var p := _players[_active]
	p.stream = st
	p.volume_db = -60.0
	p.play()
	_fade(_active, 0.0, fade, false)
	if _players[old].playing:
		_fade(old, -80.0, fade, true)

func _fade(i: int, to_db: float, seconds: float, stop_after: bool) -> void:
	if _fade_tw[i] and (_fade_tw[i] as Tween).is_valid():
		(_fade_tw[i] as Tween).kill()
	var tw := create_tween()
	tw.set_ignore_time_scale(true)            # la pausa (time_scale casi 0) no congela el fundido
	tw.tween_property(_players[i], "volume_db", to_db, seconds).set_trans(Tween.TRANS_SINE)
	if stop_after:
		var p := _players[i]
		tw.tween_callback(p.stop)
	_fade_tw[i] = tw

## Para depurar y para las sondas: qué suena ahora.
func now_playing() -> String:
	var p := _players[_active]
	return director.current if p.playing else ""
