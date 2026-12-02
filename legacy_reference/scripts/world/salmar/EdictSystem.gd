class_name EdictSystem
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Edictos (biblia de diseño, pilar 5: control indirecto)
## ═══════════════════════════════════════════════════════════════════════════
##  No se mueve a los aldeanos uno por uno: se firman edictos que inclinan la
##  balanza entre productividad, ánimo y seguridad.
##   · Raciones escasas / normales / abundantes: cuánta comida gasta cada comida
##     (−25 % / igual / +25 %) contra el ánimo (−8 / 0 / +6).
##   · Jornada larga: una hora más de trabajo por día (hasta las 19; la hora antes
##     de dormir queda para abastecer la casa) · ánimo −4.
##   · Toque de queda en la Bruma: a casa a las 17; la fiebre nocturna baja a un
##     cuarto · ánimo −3.
##   · Fiesta de la cosecha: una vez por año, en otoño; cuesta 2 comidas por
##     persona y da +12 de ánimo durante dos días.
##   · Leva: cada cuartel arma el doble de milicianos; la instrucción le quita una
##     hora de trabajo a cada día · ánimo −3. Una vez firmada NO se puede levantar
##     durante un año (biblia: «algunos no se pueden revocar»).
##  Cada edicto se puede cambiar una vez por día (sin ir y venir).
##  El ánimo se aplica con los buffs del C++ (add_mood_buff), renovados cada minuto
##  con duración corta: un cambio se nota en un par de minutos.
## ═══════════════════════════════════════════════════════════════════════════

static var current: EdictSystem = null

const RATIONS: Array[String] = ["escasas", "normales", "abundantes"]
const RATION_MOOD: Dictionary = {"escasas": -8.0, "normales": 0.0, "abundantes": 6.0}
const LONG_DAY_MOOD: float = -4.0
const LONG_DAY_EXTRA_HOURS: float = 1.0
const CURFEW_HOUR: float = 17.0
const CURFEW_MOOD: float = -3.0
const FESTIVAL_MOOD: float = 12.0
const FESTIVAL_FOOD_PER_PERSON: int = 2
const FESTIVAL_DURATION: float = 2.0 * 370.0
const AUTUMN: int = 2
const LEVY_MOOD: float = -3.0
const LEVY_DRILL_HOURS: float = 1.0
const LEVY_SLOT_MULT: int = 2
const LEVY_LOCK_DAYS: int = 28
const BUFF_REFRESH: float = 60.0
const BUFF_DURATION: float = 130.0

var rations: String = "normales"
var long_day: bool = false
var curfew: bool = false
var festival_year: int = -1
var levy: bool = false
var levy_day: int = -1             ## día en que se firmó la leva
var _changed_day: Dictionary = {}     ## edicto → día en que se cambió
var _meal_counter: int = 0
var _buff_t: float = 0.0
var _gm: Node = null
var _ui_box: VBoxContainer = null

func _ready() -> void:
	current = self
	add_to_group("edicts")
	_gm = get_node_or_null("/root/GameManager3D")

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Unidades de comida que gasta una comida. Las raciones escasas se saltean una de
## cada cuatro y las abundantes cobran doble una de cada cuatro (±25 % en promedio).
static func meal_units(r: String, counter: int) -> int:
	var fourth := counter % 4 == 3
	match r:
		"escasas": return 0 if fourth else 1
		"abundantes": return 2 if fourth else 1
	return 1

static func work_end_for(base: float, long: bool, cur: bool, lev: bool = false) -> float:
	var e := base
	if long: e += LONG_DAY_EXTRA_HOURS
	if lev: e -= LEVY_DRILL_HOURS
	if cur: e = minf(e, CURFEW_HOUR)
	return e

static func fever_mult_for(cur: bool) -> float:
	return 0.25 if cur else 1.0

