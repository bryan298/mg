class_name Army
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Ejército en compañías (SALMAR_GUERRA.md, fase 2; como Manor Lords)
## ═══════════════════════════════════════════════════════════════════════════
##  Antes la milicia existía solo mientras sonaba la alarma: aldeanos al azar que
##  peleaban cada uno por su cuenta alrededor de un único estandarte. Ahora:
##  · Compañías con sus miembros fijos: lanceros y arqueros (milicia: trabajan en
##    la aldea hasta que se los convoca) y espadachines del séquito (élite, se
##    pagan con oro cada día).
##  · Convocadas, forman detrás de su estandarte en formación cerrada o abierta y
##    con postura de mantener (no se alejan de su lugar) o atacar.
##  · Moral: baja con las bajas y con los golpes por el flanco o la espalda; por
##    debajo de 25 la compañía se desbanda y vuelve corriendo al campamento.
##  · Flanco: pegar de costado hace 1,25 veces el daño; por la espalda, 1,5.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Army = null

const KINDS := {
	"lanceros": {"name": "Lanceros", "weapons": ["spear", "club"], "armors": ["leather", "none"], "size": 10, "retinue": false},
	"arqueros": {"name": "Arqueros", "weapons": ["bow"], "armors": ["leather", "none"], "size": 8, "retinue": false},
	"espadachines": {"name": "Espadachines del séquito", "weapons": ["salt_sword", "sword"], "armors": ["plate", "chainmail", "leather", "none"], "size": 6, "retinue": true},
}
const ORDER := ["lanceros", "arqueros", "espadachines"]
const NUMERALS := ["I", "II", "III", "IV", "V", "VI"]
const RETINUE_GOLD_PER_DAY := 2        ## por espadachín y por día
const SPACING := {"cerrada": 1.5, "abierta": 3.2}
const ROWS := {"lanceros": 2, "arqueros": 2, "espadachines": 2}
const ROUT_AT := 25.0                  ## por debajo, la compañía se desbanda
const MORALE := {"baja": -18.0, "flanco": -2.0, "espalda": -4.0, "enemigo_cae": 6.0, "calma": 3.0}
const HOLD_LEASH := 8.0                ## en "mantener", cuánto se aleja un soldado de su lugar
const ATTACK_REACH := 26.0             ## en "atacar", hasta dónde busca enemigos desde el estandarte

var companies: Array = []              ## [{id, kind, name, members:[nombres], banner:Vector3, facing:Vector2, formation, stance, raised, morale, routed}]
var _next_id := 1
var _gm: Node = null
var _banners: Dictionary = {}          ## id → Node3D del estandarte
var _calm_timer := 0.0

func _ready() -> void:
	current = self
	add_to_group("army")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day)

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Lugares de la formación, relativos al estandarte: x a los costados, y hacia
## atrás (la primera fila está en el estandarte).
static func formation_slots(n: int, kind: String, formation: String) -> Array:
	var rows: int = maxi(int(ROWS.get(kind, 2)), 1)
	var cols: int = maxi(int(ceil(float(n) / rows)), 1)
	var sp: float = float(SPACING.get(formation, 1.5))
	var out: Array = []
	for i in n:
		var row: int = i / cols
		var col: int = i % cols
		out.append(Vector2((col - (cols - 1) * 0.5) * sp, row * sp))
	return out

## Un lugar relativo pasado al mundo: `facing` es hacia dónde mira la compañía.
static func slot_world(banner: Vector3, facing: Vector2, local: Vector2) -> Vector3:
	var f := facing.normalized() if facing.length() > 0.01 else Vector2(0, -1)
	var right := Vector2(-f.y, f.x)
	var p: Vector2 = Vector2(banner.x, banner.z) + right * local.x - f * local.y
	return Vector3(p.x, banner.y, p.y)

