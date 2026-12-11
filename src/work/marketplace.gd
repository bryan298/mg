class_name Marketplace
extends RefCounted
## El mercado por área, como Manor Lords (7-dic, pedido del usuario; referencia docs/referencias/mercado/mercado_1.jpg;
## diseño en docs/referencias/prompt_mercado.md). El jugador lo traza punto por punto, de la forma que quiera
## (rectangular, triangular, libre: "la gente es creativa"), y adentro entran los puestos que caben: en filas que se
## miran de a dos, con un pasillo en el medio, paralelas al lado más largo. Mientras traza, la herramienta muestra la
## forma que quedaría y un puntito blanco donde iría cada puesto (MarketTool). Esto es lo puro (test_mercado_area).

const STALL_W: float = 3.4        ## lo que ocupa un puesto a lo largo de la fila
const STALL_D: float = 2.8        ## y de fondo (el mostrador mira al pasillo)
const STALL_GAP: float = 0.6      ## entre dos puestos de la misma fila
const AISLE: float = 3.0          ## el pasillo entre dos filas que se miran
const BACK_GAP: float = 0.8       ## entre dos filas de espaldas
const EDGE_PAD: float = 0.5       ## del borde del área al puesto (la cerca)
const MIN_POINTS: int = 3
const MAX_POINTS: int = 10
const MIN_EDGE: float = 2.0
const MIN_AREA: float = 30.0      ## m²: menos no entra ni un puesto con su pasillo
## Sin rango (el usuario, 8-dic): como Manor Lords, abastece a toda la aldea y a las más cerca primero (Market.delivery_job).
const SNAP_CLOSE: float = 1.8     ## un clic a menos de esto del primer punto cierra la forma

## El área del polígono en el plano (puro; con signo: positiva en un sentido, negativa en el otro).
static func signed_area(poly: Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p: Vector3 = poly[i]
		var q: Vector3 = poly[(i + 1) % poly.size()]
		a += p.x * q.z - q.x * p.z
	return a * 0.5

static func area(poly: Array) -> float:
	return absf(signed_area(poly))

## El centro (el promedio de las puntas: alcanza para mirar y medir).
static func center(poly: Array) -> Vector3:
	var c := Vector3.ZERO
	for p in poly: c += p
	return c / maxf(poly.size(), 1)

## ¿`p` está adentro del polígono? (puro; vale para formas cóncavas)
static func inside(poly: Array, p: Vector3) -> bool:
	var hit := false
	var j := poly.size() - 1
	for i in poly.size():
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[j]
		if (a.z > p.z) != (b.z > p.z) and p.x < (b.x - a.x) * (p.z - a.z) / (b.z - a.z) + a.x: hit = not hit
		j = i
	return hit

## ¿El borde se cruza consigo mismo? (puro)
static func self_crossing(poly: Array) -> bool:
	var n := poly.size()
	for i in n:
		for j in range(i + 1, n):
			if absi(i - j) <= 1 or (i == 0 and j == n - 1): continue   # lados vecinos
			if Walls.cross_t(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n], 0.0001) >= 0.0: return true
	return false

## Por qué no sirve la forma (puro): "" si sirve.
static func shape_why(poly: Array) -> String:
	if poly.size() < MIN_POINTS: return "faltan puntos (por lo menos tres)"
	if poly.size() > MAX_POINTS: return "demasiados puntos"
	for i in poly.size():
		if Walls.length_of(poly[i], poly[(i + 1) % poly.size()]) < MIN_EDGE: return "un lado muy corto"
	if self_crossing(poly): return "el borde se cruza"
	if area(poly) < MIN_AREA: return "muy chico"
	return ""

## La dirección del lado más largo (puro): las filas van paralelas a él.
static func main_dir(poly: Array) -> Vector3:
	var best := Vector3.RIGHT
	var best_l := -1.0
	for i in poly.size():
		var d: Vector3 = poly[(i + 1) % poly.size()] - poly[i]
		d.y = 0.0
		if d.length() > best_l:
			best_l = d.length()
			best = d.normalized()
	return best