static func mood_buffs_for(r: String, long: bool, cur: bool, lev: bool = false) -> Dictionary:
	var out: Dictionary = {}
	if lev: out["edicto_leva"] = LEVY_MOOD
	var rm: float = RATION_MOOD.get(r, 0.0)
	if rm != 0.0: out["edicto_raciones_" + r] = rm
	if long: out["edicto_jornada_larga"] = LONG_DAY_MOOD
	if cur: out["edicto_toque_de_queda"] = CURFEW_MOOD
	return out

## La leva se puede levantar recién a un año de firmada.
static func levy_unlock_day(signed_day: int) -> int:
	return signed_day + LEVY_LOCK_DAYS

static func can_lift_levy(signed_day: int, today: int) -> bool:
	return today >= levy_unlock_day(signed_day)

static func can_celebrate(season: int, year: int, last_year: int) -> bool:
	return season == AUTUMN and year != last_year

## Saca de la lista de buffs del C++ los de edictos que ya no rigen (así un edicto
## levantado deja de pesar enseguida, sin esperar a que se venza su buff).
static func strip_stale(buffs: Array, keep: Dictionary) -> Array:
	var out: Array = []
	for b in buffs:
		var nm := String(b.get("name", ""))
		if nm.begins_with("edicto_") and not keep.has(nm): continue
		out.append(b)
	return out

## Atajos para los demás sistemas: sin edictos (pruebas, escenas sueltas) todo
## queda como antes.
static func meal_units_now() -> int:
	return current.meal_cost() if current else 1

static func work_end_now(base: float) -> float:
	return current.work_end(base) if current else base

static func fever_mult_now() -> float:
	return current.fever_mult() if current else 1.0

## Multiplica los lugares de milicia de los cuarteles (AlarmSystem, VillagerCombat).
static func militia_slot_mult_now() -> int:
	return LEVY_SLOT_MULT if current and current.levy else 1

# ── Lo que consultan los demás sistemas ─────────────────────────────────────

func meal_cost() -> int:
	_meal_counter += 1
	return meal_units(rations, _meal_counter)

func work_end(base: float) -> float:
	return work_end_for(base, long_day, curfew, levy)

func fever_mult() -> float:
	return fever_mult_for(curfew)

# ── Cambiar edictos ─────────────────────────────────────────────────────────

func _day() -> int:
	return int(_gm.day) if _gm else 0

func _year() -> int:
	return (_day() - 1) / 28

func can_change(edict: String) -> bool:
	# Algunos edictos se firman recién desde Aldea (SettlementTiers)
	if not SettlementTiers.can_sign(edict): return false
	return int(_changed_day.get(edict, -99)) != _day()

## "  🔒 desde Aldea" si el nivel del asentamiento todavía no alcanza.
func _tier_lock(edict: String) -> String:
	if SettlementTiers.can_sign(edict): return ""
	return "  (se firma desde %s)" % SettlementTiers.tier_name(SettlementTiers.tier_of_edict(edict))

func _mark(edict: String, msg: String) -> void:
	_changed_day[edict] = _day()
	Chronicle.write("edicto", msg)
	_apply_buffs()
	if _gm: _gm.game_notification.emit("📜 " + msg, "info")
	refresh_ui()

func set_rations(r: String) -> bool:
	if r == rations or not r in RATIONS or not can_change("raciones"): return false
	rations = r
	var txt := {"escasas": "Raciones escasas: se come un 25 % menos y el ánimo baja.",
		"normales": "Raciones normales.", "abundantes": "Raciones abundantes: se come un 25 % más y el ánimo sube."}
	_mark("raciones", txt[r])
	return true

func set_levy(on: bool) -> bool:
	if on == levy or not can_change("leva"): return false
	if not on and not can_lift_levy(levy_day, _day()):
		if _gm:
			_gm.game_notification.emit("🔒 La leva no se puede levantar hasta el %s." % Chronicle.date_label(levy_unlock_day(levy_day)), "warning")
		return false
	levy = on
	if on:
		levy_day = _day()
		if not _has_barracks() and _gm:
			_gm.game_notification.emit("🏰 Sin cuartel la leva no arma a nadie: construí uno.", "warning")
	_mark("leva", ("Leva: cada cuartel arma el doble de milicianos y la instrucción le quita una hora al día de trabajo. No se puede levantar en un año."
		if on else "Se levanta la leva: los milicianos vuelven a ser solo los del cuartel."))
	return true

