class_name SaveFlow
extends Node
## Guardar y cargar la partida: el nodo "Partidas" de la escena principal.
##
## Cada sistema con estado se anota con `add(clave, objeto)` al armarse; el objeto tiene
## `save_state() -> Dictionary` y `load_state(d: Dictionary)`. Guardar junta las secciones
## en ese orden (SaveGame) y las escribe (SaveStore). Cargar NO aplica nada en caliente:
## deja la partida en `Game.pending_load` y recarga la escena; main.gd arma el mundo con la
## semilla guardada, anota los sistemas y recién ahí llama a `restore` (el único camino de
## carga, ver docs/ARQUITECTURA.md, "Guardar y cargar").
##
## Teclas: F5 guarda en "rapido", F9 la carga. Autoguardado en "auto" al empezar cada día,
## solo con el mundo listo y el reloj andando (este nodo vive solo dentro de la partida:
## en el menú no puede autoguardar nada).

const MAIN_SCENE := "res://src/main/main.tscn"
const QUICK_SLOT := "rapido"
const AUTO_SLOT := "auto"

var world_ready := false
var play_seconds := 0.0              ## tiempo real jugado en esta partida (se guarda)
var autosave_enabled := true
var _sections: Array = []            ## [[clave, objeto]], en el orden en que se cargan
var _world: Dictionary = {}          ## semilla, versión del generador y huellas (SaveGame.world_info)
var _last_us := 0

func _ready() -> void:
	_last_us = Time.get_ticks_usec()
	Events.world_ready.connect(func(): world_ready = true)
	Clock.day_changed.connect(_on_day_changed)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if Clock.running: play_seconds += minf((now - _last_us) / 1_000_000.0, 0.25)
	_last_us = now

## Anota un sistema con estado. `obj` tiene save_state() y load_state(d).
func add(key: String, obj: Object) -> void:
	assert(obj.has_method("save_state") and obj.has_method("load_state"), "a '%s' le falta save_state/load_state" % key)
	for s in _sections: assert(s[0] != key, "clave repetida: " + key)
	_sections.append([key, obj])

func keys() -> Array:
	return _sections.map(func(s): return s[0])

## Lo que se guarda del mundo (lo arma main.gd con SaveGame.world_info).
func set_world(info: Dictionary) -> void:
	_world = info

## La partida de ahora, como diccionario (sin escribirla).
func snapshot() -> Dictionary:
	var sections := {}
	for s in _sections: sections[s[0]] = (s[1] as Object).call("save_state")
	return SaveGame.build(sections, _world, Clock.day, Clock.hour, play_seconds)

## Guarda en una ranura: {ok, error}.
func save_to(slot: String) -> Dictionary:
	if _world.is_empty():
		return _report(slot, false, "el mundo todavía no está armado")
	var err := SaveStore.write(slot, SaveGame.to_text(snapshot()))
	if err != OK:
		return _report(slot, false, "no se pudo escribir (%s)" % error_string(err))
	Events.game_saved.emit(slot)
	return _report(slot, true, "")

## Carga una ranura: revisa que se pueda leer y, si se puede, recarga la escena con ella.
## {ok, error, from_backup}.
func load_from(slot: String) -> Dictionary:
	var r := SaveStore.read(slot)
	if not r.ok:
		Events.say("No se pudo cargar la partida: %s." % r.error, "danger")
		print("[Partidas] no se cargó '%s': %s" % [slot, r.error])
		return r
	Game.pending_load = {"data": r.data, "slot": slot, "from_backup": r.from_backup, "main_error": r.error if r.from_backup else ""}
	get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)
	return r

## Pone cada sistema anotado como estaba en la partida. Devuelve los avisos para el jugador
## (el mundo salió distinto, se usó el respaldo). Lo que la partida no trae (un sistema que
## llegó después de guardarla) queda como en una partida nueva: va en `missing`, sin avisar.
func restore(pending: Dictionary) -> Dictionary:
	var data: Dictionary = pending.get("data", {})
	var warnings: Array[String] = SaveGame.check_world(data.get("mundo", {}), _world)
	if pending.get("from_backup", false):
		warnings.push_front("La partida %s: se cargó la que estaba guardada antes." % pending.get("main_error", "no se pudo leer"))
	var secs: Dictionary = data.get("secciones", {})
	var missing: Array[String] = []
	for s in _sections:
		if secs.get(s[0]) is Dictionary: (s[1] as Object).call("load_state", secs[s[0]])
		else: missing.append(s[0])
	play_seconds = SaveGame.num(data.get("resumen", {}), "jugado_s", 0.0)
	return {"warnings": warnings, "missing": missing}

## ¿Toca autoguardar? (puro): al cambiar de día, con el mundo listo, el reloj andando y el
## autoguardado prendido.
static func should_autosave(enabled: bool, ready: bool, running: bool, speed: float) -> bool:
	return enabled and ready and running and speed > 0.0

func _on_day_changed(_day: int) -> void:
	if should_autosave(autosave_enabled, world_ready, Clock.running, Clock.speed):
		save_to(AUTO_SLOT)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.keycode == KEY_F5:
		save_to(QUICK_SLOT)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F9:
		load_from(QUICK_SLOT)
		get_viewport().set_input_as_handled()

func _report(slot: String, ok: bool, why: String) -> Dictionary:
	if ok:
		print("[Partidas] guardada en '%s' (%s)" % [slot, SaveStore.path_of(slot)])
		if slot != AUTO_SLOT: Events.say("Partida guardada.", "success")
	else:
		print("[Partidas] no se guardó '%s': %s" % [slot, why])
		Events.say("No se pudo guardar la partida: %s." % why, "danger")
	return {"ok": ok, "error": why}
