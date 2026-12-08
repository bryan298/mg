extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La auditoría acumulada (pedido del usuario, 6-dic noche: "vas a ir agregando los edificios ya probados en
## simultáneo, por si sale algún error de un solo se arregla"). El granero y el almacén con su gente y, junto, cada
## estructura ya auditada, en el orden de la lista (ORDEN, hasta `hasta=`), puesta donde la pondría un jugador y con
## toda su gente. Tres días de verano. Al final, por estructura: lo que hizo (lo producido de lo suyo), adónde fue
## (sus pilas, el granero, el almacén), las horas de su gente trabajando y esperando (y por qué), y los chequeos
## que se fueron sumando al auditar cada una (CHEQUEOS). Con `foco=<tipo>`, el rastro paso por paso de su gente.
## Se le dan trabajadores (llegan en bote) y comida de sobra: lo que se mira es que cada cosa funcione, no el hambre.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 --fixed-fps 30 -s tools/sondas/auditoria.gd -- semilla=1234 paso=fijo [hasta=cazador] [foco=cazador] [dias=3]
const ORDEN := ["cazador", "recolectora", "pescador", "granja", "molino", "panaderia", "salina", "saladero", "lenador", "lenera", "aserradero", "deposito",
	"cantera", "barrero", "horno_tejas", "choza", "curtiduria", "zapatero", "tejedor", "sastre", "pozo", "puesto", "curandera", "corral", "campana", "cementerio", "fosa"]
const PEONS := 5   ## peones libres además de todos los puestos (eran 3: la choza, los árboles del depósito y la mejora a la vez
                   ## tardaban tres días; el jugador que lee "no avanza" pone más peones)
## Lo que un taller necesita y en tres días de verano no se produce (el trigo es de otoño; la leña llega con la
## leñera, más adelante en la lista): se deja en la pila de quien lo hace (si está) o en la del almacén, como lo
## que quedó de antes. Así se ve que el taller lo vaya a buscar y lo use.
## La piel del cazador da 2 o 3 en tres días y la usan dos talleres; el lino es de la primavera (los campos de la sonda
## son de nabo y habas): se dejan en la pila del cazador y en la de la granja, como lo guardado de antes.
const SEED := {"molino": {"grano": 30}, "panaderia": {"leña": 20}, "curtiduria": {"piel": 6}, "zapatero": {"piel": 6}, "tejedor": {"lino": 16}}
var OUT: String = _fotos() + "/salmar_sondas/reinicio/auditoria/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hasta := "cazador"
var foco := ""
var days := 3
var seed := 1234
var day0 := 0
var ids := {}               ## tipo → obra
var granary := -1
var store := -1
var made0 := {}             ## lo producido al empezar (tipo de cosa → n)
var hours := {}             ## obra → {"trabaja": h, "espera: …": h, …}
var last_hour := -1
var last_step := {}         ## persona → lo que hacía (para el rastro del foco)
var low_health := 100.0
var low_who := ""
var low_food := 100.0
var low_water := 100.0
var low_food_who := ""
var low_water_who := ""
var deaths0 := 0
var houses_for := {}       ## tipo → la choza que el jugador le puso al lado (por el aviso de lejos)
var start_day := 8         ## `dia=`: el día de arranque (8, verano; 1, primavera para ver la siembra)
var fields_of := []        ## los campos de la granja
var _alive := {}
var dep_seen := 0
var dep_last := 0
var dep_expected := 0
var marked_trees: Array = []
var bad_deaths: Array = []
var seen_in_granary := {}  ## lo más que hubo de cada cosa en el granero (lo que llega se come o se pudre)
var house_max := {}        ## casa → lo más que tuvo: {despensa, agua, lena, gente}
var sleep_home := 0        ## horas de noche durmiendo en su casa (los que tienen casa)
var sleep_away := 0        ## y fuera de ella
var sleep_where := {}      ## quién durmió fuera de su casa → a cuántos m
var upgrade_house := -1    ## la casa que la sonda manda a mejorar (la choza, el día 2)
var upgrade_tried := false
var grow_said := ""        ## lo que decía su ficha antes de mejorarla
var grow_could := false
var mejora_last := ""
var choza_done := false
var upgrade_done := false
var seen_in_store := {}    ## lo más que hubo de cada cosa en los almacenes
var garb0 := {}            ## persona → lo que le duraba la ropa al empezar ({abrigo, ropa, zapatos})
# Los servicios: lo que la sonda hace pasar el día 2 (un herido, la campana, un muerto de la aldea y uno de afuera)
var well_uses := 0         ## personas-hora sacando agua del pozo de la aldea
var idle_peon_h := 0       ## horas de peón esperando en el campamento con material libre para una obra
var stall_trips := 0       ## horas del mercader llevándole algo a una casa
var stall_max := 0         ## lo más que tuvo el puesto de mercado (comida + leña + agua)
var hurt_id := -1          ## el herido (la curandera)
var hurt_at := -1.0
var bell_rang := -1        ## la hora en que la sonda tocó la campana
var bell_out := ""         ## los que seguían afuera a la hora y media
var bell_hidden := -1.0    ## qué parte estaba adentro
var bell_back := -1        ## los que volvieron a su puesto después
var dead_id := -1          ## el de la aldea que se muere (el cementerio)
var stranger_id := -1      ## el cuerpo de afuera (la fosa)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("hasta="): hasta = a.get_slice("=", 1)
		if a.begins_with("foco="): foco = a.get_slice("=", 1)
		if a.begins_with("dias="): days = int(a.get_slice("=", 1))
		if a.begins_with("semilla="): seed = int(a.get_slice("=", 1))
		if a.begins_with("dia="): start_day = int(a.get_slice("=", 1))
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

## Las estructuras de esta corrida: las de ORDEN hasta `hasta` (incluida).
func _audited() -> Array:
	var out: Array = []
	for tipo in ORDEN:
		out.append(tipo)
		if tipo == hasta: break
	return out

# ── Dónde va cada una (como un jugador) ─────────────────────────────────────

## ¿Sirve `q` para `tipo`? (lo que dice la herramienta de construir, y sin árboles encima, que el chequeo no mira)
func _ok(tipo: String, q: Vector3) -> bool:
	m.build_tool.tipo = tipo
	return m.build_tool.check(q) == "" and m.harvest.ids_in(q, float(m.sites.BUILDINGS[tipo].radio) + 1.0, "arbol", 1).is_empty()

## El mejor lugar en anillos de `from` a `to` m de `c`: el primero que sirve si `score` no se da, si no el de menor puntaje.
func _spot(tipo: String, c: Vector3, from: int, to: int, score: Callable = Callable()) -> Vector3:
	var best := Vector3.INF
	var best_v := INF
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = c + Vector3(cos(k * TAU / 24.0 + 0.3), 0, sin(k * TAU / 24.0 + 0.3)) * float(ring)
			if not _ok(tipo, q): continue
			if not score.is_valid(): return q
			var v: float = float(score.call(q))
			if v < best_v:
				best_v = v
				best = q
	return best

## Como _spot, de a 1,5 m y 64 rumbos: para lo que va en una franja angosta (la salina en la orilla). El giro, el que
## le daría la herramienta (la salina se gira sola hacia el mar).
func _spot_fine(tipo: String, c: Vector3, from: int, to: int) -> Vector3:
	m.build_tool.tipo = tipo
	var why := {}
	for ring2 in range(from * 2, to * 2, 3):
		for k in 64:
			var q: Vector3 = c + Vector3(cos(k * TAU / 64.0), 0, sin(k * TAU / 64.0)) * (float(ring2) * 0.5)
			m.build_tool._face_sea(q)
			var w: String = m.build_tool.check(q)
			if w == "": return q
			why[w] = int(why.get(w, 0)) + 1
	var top := ""
	for w in why: if top == "" or int(why[w]) > int(why[top]): top = w
	print("SIN LUGAR para %s alrededor de %s: lo más común, «%s»" % [tipo, str(c.snapped(Vector3.ONE)), top])
	return Vector3.INF

func _place(tipo: String) -> Vector3:
	var camp: Vector3 = t.spawn
	var info: Dictionary = m.sites.BUILDINGS[tipo]
	match tipo:
		"cazador":   # en la aldea, del lado del manchón más cerca (su zona se pone sola sobre él)
			return _spot(tipo, camp, 30, 70, func(q): return _nearest_herd_d(q))
		"recolectora", "lenador", "lenera":   # donde más tiene para juntar en su zona, cerca de la aldea
			var what := String(info.get("cosecha", "arbol"))
			return _spot(tipo, camp, 25, 90, func(q): return -float(m.harvest.ids_in(q, float(info.zona), what, clock.day).size()) + Vector2(q.x - camp.x, q.z - camp.z).length() * 0.05)
		"salina":   # en la orilla del mar, casi al nivel del agua (una franja angosta): fino, primero junto al pescador
			var c0: Vector3 = m.sites.get_site(int(ids["pescador"])).pos if ids.has("pescador") else camp
			var q := _spot_fine(tipo, c0, 4, 90)
			return q if q != Vector3.INF else _spot_fine(tipo, camp, 10, 260)
		"pescador", "cantera", "barrero":   # su lugar (la costa, las rocas, la orilla): lo dice la herramienta
			return _spot(tipo, camp, 12, 220)
		"horno_tejas":
			return _spot(tipo, m.sites.get_site(int(ids.get("barrero", -1))).pos if ids.has("barrero") else camp, 8, 40)
		"saladero":   # junto a la salina (su sal); sin salina no hay saladero que valga (el mapa sin costa)
			if not ids.has("salina"): return Vector3.INF
			return _spot(tipo, m.sites.get_site(int(ids["salina"])).pos, 8, 40)
		"curtiduria", "zapatero":
			return _spot(tipo, m.sites.get_site(int(ids.get("cazador", -1))).pos if ids.has("cazador") else camp, 8, 30)
		"sastre":
			return _spot(tipo, m.sites.get_site(int(ids.get("tejedor", -1))).pos if ids.has("tejedor") else camp, 8, 30)
		"panaderia":
			return _spot(tipo, m.sites.get_site(int(ids.get("molino", -1))).pos if ids.has("molino") else camp, 10, 45)
		"puesto":   # junto a las casas (reparte a las que tiene a Market.RADIUS): al lado de la choza con más vecinas
			var radius: float = float(load("res://src/work/market.gd").RADIUS)
			var best_h := Vector3.INF
			var best_n := -1
			for h in m.sites.sites:
				if String(h.tipo) != "choza" or String(h.estado) != "lista": continue
				var n: int = m.sites.sites.filter(func(o): return String(o.tipo) == "choza" and String(o.estado) == "lista" and Vector2(o.pos.x - h.pos.x, o.pos.z - h.pos.z).length() <= radius * 1.5).size()
				if n > best_n:
					best_n = n
					best_h = h.pos
			return _spot(tipo, best_h if best_h != Vector3.INF else camp, 6, 30)
		_:   # en la calle, cerca del campamento
			return _spot(tipo, camp, 14, 70)

## Los campos de la granja, como los traza el jugador: dos de 7 × 7 a su alrededor (en su área), uno de nabos y
## otro de habas. En verano se dejan maduros (lo sembrado en primavera): así se ve la cosecha en tres días; en
## primavera, vacíos: se ve arar, sembrar, crecer y cosechar.
func _farm_fields(farm: int) -> void:
	var near: Vector3 = m.sites.get_site(farm).pos
	var ground := func(p: Vector3) -> String:
		if t.is_water(p.x, p.z) or t.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
		if t.slope_deg(p.x, p.z) > 10.0: return "mucha pendiente"
		return ""
	for plan in [["nabo", "habas", "barbecho"], ["habas", "nabo", "barbecho"]]:
		var blockers: Array = [[t.spawn, 16.0, "el campamento"]]
		for sd in m.sites.sites: blockers.append([sd.pos, float(m.sites.BUILDINGS[sd.tipo].radio) + 1.5, "una obra"])
		for f in m.fields.fields: blockers.append([f.pos, 7.0 * 2.0 * 1.42, "un campo"])
		for i in m.harvest.nodes.size():
			if m.harvest.gone.has(i) or m.harvest.nodes[i].tipo == "pesca": continue
			var hp: Vector3 = m.harvest.nodes[i].pos
			if Vector2(hp.x - near.x, hp.z - near.z).length() < 70.0: blockers.append([hp, float(m.harvest.nodes[i].get("r", 0.5)) + 0.5, "algo"])
		var at := Vector3.INF
		for ring in range(16, 45, 2):
			if at != Vector3.INF: break
			for k in 24:
				var q := near + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
				if m.fields.check(q, 0.0, 7, 7, ground, blockers) == "":
					at = q
					break
		if at == Vector3.INF:
			print("CAMPO: no hubo lugar")
			continue
		var fid: int = m.fields.add(at, 0.0, 7, 7)
		var f: Dictionary = m.fields.get_field(fid)
		f.plan = plan
		if (int((clock.day - 1) / 7) % 4) >= 1:   # verano u otoño: lo sembrado en primavera, ya maduro
			var c: Dictionary = load("res://src/people/people_balance.gd").CROPS[plan[0]]
			f.crop = plan[0]
			f.stage = "maduro"
			f.grown = float(c.dias)
			f.ripe_at = float(clock.day) + clock.hour / 24.0
		fields_of.append(fid)
		print("CAMPO %d de %s a %d m de la granja%s" % [fid, plan[0], roundi(Vector2(at.x - near.x, at.z - near.z).length()), " (maduro)" if String(f.stage) == "maduro" else ""])

## Dónde dejar lo de SEED: la pila de quien lo hace (la granja para el grano), si no la del almacén, si no la primera.
func _seed_pile(kind: String) -> int:
	var maker := {"grano": "granja", "harina": "molino", "leña": "lenera", "madera": "lenador", "sal": "salina", "arcilla": "barrero", "lino": "granja", "tela": "tejedor", "piel": "cazador"}
	if maker.has(kind) and ids.has(maker[kind]):
		for i in m.stocks.piles.size():
			if int(m.stocks.piles[i].get("obra", -1)) == int(ids[maker[kind]]) and m.stocks.piles[i].tipo == kind: return i
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == store and m.stocks.piles[i].tipo == kind: return i
	return m.stocks.pile_for(kind)

func _any_near(tipo: String, at: Vector3, r: float) -> bool:
	for sd in m.sites.sites:
		if String(sd.tipo) == tipo and Vector2(sd.pos.x - at.x, sd.pos.z - at.z).length() <= r: return true
	return false

func _nearest_herd_d(q: Vector3) -> float:
	var best := INF
	for pl in m.wildlife.places:
		if String(pl.especie) == "ciervo": best = minf(best, Vector2(pl.centro.x - q.x, pl.centro.z - q.z).length())
	return best

## Una obra por hacer (la choza: la levantan los peones con lo que pide y su trabajo).
func _obra_site(tipo: String, at: Vector3) -> int:
	m.build_tool.set_active(true, tipo)
	m.build_tool.yaw = atan2(t.spawn.x - at.x, t.spawn.z - at.z)
	var id := int(m.build_tool.place_at(at))
	m.build_tool.set_active(false)
	return id

func _done_site(tipo: String, at: Vector3) -> int:
	m.build_tool.set_active(true, tipo)
	m.build_tool.yaw = atan2(t.spawn.x - at.x, t.spawn.z - at.z)
	var id := int(m.build_tool.place_at(at))
	m.build_tool.set_active(false)
	if id < 0: return id
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

# ── Lo que se mide ──────────────────────────────────────────────────────────

## Lo que hace la obra `id`: las cosas de sus pilas.
func _outputs(tipo: String) -> Array:
	var out: Array = []
	for e in m.sites.BUILDINGS[tipo].get("pilas", []): out.append(String(e[0]))
	return out

func _pile_n(id: int, kind: String) -> int:
	var n := 0
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == id and m.stocks.piles[i].tipo == kind: n += int(m.stocks.piles[i].n)
	return n

func _job_name(p) -> String:
	if int(p.job) < 0: return "peón"
	var s = m.sites.get_site(int(p.job))
	return String(s.tipo) if not s.is_empty() else "peón"

func _workers(id: int) -> Array:
	return m.people.all().filter(func(p): return int(p.job) == id)

## Lo que hace alguien, para las horas: "trabaja", "espera: <por qué>" o "<lo suyo>" (comer, dormir…).
func _doing(p) -> String:
	var st: Dictionary = p.current_step()
	var what := String(st.get("que", ""))
	if what.begins_with("espera en su puesto: ") or what.begins_with("atiende el puesto: "): return "espera: " + what.substr(what.find(":") + 2)
	if what.begins_with("espera en su puesto") or what.begins_with("va a su puesto"): return "a su puesto"
	var k := String(st.get("k", ""))
	if k in ["comer", "beber", "dormir", "tomar", "despensa", "abrigarse", "reposar"] or what.contains("comer") or what.contains("agua") or what.contains("carpa") or what.contains("su choza"): return "lo suyo"
	return "trabaja"

## Los chequeos que se suman al auditar cada estructura (pedido del usuario: que funcione de verdad y produzca).
func _checks_of(tipo: String, id: int, made: Dictionary) -> void:
	var outs := _outputs(tipo)
	var h: Dictionary = hours.get(id, {})
	var work := float(h.get("trabaja", 0.0))
	match tipo:
		"granero", "almacen":
			pass   # lo que traen se ve en lo que llega (GRANERO / ALMACÉN)
		"deposito":   # sin gente: le dejan los troncos y la piedra los que cosechan y los peones
			var felled: int = marked_trees.filter(func(i): return m.harvest.gone.has(i)).size()
			var logs := []
			for i in m.stocks.piles.size():
				if m.stocks.piles[i].tipo == "madera" and int(m.stocks.piles[i].n) > 0: logs.append("%s %d" % [String(m.sites.get_site(int(m.stocks.piles[i].get("obra", -1))).get("tipo", "campamento")) if int(m.stocks.piles[i].get("obra", -1)) >= 0 else "campamento", int(m.stocks.piles[i].n)])
			print("TRONCOS: talados %d de %d marcados · pilas de troncos: %s" % [felled, marked_trees.size(), ", ".join(logs)])
			_check("deposito: le dejan lo talado que le queda más cerca", int(dep_seen) > 0 or felled == 0 or dep_expected == 0, "le dejaron %d en total; le tocaban %d de %d árboles" % [int(dep_seen), dep_expected, marked_trees.size()])
			return
		"choza":
			var cs = m.sites.get_site(id)
			var res: Array = m.people.all().filter(func(q): return int(q.home) == id)
			var now_h: float = m.people_sim.now_hours()
			_check("choza: la levantan los peones", String(cs.estado) == "lista", "estado %s · llegó %s de %s · trabajo %.0f de %.0f · sin llegar: %s · constructores: %s · limpia: %s" % [String(cs.estado), str(m.sites.got_of(cs)), str(m.sites.asks_of(cs)), m.sites.work_done(cs), m.sites.work_need(cs), str(m.sites.blocked(id, now_h)), str(m.sites._builders.get(id, {})), str(m.sites.cleared(cs, m.harvest.gone))])
			_check("choza: se muda gente", not res.is_empty(), ", ".join(res.map(func(q): return "%s (%s)" % [q.name.get_slice(" ", 0), _job_name(q)])))
			var no_food: PackedStringArray = []
			var no_water: PackedStringArray = []
			for hid in house_max:
				var hm: Dictionary = house_max[hid]
				var hs = m.sites.get_site(int(hid))
				var near_g := float(hm.comida_m)   # la comida más cerca que tuvo (más de 70 m no la traen: Decider, HOME_STOCK_M; la ficha lo dice)
				var who_in: Array = m.people.all().filter(func(q): return int(q.home) == int(hid)).map(func(q): return "%s (%s)" % [q.name.get_slice(" ", 0), _job_name(q)])
				print("CASA obra %d · a %d m del campamento · la comida más cerca a %s · nivel %d · vivieron hasta %d (%s) · despensa hasta %d (en camino ahora %d) · agua hasta %d · leña hasta %.0f%s" % [int(hid), roundi(Vector2(hs.pos.x - t.spawn.x, hs.pos.z - t.spawn.z).length()), "—" if near_g == INF else "%d m" % roundi(near_g), m.sites.level_of(hs), int(hm.gente), ", ".join(who_in), int(hm.despensa), m.sites.food_coming(int(hid)), int(hm.agua), float(hm.lena), "" if int(hm.despensa) > 0 else " · la ficha: «%s»" % m.site_card.pantry_words({}, near_g)])
				if int(hm.get("horas", 0)) < 24 or near_g > 70.0: continue   # habitada al menos un día (los que se mudan enseguida, no)
				if int(hm.despensa) == 0: no_food.append("obra %d" % int(hid))
				if int(hm.agua) == 0: no_water.append("obra %d" % int(hid))
			_check("las casas habitadas con comida a menos de 70 m llenan su despensa", no_food.is_empty(), ", ".join(no_food))
			_check("esas casas tienen agua guardada", no_water.is_empty(), ", ".join(no_water))
			print("PEONES OCIOSOS con material libre para una obra: %d horas de peón (de día)" % idle_peon_h)
			_check("el que tiene casa duerme en ella", sleep_away * 10 <= sleep_home + sleep_away, "%d horas en su casa, %d fuera%s" % [sleep_home, sleep_away, "" if sleep_where.is_empty() else ": " + str(sleep_where)])
			if upgrade_house >= 0:
				var u = m.sites.get_site(upgrade_house)
				_check("la ficha dice qué le falta a la casa para crecer", grow_could or grow_said.contains("✗"), grow_said)
				var all_in: bool = u.has("mejora") and m.sites.supplied(upgrade_house) and m.sites.work_done(u) > 0.0
				_check("la mejora a casa: le llevan todo el material y la levantan (o ya es casa de 6 camas)", (m.sites.level_of(u) == 2 and m.sites.beds_of(u) == 6) or all_in, "nivel %d, %d camas%s" % [m.sites.level_of(u), m.sites.beds_of(u), "" if not u.has("mejora") else " · mejorando: llegó %s de %s, trabajo %.0f de %.0f" % [str(m.sites.got_of(u)), str(m.sites.asks_of(u)), m.sites.work_done(u), m.sites.work_need(u)]])
			else:
				_check("hay una casa habitada para mejorar", false, "ninguna casa tenía gente el día 2")
			return
		"pozo":
			_check("pozo: sacan agua de él", well_uses > 0, "%d personas-hora" % well_uses)
			return
		"puesto":
			var homes_served := 0
			for sd in m.sites.sites:
				if m.sites.is_home(sd) and int(load("res://src/work/market.gd").stall_of_home(m.sites, sd).get("id", -1)) == id: homes_served += 1
			_check("puesto: el mercader lo llena", stall_max > 0, "lo más que tuvo: %d" % stall_max)
			_check("puesto: el mercader le lleva a las casas", stall_trips > 0, "%d horas llevándole algo a una casa" % stall_trips)
			_check("puesto: tiene casas a su alcance", homes_served > 0, "%d casas" % homes_served)
			_check("puesto: su gente trabaja", work > 0.0 or _workers(id).is_empty(), "%.0f horas" % work)
			return
		"curandera":
			var hp = m.people.get_person(hurt_id) if hurt_id >= 0 else null
			_check("curandera: cura al herido", hp != null and (hp.treated_until > hurt_at or not hp.wounded), "nadie se lastimó" if hp == null else "%s: vida %d, curado hasta %.1f, %s" % [hp.name, int(hp.health), hp.treated_until, "herido" if hp.wounded else "sano"])
		"campana":
			_check("campana: con la campana se meten adentro (o van)", bell_hidden >= 0.9, "%d %% de los que la oyen y no tienen hambre urgente · afuera: %s" % [roundi(bell_hidden * 100.0), bell_out])
			_check("campana: después vuelven a trabajar", bell_back > 0, "%d" % bell_back)
			return
		"cementerio":
			var dd: Dictionary = m.deaths.get_dead(dead_id) if dead_id >= 0 else {}
			_check("cementerio: entierran al de la aldea", not dd.is_empty() and int(dd.get("tumba", -1)) >= 0 and int(dd.get("obra", -1)) == id, str(dd.get("nombre", "nadie")) + " · tumba %d" % int(dd.get("tumba", -1)))
			return
		"fosa":
			var sd2: Dictionary = m.deaths.get_dead(stranger_id) if stranger_id >= 0 else {}
			_check("fosa: el de afuera va a la fosa común", not sd2.is_empty() and int(sd2.get("obra", -1)) == id, "obra %d · cuerpos en la fosa %d" % [int(sd2.get("obra", -1)), int(m.sites.get_site(id).get("cuerpos", 0))])
			return
		"curtiduria", "zapatero", "sastre":   # lo que hacen llega al almacén, o se lo ponen
			var kind: String = {"curtiduria": "abrigo", "zapatero": "zapatos", "sastre": "ropa"}[tipo]
			var wearing := 0   # los que se pusieron uno nuevo en la corrida (los que llegan en bote traen su abrigo)
			for q in m.people.all():
				var until: float = {"abrigo": q.coat_until, "zapatos": q.shoes_until, "ropa": q.tunic_until}[kind]
				if until > float((garb0.get(q.id, {}) as Dictionary).get(kind, -1.0)) + 0.01: wearing += 1
			_check("%s: produce" % tipo, int(made.get(kind, 0)) > 0, "%s %d" % [kind, int(made.get(kind, 0))])
			# El abrigo, en verano nadie lo busca (traen el suyo) y los almaceneros llevan antes las cargas grandes: queda a mano en su pila
			var own_n := _pile_n(id, kind)
			_check("%s: llega al almacén o se lo ponen%s" % [tipo, " (o queda a mano en su pila)" if kind == "abrigo" else ""], int(seen_in_store.get(kind, 0)) > 0 or wearing > 0 or int(made.get(kind, 0)) == 0 or (kind == "abrigo" and own_n > 0), "en el almacén hasta %d · se lo pusieron %d · en su pila %d" % [int(seen_in_store.get(kind, 0)), wearing, own_n])
			_check("%s: su gente trabaja" % tipo, work > 0.0 or _workers(id).is_empty(), "%.0f horas" % work)
			return
		"cazador":
			_check("cazador: caza y carnea", int(made.get("carne", 0)) > 0 and int(made.get("piel", 0)) > 0, "carne %d, pieles %d" % [int(made.get("carne", 0)), int(made.get("piel", 0))])
			var full_g := ""   # el granero lleno (lo avisa su ficha): la carne espera en la pila del cazador
			for sd in m.sites.sites:
				if String(sd.tipo) != "granero": continue
				var in_g := 0
				for k in m.sites.BUILDINGS.granero.almacena: in_g += _pile_n(int(sd.id), k)
				if in_g >= int(float(m.sites.BUILDINGS.granero.get("tope", 200)) * 0.95): full_g = "el granero obra %d está lleno (%d)" % [int(sd.id), in_g]
			_check("cazador: la carne llega al granero (o el granero está lleno y lo avisa)", int(seen_in_granary.get("carne", 0)) > 0 or int(made.get("carne", 0)) == 0 or days < 3 or full_g != "", "llegaron hasta %d juntas%s" % [int(seen_in_granary.get("carne", 0)), "" if full_g == "" else " · " + full_g])
		_:
			var total := 0
			for k in outs: total += int(made.get(k, 0))
			_check("%s: produce" % tipo, total > 0 or outs.is_empty(), "%s" % str(made))
	_check("%s: su gente trabaja" % tipo, work > 0.0 or _workers(id).is_empty(), "%.0f horas" % work)

func _process(_d: float) -> bool:
	if Reloj.ms() > 1500000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "wildlife" in m or m.wildlife == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = start_day   # 8: verano
			clock.hour = 6.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(6.0)
			var camp: Vector3 = t.spawn
			granary = _done_site("granero", _spot("granero", camp, 14, 40))
			store = _done_site("almacen", _spot("almacen", camp, 16, 46))
			_check("el granero y el almacén puestos", granary >= 0 and store >= 0)
			for id in [granary, store]:
				m.sites.get_site(id)["auto"] = false
				m.sites.set_cupo(id, 2)
			ids["granero"] = granary   # también tienen gente: sus horas y su rastro (foco=granero)
			ids["almacen"] = store
			var seats := 4
			for tipo in _audited():
				if tipo == "cementerio":   # se traza (6 × 2 tumbas) donde entra, y se da hecho
					var cem: Object = load("res://src/work/cemetery.gd")
					var sz: Vector2 = cem.size_of(6, 2)
					var tr := {}
					m.build_tool.set_active(true, "cementerio")
					m.build_tool.yaw = 0.0
					for ring in range(20, 90, 3):
						if not tr.is_empty(): break
						for k in 20:
							var a: Vector3 = camp + Vector3(cos(k * TAU / 20.0 + 0.3), 0, sin(k * TAU / 20.0 + 0.3)) * float(ring)
							var tq: Dictionary = m.build_tool.trace_from(a, a + Vector3(sz.x, 0, sz.y), m.build_tool.yaw)
							if m.build_tool.check_trace(tq) == "":
								tr = tq
								break
					var cid2 := -1
					if not tr.is_empty():
						m.build_tool.trace = tr
						cid2 = int(m.build_tool.place_trace())
					m.build_tool.set_active(false)
					_check("cementerio: hay lugar", cid2 >= 0)
					if cid2 >= 0:
						var cs = m.sites.get_site(cid2)
						cs.llego = m.sites.pide_of(cs).duplicate()
						cs.trabajo = m.sites.work_of(cs)
						cs.estado = "lista"
						m.sites.changed.emit(cid2)
						ids["cementerio"] = cid2
						print("PUESTA cementerio (obra %d) a %d m del campamento" % [cid2, roundi(Vector2(cs.pos.x - camp.x, cs.pos.z - camp.z).length())])
					continue
				if tipo == "choza":   # la choza no se da hecha: la levantan los peones (6 troncos y su trabajo), y se muda alguien
					var cq := _place(tipo)
					var cid := _obra_site(tipo, cq) if cq != Vector3.INF else -1
					_check("choza: hay lugar", cid >= 0)
					if cid >= 0:
						ids["choza"] = cid
						print("OBRA choza (obra %d) a %d m del campamento: la levantan los peones" % [cid, roundi(Vector2(cq.x - camp.x, cq.z - camp.z).length())])
					continue
				var q := _place(tipo)
				var id := _done_site(tipo, q) if q != Vector3.INF else -1
				if id < 0 and tipo in ["salina", "saladero"]:   # sin costa de mar cerca: el mapa no la tiene (no es una falla)
					print("SIN %s: este mapa no tiene orilla de mar a mano" % tipo.to_upper())
					continue
				_check("%s: hay lugar" % tipo, id >= 0, "" if id >= 0 else "ningún lugar sirve")
				if id < 0: continue
				ids[tipo] = id
				if tipo == "granja": _farm_fields(id)
				# La leña del horno (o de la panadería) a más de Storage.HAUL_MAX_M: el jugador pone una leñera cerca
				if tipo in ["horno_tejas", "panaderia"]:
					var hp: Vector3 = m.sites.get_site(id).pos
					var has_wood := false
					for sd in m.sites.sites:
						if String(sd.tipo) in ["lenera", "almacen"] and Vector2(sd.pos.x - hp.x, sd.pos.z - hp.z).length() <= 110.0: has_wood = true
					if not has_wood and ids.has("lenera"):
						var lq := _spot("lenera", hp, 15, 80, func(q): return -float(m.harvest.ids_in(q, 24.0, "arbol", clock.day).size()))
						var lid := _done_site("lenera", lq) if lq != Vector3.INF else -1
						if lid >= 0:
							m.sites.get_site(lid)["auto"] = false
							m.sites.set_cupo(lid, 2)
							seats += 2
						print("LEÑERA CERCA de %s: %s" % [tipo, "obra %d" % lid if lid >= 0 else "no hubo lugar"])
				if tipo == "deposito":   # lo que se le deja es lo que el jugador marca: unos árboles cerca, como para las obras
					var dpos: Vector3 = m.sites.get_site(id).pos
					var near_trees: Array = []
					for i in m.harvest.nodes.size():
						var nd: Dictionary = m.harvest.nodes[i]
						if nd.tipo != "arbol" or m.harvest.gone.has(i) or Vector2(nd.pos.x - dpos.x, nd.pos.z - dpos.z).length() >= 60.0: continue
						var in_zone := false   # fuera de las zonas del leñador y la leñera (esos los talan ellos y van a su pila)
						for sd in m.sites.sites:
							if String(sd.tipo) in ["lenador", "lenera"] and Vector2(nd.pos.x - m.sites.zone_center(sd).x, nd.pos.z - m.sites.zone_center(sd).z).length() <= float(m.sites.BUILDINGS[sd.tipo].zona) + 2.0: in_zone = true
						if not in_zone: near_trees.append(i)
					near_trees = near_trees.slice(0, 8)
					m.harvest.mark(near_trees, true)
					marked_trees = near_trees
					for i in near_trees:   # los que le tocan al depósito: los que tienen su pila como la más cerca (Stocks.drop_pile)
						var dp: int = m.stocks.drop_pile("madera", m.harvest.nodes[i].pos)
						if dp >= 0 and int(m.stocks.piles[dp].get("obra", -1)) == id: dep_expected += 1
					print("MARCADOS %d árboles cerca del depósito" % near_trees.size())
				# El saladero junto a la salina necesita pescado fresco a menos de 80 m: si el pescador queda lejos, el
				# jugador pone otro en esa costa (un saladero junto al mar, con su pescador)
				if tipo == "saladero" and not _any_near("pescador", m.sites.get_site(id).pos, 80.0):
					var fq := _spot_fine("pescador", m.sites.get_site(id).pos, 6, 80)
					var fid := _done_site("pescador", fq) if fq != Vector3.INF else -1
					if fid >= 0:
						m.sites.get_site(fid)["auto"] = false
						m.sites.set_cupo(fid, 2)
						seats += 2
						ids["pescador_costa"] = fid
					print("PESCADOR DE LA COSTA para el saladero: %s" % ("obra %d" % fid if fid >= 0 else "no hubo lugar"))
				var n := int(m.sites.BUILDINGS[tipo].get("puestos", 0))
				m.sites.get_site(id)["auto"] = false
				if n > 0: m.sites.set_cupo(id, n)
				seats += n
				var s = m.sites.get_site(id)
				var zinfo := ""
				if m.sites.BUILDINGS[tipo].has("zona"):
					var zc: Vector3 = m.sites.zone_center(s)
					zinfo = " · zona a %d m de ella" % roundi(Vector2(zc.x - s.pos.x, zc.z - s.pos.z).length())
					if m.sites.BUILDINGS[tipo].has("cosecha"):
						var what := String(m.sites.BUILDINGS[tipo].cosecha)
						zinfo += " · en su zona: %d de %s listos, %d en total" % [m.harvest.ids_in(zc, float(m.sites.BUILDINGS[tipo].zona), what, clock.day).size(), what, m.harvest.nodes.filter(func(nd): return nd.tipo == what and Vector2(nd.pos.x - zc.x, nd.pos.z - zc.z).length() <= float(m.sites.BUILDINGS[tipo].zona)).size()]
				print("PUESTA %s (obra %d) a %d m del campamento%s" % [tipo, id, roundi(Vector2(s.pos.x - camp.x, s.pos.z - camp.z).length()), zinfo])
				# Lo que haría el jugador al leer el aviso de lejos: una choza al lado (el que trabaja lejos se muda solo)
				var work_at: Vector3 = m.sites.zone_center(s) if m.sites.BUILDINGS[tipo].has("zona") else s.pos
				if m.build_tool.far_text(tipo, work_at, [camp]) != "":   # lejos del campamento: una choza propia (si no, la de otro se llena: la saladera quedaba afuera)
					var hq := _spot("choza", s.pos, 8, 30)
					var hid := _done_site("choza", hq) if hq != Vector3.INF else -1
					print("CASA AL LADO de %s: %s" % [tipo, "obra %d a %d m" % [hid, roundi(Vector2(hq.x - s.pos.x, hq.z - s.pos.z).length())] if hid >= 0 else "no hubo lugar"])
					# Y un pozo, si el agua dulce queda lejos (la costa: la salina y el saladero tomaban agua del lago a horas)
					var wq := _spot("pozo", s.pos, 6, 40)
					if wq != Vector3.INF and Vector2(wq.x - s.pos.x, wq.z - s.pos.z).length() < 45.0: print("POZO AL LADO de %s: obra %d" % [tipo, _done_site("pozo", wq)])
					if hid >= 0: houses_for[tipo] = hid
				# Y si lo que hace queda lejos de su granero o su almacén (la ficha dice "hacé otro cerca"), otro al lado
				for st_tipo in ["granero", "almacen"]:
					var keeps: Array = m.sites.BUILDINGS[st_tipo].almacena
					if not _outputs(tipo).any(func(k): return k in keeps): continue
					var near_store := false
					for sd in m.sites.sites:
						if String(sd.tipo) == st_tipo and String(sd.estado) == "lista" and Vector2(sd.pos.x - s.pos.x, sd.pos.z - s.pos.z).length() <= (70.0 if st_tipo == "granero" else 120.0): near_store = true   # lo que se pudre, cerca; lo que dura, hasta Storage.HAUL_MAX_M
					if near_store: continue
					var sq := _spot(st_tipo, s.pos, 10, 40)
					var sid := _done_site(st_tipo, sq) if sq != Vector3.INF else -1
					if sid >= 0:
						m.sites.get_site(sid)["auto"] = false
						m.sites.set_cupo(sid, 2)
						seats += 2
						if m.build_tool.far_text(st_tipo, sq, [camp]) != "":   # sus despenseros también duermen cerca
							var hq2 := _spot("choza", sq, 8, 30)
							if hq2 != Vector3.INF: _done_site("choza", hq2)
					print("%s AL LADO de %s: %s" % [st_tipo.to_upper(), tipo, "obra %d" % sid if sid >= 0 else "no hubo lugar"])
			# Gente para todos los puestos y los peones (llegan en bote), y comida de sobra
			var adults: int = m.people.all().filter(func(p): return p.stage(float(clock.day)) in ["adulto", "anciano"]).size()
			if adults < seats + PEONS:
				# De a dos, como los botes del juego: los que llegan juntos viven juntos (Homes.families), y una "familia"
				# de 17 no entraba en ninguna choza (nadie se mudaba cerca de su trabajo)
				var got := 0
				var k := 0
				while got < seats + PEONS - adults + 2:
					got += m.people.add_arrivals(2, seed + 7 * k, camp, 6.0, t, float(clock.day)).size()
					k += 1
				print("LLEGAN %d para los puestos, de a dos" % got)
			for k in ["galleta", "queso", "pescado"]: m.stocks.deposit(k, 15 * m.people.count())
			for tipo in ids:
				for k in SEED.get(tipo, {}):
					var to := _seed_pile(String(k))
					if to >= 0: m.stocks.deposit_at(to, String(k), int(SEED[tipo][k]))
					print("SEMBRADO para %s: %d de %s en %s" % [tipo, int(SEED[tipo][k]), k, "la pila %d" % to if to >= 0 else "ninguna pila"])
			for k in ["galleta", "queso", "pescado", "manzanas", "bayas", "carne", "pan", "nabo", "habas", "pescado_fresco", "madera", "piedra", "leña", "tablones", "tejas", "piel", "abrigo", "tela", "ropa", "zapatos", "harina", "grano", "lino", "sal", "arcilla"]:
				made0[k] = int(m.stocks.produced.get(k, 0))
			deaths0 = int(m.people_sim.stats.get("deaths", 0))
			for q in m.people.all(): garb0[q.id] = {"abrigo": q.coat_until, "ropa": q.tunic_until, "zapatos": q.shoes_until}
			m.sites.pantry_changed.connect(func(hid):   # lo que entra a una despensa y se come en la misma hora también cuenta
				var hs = m.sites.get_site(hid)
				if hs.is_empty() or String(hs.tipo) != "choza": return
				var hm: Dictionary = house_max.get(int(hid), {"despensa": 0, "agua": 0, "lena": 0.0, "gente": 0, "comida_m": INF})
				hm.despensa = maxi(int(hm.despensa), m.sites.pantry_total(hs))
				house_max[int(hid)] = hm)
			root.get_node("/root/Events").person_died.connect(func(id, who, cause):
				print("MURIÓ día %d %05.2f h: %s (%s) · antes: %s" % [clock.day, clock.hour, who, cause, String(_alive.get(id, "?"))])
				if cause != "vejez": bad_deaths.append(who + " (" + cause + ")"))
			m.people_sim.jobs_dirty = true
			day0 = clock.day
			clock.running = true
			clock.set_speed(10.0)
			_next()
		1:
			# El rastro del foco: cada paso de su gente, con sus necesidades
			var traced: Array = []
			if foco.begins_with("persona:"): traced = m.people.all().filter(func(p): return p.name.begins_with(foco.substr(8)))
			elif foco == "peones": traced = m.people.all().filter(func(p): return int(p.job) < 0 and p.stage(float(clock.day)) in ["adulto", "anciano"])
			elif foco != "" and ids.has(foco): traced = _workers(int(ids[foco]))
			if not traced.is_empty():
				for p in traced:
					var w := String(p.current_step().get("que", ""))
					if String(last_step.get(p.id, "")) != w:
						last_step[p.id] = w
						print("PASO %s día %d %05.2f h · %s · comida %d agua %d descanso %d calor %d vida %d%s · lleva %s" % [p.name.get_slice(" ", 0), clock.day, clock.hour, w, int(p.needs.get("saciedad", 0)), int(p.needs.get("hidratacion", 0)), int(p.needs.get("descanso", 0)), int(p.needs.get("calor", 0)), int(p.health), "" if p.sick == "" else " · enferma/o: " + p.sick, p.carry])
			if ids.has("deposito"):   # en cada cuadro: lo que le dejan se lo puede llevar enseguida el aserradero de al lado
				var dn: int = _pile_n(int(ids.deposito), "madera") + _pile_n(int(ids.deposito), "piedra")
				if dn > dep_last: dep_seen += dn - dep_last
				dep_last = dn
			var hh := int(clock.hour)
			if hh != last_hour:
				last_hour = hh
				for tipo in ids:
					var id := int(ids[tipo])
					var h: Dictionary = hours.get(id, {})
					for p in _workers(id):
						var key := _doing(p)
						h[key] = float(h.get(key, 0.0)) + 1.0
					hours[id] = h
				for k in m.sites.BUILDINGS.almacen.almacena:   # en todos los almacenes
					var in_st := 0
					for sd in m.sites.sites:
						if String(sd.tipo) == "almacen": in_st += _pile_n(int(sd.id), k)
					seen_in_store[k] = maxi(int(seen_in_store.get(k, 0)), in_st)
				for k in m.sites.BUILDINGS.granero.almacena:   # en todos los graneros
					var in_all := 0
					for sd in m.sites.sites:
						if String(sd.tipo) == "granero": in_all += _pile_n(int(sd.id), k)
					seen_in_granary[k] = maxi(int(seen_in_granary.get(k, 0)), in_all)
				# Las casas: lo más que tuvieron, y dónde duerme de noche el que tiene casa
				for sd in m.sites.sites:
					if String(sd.tipo) != "choza" or String(sd.estado) != "lista": continue
					var hm: Dictionary = house_max.get(int(sd.id), {"despensa": 0, "agua": 0, "lena": 0.0, "gente": 0, "comida_m": INF})
					var hdoor: Vector3 = m.sites.door_of(sd)
					for k in m.stocks.free_by_kind():   # la comida libre más cerca de la puerta (más de 70 m, no la traen: Decider)
						var fi: int = m.stocks.pile_of(k, hdoor)
						if fi >= 0: hm.comida_m = minf(float(hm.comida_m), Vector2(m.stocks.piles[fi].uso.x - hdoor.x, m.stocks.piles[fi].uso.z - hdoor.z).length())
					hm.despensa = maxi(int(hm.despensa), m.sites.pantry_total(sd))
					hm.agua = maxi(int(hm.agua), m.sites.water_of(sd))
					hm.lena = maxf(float(hm.lena), m.sites.firewood_of(sd))
					var n_in: int = m.people.all().filter(func(q): return int(q.home) == int(sd.id)).size()
					hm.gente = maxi(int(hm.gente), n_in)
					if n_in > 0: hm["horas"] = int(hm.get("horas", 0)) + 1
					house_max[int(sd.id)] = hm
				if hh >= 22 or hh < 4:
					for p in m.people.all():
						if int(p.home) < 0 or String(p.current_step().get("k", "")) != "dormir": continue
						var hs = m.sites.get_site(int(p.home))
						if hs.is_empty(): continue
						var dd: float = Vector2(p.position.x - hs.pos.x, p.position.z - hs.pos.z).length()
						if dd <= float(m.sites.BUILDINGS.choza.radio) + 3.0: sleep_home += 1
						else:
							sleep_away += 1
							sleep_where[p.name.get_slice(" ", 0)] = roundi(dd)
				# La mejora de la casa: el día 1 al mediodía, la casa habitada más cerca del almacén (de ahí salen los tablones)
				if ids.has("choza") and not upgrade_tried and clock.hour >= 12.0:
					upgrade_tried = true
					var sp: Vector3 = m.sites.get_site(store).pos
					var bd := INF
					for sd in m.sites.sites:
						if String(sd.tipo) != "choza" or String(sd.estado) != "lista": continue
						if m.people.all().filter(func(q): return int(q.home) == int(sd.id)).is_empty(): continue
						var d0: float = Vector2(sd.pos.x - sp.x, sd.pos.z - sp.z).length()
						if d0 < bd:
							bd = d0
							upgrade_house = int(sd.id)
					if upgrade_house >= 0:
						var us = m.sites.get_site(upgrade_house)
						var res: Array = m.people.all().filter(func(q): return int(q.home) == upgrade_house)
						var tx: Dictionary = m.site_card.grow_text(us, m.sites.house_snapshot(us, res, float(clock.day) + clock.hour / 24.0))
						grow_said = "%s · %s" % [String(tx.titulo), String(tx.lineas).replace("\n", " · ")]
						grow_could = bool(tx.puede)
						print("FICHA DE LA CASA obra %d (%s): %s" % [upgrade_house, ", ".join(res.map(func(q): return q.name.get_slice(" ", 0))), grow_said])
						print("MEJORA a casa pedida por la sonda: %s (lo que se mira es que le lleven el material y la levanten)" % str(m.sites.start_upgrade(upgrade_house)))
						# Los tablones y las tejas de antes, en el almacén: el horno arranca tarde (espera la arcilla) y sus primeras
						# tejas salen el día 2 o 3; lo que se mide acá es el acarreo y la obra (el horno y el aserradero, aparte)
						for k in ["tablones", "tejas"]:
							var tp := _seed_pile(k)
							if tp >= 0: m.stocks.deposit_at(tp, k, int(m.sites.asks_of(us).get(k, 0)))
							print("SEMBRADO para la mejora: %d %s en la pila %d" % [int(m.sites.asks_of(us).get(k, 0)), k, tp])
				# Los peones esperando sin hacer nada mientras una obra espera material que hay libre (lo que cuesta la regla de la hora)
				var pending := false
				var fa: Dictionary = m.stocks.free_all()
				for sd in m.sites.sites:
					if not m.sites.in_works(sd): continue
					for k in m.sites.asks_of(sd):
						if m.sites.missing(int(sd.id), k) > 0 and int(fa.get(k, 0)) > 0: pending = true
				if pending and hh >= 6 and hh < 19:
					for q in m.people.all():
						if int(q.job) < 0 and q.stage(float(clock.day)) in ["adulto", "anciano"] and "campamento" in String(q.current_step().get("que", "")): idle_peon_h += 1
				for q in m.people.all():   # el mercader que le lleva a una casa
					if "a una casa" in String(q.current_step().get("que", "")) and "le lleva" in String(q.current_step().get("que", "")): stall_trips += 1
				if ids.has("pozo"):   # los que sacan agua del pozo de la aldea
					var wp: Vector3 = m.sites.get_site(int(ids.pozo)).pos
					for q in m.people.all():
						var wq := String(q.current_step().get("que", ""))
						if Vector2(q.position.x - wp.x, q.position.z - wp.z).length() <= 4.0 and ("agua" in wq or "balde" in wq): well_uses += 1
				if ids.has("puesto"):
					var ss = m.sites.get_site(int(ids.puesto))
					stall_max = maxi(stall_max, m.sites.pantry_total(ss) + m.sites.water_of(ss) + int(m.sites.firewood_of(ss)))
				var adults_now: Array = m.people.all().filter(func(q): return q.stage(float(clock.day)) in ["adulto", "anciano"])
				if clock.day == day0 + 1:
					if hh == 8 and ids.has("curandera") and hurt_id < 0:   # un peón se lastima (una mordida, un golpe)
						# Llegan dos en bote solo para esto (así no cambian las familias ni los puestos de la aldea): uno lastimado
						for q in m.people.add_arrivals(1, seed + 901, t.spawn, 6.0, t, float(clock.day)):
							if true:
								q.health = 50.0
								q.wounded = true
								hurt_id = q.id
								hurt_at = float(clock.day) + clock.hour / 24.0
								print("HERIDO día %d %02d h: %s (%s), vida 50" % [clock.day, hh, q.name, _job_name(q)])
								break
					if hh == 9 and ids.has("cementerio") and dead_id < 0:   # se muere uno de la aldea, y aparece un cuerpo de afuera
						for q in m.people.add_arrivals(1, seed + 902, t.spawn, 6.0, t, float(clock.day)):
							if q.id != hurt_id:
								dead_id = q.id
								print("MUERE día %d %02d h: %s (la sonda; %s)" % [clock.day, hh, q.name, _job_name(q)])
								m.people_sim.die(q, "vejez")
								break
					if hh == 9 and ids.has("fosa") and stranger_id < 0:
						var stranger = load("res://src/people/person.gd").new()
						stranger.id = 90000
						stranger.name = "Forastero"
						var sp0: Vector3 = t.spawn + Vector3(18, 0, 6)
						var dd: Dictionary = m.deaths.add(stranger, "pelea", float(clock.day) + clock.hour / 24.0, sp0, 0.0)
						dd["enemigo"] = true
						stranger_id = int(dd.id)
						print("CUERPO DE AFUERA día %d %02d h: a 19 m del campamento" % [clock.day, hh])
					if hh == 11 and ids.has("campana") and bell_rang < 0:   # el jugador toca la campana un rato
						m.sites.set_ringing(int(ids.campana), true)
						bell_rang = hh
						print("CAMPANA día %d %02d h: la sonda la toca" % [clock.day, hh])
					if bell_rang >= 0 and hh == bell_rang + 2 and bell_hidden < 0.0:
						# Los que la oyen (PeopleSim.BELL_SEND_M, 160 m) y no tienen hambre o sed urgentes (primero comen: así está
						# hecha), menos el cazador, que vigila junto a la campana; adentro o yendo a la casa, cumplen
						var bp: Vector3 = m.sites.get_site(int(ids.campana)).pos
						var should: Array = adults_now.filter(func(q): return Vector2(q.position.x - bp.x, q.position.z - bp.z).length() <= 160.0 and float(q.needs.get("saciedad", 100.0)) >= 25.0 and float(q.needs.get("hidratacion", 100.0)) >= 25.0 and not "vigila" in String(q.current_step().get("que", "")))
						var outside: Array = should.filter(func(q): return not q.hidden() and not "campana" in String(q.current_step().get("que", "")))
						bell_hidden = 1.0 - float(outside.size()) / float(maxi(should.size(), 1))
						var nh: float = m.people_sim.now_hours()
						bell_out = ", ".join(outside.slice(0, 6).map(func(q): return "%s: %s (a %d m de la campana%s%s)" % [q.name.get_slice(" ", 0), String(q.current_step().get("que", "")), roundi(Vector2(q.position.x - bp.x, q.position.z - bp.z).length()), "; salió a comer hace %.1f h" % (nh - float(m.people_sim._bell_out[q.id])) if m.people_sim._bell_out.has(q.id) else "", "; no llegó a la puerta hace %.1f h" % (nh - float(m.people_sim._bell_failed[q.id])) if m.people_sim._bell_failed.has(q.id) else ""]))
						m.sites.set_ringing(int(ids.campana), false)
						print("CAMPANA día %d %02d h: adentro %d %% · afuera: %s · la sonda la para" % [clock.day, hh, roundi(bell_hidden * 100.0), bell_out])
					if bell_rang >= 0 and hh == bell_rang + 5 and bell_back < 0:
						bell_back = adults_now.filter(func(q): return int(q.job) >= 0 and _doing(q) == "trabaja").size()
						print("CAMPANA día %d %02d h: trabajando otra vez %d" % [clock.day, hh, bell_back])
				if ids.has("choza") and not choza_done and m.sites.supplied(int(ids.choza)):   # con todo el material: ¿por qué no la levantan?
					var nb: int = m.sites.next_build(t.spawn, m.people_sim.now_hours(), false, m.harvest.gone)
					if hh % 2 == 0: print("CHOZA día %d %02d h: sin llegar %s · la que toca desde el campamento: obra %d · constructores %s" % [clock.day, hh, str(m.sites.blocked(int(ids.choza), m.people_sim.now_hours())), nb, str(m.sites._builders.get(int(ids.choza), {}))])
				if ids.has("choza") and not choza_done and String(m.sites.get_site(int(ids.choza)).estado) == "lista":
					choza_done = true
					print("CHOZA LISTA día %d %02d h (la levantaron los peones)" % [clock.day, hh])
				if upgrade_house >= 0 and not m.sites.get_site(upgrade_house).has("mejora") and m.sites.level_of(m.sites.get_site(upgrade_house)) == 2 and not upgrade_done:
					upgrade_done = true
					print("MEJORA TERMINADA día %d %02d h: casa de 6 camas" % [clock.day, hh])
				if upgrade_house >= 0 and m.sites.get_site(upgrade_house).has("mejora"):   # lo que le va llegando a la mejora
					var got_s := str(m.sites.got_of(m.sites.get_site(upgrade_house)))
					if got_s != mejora_last:
						mejora_last = got_s
						print("MEJORA día %d %02d h: llegó %s · libres: %s" % [clock.day, hh, got_s, str(["tablones", "tejas", "piedra"].map(func(k): return "%s %d" % [k, int(m.stocks.free_all().get(k, 0))]))])
				if upgrade_house >= 0 and m.sites.get_site(upgrade_house).has("mejora") and hh % 3 == 0:   # quién tiene las tejas
					for i in m.stocks.piles.size():
						if m.stocks.piles[i].tipo != "tejas" or int(m.stocks.piles[i].n) <= 0: continue
						var holders: PackedStringArray = []
						for who in m.stocks._held:
							if int(m.stocks._held[who]) != i: continue
							var hp = m.people.get_person(int(who)) if m.people.has_method("get_person") else null
							holders.append("%s %d: %s" % [hp.name.get_slice(" ", 0) if hp else str(who), int(m.stocks._held_n.get(who, 1)), String(hp.current_step().get("que", "")) if hp else "?"])
						print("TEJAS día %d %02d h: pila %d (obra %d) con %d, libres %d · las tienen: %s" % [clock.day, hh, i, int(m.stocks.piles[i].get("obra", -1)), int(m.stocks.piles[i].n), m.stocks.free_of(i), ", ".join(holders)])
				# Quién se murió: el que estaba la hora anterior y ya no está
				var now_ids := {}
				for p in m.people.all(): now_ids[p.id] = "%s (%s, %s) con comida %d agua %d calor %d descanso %d vida %d · %s" % [p.name, _job_name(p), "casa" if int(p.home) >= 0 else "carpa", int(p.needs.get("saciedad", 0)), int(p.needs.get("hidratacion", 0)), int(p.needs.get("calor", 0)), int(p.needs.get("descanso", 0)), int(p.health), String(p.current_step().get("que", ""))]
				for id in _alive:
					if not now_ids.has(id): print("MURIÓ día %d %02d h: %s" % [clock.day, hh, _alive[id]])
				_alive = now_ids
				for p in m.people.all():
					if p.id == hurt_id: continue   # el herido de la sonda (la curandera) no cuenta
					# La vida perdida con hambre o sed fuertes (una anciana que se lastima talando no es hambre: Person.elder_hurts)
					var starving: bool = float(p.needs.get("saciedad", 100.0)) < 25.0 or float(p.needs.get("hidratacion", 100.0)) < 25.0
					if starving and float(p.health) < low_health: low_who = "%s (%s, vive en %s)" % [p.name, _job_name(p), "una casa" if int(p.home) >= 0 else "carpa"]
					if starving: low_health = minf(low_health, float(p.health))
					if float(p.needs.get("saciedad", 100.0)) < low_food: low_food_who = "%s (%s)" % [p.name.get_slice(" ", 0), _job_name(p)]
					low_food = minf(low_food, float(p.needs.get("saciedad", 100.0)))
					if float(p.needs.get("hidratacion", 100.0)) < low_water: low_water_who = "%s (%s)" % [p.name.get_slice(" ", 0), _job_name(p)]
					low_water = minf(low_water, float(p.needs.get("hidratacion", 100.0)))
			if clock.day >= day0 + days:
				clock.set_speed(0.0)
				_next()
		2:
			if _wait(600): return false
			var made := {}
			for k in made0: made[k] = int(m.stocks.produced.get(k, 0)) - int(made0[k])
			print("PRODUCIDO: %s" % str(made.keys().filter(func(k): return int(made[k]) != 0).map(func(k): return "%s %d" % [k, int(made[k])])))
			print("GRANERO: %s" % str(m.sites.BUILDINGS.granero.almacena.filter(func(k): return _pile_n(granary, k) > 0).map(func(k): return "%s %d" % [k, _pile_n(granary, k)])))
			print("ALMACÉN: %s" % str(m.sites.BUILDINGS.almacen.almacena.filter(func(k): return _pile_n(store, k) > 0).map(func(k): return "%s %d" % [k, _pile_n(store, k)])))
			for sd in m.sites.sites:   # todos los graneros y almacenes (los que el jugador puso cerca de lo que se produce)
				if not String(sd.tipo) in ["granero", "almacen"]: continue
				var got: PackedStringArray = []
				for k in m.sites.BUILDINGS[sd.tipo].almacena:
					if _pile_n(int(sd.id), k) > 0: got.append("%s %d" % [k, _pile_n(int(sd.id), k)])
				print("DEPÓSITO %s obra %d · gente %d · guarda: %s" % [sd.tipo, int(sd.id), _workers(int(sd.id)).size(), ", ".join(got)])
			for tipo in ids:
				var id := int(ids[tipo])
				var piles: PackedStringArray = []
				for k in _outputs(String(m.sites.get_site(id).tipo)): piles.append("%s %d" % [k, _pile_n(id, k)])
				print("ESTRUCTURA %s · gente %d · horas %s · en sus pilas: %s" % [tipo, _workers(id).size(), str(hours.get(id, {})), ", ".join(piles)])
				if houses_for.has(tipo):   # a una casa cerca de su trabajo (la de al lado, o la de otra obra vecina)
					var sp: Vector3 = m.sites.get_site(id).pos
					var moved: int = _workers(id).filter(func(p): return int(p.home) >= 0 and Vector2(m.sites.get_site(int(p.home)).pos.x - sp.x, m.sites.get_site(int(p.home)).pos.z - sp.z).length() <= float(m.build_tool.FAR_WORK_M)).size()   # lo que la ficha da por cerca
					var where: PackedStringArray = []
					for w in _workers(id): where.append("%s en %s" % [w.name.get_slice(" ", 0), ("una casa a %d m" % roundi(Vector2(m.sites.get_site(int(w.home)).pos.x - sp.x, m.sites.get_site(int(w.home)).pos.z - sp.z).length())) if int(w.home) >= 0 else "carpa"])
					var hs = m.sites.get_site(int(houses_for[tipo]))
					var in_it: int = m.people.all().filter(func(q): return int(q.home) == int(houses_for[tipo])).size()
					var warn: String = m.site_card.far_beds_text(m.sites.get_site(id), _workers(id), m.sites, t.spawn)
					_check("%s: su gente vive cerca de su trabajo, o la ficha lo avisa" % tipo, moved > 0 or warn != "", "%d de %d · %s · la choza de al lado tiene %d de %d · la ficha: «%s»" % [moved, _workers(id).size(), ", ".join(where), in_it, int(m.sites.beds_of(hs)), warn])
				_checks_of(String(m.sites.get_site(id).tipo) if tipo != "granero" and tipo != "almacen" else tipo, id, made)
			_check("nadie murió (sin contar la vejez de los que llegan en bote)", bad_deaths.is_empty(), ", ".join(bad_deaths))
			_check("nadie perdió vida de hambre o sed", low_health >= 95.0, "vida mínima %d%s · comida mínima %d (%s) · agua mínima %d (%s)" % [int(low_health), "" if low_who == "" else " (" + low_who + ")", int(low_food), low_food_who, int(low_water), low_water_who])
			_focus_on(m.sites.get_site(int(ids[foco])).pos if foco != "" and ids.has(foco) else t.spawn, 70.0)
			if foco != "" and ids.has(foco): m.site_card.select(int(ids[foco]))
			_next()
		3:
			if _wait(1200): return false
			if not has_meta("foto1"):
				set_meta("foto1", true)
				_shot("auditoria_%s_%d.png" % [foco if foco != "" else hasta, seed])
				# La ficha de una casa con la despensa vacía (el texto nuevo, que no se corte)
				var far_h := -1
				for sd in m.sites.sites:
					if String(sd.tipo) == "choza" and String(sd.estado) == "lista" and m.sites.pantry_total(sd) == 0 and m.people.all().any(func(q): return int(q.home) == int(sd.id)): far_h = int(sd.id)
				if far_h >= 0:
					_focus_on(m.sites.get_site(far_h).pos, 30.0)
					m.site_card.select(far_h)
					print("FICHA DE CASA sin despensa: obra %d · «%s»" % [far_h, m.site_card._pantry_text.text])
					t0 = Reloj.ms()
					return false
			elif not has_meta("foto2"):
				set_meta("foto2", true)
				_shot("auditoria_casa_despensa_%d.png" % seed)
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