func set_long_day(on: bool) -> bool:
	if on == long_day or not can_change("jornada"): return false
	long_day = on
	_mark("jornada", "Jornada larga: una hora más de trabajo cada día." if on else "Se vuelve a la jornada de siempre.")
	return true

func set_curfew(on: bool) -> bool:
	if on == curfew or not can_change("queda"): return false
	curfew = on
	_mark("queda", "Toque de queda en la Bruma: a casa a las 17." if on else "Se levanta el toque de queda.")
	return true

func celebrate() -> bool:
	if _gm == null: return false
	if not can_celebrate(int(_gm.season), _year(), festival_year): return false
	if not SettlementTiers.can_sign("fiesta"): return false
	var vm = _vm()
	var pop: int = vm.villagers.size() if vm else 0
	var cost: int = pop * FESTIVAL_FOOD_PER_PERSON
	if not _spend_food(cost):
		_gm.game_notification.emit("📜 Para la fiesta hacen falta %d comidas en el granero." % cost, "warning")
		return false
	festival_year = _year()
	Chronicle.write("fiesta", "Fiesta de la cosecha: %d comidas en la mesa larga." % cost)
	if Bonds.current: Bonds.current.reconcile_all()   # en la fiesta se hacen las paces
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_alive:
				v.needs.add_mood_buff("fiesta_cosecha", FESTIVAL_MOOD, FESTIVAL_DURATION)
	_gm.game_notification.emit("🎉 ¡Fiesta de la cosecha! %d comidas para la mesa larga: dos días de buen ánimo." % cost, "success")
	refresh_ui()
	return true

## Gasta comida de los graneros y el campamento (no de las casas).
func _spend_food(amount: int) -> bool:
	if not is_inside_tree(): return false
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else null
	if bm == null: return false
	var stores: Array = []
	var have := 0
	for b in bm.placed_buildings:
		if b.active and b.type in ["granary", "camp"]:
			stores.append(b)
			for k in b.stored:
				if k in ResourceManager.FOOD_TYPES: have += int(b.stored[k])
	if have < amount: return false
	var left := amount
	for b in stores:
		for k in b.stored.keys():
			if left <= 0: break
			if not k in ResourceManager.FOOD_TYPES: continue
			var take: int = mini(int(b.stored[k]), left)
			b.stored[k] = int(b.stored[k]) - take
			left -= take
	_gm.recalc_resources()
	return true

func _has_barracks() -> bool:
	if not is_inside_tree(): return false
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else null
	if bm == null: return false
	for b in bm.placed_buildings:
		if b.type == "barracks" and b.active: return true
	return false

func _vm():
	if not is_inside_tree(): return null
	var svc = get_node_or_null("/root/Services")
	return svc.villager_manager if svc else null

# ── Ánimo ───────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	# delta ya viene escalado por la velocidad del juego (Engine.time_scale), igual
	# que el tick de las necesidades: el buff se renueva en el mismo tiempo en que se gasta.
	_buff_t -= delta
	if _buff_t <= 0.0:
		_buff_t = BUFF_REFRESH
		_apply_buffs()

func _apply_buffs() -> void:
	var vm = _vm()
	if vm == null or not "villagers" in vm: return
	var buffs := mood_buffs_for(rations, long_day, curfew, levy)
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		var n = v.needs
		var cleaned := strip_stale(n.mood_buffs, buffs)
		if cleaned.size() != n.mood_buffs.size():
			n.mood_buffs = cleaned
		for name in buffs:
			n.add_mood_buff(name, buffs[name], BUFF_DURATION)