## Daño según desde dónde llega el golpe: de frente ×1, de costado ×1,25, por la
## espalda ×1,5. `target_forward`: hacia dónde mira el que recibe; `to_attacker`:
## del que recibe al que pega.
## Hacia dónde mira alguien, para el flanco. Los modelos de los aldeanos (y la gente del
## rival) miran a +Z: caminan con rotation.y = atan2(dir.x, dir.z). Un cuerpo que se
## mueve (bandidos, lobos: no giran el nodo) mira hacia donde va; quieto, hacia su blanco.
static func facing_from(basis_z: Vector3, velocity: Vector3, to_target: Vector3) -> Vector2:
	var v := Vector2(velocity.x, velocity.z)
	if v.length() > 0.1: return v.normalized()
	var t := Vector2(to_target.x, to_target.z)
	if t.length() > 0.1: return t.normalized()
	return Vector2(basis_z.x, basis_z.z).normalized()

static func facing_of(n: Node3D) -> Vector3:
	var vel: Vector3 = n.velocity if n is CharacterBody3D else Vector3.ZERO
	var to_t := Vector3.ZERO
	# Los aldeanos sí giran el nodo: su +Z es el frente aunque se muevan.
	if n is Villager3D or n is RivalUnit:
		vel = Vector3.ZERO
	elif "_target" in n and n._target is Node3D and is_instance_valid(n._target):
		to_t = (n._target as Node3D).global_position - n.global_position
	var f := facing_from(n.global_transform.basis.z, vel, to_t)
	return Vector3(f.x, 0, f.y)

static func flank_mult(target_forward: Vector2, to_attacker: Vector2) -> float:
	if target_forward.length() < 0.01 or to_attacker.length() < 0.01: return 1.0
	var ang: float = rad_to_deg(absf(target_forward.normalized().angle_to(to_attacker.normalized())))
	if ang <= 60.0: return 1.0
	if ang <= 120.0: return 1.25
	return 1.5

static func flank_kind(mult: float) -> String:
	if mult >= 1.5: return "espalda"
	if mult >= 1.25: return "flanco"
	return ""

static func morale_after(morale: float, event: String) -> float:
	return clampf(morale + float(MORALE.get(event, 0.0)), 0.0, 100.0)

static func routs(morale: float) -> bool:
	return morale < ROUT_AT

## Cuántos entran en una compañía nueva: su tamaño, lo que dejan el cuartel o el
## nivel, y nunca más de la mitad de los adultos (redondeando para arriba, mínimo 3):
## con 7 aldeanos, la primera no se lleva a todos y queda gente para otra y para
## trabajar cuando se convoque.
static func company_size(kind_size: int, room: int, free: int, adults: int) -> int:
	var half: int = maxi(3, ceili(adults / 2.0))
	return maxi(0, mini(mini(kind_size, room), mini(free, half)))

## Cuántos soldados de milicia (lanceros y arqueros) entran: el doble de los lugares
## del cuartel (un cuartel entrena dos compañías: con 6 solo entraba una y no quedaba
## lugar para arqueros). El séquito tiene su tope: 4 más 4 por nivel de la aldea.
static func militia_cap(barracks_slots: int) -> int:
	return barracks_slots * 2

static func retinue_cap(tier: int) -> int:
	return 4 + 4 * tier

## El arma y la armadura que le tocan a un soldado de esta clase: la mejor de su
## lista que esté desbloqueada y alcance; si ninguna, puños / sin armadura.
static func gear_for(kind: String, unlocked: Array, have: Dictionary) -> Dictionary:
	var spec: Dictionary = KINDS.get(kind, KINDS["lanceros"])
	var w := "fists"
	for id in spec.weapons:
		var it: Dictionary = CombatData.WEAPONS.get(id, {})
		var u: String = it.get("unlock", "")
		if (u == "" or u in unlocked) and CombatData.can_afford(it.get("cost", {}), have):
			w = id; break
	var a := "none"
	for id in spec.armors:
		var it: Dictionary = CombatData.ARMORS.get(id, {})
		var u: String = it.get("unlock", "")
		if (u == "" or u in unlocked) and CombatData.can_afford(it.get("cost", {}), have):
			a = id; break
	return {"weapon": w, "armor": a}

# ── Consultas ───────────────────────────────────────────────────────────────

func company(id: int) -> Dictionary:
	for c in companies:
		if int(c.id) == id: return c
	return {}

func company_of(name: String) -> Dictionary:
	for c in companies:
		if name in c.members: return c
	return {}