## ¿Entra un puesto con centro `c`, girado con su frente hacia `f`? (puro) Las cuatro puntas con el margen del borde,
## el centro y el lugar del cliente delante del mostrador, adentro.
static func fits(poly: Array, c: Vector3, f: Vector3) -> bool:
	var s := Vector3(-f.z, 0.0, f.x)
	var hw := STALL_W * 0.5 + EDGE_PAD
	var hd := STALL_D * 0.5 + EDGE_PAD
	for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		if not inside(poly, c + s * hw * float(k[0]) + f * hd * float(k[1])): return false
	return inside(poly, c) and inside(poly, c + f * (STALL_D * 0.5 + 1.2))

## Los lugares de los puestos (puro): [[centro, frente], …], con el frente hacia el pasillo. Filas paralelas al lado más
## largo, de a dos mirándose (fila, pasillo, fila, espaldas, fila, pasillo…); se prueban corrimientos de la grilla y
## queda el que más puestos mete. Lo que no entra entero, no va.
static func slots(poly: Array) -> Array:
	if shape_why(poly) != "": return []
	var u := main_dir(poly)
	var v := Vector3(-u.z, 0.0, u.x)
	var c0 := center(poly)
	var umin := INF
	var umax := -INF
	var vmin := INF
	var vmax := -INF
	for p in poly:
		var d: Vector3 = p - c0
		umin = minf(umin, d.dot(u))
		umax = maxf(umax, d.dot(u))
		vmin = minf(vmin, d.dot(v))
		vmax = maxf(vmax, d.dot(v))
	var period := STALL_D * 2.0 + AISLE + BACK_GAP   # dos filas que se miran y la espalda con el par siguiente
	var step := STALL_W + STALL_GAP
	var best: Array = []
	for ov in 6:
		for ou in 4:
			var out: Array = []
			var v0 := vmin + float(ov) / 6.0 * period - period
			while v0 < vmax + period:
				for row in 2:   # la de abajo mira hacia +v (al pasillo), la de arriba hacia −v
					var vc := v0 + STALL_D * 0.5 if row == 0 else v0 + STALL_D * 1.5 + AISLE
					var f := v if row == 0 else -v
					var u0 := umin + float(ou) / 4.0 * step - step
					while u0 < umax + step:
						var c := c0 + u * u0 + v * vc
						if fits(poly, c, f): out.append([Vector3(c.x, 0.0, c.z), f])
						u0 += step
				v0 += period
			if out.size() > best.size(): best = out
	return best

## El giro de un puesto con el frente hacia `f` (+Z del modelo).
static func yaw_of(f: Vector3) -> float:
	return atan2(f.x, f.z)

## Lo que pide (propuesto): la cerca por metro de borde y cada puesto aparte (se levanta de a uno).
static func cost(poly: Array, stalls: int) -> Dictionary:
	var perim := 0.0
	for i in poly.size(): perim += Walls.length_of(poly[i], poly[(i + 1) % poly.size()])
	return {"madera": int(ceil(perim / 4.0)) + stalls * 4}

## Los tramos de cerca (puro): cada lado, con una entrada de 3 m en el medio si mide más de 7 m. [[a, b], …]
static func fence(poly: Array) -> Array:
	var out: Array = []
	for i in poly.size():
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % poly.size()]
		var l := Walls.length_of(a, b)
		if l > 7.0:
			var g := 1.5 / l
			out.append([a, a.lerp(b, 0.5 - g)])
			out.append([a.lerp(b, 0.5 + g), b])
		else: out.append([a, b])
	return out

## Qué tan cerca queda de `points` (puro): la distancia media desde el borde (adentro, 0). Para elegir dónde trazarlo
## (el jugador emulado): sin rango, lo que cuesta es lo que camina el mercader.
static func mean_dist(poly: Array, points: Array) -> float:
	if poly.size() < 3 or points.is_empty(): return INF
	var sum := 0.0
	for q in points:
		if inside(poly, q): continue
		var d := INF
		for i in poly.size(): d = minf(d, Walls.dist_to(poly[i], poly[(i + 1) % poly.size()], q))
		sum += d
	return sum / float(points.size())