# ── Interfaz (dentro del Consejo, tecla K) ──────────────────────────────────

func build_ui(parent: VBoxContainer) -> void:
	var head := Label.new()
	head.text = "Edictos"
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Color(0.95, 0.66, 0.23))
	parent.add_child(head)
	_ui_box = VBoxContainer.new()
	_ui_box.add_theme_constant_override("separation", 6)
	parent.add_child(_ui_box)
	refresh_ui()

func _btn(text: String, on: bool, enabled: bool, cb: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.text = UIStyle.plain(text)
	b.set_pressed_no_signal(on)
	b.disabled = not enabled
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_toggle(b)
	if text.length() > 20:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(390, 0)
	b.pressed.connect(cb)
	return b

func refresh_ui() -> void:
	if _ui_box == null or not is_instance_valid(_ui_box): return
	for c in _ui_box.get_children():
		c.queue_free()
	# Raciones
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var lbl := Label.new()
	lbl.text = "🍞 Raciones"
	lbl.custom_minimum_size.x = 110
	row.add_child(lbl)
	var tips := {"escasas": "Se come un 25 % menos · ánimo −8", "normales": "Lo de siempre", "abundantes": "Se come un 25 % más · ánimo +6"}
	for r in RATIONS:
		var rr: String = r
		row.add_child(_btn(r.capitalize(), rations == r, can_change("raciones") or rations == r, func(): set_rations(rr), tips[r]))
	_ui_box.add_child(row)
	_ui_box.add_child(_btn("⏰ Jornada larga — una hora más de trabajo por día (ánimo −4)" + _tier_lock("jornada"), long_day, can_change("jornada"), func(): set_long_day(not long_day)))
	_ui_box.add_child(_btn("🌫 Toque de queda en la Bruma — a casa a las 17 (fiebre de noche −75 % · ánimo −3)" + _tier_lock("queda"), curfew, can_change("queda"), func(): set_curfew(not curfew)))
	var levy_txt := "⚔ Leva — cada cuartel arma el doble de milicianos; una hora menos de trabajo por la instrucción (ánimo −3). No se puede levantar en un año." + _tier_lock("leva")
	var levy_ok := can_change("leva")
	if levy and not can_lift_levy(levy_day, _day()):
		levy_txt = "Leva firmada: no se puede levantar hasta el %s" % Chronicle.date_label(levy_unlock_day(levy_day))
		levy_ok = false
	_ui_box.add_child(_btn(levy_txt, levy, levy_ok, func(): set_levy(not levy)))
	var season: int = int(_gm.season) if _gm else 0
	var can_fest := can_celebrate(season, _year(), festival_year) and SettlementTiers.can_sign("fiesta")
	var fest_txt := "🎉 Fiesta de la cosecha — 2 comidas por persona · ánimo +12 por dos días" + _tier_lock("fiesta")
	if not can_fest and SettlementTiers.can_sign("fiesta"):
		fest_txt += "  (solo en otoño, una vez por año)" if festival_year != _year() else "  (ya se hizo este año)"
	var fb := _btn(fest_txt, false, can_fest, func(): celebrate())
	fb.toggle_mode = false
	_ui_box.add_child(fb)
	var note := Label.new()
	note.text = "Cada edicto se puede cambiar una vez por día: lo apagado en gris se vuelve a poder mañana."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 390
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Color(0.6, 0.65, 0.65))
	_ui_box.add_child(note)

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"rations": rations, "long_day": long_day, "curfew": curfew, "festival_year": festival_year,
		"levy": levy, "levy_day": levy_day}

func deserialize(d: Dictionary) -> void:
	rations = String(d.get("rations", "normales"))
	long_day = bool(d.get("long_day", false))
	levy = bool(d.get("levy", false))
	levy_day = int(d.get("levy_day", -1))
	curfew = bool(d.get("curfew", false))
	festival_year = int(d.get("festival_year", -1))
	_apply_buffs()
	refresh_ui()