func _vm():
	var svc = get_node_or_null("/root/Services")
	return svc.villager_manager if svc else null

func _bm():
	var svc = get_node_or_null("/root/Services")
	return svc.building_manager if svc else null

func _villager(name: String):
	var vm = _vm()
	if vm == null: return null
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive and v.villager_name == name: return v
	return null

func soldiers_of(kind_is_retinue: bool) -> int:
	var n := 0
	for c in companies:
		if bool(KINDS[c.kind].retinue) == kind_is_retinue:
			n += c.members.size()
	return n

func barracks_slots() -> int:
	var bm = _bm()
	if bm == null: return 0
	var total := 0
	for b in bm.placed_buildings:
		if b.active and b.type == "barracks":
			total += int(b.data.get("provides", {}).get("militia_slots", 6))
	return total * EdictSystem.militia_slot_mult_now()

## Dónde tiene que estar un soldado: su lugar en la formación de su compañía.
func slot_of(v: Node) -> Vector3:
	var c := company_of(v.villager_name)
	if c.is_empty(): return v._camp_pos
	var idx: int = c.members.find(v.villager_name)
	var slots := formation_slots(c.members.size(), c.kind, c.formation)
	var p := slot_world(c.banner, c.facing, slots[maxi(idx, 0)])
	var w = get_node_or_null("/root/Main/WorldGenerator")
	if w and w.has_method("get_height"): p.y = w.get_height(p.x, p.z)
	return p

# ── Formar compañías ────────────────────────────────────────────────────────

## Arma una compañía nueva con aldeanos libres. "" si se pudo; si no, por qué.
func create_company(kind: String) -> String:
	if not KINDS.has(kind): return "No existe esa clase de compañía."
	var spec: Dictionary = KINDS[kind]
	var bm = _bm()
	var built: Array = bm.get_built_types() if bm and bm.has_method("get_built_types") else []
	var room: int
	if spec.retinue:
		var steel: int = int(_gm.resources.get("salt_steel", 0)) if _gm else 0
		if not ("blacksmith" in built) and steel <= 0:
			return "El séquito necesita una herrería o acero de sal."
		var tier: int = SettlementTiers.current.tier if SettlementTiers.current else 0
		room = retinue_cap(tier) - soldiers_of(true)
	else:
		if not ("barracks" in built): return "Hace falta un cuartel."
		room = militia_cap(barracks_slots()) - soldiers_of(false)
	if room <= 0: return "No hay lugar: %s." % ("subí el nivel de la aldea" if spec.retinue else "construí otro cuartel o firmá la leva")
	var vm = _vm()
	var taken := {}
	for c in companies:
		for n in c.members: taken[n] = true
	var free: Array = []
	if vm:
		for v in vm.villagers:
			if not is_instance_valid(v) or not v.is_alive or v.is_child(): continue
			if taken.has(v.villager_name) or v.job == "watchman" or Mourning.refuses_militia(v): continue
			free.append(v)
	if free.is_empty(): return "No hay aldeanos libres para la compañía."
	var adults: int = free.size() + taken.size()
	var size: int = company_size(int(spec.size), room, free.size(), adults)
	var members: Array = []
	for i in size: members.append(free[i].villager_name)
	var count := companies.filter(func(c): return c.kind == kind).size()
	var camp: Vector3 = bm.get_camp_pos() if bm else Vector3.ZERO
	var c := {"id": _next_id, "kind": kind, "name": "%s %s" % [spec.name, NUMERALS[count % NUMERALS.size()]],
		"members": members, "banner": camp + Vector3(6.0 + 4.0 * companies.size(), 0, 6.0), "facing": Vector2(0, -1),
		"formation": "cerrada", "stance": "mantener", "raised": false, "morale": 100.0, "routed": false}
	_next_id += 1
	companies.append(c)
	if _gm: _gm.game_notification.emit("Se formó %s: %d soldados." % [c.name, members.size()], "success")
	return ""