# ── Los rubros (5.51): qué vende cada puesto ─────────────────────────────────────────────────────

const RUBROS := ["verduras", "pescado", "lena", "panos"]
## Lo que lleva cada rubro (las claves de Market) y el reparto propuesto entre los puestos.
const RUBRO_GOODS := {"verduras": ["comida", "agua"], "pescado": ["comida"], "lena": ["leña"], "panos": ["ropa"]}
const RUBRO_SHARE := {"verduras": 0.40, "lena": 0.25, "pescado": 0.20, "panos": 0.15}
const MEAT_FISH := ["pescado", "pescado_fresco", "pescado_ahumado", "pescado_seco", "anguila", "carne", "carne_ahumada"]
const CLOTHES := ["abrigo", "ropa", "zapatos"]
const RUBRO_NAME := {"verduras": "verduras y pan", "pescado": "pescado y carne", "lena": "leña y carbón", "panos": "paños y cuero"}

## ¿La comida `kind` es del rubro `r`? (puro) El pescado y la carne, del puesto de pescado; lo demás, del de verduras.
static func food_of_rubro(kind: String, r: String) -> bool:
	if r == "pescado": return MEAT_FISH.has(kind)
	if r == "verduras": return not MEAT_FISH.has(kind)
	return false

## Qué rubro le toca a cada uno de `n` puestos (puro), según lo que hay en la aldea: `supply` = rubro → cuánto hay
## (en las pilas). Un rubro sin nada no lleva puestos; los demás se reparten los lugares según RUBRO_SHARE (redondeado
## por el mayor resto, todos con por lo menos uno si alcanzan los lugares). Sin nada de nada, todos de verduras.
## Los puestos de un rubro quedan juntos (como en un mercado de verdad: la fila del pescado).
static func assign_rubros(n: int, supply: Dictionary) -> Array:
	if n <= 0: return []
	var live: Array = RUBROS.filter(func(r): return int(supply.get(r, 0)) > 0)
	if live.is_empty(): live = ["verduras"]
	var total := 0.0
	for r in live: total += float(RUBRO_SHARE[r])
	var count := {}
	var left := n
	for r in live:
		count[r] = int(floor(float(n) * float(RUBRO_SHARE[r]) / total))
		left -= int(count[r])
	var bumped := {}
	if n >= live.size():   # cada rubro vivo, por lo menos uno
		for r in live:
			if int(count[r]) == 0:
				count[r] = 1
				left -= 1
				bumped[r] = true
	var order: Array = live.filter(func(r): return not bumped.has(r))   # lo que sobra, al de mayor resto (no al que ya subió a uno: el revisor)
	if order.is_empty(): order = live.duplicate()
	order.sort_custom(func(a, b): return fmod(float(n) * float(RUBRO_SHARE[a]) / total, 1.0) > fmod(float(n) * float(RUBRO_SHARE[b]) / total, 1.0))
	var k := 0
	while left > 0:
		count[order[k % order.size()]] = int(count[order[k % order.size()]]) + 1
		left -= 1
		k += 1
	while left < 0:   # se pasó por los "por lo menos uno": le saca al que más tiene
		var most: String = live[0]
		for r in live: if int(count[r]) > int(count[most]): most = r
		count[most] = int(count[most]) - 1
		left += 1
	var out: Array = []
	for r in RUBROS:
		for i in int(count.get(r, 0)): out.append(r)
	return out

const IDLE_HOURS: int = 18        ## un puesto sin nada que hacer tantas horas del día cambia de rubro
const CHANGE_WAIT_DAYS: int = 2   ## el que deja de traer para cambiar, si en tantos días no se vació, vuelve a lo suyo
const GIVE_UP := "×"              ## en `rebalance`: el puesto deja de esperar para cambiar
const REST_DAYS: int = 3          ## el que abandonó un cambio, tantos días sin que lo vuelvan a elegir

