class_name Cemetery
extends RefCounted
## El cementerio (paso 11.5·4b; decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.14 y 5.19;
## referencia docs/referencias/fase11/vida_7_cementerio.jpg). Se traza del tamaño que quiera el
## jugador (CemeteryTool): un rectángulo con el muro de piedra alrededor y la tranquera al frente, y
## adentro los lugares de tumba en filas, la cabecera hacia el fondo. Las tumbas quedan para siempre.
##
## Puro: el tamaño se ajusta a la grilla de tumbas (columnas × filas), y de ahí sale todo: el ancho y el
## fondo, lo que pide (piedra por el muro), el trabajo, el radio y dónde va cada tumba. Coordenadas del
## cementerio: +Z es el frente (la tranquera), −Z el fondo.

const PLOT_W: float = 1.2         ## el lugar de una tumba: de ancho …
const PLOT_D: float = 2.4         ## … y de largo
const WALL_T: float = 0.42        ## el muro (salmar_cementerio.py)
const MARGIN: float = 0.6         ## entre el muro y las tumbas
const PATH: float = 1.4           ## el paso de adelante, de la tranquera a la primera fila
const GATE_W: float = 1.6         ## la tranquera
const COLS := Vector2i(3, 11)     ## columnas: de 3 a 11 (de unos 6 a 16 m de ancho)
const ROWS := Vector2i(1, 5)      ## filas: de 1 a 5
const STONE_PER_M: float = 0.5    ## piedra por metro de muro
const WORK_PER_M: float = 3.5     ## s de trabajo por metro de muro

## El tamaño (puro): [ancho, fondo] de `cols` × `rows` lugares.
static func size_of(cols: int, rows: int) -> Vector2:
	return Vector2(float(cols) * PLOT_W + 2.0 * (WALL_T + MARGIN), float(rows) * PLOT_D + 2.0 * WALL_T + MARGIN + PATH)

## Cuántas columnas y filas entran en un rectángulo de `w` × `d` m (puro), dentro de los topes.
static func grid_for(w: float, d: float) -> Vector2i:
	var c := int(floor((w - 2.0 * (WALL_T + MARGIN)) / PLOT_W + 0.001))
	var r := int(floor((d - 2.0 * WALL_T - MARGIN - PATH) / PLOT_D + 0.001))
	return Vector2i(clampi(c, COLS.x, COLS.y), clampi(r, ROWS.x, ROWS.y))

static func capacity(cols: int, rows: int) -> int:
	return cols * rows

## Lo de la obra que depende del tamaño (puro): {ancho, fondo, columnas, filas, radio, pide, obra_trabajo}.
## El muro se paga por metro de perímetro; la tranquera, dos de madera.
static func spec(cols: int, rows: int) -> Dictionary:
	var sz := size_of(cols, rows)
	var perimeter := 2.0 * (sz.x + sz.y) - GATE_W
	return {"ancho": sz.x, "fondo": sz.y, "columnas": cols, "filas": rows, "radio": sz.length() * 0.5,
		"pide": {"piedra": int(ceil(perimeter * STONE_PER_M)), "madera": 2}, "obra_trabajo": snappedf(perimeter * WORK_PER_M, 1.0)}

## Dónde va la tumba `i` (puro), en coordenadas del cementerio: de atrás hacia adelante y de izquierda a
## derecha, la cabecera hacia el fondo (−Z).
static func plot_local(cols: int, rows: int, i: int) -> Vector3:
	var sz := size_of(cols, rows)
	var c := i % cols
	var r := i / cols
	var x := -float(cols) * PLOT_W * 0.5 + (float(c) + 0.5) * PLOT_W
	var z := -sz.y * 0.5 + WALL_T + MARGIN + (float(r) + 0.5) * PLOT_D
	return Vector3(x, 0.0, z)

## Dónde va la tumba `i` de un cementerio, en el mundo.
static func plot_world(s: Dictionary, i: int) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.get("yaw", 0.0))) * plot_local(int(s.get("columnas", COLS.x)), int(s.get("filas", ROWS.x)), i)

## Qué lugar de tumba hay en el punto `at` del mundo (puro): -1 si cae fuera de los lugares (el paso,
## el margen, el muro, o afuera). Para el cartel de la tumba bajo el mouse (11.5·4c).
static func plot_at(s: Dictionary, at: Vector3) -> int:
	var cols := int(s.get("columnas", COLS.x))
	var rows := int(s.get("filas", ROWS.x))
	var local: Vector3 = Basis(Vector3.UP, float(s.get("yaw", 0.0))).inverse() * (at - Vector3(s.pos))
	var first := plot_local(cols, rows, 0)   # el centro de la de atrás a la izquierda
	var c := int(floor((local.x - first.x) / PLOT_W + 0.5))
	var r := int(floor((local.z - first.z) / PLOT_D + 0.5))
	if c < 0 or c >= cols or r < 0 or r >= rows: return -1
	return r * cols + c

## El primer lugar libre (-1 si está lleno). `taken`: {lugar: muerto}.
static func free_plot(s: Dictionary) -> int:
	var taken: Dictionary = s.get("tumbas", {})
	for i in capacity(int(s.get("columnas", COLS.x)), int(s.get("filas", ROWS.x))):
		if not taken.has(i): return i
	return -1

## Lo que se dice al trazarlo (puro): "Cementerio de 10 × 8 m: 12 tumbas. Pide 18 piedras y 2 de madera."
static func plan_text(cols: int, rows: int) -> String:
	var sp := spec(cols, rows)
	return "Cementerio de %d × %d m: %d tumbas. Pide %d piedras y %d de madera." % [roundi(float(sp.ancho)), roundi(float(sp.fondo)), capacity(cols, rows), int(sp.pide.piedra), int(sp.pide.madera)]
