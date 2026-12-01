class_name BoatInstance
extends RefCounted
## Datos de runtime de un barco activo.
## Análogo a BuildingInstance: solo datos, sin lógica visual.
## El nodo visual Boat3D se referencia en `node`.

# ── Identidad ────────────────────────────────────────────────────────────────
var boat_id: int = -1
var boat_type: String = ""           ## "merchant_boat" | "warship"
var boat_name: String = ""           ## Nombre generado: "La Paloma", "El Dragón"...
var data: Dictionary = {}            ## Copia de BoatCatalog.get_boat_copy()

# ── Estado ───────────────────────────────────────────────────────────────────
enum State {
	DOCKED,      ## Anclado en el muelle, disponible para órdenes
	SAILING,     ## Navegando hacia un destino
	TRADING,     ## En isla realizando intercambio
	COMBAT,      ## En batalla naval
	RETURNING,   ## Volviendo al muelle de origen
	SUNK,        ## Hundido (eliminar del juego)
}
var state: State = State.DOCKED

# ── Combate y salud ──────────────────────────────────────────────────────────
var hp: int = 150
var max_hp: int = 150

# ── Tripulación ──────────────────────────────────────────────────────────────
## Aldeanos embarcados. Máximo definido en data["max_crew"] (default 20).
var crew: Array = []

# ── Carga (solo barco mercante) ──────────────────────────────────────────────
## Recursos a bordo. Ej: {"wood": 30, "stone": 20}
var cargo: Dictionary = {}

# ── Misión activa ────────────────────────────────────────────────────────────
var home_dock: BuildingInstance = null   ## Muelle donde está registrado
var target_island_id: int = -1           ## Isla destino (-1 = ninguna)
var mission_type: String = ""            ## "trade" | "attack" | "explore" | ""
var mission_timer: float = 0.0           ## Tiempo transcurrido en misión
var mission_duration: float = 0.0        ## Tiempo total estimado hasta llegar
var mission_reward: Dictionary = {}      ## Calculado al llegar

# ── Nodo visual ──────────────────────────────────────────────────────────────
var node: Node3D = null   ## Boat3D instanciado en la escena

# ── Movimiento ───────────────────────────────────────────────────────────────
## Destino de movimiento en coordenadas mundo. Vector3.ZERO = sin destino.
var move_target: Vector3 = Vector3.ZERO
## Puntos de la ruta por agua que faltan después de move_target (NavalRoutes).
var waypoints: Array[Vector3] = []
## Barco de una facción (incursión): no es del jugador, no aparece en el muelle.
var enemy: bool = false
var faction_island_id: int = -1
## Combate: segundos hasta la próxima salva.
var volley_timer: float = 0.0

# ── Helpers ──────────────────────────────────────────────────────────────────

func is_available() -> bool:
	return state == State.DOCKED and hp > 0

func is_alive() -> bool:
	return state != State.SUNK

func current_cargo_amount() -> int:
	var total: int = 0
	for v in cargo.values():
		total += int(v)
	return total

func cargo_space_remaining() -> int:
	return data.get("cargo_capacity", 0) - current_cargo_amount()

func crew_count() -> int:
	return crew.size()

func max_crew() -> int:
	return data.get("max_crew", 20)

func can_board_more() -> bool:
	return crew_count() < max_crew()

# ── Serialización ────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var crew_ids: Array = []
	for c in crew:
		if is_instance_valid(c):
			crew_ids.append(c.get_meta("villager_id", -1))

	var node_pos := Vector3.ZERO
	if is_instance_valid(node):
		node_pos = node.global_position

	return {
		"boat_id": boat_id,
		"boat_type": boat_type,
		"boat_name": boat_name,
		"state": int(state),
		"hp": hp,
		"max_hp": max_hp,
		"cargo": cargo.duplicate(),
		"crew_ids": crew_ids,
		"target_island_id": target_island_id,
		"mission_type": mission_type,
		"mission_timer": mission_timer,
		"mission_duration": mission_duration,
		"mission_reward": mission_reward.duplicate(),
		"move_target": {"x": move_target.x, "y": move_target.y, "z": move_target.z},
		"position": {"x": node_pos.x, "y": node_pos.y, "z": node_pos.z},
		## Muelle de origen por posición: BoatManager lo vuelve a enlazar al cargar.
		"home_dock_pos": ({"x": home_dock.position.x, "z": home_dock.position.z} if home_dock else {}),
	}

static func deserialize(d: Dictionary) -> BoatInstance:
	var b := BoatInstance.new()
	b.boat_id = d.get("boat_id", -1)
	b.boat_type = d.get("boat_type", "")
	b.boat_name = d.get("boat_name", "")
	b.state = d.get("state", State.DOCKED) as State
	b.hp = d.get("hp", 150)
	b.max_hp = d.get("max_hp", 150)
	b.cargo = d.get("cargo", {}).duplicate()
	b.target_island_id = d.get("target_island_id", -1)
	b.mission_type = d.get("mission_type", "")
	b.mission_timer = d.get("mission_timer", 0.0)
	b.mission_duration = d.get("mission_duration", 0.0)
	b.mission_reward = d.get("mission_reward", {}).duplicate()
	var mt: Dictionary = d.get("move_target", {})
	b.move_target = Vector3(mt.get("x", 0), mt.get("y", 0), mt.get("z", 0))
	b.data = BoatCatalog.get_boat_copy(b.boat_type)
	return b

func is_empty() -> bool:
	return boat_type == ""
