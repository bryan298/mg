class_name WorldEvents
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Eventos que pasan solos (biblia de diseño, sección 4)
## ═══════════════════════════════════════════════════════════════════════════
##  Se tiran una vez por día de juego:
##  · Marea viva — cada 14 días (luna llena) la marea sube y baja un 60 % más.
##    La campana avisa el día anterior.
##  · Ballena varada — en primavera, a veces: carne y aceite para los faros.
##  · Mercader de paso — con un faro encendido: ofrece un cristal de sal-de-luz
##    a cambio de comida o madera (decisión).
##  · Incendio forestal — en verano, con tormenta: se queman árboles cerca.
##  · Mensaje en una botella — después de explorar: revela uno de los dos faros
##    perdidos en la Bruma, en un cayo lejano.
## ═══════════════════════════════════════════════════════════════════════════

const SPRING_TIDE_EVERY_DAYS: int = 14
const SPRING_TIDE_MULT: float = 1.6
const WHALE_CHANCE: float = 0.06
const MERCHANT_CHANCE: float = 0.07
const FIRE_CHANCE: float = 0.05
const BOTTLE_CHANCE: float = 0.05

var _gm: Node = null
var _rng := RandomNumberGenerator.new()
var events_seen: Dictionary = {}

func _ready() -> void:
	add_to_group("world_events")
	_rng.randomize()
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

func _svc(): return get_node_or_null("/root/Services")

func _on_day_changed(day: int) -> void:
	_spring_tide(day)
	var season: int = int(_gm.season) if _gm else 0
	if season == 0 and _rng.randf() < WHALE_CHANCE: _whale()
	if _faro_lit() and _rng.randf() < MERCHANT_CHANCE: _merchant()
	if season == 1 and _raining() and _rng.randf() < FIRE_CHANCE: _forest_fire()
	if events_seen.get("explored", false) and _rng.randf() < BOTTLE_CHANCE: _bottle()

# ── Marea viva ─────────────────────────────────────────────────────────────

func _spring_tide(day: int) -> void:
	var tide = get_tree().get_first_node_in_group("tide_system")
	if tide == null: return
	var phase: int = day % SPRING_TIDE_EVERY_DAYS
	tide.spring_tide_mult = SPRING_TIDE_MULT if phase == 0 else 1.0
	if phase == SPRING_TIDE_EVERY_DAYS - 1:
		_gm.game_notification.emit("🔔🌕 Mañana hay luna llena: marea viva. Mové lo que esté en la orilla.", "warning")
	elif phase == 0:
		_gm.game_notification.emit("🌕 Marea viva: el mar sube y baja más que nunca hoy.", "warning")

# ── Ballena varada ─────────────────────────────────────────────────────────

func _whale() -> void:
	var main := get_tree().current_scene
	var svc = _svc()
	var world = svc.world_generator if svc else null
	if main == null or world == null or not main.has_method("create_pile"): return
	var c: Vector3 = world.get_center()
	var pos := c
	for i in range(36):
		var ang := TAU * i / 36.0
		for r in [60.0, 90.0, 120.0, 150.0]:
			var p := Vector3(c.x + cos(ang) * r, 0.0, c.z + sin(ang) * r)
			if not world.is_water_at(p.x, p.z) and world.is_water_at(p.x + cos(ang) * 6.0, p.z + sin(ang) * 6.0):
				pos = p
				break
		if pos != c: break
	main.create_pile("🐋", "raw_meat", 40, pos)
	main.create_pile("🛢️", "whale_oil", 12, pos + Vector3(2.5, 0, 0))
	events_seen["whale"] = true
	_gm.game_notification.emit("🐋 Una ballena varó en la playa: carne y aceite. El aceite sirve para encender faros.", "success")

# ── Mercader de paso ───────────────────────────────────────────────────────

