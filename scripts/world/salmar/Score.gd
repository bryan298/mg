class_name Score
extends RefCounted
## ═══════════════════════════════════════════════════════════════════════════
##  Puntaje de la partida (biblia de diseño: Presagios, «más riesgo, más puntaje»)
## ═══════════════════════════════════════════════════════════════════════════
##  Suma lo que la aldea logró y lo multiplica por los Presagios elegidos: el mismo
##  Salmar con Invierno eterno y Sin faros vale casi el doble. Se ve en el Consejo,
##  en el cartel del final o de la caída y en la tarjeta de la partida.
## ═══════════════════════════════════════════════════════════════════════════

const POINTS := {
	"day": 2,            ## por cada día vivido
	"pop": 10,           ## por cada habitante
	"tier": 250,         ## por cada nivel (aldea, pueblo, villa portuaria)
	"faro": 150,         ## por cada faro encendido
	"island": 120,       ## por cada isla sometida
	"saber": 60,         ## por cada Saber de los Fareros
	"ending": 1500,      ## por cada final alcanzado
}
## Lo que suma cada Presagio al multiplicador (más duro, más suma).
const PRESAGE_WEIGHT := {"invierno_eterno": 0.30, "mareas_vivas": 0.25, "peste_bruma": 0.25, "sin_faros": 0.40}

## `s`: day, pop, tier, faros, islands, saberes, endings, presages (Array).
## → {base, mult, total}
static func compute(s: Dictionary) -> Dictionary:
	var base := 0
	base += int(s.get("day", 0)) * int(POINTS.day)
	base += int(s.get("pop", 0)) * int(POINTS.pop)
	base += int(s.get("tier", 0)) * int(POINTS.tier)
	base += int(s.get("faros", 0)) * int(POINTS.faro)
	base += int(s.get("islands", 0)) * int(POINTS.island)
	base += int(s.get("saberes", 0)) * int(POINTS.saber)
	base += int(s.get("endings", 0)) * int(POINTS.ending)
	var m := multiplier(s.get("presages", []))
	return {"base": base, "mult": m, "total": int(round(base * m))}

static func multiplier(presages: Array) -> float:
	var m := 1.0
	for p in presages:
		m += float(PRESAGE_WEIGHT.get(String(p), 0.0))
	return m

## "2.340" (punto de miles, como se escribe en castellano).
static func fmt(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "." + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return ("-" if n < 0 else "") + t + out

## "Puntaje: 2.340" o "Puntaje: 3.627 (×1,55 por los Presagios)".
static func line(r: Dictionary) -> String:
	var t := "Puntaje: %s" % fmt(int(r.get("total", 0)))
	var m: float = float(r.get("mult", 1.0))
	if m > 1.001:
		t += " (×%s por los Presagios)" % ("%.2f" % m).replace(".", ",")
	return t

## El puntaje de la partida en curso.
static func current_state(tree: SceneTree) -> Dictionary:
	var s := {"presages": Presagios.active.duplicate()}
	var gm = tree.root.get_node_or_null("GameManager3D")
	s["day"] = int(gm.day) if gm else 0
	var svc = tree.root.get_node_or_null("Services")
	var vm = svc.villager_manager if svc else null
	var pop := 0
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_alive: pop += 1
	s["pop"] = pop
	s["tier"] = SettlementTiers.current.tier if SettlementTiers.current else 0
	var ls = tree.get_first_node_in_group("lighthouse_system")
	s["faros"] = int(ls.lit_count()) if ls and ls.has_method("lit_count") else 0
	var islands := 0
	var bm = tree.root.get_node_or_null("Main/BoatManager")
	if bm and bm.has_method("get_all_islands"):
		for i in bm.get_all_islands():
			if i.is_conquered: islands += 1
	s["islands"] = islands
	s["saberes"] = Saberes.current.owned.size() if Saberes.current else 0
	s["endings"] = Endings.current.reached.size() if Endings.current else 0
	return compute(s)