## Convocar: los miembros dejan el trabajo, se equipan y forman en su lugar.
func raise(id: int) -> void:
	var c := company(id)
	if c.is_empty() or c.raised: return
	c.raised = true
	c.routed = false
	var bm = _bm()
	var built: Array = bm.get_built_types() if bm and bm.has_method("get_built_types") else []
	for n in c.members:
		var v = _villager(n)
		if v == null or v.is_militia: continue
		if _gm: _gm.recalc_resources()
		var have: Dictionary = _gm.resources.duplicate() if _gm else {}
		var unlocked: Array = built.duplicate()
		if int(have.get("salt_steel", 0)) > 0: unlocked.append("salt_steel")
		var gear := gear_for(c.kind, unlocked, have)
		_pay_gear(v, gear)
		v._combat.enlist(slot_of(v))
	_show_banner(c)
	if _gm: _gm.game_notification.emit("%s forma detrás de su estandarte." % String(c.name), "info")

func _pay_gear(v: Node, gear: Dictionary) -> void:
	# Lo que ya tiene y es igual o mejor no se vuelve a pagar.
	if _gm == null: return
	if CombatData.WEAPONS.get(v.weapon, {}).get("damage", 0.0) < CombatData.WEAPONS.get(gear.weapon, {}).get("damage", 0.0):
		for k in CombatData.WEAPONS[gear.weapon].get("cost", {}):
			_gm.spend_resource(k, int(CombatData.WEAPONS[gear.weapon].cost[k]))
		v.weapon = gear.weapon
	if CombatData.ARMORS.get(v.armor, {}).get("defense", 0.0) < CombatData.ARMORS.get(gear.armor, {}).get("defense", 0.0):
		for k in CombatData.ARMORS[gear.armor].get("cost", {}):
			_gm.spend_resource(k, int(CombatData.ARMORS[gear.armor].cost[k]))
		v.armor = gear.armor

## Licenciar: vuelven a su trabajo.
func disband(id: int) -> void:
	var c := company(id)
	if c.is_empty(): return
	c.raised = false
	for n in c.members:
		var v = _villager(n)
		if v and v.is_militia: v.dismiss_militia()
	_hide_banner(id)

func raise_all() -> void:
	for c in companies:
		if not c.raised and not c.routed: raise(int(c.id))

func dissolve(id: int) -> void:
	disband(id)
	companies = companies.filter(func(c): return int(c.id) != id)

# ── Órdenes ─────────────────────────────────────────────────────────────────

## Mover el estandarte: la compañía mira hacia donde marcha.
func order_move(id: int, pos: Vector3) -> void:
	var c := company(id)
	if c.is_empty(): return
	var d := Vector2(pos.x - c.banner.x, pos.z - c.banner.z)
	if d.length() > 1.0: c.facing = d.normalized()
	c.banner = pos
	_regroup(c)
	_show_banner(c)

func set_formation(id: int, formation: String) -> void:
	var c := company(id)
	if c.is_empty() or not SPACING.has(formation): return
	c.formation = formation
	_regroup(c)

func set_stance(id: int, stance: String) -> void:
	var c := company(id)
	if c.is_empty() or not stance in ["mantener", "atacar"]: return
	c.stance = stance

func _regroup(c: Dictionary) -> void:
	for n in c.members:
		var v = _villager(n)
		if v and v.is_militia and v.current_state is MilitiaState:
			(v.current_state as MilitiaState).regroup(slot_of(v))

# ── Combate: moral ──────────────────────────────────────────────────────────

func on_member_hit(v: Node, mult: float) -> void:
	var c := company_of(v.villager_name)
	if c.is_empty(): return
	var k := flank_kind(mult)
	if k != "": _morale(c, k)

func on_member_death(v: Node) -> void:
	var c := company_of(v.villager_name)
	if c.is_empty(): return
	c.members.erase(v.villager_name)
	_morale(c, "baja")
	if c.members.is_empty():
		_hide_banner(int(c.id))
		companies.erase(c)
		Chronicle.write("guerra", "%s cayó entera." % String(c.name))

func on_enemy_down_near(pos: Vector3) -> void:
	for c in companies:
		if c.raised and Vector3(c.banner).distance_to(pos) < 30.0:
			_morale(c, "enemigo_cae")