func _merchant() -> void:
	var opts: Array = []
	if _gm.has_resources({"smoked_meat": 40}):
		opts.append({"label": "Pagar con 40 de carne ahumada", "hint": "Recibís 1 cristal de sal-de-luz.",
			"action": func(): _pay({"smoked_meat": 40})})
	if _gm.has_resources({"bread": 40}):
		opts.append({"label": "Pagar con 40 de pan", "hint": "Recibís 1 cristal de sal-de-luz.",
			"action": func(): _pay({"bread": 40})})
	if _gm.has_resources({"wood": 60}):
		opts.append({"label": "Pagar con 60 de madera", "hint": "Recibís 1 cristal de sal-de-luz.",
			"action": func(): _pay({"wood": 60})})
	opts.append({"label": "No comerciar", "hint": "El barco sigue viaje.", "action": func(): pass})
	if opts.size() == 1:
		return  # no hay con qué pagar: el mercader ni ancla
	# Sin pantalla se elige la primera opción: para que las pruebas no gasten, la
	# primera opción real va después de "No comerciar" solo en modo sin pantalla.
	if DisplayServer.get_name() == "headless":
		opts.push_front(opts.pop_back())
	DecisionDialog.ask(get_tree(), "Un mercante de la Liga del Manglar",
		"Vio la luz del faro y echó el ancla. Trae un cristal de sal-de-luz envuelto en lana y quiere algo a cambio.",
		opts, "Capitana Noa, de la Liga del Manglar")

func _pay(cost: Dictionary) -> void:
	for r in cost:
		if not _gm.spend_resource(r, int(cost[r])): return
	var left: int = _gm.add_resource("sal_de_luz", 1)
	if left > 0:
		var main := get_tree().current_scene
		var svc = _svc()
		if main and main.has_method("create_pile") and svc and svc.world_generator:
			main.create_pile("✨", "sal_de_luz", left, svc.world_generator.get_center() + Vector3(5, 0, 5))
	_gm.game_notification.emit("✨ Trato hecho: un cristal de sal-de-luz más para la aldea.", "success")

# ── Incendio forestal ──────────────────────────────────────────────────────

func _forest_fire() -> void:
	var svc = _svc()
	var tm = svc.tree_manager if svc else null
	var world = svc.world_generator if svc else null
	if tm == null or world == null or not "trees" in tm: return
	var c: Vector3 = world.get_center()
	var ang := _rng.randf() * TAU
	var r := _rng.randf_range(40.0, 90.0)
	var focus := Vector3(c.x + cos(ang) * r, 0.0, c.z + sin(ang) * r)
	var burned := 0
	for i in tm.trees.size():
		if burned >= 25: break
		var t: Dictionary = tm.trees[i]
		if t.get("status", "") != "alive": continue
		if Vector2(t.position.x, t.position.z).distance_to(Vector2(focus.x, focus.z)) > 12.0: continue
		if is_instance_valid(t.get("mm_node")):
			t.mm_node.multimesh.set_instance_transform(t.mm_instance, Transform3D(Basis().scaled(Vector3.ONE * 0.01), t.position))
		t.status = "dead"
		if tm.has_method("_update_grid_for_tree"):
			tm._update_grid_for_tree(i, false)
		burned += 1
	if burned > 0:
		events_seen["fire"] = true
		_gm.game_notification.emit("🔥 Un rayo incendió el bosque: se quemaron %d árboles." % burned, "danger")

# ── Mensaje en una botella ─────────────────────────────────────────────────

func _bottle() -> void:
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	if ls == null or not ls.has_method("reveal_lost_faro"): return
	var svc = _svc()
	var world = svc.world_generator if svc else null
	if world == null or not "_island_gen" in world or world._island_gen == null: return
	var cays: Array = world._island_gen.cay_islands if "cay_islands" in world._island_gen else []
	if cays.is_empty(): return
	var ws: float = world.world_size * 2.0
	var cay: Dictionary = cays[_rng.randi() % cays.size()]
	var cc: Vector2 = cay.get("center", Vector2(0.5, 0.5))
	if ls.reveal_lost_faro(Vector3(cc.x * ws, 0.0, cc.y * ws)):
		events_seen["bottle"] = true

# ── Utilidades ─────────────────────────────────────────────────────────────

func _faro_lit() -> bool:
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	return ls != null and ls.lit_count() > 0

func _raining() -> bool:
	var svc = _svc()
	var ws = svc.weather_system if svc else null
	if ws == null: ws = get_node_or_null("/root/Main/WeatherSystem")
	return ws != null and bool(ws.get("is_raining"))

func mark_explored() -> void:
	events_seen["explored"] = true

func serialize() -> Dictionary:
	return {"seen": events_seen}

func deserialize(data: Dictionary) -> void:
	events_seen = data.get("seen", {})