## El reacomodo de los puestos de un mercado (puro; una vez por día, 5.51). `stalls`: [{id, rubro, vacio: sin nada de lo
## suyo en el mostrador ni en camino, stock: cuánto tiene, ocioso: horas del día sin nada que traer ni repartir, cambia_a:
## el rubro al que va (o ""), espera: días que lleva esperando para cambiar, con_gente: tiene mercader, descansa: abandonó
## un cambio hace poco}].
## Devuelve [[id, rubro nuevo], …] (cambia ya), [[id, "→" + rubro], …] (deja de traer y cambia cuando se vacíe) y
## [[id, GIVE_UP], …] (vuelve a lo suyo):
##   - el que estaba por cambiar y ya se vació, cambia; si pasaron CHANGE_WAIT_DAYS y no se vació (sin mercader, la ropa
##     que nadie viene a buscar, la leña con calor), vuelve a lo suyo (el revisor: quedaba sin traer ni cambiar);
##   - el que pasó el día sin nada que hacer y está vacío, al rubro que más le falta contra el reparto de lo que hay;
##   - un rubro que tiene de qué y le faltan puestos (contra `assign_rubros`), si nadie está ocioso: uno del que más
##     sobra deja de traer y cambia al vaciarse (así un rubro que no había al abrir aparece cuando hay).
static func rebalance(stalls: Array, supply: Dictionary) -> Array:
	var out: Array = []
	if stalls.is_empty(): return out
	var target := assign_rubros(stalls.size(), supply)
	var have := {}
	for st in stalls:
		var r := String(st.cambia_a) if String(st.get("cambia_a", "")) != "" else String(st.rubro)
		have[r] = int(have.get(r, 0)) + 1
	var gap := func(r: String) -> int: return target.count(r) - int(have.get(r, 0))
	for st in stalls:   # los que ya se vaciaron para cambiar, y los que se cansaron de esperar
		if String(st.get("cambia_a", "")) == "": continue
		if bool(st.vacio): out.append([int(st.id), String(st.cambia_a)])
		elif int(st.get("espera", 0)) >= CHANGE_WAIT_DAYS:
			out.append([int(st.id), GIVE_UP])
			have[String(st.cambia_a)] = int(have.get(String(st.cambia_a), 0)) - 1
			have[String(st.rubro)] = int(have.get(String(st.rubro), 0)) + 1
	for st in stalls:   # los ociosos y vacíos, al que más falta
		if String(st.get("cambia_a", "")) != "" or not bool(st.vacio) or int(st.get("ocioso", 0)) < IDLE_HOURS: continue
		var best := ""
		var best_gap := 0
		for r in RUBROS:
			if r != String(st.rubro) and int(supply.get(r, 0)) > 0 and int(gap.call(r)) > best_gap:
				best_gap = int(gap.call(r))
				best = r
		if best == "": continue
		have[String(st.rubro)] = int(have.get(String(st.rubro), 0)) - 1
		have[best] = int(have.get(best, 0)) + 1
		out.append([int(st.id), best])
	for r in RUBROS:   # un rubro que tiene de qué y le faltan puestos: uno del que más sobra, al vaciarse
		if int(supply.get(r, 0)) <= 0 or int(gap.call(r)) <= 0 or int(have.get(r, 0)) > 0 and int(gap.call(r)) < 2: continue
		var over := ""
		for o in RUBROS:
			if o != r and int(gap.call(o)) < 0 and (over == "" or int(gap.call(o)) < int(gap.call(over))): over = o
		if over == "": continue
		var pick := {}   # el que menos tiene: se vacía antes (el revisor). No el que descansa de un cambio abandonado, ni uno sin
		# mercader con mercadería (nadie la reparte: no se vaciaría nunca; el asesor)
		for st in stalls:
			if bool(st.get("descansa", false)) or (not bool(st.get("con_gente", true)) and not bool(st.vacio)): continue
			if String(st.rubro) == over and String(st.get("cambia_a", "")) == "" and not out.any(func(x): return int(x[0]) == int(st.id)):
				if pick.is_empty() or int(st.get("stock", 0)) < int(pick.get("stock", 0)): pick = st
		if pick.is_empty(): continue
		out.append([int(pick.id), "→" + r])
		have[over] = int(have.get(over, 0)) - 1
		have[r] = int(have.get(r, 0)) + 1
	return out

