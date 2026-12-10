class_name RoadDressing
## Lo que viste un camino (10-dic): los módulos 3D de Gemini (lote 11 v2) encima de lo pintado por RoadMask,
## sus props (lote 11: faroles, hitos, el poste del cruce, lo que espera una mejora) y, pedido del usuario,
## matas y pasto en las orillas "para que no se vea simple". Puro: todo sale del camino y del tramo (el
## azar, de su id: regla 13) y RoadsView lo apoya en el terreno, saca lo que pisa algo y lo dibuja por celdas.
##
## Cada cosa es un diccionario: {m: el modelo (assets/roads/<m>.glb, o "veg:<tipo>" una planta de la
## vegetación), s: metros por el camino, lado: metros al costado (+ a la derecha, Roads.side_at), giro: rad
## sobre su eje, y: lo que sube (− se hunde), esc: escala, eje: "x" (su X a lo largo del camino: las
## superficies) o "z" (su Z a lo largo: los bordes y lo que cruza), planta: va derecha, no con el camino}.

const DIR := "res://assets/roads/%s.glb"
## Cada cuánto va la superficie, por nivel (tierra, grava, empedrado): un poco menos que su largo (3,0 /
## 3,0 / 2,3 m), así en las curvas no quedan huecos; donde se pisan, una de cada dos va ALT más arriba y no titilan.
const STEP_SURFACE := [2.6, 2.6, 2.0]
const ALT := 0.012
## Lo que se hunde la superficie en el terreno: la gente camina a la altura del terreno y con el módulo
## entero arriba se le hundían los pies 10-28 cm (el adoquín sobresale 12 cm; el lomo de la tierra, 28)
const SINK := 0.07
const MUD_PLANKS := 0.06       ## en la tierra, qué parte de los tramos son tablones sobre el barro
const MUD_SLABS := 0.10        ## y lajas en el barro
const CURB_AT := 1.22          ## el cordón del empedrado, al costado del eje (el parche mide 1,88 de ancho)
const CURB_STEP := 1.75        ## el cordón mide 1,79
const GRAVEL_EDGE_AT := 1.37   ## la hilera de piedras de la grava (la cama mide 2,35 de ancho)
const GRAVEL_EDGE_STEP := 2.1
const LAMP_EVERY := 20.0       ## un farol cada tanto en el empedrado, de un lado y del otro
const LAMP_AT := Roads.HALF + 0.85
const MILESTONE_EVERY := 45.0  ## un hito en la grava y el empedrado
const CULVERT_EVERY := 28.0    ## una alcantarilla en la grava
## Las orillas (pedido del usuario, 10-dic): matas por cada 10 m y por lado, según el nivel (el empedrado
## es de pueblo: menos), desde esta distancia del eje y hasta BUSH_SPREAD más afuera (más cerca, más).
const BUSH_PER_10M := [4.0, 3.0, 1.5]
const BUSH_FROM := [Roads.HALF + 0.35, Roads.HALF + 0.45, Roads.HALF + 0.9]
const BUSH_SPREAD := 2.2
## Qué plantas y cuántas de cada (peso): de la vegetación del juego, ninguna de bayas (no se juntan).
const BUSHES := [["mata_a", 3], ["mata_b", 3], ["pasto_alto", 4], ["helecho", 2], ["brezo_a", 1], ["brezo_b", 1], ["flores_amarillas", 1], ["flores_blancas", 1]]
## Los modelos que dan sombra (lo alto); la superficie y los bordes no (ahorra dibujos).
const SHADOWS := ["farol_camino", "hito_camino", "poste_cruce", "bolardo_piedra", "pila_adoquines", "saco_grava", "cubo_grava"]

