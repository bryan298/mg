class_name FieldSoil
extends RefCounted
## La fertilidad viva de la tierra cultivada (docs/SIEMBRA.md, decisión 7): una celda de CELL_M m
## del mundo (no del campo: así persiste aunque se borre o se redibuje el campo, como en Farthest
## Frontier, y no se hace trampa). Arranca en su techo, el mapa de fertilidad de SoilPlanner (la
## fertilidad natural, como en Manor Lords); baja con cada cosecha, sube en barbecho y con las
## legumbres, y nunca pasa el techo. Datos con su guardado (sección "suelo_cultivado").

var cells := {}   ## Vector2i → fertilidad (0 … techo); las que no están siguen en su techo

## La celda del mundo de un punto.
static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / PeopleBalance.CELL_M), floori(p.z / PeopleBalance.CELL_M))

## El centro de una celda.
static func center_of(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * PeopleBalance.CELL_M, 0.0, (c.y + 0.5) * PeopleBalance.CELL_M)

## La fertilidad de una celda, con su techo (el del mapa en ese lugar).
func value(c: Vector2i, ceiling: float) -> float:
	return minf(float(cells.get(c, ceiling)), ceiling)

## Suma (o resta) a una celda sin pasar de 0 ni del techo.
func add(c: Vector2i, delta: float, ceiling: float) -> void:
	cells[c] = clampf(value(c, ceiling) + delta, 0.0, maxf(ceiling, 0.0))

func save_state() -> Dictionary:
	var out := []
	for c in cells: out.append([c.x, c.y, snappedf(float(cells[c]), 0.001)])
	return {"celdas": out}

func load_state(d: Dictionary) -> void:
	cells.clear()
	for e in d.get("celdas", []):
		if e is Array and e.size() == 3: cells[Vector2i(int(e[0]), int(e[1]))] = clampf(float(e[2]), 0.0, 1.0)
