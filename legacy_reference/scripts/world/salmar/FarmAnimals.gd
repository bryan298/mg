class_name FarmAnimals
extends Node3D
## Los animales de la aldea. Lo construido da el LUGAR de cada especie (`wanted`) y
## el ganado se compra en el muelle (Livestock: llega en barco, se cría y produce);
## el perro y el gato vienen solos. Cada uno pasea cerca del edificio que lo justifica.
## Lugar que da cada edificio:
##   campamento → perro, gato y tres gallinas
##   cada granja → dos ovejas, una vaca y una cabra
##   cada casa o choza → una gallina; cada tres → un cerdo
##   depósito o granero → un gato
##   cuartel → un caballo
##   leñador o aserradero → un buey con su carro
## Se guardan lo comprado y lo pedido (`serialize`); los animales en sí se rearman
## al cargar. `wanted` y todo Livestock son puros, con tests.

static var current: FarmAnimals = null

const CAPS := {"gallina": 12, "perro": 2, "gato": 4, "oveja": 10, "vaca": 4, "cabra": 4, "cerdo": 4, "caballo": 3, "buey": 2}
const CART_PATH := "res://assets/animales/carro.glb"

var _animals: Dictionary = {}    ## especie → [FarmAnimal]
var _carts: Array = []
var _bm: Node = null
var _pending := false
## Cabezas compradas (o criadas) por especie; las del naufragio, al empezar.
var owned: Dictionary = Livestock.START.duplicate()
## Pedidos en camino: [{species, count, day}] (el día en que llega el barco).
var orders: Array = []

func _ready() -> void:
	current = self
	add_to_group("farm_animals_manager")
	var gm = get_node_or_null("/root/GameManager3D")
	if gm and gm.has_signal("day_changed"):
		gm.day_changed.connect(_on_day)

func _exit_tree() -> void:
	if current == self: current = null

## Cuántos de cada especie según los edificios: {tipo: cantidad} → {especie: cantidad}.
static func wanted(built: Dictionary) -> Dictionary:
	var houses := int(built.get("hut", 0)) + int(built.get("house", 0)) + int(built.get("stone_house", 0))
	var farms := int(built.get("farm", 0))
	var stores := int(built.get("storehouse", 0)) + int(built.get("granary", 0))
	var w := {
		"perro": 1 if int(built.get("camp", 0)) > 0 else 0,
		"gato": (1 if int(built.get("camp", 0)) > 0 else 0) + stores,
		"gallina": (3 if int(built.get("camp", 0)) > 0 else 0) + houses,
		"cerdo": houses / 3,
		"oveja": farms * 2,
		"vaca": farms,
		"cabra": farms,
		"caballo": int(built.get("barracks", 0)),
		"buey": int(built.get("lumberjack", 0)) + int(built.get("sawmill", 0)),
	}
	for k in w.keys():
		w[k] = mini(int(w[k]), int(CAPS.get(k, 4)))
	return w

## Dónde vive cada especie (tipos de edificio, el primero que exista).
const HOMES := {
	"perro": ["camp"], "gato": ["storehouse", "granary", "camp"], "gallina": ["hut", "house", "stone_house", "camp"],
	"cerdo": ["hut", "house", "stone_house"], "oveja": ["farm"], "vaca": ["farm"], "cabra": ["farm"],
	"caballo": ["barracks"], "buey": ["lumberjack", "sawmill"],
}

func _bm_node():
	if _bm == null or not is_instance_valid(_bm):
		_bm = get_node_or_null("/root/Main/BuildingManager")
		if _bm and _bm.has_signal("building_placed") and not _bm.building_placed.is_connected(_on_placed):
			_bm.building_placed.connect(_on_placed)
	return _bm

func _on_placed(_b) -> void:
	if _pending: return
	_pending = true
	call_deferred("_deferred_sync")

func _deferred_sync() -> void:
	_pending = false
	sync()

func sync() -> void:
	var bm = _bm_node()
	if bm == null: return
	var built := {}
	var by_type := {}
	for b in bm.placed_buildings:
		if b == null or not b.active: continue
		built[b.type] = int(built.get(b.type, 0)) + 1
		if not by_type.has(b.type): by_type[b.type] = []
		by_type[b.type].append(b.position)
	var w := Livestock.shown(owned, wanted(built))
	for sp in w:
		var list: Array = (_animals.get(sp, []) as Array).filter(func(a): return is_instance_valid(a))
		var homes: Array = []
		for t in HOMES.get(sp, []):
			homes.append_array(by_type.get(t, []))
		while list.size() < int(w[sp]) and not homes.is_empty():
			var home: Vector3 = homes[list.size() % homes.size()]
			list.append(_spawn(sp, home))
		while list.size() > int(w[sp]):
			var a = list.pop_back()
			a.queue_free()
		_animals[sp] = list
	_sync_carts(by_type)