func _morale(c: Dictionary, event: String) -> void:
	c.morale = morale_after(float(c.morale), event)
	if c.raised and not c.routed and routs(float(c.morale)):
		c.routed = true
		if _gm: _gm.game_notification.emit("%s se desbanda y huye al campamento." % String(c.name), "danger")
		Chronicle.write("guerra", "%s se desbandó." % String(c.name))
		disband(int(c.id))

func _process(delta: float) -> void:
	_calm_timer -= delta
	if _calm_timer > 0.0: return
	_calm_timer = 2.0
	# Sin enemigos cerca, la moral se recupera de a poco.
	for c in companies:
		if float(c.morale) >= 100.0: continue
		var near := false
		for g in ["bandits", "wolves", "enemy_soldiers"]:
			for e in get_tree().get_nodes_in_group(g):
				if is_instance_valid(e) and ("is_alive" not in e or e.is_alive) and e.global_position.distance_to(c.banner) < 30.0:
					near = true; break
			if near: break
		if not near:
			c.morale = morale_after(float(c.morale), "calma")
			if c.routed and float(c.morale) >= 55.0: c.routed = false

## El séquito cobra cada día; sin oro, se va un espadachín.
func _on_day(_d: int) -> void:
	if _gm == null: return
	var need := soldiers_of(true) * RETINUE_GOLD_PER_DAY
	if need <= 0: return
	if not _gm.spend_resource("gold", need):
		for c in companies:
			if bool(KINDS[c.kind].retinue) and not c.members.is_empty():
				var gone: String = c.members.pop_back()
				_gm.game_notification.emit("Sin oro para la paga: %s deja el séquito." % gone, "warning")
				if c.members.is_empty(): dissolve(int(c.id))
				break

# ── Estandartes en el mundo ─────────────────────────────────────────────────

const KIND_COLOR := {"lanceros": Color(0.62, 0.20, 0.14), "arqueros": Color(0.24, 0.42, 0.22), "espadachines": Color(0.75, 0.62, 0.30)}

func _show_banner(c: Dictionary) -> void:
	var id: int = int(c.id)
	var node: Node3D = _banners.get(id)
	if node == null or not is_instance_valid(node):
		node = Node3D.new()
		node.name = "Estandarte%d" % id
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new(); cyl.top_radius = 0.05; cyl.bottom_radius = 0.06; cyl.height = 3.2
		pole.mesh = cyl; pole.position.y = 1.6
		var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.30, 0.20, 0.10)
		pole.material_override = pm
		node.add_child(pole)
		var cloth := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(0.9, 1.2)
		cloth.mesh = q; cloth.position = Vector3(0.48, 2.5, 0)
		var cm := StandardMaterial3D.new(); cm.albedo_color = KIND_COLOR.get(c.kind, Color.WHITE); cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.material_override = cm
		node.add_child(cloth)
		var main := get_node_or_null("/root/Main")
		if main: main.add_child(node)
		_banners[id] = node
	var p: Vector3 = c.banner
	var w = get_node_or_null("/root/Main/WorldGenerator")
	if w and w.has_method("get_height"): p.y = w.get_height(p.x, p.z)
	node.global_position = p
	node.visible = true

func _hide_banner(id: int) -> void:
	var node = _banners.get(id)
	if node and is_instance_valid(node): node.visible = false

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var arr: Array = []
	for c in companies:
		var d: Dictionary = c.duplicate(true)
		d.banner = [c.banner.x, c.banner.y, c.banner.z]
		d.facing = [c.facing.x, c.facing.y]
		arr.append(d)
	return {"companies": arr, "next": _next_id}

func deserialize(d: Dictionary) -> void:
	companies.clear()
	for e in d.get("companies", []):
		var c: Dictionary = (e as Dictionary).duplicate(true)
		var b: Array = c.get("banner", [0, 0, 0])
		c.banner = Vector3(float(b[0]), float(b[1]), float(b[2]))
		var f: Array = c.get("facing", [0, -1])
		c.facing = Vector2(float(f[0]), float(f[1]))
		c.id = int(c.id)
		c.raised = false     # al cargar, todos en sus casas
		companies.append(c)
	_next_id = int(d.get("next", companies.size() + 1))
