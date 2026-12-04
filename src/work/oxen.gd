class_name Oxen
extends RefCounted
## Los bueyes (paso 10·3, como Manor Lords; decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.13 y
## 5.17; referencia docs/referencias/fase10/logistica_1_bueyes.jpg). Del naufragio se salvan dos,
## atados a una estaca al lado del campamento; cuando se termina un corral (dos lugares) se mudan ahí.
## Quietos, pastan, se echan y miran (no comen de las pilas: el campo les alcanza). Arrastrar con su
## guía es la parte 6b.
##
## Lo que vive acá: cada buey (nombre, dónde vive, dónde está) y la estaca. Se guarda en "bueyes".

const START: int = 2                  ## los que se salvan del naufragio
const PEN_PLACES: int = 2             ## lugares de un corral
const NAMES := ["Lucero", "Barroso", "Moreno", "Pinto", "Bravo", "Manso", "Rubio", "Castaño"]
## Dónde se echa cada uno adentro del corral (coordenadas del corral: +Z es el frente con la
## tranquera; el cobertizo está atrás). Y alrededor de la estaca.
const PEN_SPOTS := [Vector3(-0.6, 0.0, 1.0), Vector3(0.8, 0.0, 0.6)]
const STAKE_SPOTS := [Vector3(1.6, 0.0, 0.4), Vector3(-1.2, 0.0, 1.3)]
const GATE_OUT: float = 1.6           ## el punto de afuera de la tranquera, a tanto del frente
const GATE_IN: float = 1.0            ## y el de adentro

var oxen: Array = []                  ## [{id, nombre, corral: int (-1: la estaca), pos: Vector3}]
var stake := Vector3.INF              ## la estaca del campamento
var next_id: int = 1

signal changed                        ## se mudó alguno (el dibujo y el panel)

## Los dos del naufragio, atados a la estaca.
func start(at: Vector3) -> void:
	stake = at
	oxen.clear()
	for i in START: add(NAMES[i])

func add(name: String) -> Dictionary:
	var ox := {"id": next_id, "nombre": name, "corral": -1, "pos": stake}
	ox.pos = home_spot(ox, null)
	next_id += 1
	oxen.append(ox)
	return ox

func get_ox(id: int) -> Dictionary:
	for ox in oxen:
		if int(ox.id) == id: return ox
	return {}

## Los que viven en un corral.
func in_pen(pen_id: int) -> Array:
	return oxen.filter(func(ox): return int(ox.corral) == pen_id)

## Lugares libres de un corral terminado (puro con el estado).
func free_places(s: Dictionary) -> int:
	if s.is_empty() or String(s.get("estado", "")) != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): return 0
	return maxi(PEN_PLACES - in_pen(int(s.id)).size(), 0)

## Dónde se queda: su lugar en el corral, o al lado de la estaca.
func home_spot(ox: Dictionary, sites: Sites) -> Vector3:
	var i := oxen.find(ox)
	if i < 0: i = oxen.size()
	if int(ox.corral) >= 0 and sites:
		var s := sites.get_site(int(ox.corral))
		if not s.is_empty():
			var mates := in_pen(int(ox.corral))
			var k := clampi(mates.find(ox), 0, PEN_SPOTS.size() - 1)
			return s.pos + Basis(Vector3.UP, float(s.yaw)) * (PEN_SPOTS[k] as Vector3)
	return stake + (STAKE_SPOTS[i % STAKE_SPOTS.size()] as Vector3)

## La tranquera de un corral (puro): un punto afuera, frente al medio del hueco, y uno adentro. Para
## que el buey entre por el medio y no rozando el poste (la malla recorta la cerca sin margen).
static func gate_points(s: Dictionary) -> Array:
	var b := Basis(Vector3.UP, float(s.get("yaw", 0.0)))
	var d: float = float(Sites.BUILDINGS[s.tipo].get("fondo", 4.0)) * 0.5
	return [s.pos + b * Vector3(0.0, 0.0, d + GATE_OUT), s.pos + b * Vector3(0.0, 0.0, d - GATE_IN)]

## ¿`p` está dentro de la cerca del corral? (puro)
static func inside_pen(s: Dictionary, p: Vector3) -> bool:
	var loc := Basis(Vector3.UP, float(s.get("yaw", 0.0))).inverse() * (p - (s.pos as Vector3))
	return absf(loc.x) < float(Sites.BUILDINGS[s.tipo].get("ancho", 0.0)) * 0.5 and absf(loc.z) < float(Sites.BUILDINGS[s.tipo].get("fondo", 0.0)) * 0.5

## Los que viven en la estaca se mudan a un corral con lugar (el más cerca). Devuelve los que se
## mudaron: [[buey, corral], …].
func house(sites: Sites) -> Array:
	var moved: Array = []
	for ox in oxen:
		if int(ox.corral) >= 0 and not sites.get_site(int(ox.corral)).is_empty(): continue
		var best := {}
		var best_d := INF
		for s in sites.sites:
			if free_places(s) <= 0: continue
			var d := Vector2(s.pos.x - ox.pos.x, s.pos.z - ox.pos.z).length()
			if d < best_d:
				best_d = d
				best = s
		if best.is_empty():
			ox.corral = -1
			continue
		ox.corral = int(best.id)
		moved.append([ox, int(best.id)])
	if not moved.is_empty(): changed.emit()
	return moved

## El aviso (puro).
static func moved_text(names: Array, where: String) -> String:
	if names.size() == 1: return "El buey %s se va a vivir %s." % [names[0], where]
	return "Los bueyes %s y %s se van a vivir %s." % [", ".join(names.slice(0, names.size() - 1)), names.back(), where]

# ── Guardar y cargar (sección "bueyes") ─────────────────────────────────────

func save_state() -> Dictionary:
	return {"siguiente": next_id, "estaca": [stake.x, stake.y, stake.z] if stake != Vector3.INF else null,
		"bueyes": oxen.map(func(ox): return {"id": ox.id, "nombre": ox.nombre, "corral": ox.corral, "pos": [ox.pos.x, ox.pos.y, ox.pos.z]})}

func load_state(d: Dictionary) -> void:
	next_id = maxi(SaveGame.whole(d, "siguiente", 1), 1)
	var e = d.get("estaca")
	if e is Array and (e as Array).size() == 3: stake = Vector3(float(e[0]), float(e[1]), float(e[2]))
	oxen.clear()
	for o in d.get("bueyes", []):
		if not o is Dictionary: continue
		var p = o.get("pos", [])
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2])) if p is Array and (p as Array).size() == 3 else (stake if stake != Vector3.INF else Vector3.ZERO)
		oxen.append({"id": SaveGame.whole(o, "id", next_id), "nombre": SaveGame.text(o, "nombre", "Buey"), "corral": SaveGame.whole(o, "corral", -1), "pos": pos})
		next_id = maxi(next_id, int(oxen.back().id) + 1)
	changed.emit()