func _spawn(sp: String, home: Vector3) -> FarmAnimal:
	var a := FarmAnimal.new()
	a.species = sp
	a.anchor = home + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	a.position = a.anchor
	add_child(a)
	return a

## Un carro junto a cada leñador o aserradero (donde está el buey).
func _sync_carts(by_type: Dictionary) -> void:
	var spots: Array = []
	for t in ["lumberjack", "sawmill"]:
		spots.append_array(by_type.get(t, []))
	spots = spots.slice(0, int(CAPS.buey))
	while _carts.size() > spots.size():
		var c = _carts.pop_back()
		if is_instance_valid(c): c.queue_free()
	if not ResourceLoader.exists(CART_PATH): return
	var w = get_node_or_null("/root/Main/WorldGenerator")
	for i in range(_carts.size(), spots.size()):
		var c: Node3D = (load(CART_PATH) as PackedScene).instantiate()
		var p: Vector3 = spots[i] + Vector3(5.5, 0, 2.5)
		if w and w.has_method("get_height"): p.y = w.get_height(p.x, p.z)
		c.position = p
		c.rotation.y = 0.6
		add_child(c)
		_carts.append(c)

# ── El ganado: comprar, llegar, criarse y producir ─────────────────────────

func _gm():
	return get_node_or_null("/root/GameManager3D")

## Lugar de cada especie según lo construido hoy.
func capacity() -> Dictionary:
	var bm = _bm_node()
	var built := {}
	if bm:
		for b in bm.placed_buildings:
			if b == null or not b.active: continue
			built[b.type] = int(built.get(b.type, 0)) + 1
	return wanted(built)

func has_dock() -> bool:
	var bm = _bm_node()
	if bm == null: return false
	for b in bm.placed_buildings:
		if b != null and b.active and b.type == "dock": return true
	return false

func today() -> int:
	var gm = _gm()
	return int(gm.day) if gm and "day" in gm else 0

## Por qué no se puede comprar una cabeza ("" si se puede).
func why_not(sp: String) -> String:
	var gm = _gm()
	var price: int = int(Livestock.PRICE.get(sp, 0))
	var gold: int = price if gm and gm.has_resources({"gold": price}) else 0
	return Livestock.why_not(sp, owned, Livestock.pending(orders, today()), capacity(), gold, has_dock())

## Comprar una cabeza: se paga ahora y llega en barco a los ARRIVAL_DAYS.
func buy(sp: String) -> String:
	var why := why_not(sp)
	if why != "": return why
	var gm = _gm()
	if not gm.spend_resource("gold", int(Livestock.PRICE[sp])): return "Falta oro."
	orders.append({"species": sp, "count": 1, "day": today() + Livestock.ARRIVAL_DAYS})
	gm.game_notification.emit("%s Pedido al muelle: %s. Llega en barco en %d días." % [
		Livestock.ICONS.get(sp, ""), Livestock.NAMES.get(sp, sp).to_lower(), Livestock.ARRIVAL_DAYS], "info")
	return ""

func _on_day(day: int) -> void:
	var gm = _gm()
	# Llegan los barcos
	var arrived := Livestock.arrivals(orders, day)
	if not arrived.is_empty():
		orders = orders.filter(func(o): return int(o.day) > day)
		var parts: Array[String] = []
		for sp in arrived:
			owned[sp] = int(owned.get(sp, 0)) + int(arrived[sp])
			parts.append("%s %s" % [Livestock.ICONS.get(sp, ""), Livestock.count_text(sp, int(arrived[sp]))])
		if gm: gm.game_notification.emit("⛵ Llegó el barco con el ganado: %s." % ", ".join(parts), "success")
	var cap := capacity()
	var season: int = int(gm.season) if gm else 0
	# Crías
	var born := Livestock.births(owned, cap, season, day)
	for sp in born:
		owned[sp] = int(owned.get(sp, 0)) + int(born[sp])
	if born.has("oveja") or born.has("vaca") or born.has("cabra"):
		if gm: gm.game_notification.emit("🐣 Nacieron crías en la granja.", "info")
	# Producción
	if gm:
		var made := Livestock.produce(Livestock.shown(owned, cap), season, day)
		for res in made:
			gm.add_resource(res, int(made[res]))
	sync()

func serialize() -> Dictionary:
	return {"owned": owned.duplicate(), "orders": orders.duplicate(true)}

func deserialize(d: Dictionary) -> void:
	owned = (d.get("owned", Livestock.START) as Dictionary).duplicate()
	orders = (d.get("orders", []) as Array).duplicate(true)
	call_deferred("sync")

func count(sp: String) -> int:
	return (_animals.get(sp, []) as Array).filter(func(a): return is_instance_valid(a)).size()