## Lo que lleva el tramo `k` hecho (vacío si está planeado).
static func items(r: Dictionary, k: int) -> Array:
	var t: Dictionary = r.tramos[k]
	var lvl := int(t.nivel)
	if lvl < 0: return []
	var a := float(t.a)
	var b := float(t.b)
	var len_m := b - a
	if len_m <= 0.05: return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(int(r.id), k, int(round(a * 10.0))))
	var out: Array = []
	# la superficie
	var n := maxi(1, int(ceil(len_m / float(STEP_SURFACE[lvl]))))
	for i in n:
		var s := a + (float(i) + 0.5) * len_m / float(n)
		var m: String = ["tierra_huella_parche", "grava_lecho_3d", "empedrado_parche_a"][lvl]
		var roll := rng.randf()
		if lvl == 0 and roll < MUD_PLANKS: m = "tierra_tablones_barro"
		elif lvl == 0 and roll < MUD_PLANKS + MUD_SLABS: m = "tierra_lajas_barro"
		elif lvl == 2 and roll < 0.45: m = "empedrado_parche_b"
		out.append({"m": m, "s": s, "lado": 0.0, "giro": PI if rng.randf() < 0.5 else 0.0, "y": -SINK + (ALT if i % 2 == 1 else 0.0), "esc": 1.0, "eje": "x"})
	# los bordes: el cordón del empedrado y la hilera de piedras de la grava (su X hacia afuera, los dos lados)
	if lvl >= 1:
		var edge: String = "grava_borde_piedras" if lvl == 1 else "cordon_adoquin_3d"
		var at: float = GRAVEL_EDGE_AT if lvl == 1 else CURB_AT
		var ne := maxi(1, int(ceil(len_m / (GRAVEL_EDGE_STEP if lvl == 1 else CURB_STEP))))
		for i in ne:
			var s := a + (float(i) + 0.5) * len_m / float(ne)
			for side in [1.0, -1.0]:
				out.append({"m": edge, "s": s, "lado": side * at, "giro": 0.0 if side > 0.0 else PI, "y": -0.03 + (ALT if i % 2 == 1 else 0.0), "esc": 1.0, "eje": "z"})
	# lo que va de a uno: la alcantarilla (grava), el hito (grava y empedrado) y los faroles (empedrado)
	if lvl == 1 and len_m >= 6.0 and rng.randf() < len_m / CULVERT_EVERY:
		out.append({"m": "alcantarilla_camino", "s": rng.randf_range(a + 2.0, b - 2.0), "lado": 0.0, "giro": 0.0, "y": -SINK + 0.03, "esc": 1.0, "eje": "z"})
	if lvl >= 1 and len_m >= 4.0 and rng.randf() < len_m / MILESTONE_EVERY:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		out.append({"m": "hito_camino", "s": rng.randf_range(a + 1.0, b - 1.0), "lado": side * (Roads.HALF + 0.65), "giro": PI * 0.5 if side > 0.0 else -PI * 0.5, "y": -0.04, "esc": 1.0, "eje": "x"})
	if lvl == 2:
		var nl := int(floor(len_m / LAMP_EVERY + rng.randf()))
		for i in nl:
			var side := 1.0 if (k + i) % 2 == 0 else -1.0
			out.append({"m": "farol_camino", "s": a + (float(i) + 0.5) * len_m / float(maxi(nl, 1)), "lado": side * LAMP_AT, "giro": PI if side > 0.0 else 0.0, "y": -0.04, "esc": 1.0, "eje": "z"})
	# las orillas: matas, pasto alto, helechos, brezo y flores (de pie, no con el camino)
	var total_w := 0
	for e in BUSHES: total_w += int(e[1])
	for side in [1.0, -1.0]:
		var nb := int(round(len_m / 10.0 * float(BUSH_PER_10M[lvl]) * rng.randf_range(0.7, 1.3)))
		for i in nb:
			var pick := rng.randi_range(1, total_w)
			var kind := ""
			for e in BUSHES:
				pick -= int(e[1])
				if pick <= 0:
					kind = String(e[0])
					break
			var herb := kind.begins_with("pasto") or kind.begins_with("helecho") or kind.begins_with("flores")
			out.append({"m": "veg:" + kind, "s": rng.randf_range(a, b), "lado": side * (float(BUSH_FROM[lvl]) + pow(rng.randf(), 1.6) * BUSH_SPREAD),
				"giro": rng.randf_range(0.0, TAU), "y": -0.02, "esc": rng.randf_range(0.7, 1.2) if herb else rng.randf_range(0.55, 1.0), "eje": "x", "planta": true})
	return out

## Lo que espera la mejora de un tramo (lote 11, panel "Upgrading"), al lado de su pila de piedras: los sacos
## y el cubo de grava si va a grava, la pila de adoquines si va a empedrado. Nada sin piedra traída.
static func heap_items(r: Dictionary, k: int) -> Array:
	var t: Dictionary = r.tramos[k]
	if int(t.get("piedra", 0)) <= 0: return []
	var to := int(t.nivel) + 1
	if to < 1: return []
	var s := (float(t.a) + float(t.b)) * 0.5 + 1.1   # un poco más adelante que la pila (Roads.heap_at, en el medio del tramo)
	var side := 1.0 if k % 2 == 0 else -1.0
	var lado := side * (Roads.HALF + 0.55)
	if to == 1:
		return [{"m": "saco_grava", "s": s, "lado": lado, "giro": 0.4 * side, "y": -0.03, "esc": 1.0, "eje": "x"},
			{"m": "cubo_grava", "s": s + 0.8, "lado": lado + side * 0.25, "giro": 1.1, "y": -0.02, "esc": 1.0, "eje": "x"}]
	return [{"m": "pila_adoquines", "s": s, "lado": lado + side * 0.2, "giro": 0.0, "y": -0.03, "esc": 1.0, "eje": "z"}]

## ¿Se dibuja la superficie de este camino en `q`, donde también pasa `other` (de `other_lvl`)? En un
## cruce, uno solo: el de más nivel, y entre iguales el de id menor (si no, los dos titilan).
static func surface_wins(own_lvl: int, own_id: int, other_lvl: int, other_id: int) -> bool:
	if other_lvl < 0: return true
	if own_lvl != other_lvl: return own_lvl > other_lvl
	return own_id < other_id

## El ancho que ocupa en el suelo lo que va en el camino (para no tapar el cruce con una orilla).
static func is_surface(m: String) -> bool:
	return m.begins_with("tierra_") or m.begins_with("grava_lecho") or m.begins_with("empedrado_") or m == "alcantarilla_camino"
