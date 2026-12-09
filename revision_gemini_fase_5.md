# Revisión de código — FASE 5: La economía (pilas, reservas y oficios)

- **Proyecto:** Salmar (Godot 4.7.2 / GDScript 2.0), rama `reinicio` (árbol de trabajo actual).
- **Alcance:** Auditoría de solo lectura según `docs/AUDITORIA_GEMINI.md` (sección 0 y FASE 5). No se repiten los 10 hallazgos ya corregidos de `revision_gemini.md`.
- **Archivos revisados:** `src/people/stocks.gd`, `src/work/storage.gd`, `src/work/market.gd`, `src/work/marketplace.gd`, `src/work/crafts.gd`, `src/work/farming.gd`, `src/work/fields.gd`, `src/work/field_soil.gd`, `src/work/jobs.gd`, `src/work/limits.gd`, `src/work/homes.gd`, `src/work/charcoal.gd`, `src/work/livestock.gd`, `src/work/demolition.gd`, `src/work/deposits.gd`, `src/work/barrows.gd`, `src/work/oxen.gd`, `src/work/roads.gd`, `src/work/sites.gd`, `src/work/ledger.gd`, `src/world/harvest.gd`, `src/people/decider.gd`, `src/people/people_sim.gd`, `src/people/people_balance.gd`, `src/main/main.gd` y secciones 5.23, 5.35–5.36, 5.45–5.49, 5.51–5.52 de `docs/ALDEANOS.md`.

---

## Resumen de hallazgos

| # | Severidad | Certeza | Clase de error | Archivo principal | Título |
|---|---|---|---|---|---|
| 1 | **Alta** | Seguro | Conservación rota / transmutación | `src/people/stocks.gd:177-182` | `Stocks.put_back` convierte bienes sin pila abierta en `piles[0]` (galleta) |
| 2 | **Media** | Seguro | Sub-reserva / estado incoherente | `src/people/decider.gd:911-928, 1074-1081` | `despensa`, `abastecer` y `saladero` reservan 1 unidad en `Stocks` cuando retiran lotes de 2 a 4 |
| 3 | **Media** | Seguro | Robo de reserva | `src/work/sites.gd:801-810, 945-953` | `take_food` y `take_water_from` ignoran `_pantry_held` / `_water_held` al sacar varias porciones |
| 4 | **Media** | Seguro | Techo ignorado / desborde | `src/work/storage.gd:129, 144` | `Storage.next_haul` evalúa `CAMP_FILL` sin `store_coming` ni acotar `n`: desborda hasta 196/200 |
| 5 | **Media** | Seguro | Rechazo de entrega parcial | `src/work/sites.gd:1748-1760` | `Sites.deliver` rechaza toda la carga si `got + n > want` sin entrada en `_haulers` |
| 6 | **Media** | Seguro | Tránsito sin contabilizar | `src/people/decider.gd:711-720` y `src/main/main.gd:808-834` | El puesto de `paños` no contabiliza ropa en camino: `_stall_stock` lo ve vacío y `_count_idle_stalls` lo marca ocioso |
| 7 | **Media** | Seguro | Recurso inalcanzable sin bloqueo | `src/people/stocks.gd:110-119` y `src/people/people_sim.gd:3273-3345` | `Stocks` carece de `_blocked` y `comer`/`despensa` no filtran pilas peligrosas ni tras muros |
| 8 | **Baja** | Seguro | Doble asignación de semilla | `src/work/fields.gd:104-118` | `Fields.next_job` no cuenta en `committed` las franjas de `"sembrar"` ya reservadas en `_strips` |
| 9 | **Baja** | Seguro | Diagnóstico inconsistente | `src/work/storage.gd:152-154, 178-188` | `Storage.wait_why` y `skip_why` no excluyen los puestos de `paños` como hace `next_haul` |

---

## Hallazgos detallados

### Hallazgo 1 — `Stocks.put_back` transmuta bienes sin pila abierta en `piles[0]` (galleta de barco)

- **Archivo y líneas:** `src/people/stocks.gd:177-182`, `src/work/demolition.gd:49-64`, `src/main/main.gd:1013-1020`, `src/people/people_sim.gd:860-865, 889, 2972-2989, 3121-3125`
- **Código citado:**
```gdscript
# src/people/stocks.gd:177-182
func put_back(kind: String, n: int = 1, near: Vector3 = Vector3.INF) -> void:
	if piles.is_empty() or kind == "" or n <= 0: return
	var to := drop_pile(kind, near) if near != Vector3.INF else -1
	if to < 0: to = maxi(pile_for(kind), 0)
	piles[to].n = int(piles[to].n) + n
	changed.emit(to)
```
```gdscript
# src/work/demolition.gd:49-64
static func why_not(sites: Sites, stocks: Stocks, id: int) -> String:
	...
	var ids := ids_of(sites, id)
	var own := own_piles(stocks, ids)
	var kinds: Array = piles_hold(stocks, own).keys()
	for x in ids:
		var xs := sites.get_site(int(x))
		kinds += (Sites.demolish_yield(xs).back as Dictionary).keys()
		if xs.has("mejora"): kinds += (xs.mejora.llego as Dictionary).keys()
	var nowhere := no_place(stocks, kinds, own)
```
```gdscript
# src/people/people_sim.gd:2981-2989 (forget_sites)
		if not hit:
			for j in range(maxi(p.step, 0), p.plan.size()):
				var st: Dictionary = p.plan[j]
				for key in SITE_KEYS:
					if st.has(key) and gone.has(int(st[key])): hit = true
				if st.has("pila") and own.has(int(st.pila)): hit = true
				if st.has("x") and _near_any(Plan.target(st), spots): hit = true
				if hit: break
		if hit and not p.plan.is_empty(): interrupt(p)
```
```gdscript
# src/people/people_sim.gd:889 ("comer") y 3121-3125 ("_drop")
			if p.carry_n > 0 and stocks: stocks.put_back(ate, p.carry_n, p.position)
...
		if p.carry != "":
			if not bool(Stocks.catalog(p.carry).get("sin_pila", false)):
				stocks.put_back(p.carry, maxi(p.carry_n, 1), p.position)
```
- **Qué falla y escenario concreto:**
  `Demolition.why_not` comprueba que haya otra pila abierta solo para lo que queda en las pilas del edificio demolido (`piles_hold`) y su reembolso (`demolish_yield`), pero no para lo que ya está en la mano de los aldeanos (`p.carry`) ni en las despensas de las casas. Además, `forget_sites` solo inspecciona los pasos pendientes (`p.step .. p.plan.size()`), así que un aldeano que ya pasó `"tomar"` y camina hacia su casa o hacia una obra no es interrumpido.
  1. El jugador construye un único `gallinero` (produce `"huevos"`, que no están en `granero.almacena` ni en el campamento) o un único `aserradero` sin `almacen` (produce `"tablones"`).
  2. Un aldeano recoge los últimos 4 `"huevos"` para su despensa (o saca 2 `"huevos"` de su despensa para comer) y la pila del gallinero queda en `0`.
  3. El jugador demuele el gallinero: `piles_hold` está vacío, `Demolition.why_not` devuelve `""` y `main.gd:1019` cierra la única pila de `"huevos"` (`cerrada = true`).
  4. Al aldeano le sobra 1 huevo al comer (`people_sim.gd:889`), no le caben todos en la despensa (`people_sim.gd:862`) o es interrumpido (`_drop`, `people_sim.gd:3123`): llama a `stocks.put_back("huevos", n, p.position)`.
  5. `drop_pile("huevos", ...)` devuelve `-1`, `pile_for("huevos")` devuelve `-1`, y `maxi(-1, 0)` devuelve **`0`**, sumando `n` a `piles[0].n` (**`"galleta"`**, la primera pila del campamento). Los huevos —o tablones, tejas, sal, leche, harina, lino, mineral, arcos, flechas— se **transmutan silenciosamente en galletas de barco**, rompiendo la conservación por tipo (`produced` / `eaten` / `amount`).
  - *Efecto colateral relacionado en cancelación:* en `src/main/main.gd:991-993` (`_on_site_cancelled`), `stocks.deposit_at(stocks.drop_pile(k, at), k, int(back[k]))` cae en `deposit(k, n)` que devuelve `false` si no hay pila abierta de `k` (p. ej. si se demolió el único aserradero vacío mientras una mejora de casa ya tenía 4 `"tablones"` entregados y luego se cancela la mejora): esos 4 tablones desaparecen sin aviso.
- **Certeza:** **Seguro.** Causa (`stocks.gd:180`) y caminos de disparo (`demolition.gd:57`, `people_sim.gd:889, 2982, 3123`) citados y verificables directamente.
- **Severidad:** **Alta.**
- **Clase de error:** Pérdida/transmutación de bienes y rotura de la invariante de conservación.
- **Cómo se comprobaría:** Prueba GUT unitaria: crear `Stocks` con las pilas del campamento (`piles[0].tipo == "galleta"`, `n = 85`), añadir una pila de `"huevos"` con `n = 0` y marcarla `cerrada = true`, llamar `stocks.put_back("huevos", 3, Vector3.ZERO)`. Verificar que `stocks.piles[0].n` sube a `88` (se crearon 3 galletas de la nada a partir de 3 huevos).

---

### Hallazgo 2 — `Decider.choose` reserva solo 1 unidad (`reserve_n = 1`) en `"despensa"`, `"abastecer"` y el saladero (`job_fish`), aunque el plan retira lotes de 2 a 4 y promete el lote entero a la casa

- **Archivo y líneas:** `src/people/decider.gd:663, 911-928, 1074-1081`, `src/people/stocks.gd:124-131, 159-166`
- **Código citado:**
```gdscript
# src/people/decider.gd:663
	var reserve_n := 1               ## cuántas reserva de la pila `reserve` (con la carretilla, varias)
```
```gdscript
# src/people/decider.gd:911-928
		"oficio" when job_fish >= 0:   # el saladero (11e): pescado fresco de la pila más cerca, a la mesa, a salarlo
			reserve = job_fish
			var pile: Dictionary = stocks.piles[job_fish]
			var table := Sites.table_of(job_site)
			var n := mini(PeopleBalance.SALT_BATCH, mini(maxi(stocks.free_of(job_fish), 1), salt_left))
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar pescado fresco para salar"),
				Plan.take(job_fish, pile.centro, "agarra pescado fresco", n),
				Plan.go_to(free_spot(around(table, 0.9, from, 6), taken), "lleva el pescado a la mesa del saladero"),
				Plan.salt_fish(int(job_site.id), table, "sala el pescado")]
		"abastecer":   # a la pila de leña (o de carbón, 7-dic), de a dos, y a guardarla en su casa
			reserve = wood_pile
			var pile: Dictionary = stocks.piles[wood_pile]
			var fuel := String(pile.tipo)
			var word := "carbón" if fuel == "carbon" else "leña"
			reserve_firewood = [int(home.id), PeopleBalance.FIREWOOD_CARRY, PeopleBalance.FIREWOOD_CARRY * PeopleBalance.fuel_heat(fuel)]   # los demás vecinos ya la cuentan
			var bed: String = ctx.get("bed", "su choza")
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar %s para %s" % [word, bed]),
				Plan.take(wood_pile, pile.centro, "agarra " + word, PeopleBalance.FIREWOOD_CARRY),
```
```gdscript
# src/people/decider.gd:1074-1081
		"despensa":   # a la pila, de a FOOD_CARRY raciones de lo que menos tiene la casa, a guardarlas (10a)
			reserve = pantry_pile
			reserve_food = [int(home.id), PeopleBalance.FOOD_CARRY, pantry_kind]   # los demás de la casa ya las cuentan (y qué trae)
			var pile: Dictionary = stocks.piles[pantry_pile]
			var bed: String = ctx.get("bed", "su casa")
			var what: String = String(PeopleBalance.FOODS[pantry_kind].nombre)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + what + " para " + bed),
				Plan.take(pantry_pile, pile.centro, "agarra " + what, PeopleBalance.FOOD_CARRY),
```
```gdscript
# src/people/stocks.gd:159-166
func take_n(pile: int, who: int, n: int) -> int:
	if take(pile, who) == "": return 0
	var got := 1
	while got < n and free_of(pile) > 0 and int(piles[pile].n) > 0:
		piles[pile].n = int(piles[pile].n) - 1
		got += 1
	if got > 1: changed.emit(pile)
	return got
```
- **Qué falla y escenario concreto:**
  En los talleres (`decider.gd:892, 903`), la carbonera (`875`), los corrales (`861`), los almacenes (`689`) y el mercado (`716, 736`), `Decider.choose` asigna explícitamente `reserve_n = n` (de hecho el comentario en `decider.gd:903` documenta el fix del 7-dic para el ahumadero). Sin embargo, olvidó asignar `reserve_n` en tres ramas de lote:
  1. **`"despensa"` (`FOOD_CARRY = 4`):** Si quedan 4 quesos en la pila y 4 vecinos de distintas casas deciden `"despensa"`, cada uno reserva solo `1` (`_reserved = 4`, `free_of = 0`), pero registra `expect_food(home, 4, "queso")`. Al llegar, `take_n(pile, p.id, 4)` suelta su única reserva (dejando `free_of == 0` por los otros 3) y devuelve solo `1`: los 4 hacen un viaje entero para volver con 1 sola ración en vez de 4, mientras sus casas estuvieron todo el viaje creyendo que venían 4 raciones (sin que ningún conviviente fuera a otra pila).
  2. **`"abastecer"` (`FIREWOOD_CARRY = 2`):** Con 2 bolsas de carbón en la pila y 2 casas frías, ambos reservan `1` y prometen `2` bolsas (`4.0` de calor) en `expect_firewood`; cada uno vuelve con 1 sola bolsa.
  3. **`saladero` (`job_fish`, `SALT_BATCH = 4`):** El salinero/saladero sale por 4 pescados frescos reservando solo 1; otros aldeanos que deciden `"comer"` o `"despensa"` reservan los otros 3, reduciendo su tanda de 4 a 1.
  - *Nota adicional:* en `hunt_equip` (`decider.gd:985-998`), cuando un cazador o vigía necesita arco **y** flechas en el mismo plan, `if reserve < 0:` (`993`) deja la pila de flechas sin reservar porque `Stocks` solo guarda una pila por persona (`_held[who]`).
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Sub-reserva y desalineación entre reserva de origen y expectativa en destino.
- **Cómo se comprobaría:** Prueba GUT sobre `Decider.choose`: con una pila de 4 `"queso"` y una choza con despensa vacía, llamar `Decider.choose` para `"despensa"` y comprobar que `d.reserve_n == 1` mientras `d.plan[1].n == 4` y `d.reserve_food[1] == 4`. Repetir para `"abastecer"` (`d.reserve_n == 1` vs `d.plan[1].n == 2`) y `saladero` (`d.reserve_n == 1` vs `d.plan[1].n == 4`).

---

### Hallazgo 3 — `Sites.take_food` y `Sites.take_water_from` ignoran las reservas ajenas (`_pantry_held` / `_water_held`), y las tomas múltiples roban la ración o el trago reservado de otro aldeano

- **Archivo y líneas:** `src/work/sites.gd:764-770, 794-810, 913-919, 933-953`, `src/people/people_sim.gd:513-524, 900-917`
- **Código citado:**
```gdscript
# src/work/sites.gd:800-810
## Saca una ración de la despensa. false si ya no hay.
func take_food(id: int, kind: String, who: int) -> bool:
	_pantry_held.erase(who)
	var s := get_site(id)
	var d: Dictionary = pantry_of(s).duplicate()
	if s.is_empty() or int(d.get(kind, 0)) <= 0: return false
	d[kind] = int(d[kind]) - 1
	if int(d[kind]) <= 0: d.erase(kind)
	s["despensa"] = d
	pantry_changed.emit(id)
	return true
```
```gdscript
# src/people/people_sim.gd:513-523 ("despensa")
			if p.carry != "" or sites == null or not sites.take_food(SaveGame.whole(st, "casa", -1), kind, p.id):
				_fail(p)   # ya no quedaba: decide otra cosa
				return t - need
			p.carry = kind
			p.carry_n = 1
			if _eats_next(p):   # hasta llenarse (6-dic): las que hacen falta, de la misma despensa, si quedan
				var more := PeopleSim.meal_portions(Needs.value(p, Needs.SATIETY), kind) - 1
				while more > 0 and sites.take_food(SaveGame.whole(st, "casa", -1), kind, p.id):
					p.carry_n += 1
					more -= 1
```
```gdscript
# src/work/sites.gd:945-953
func take_water_from(id: int, who: int) -> int:
	_water_held.erase(who)
	var s := get_site(id)
	if s.is_empty() or water_of(s) <= 0: return -1
	...
	s["agua"] = water_of(s) - 1
```
```gdscript
# src/people/people_sim.gd:913-917 ("beber")
			var sips := SaveGame.whole(st, "mas", 0)
			if sips + 1 < PeopleBalance.DRINK_MAX and Needs.value(p, Needs.THIRST) < PeopleBalance.DRINK_FULL and (not st.has("casa") or (sites and Sites.water_of(sites.get_site(SaveGame.whole(st, "casa", -1))) > 0)):
				st["mas"] = sips + 1
				p.step_t = maxf(SaveGame.num(st, "s") - PeopleBalance.SIP_S, 0.0)
				return t - need
```
- **Qué falla y escenario concreto:**
  A diferencia de `Stocks.take` (`stocks.gd:148-151`) y `Sites.withdraw` (`sites.gd:827, 832`), ni `take_food` ni `take_water_from` comprueban si quien saca tenía reserva (`_pantry_held.has(who)` / `_water_held.has(who)`) ni respetan `pantry_free` / `water_free` en las extracciones adicionales.
  1. En una casa (o en un puesto de mercado con las pilas vacías) quedan **2 nabos** (`sacia = 25` → un aldeano con hambre pide 2 o 3 porciones en `meal_portions`).
  2. Aldeano A y Aldeano B reservan ambos `"nabo"` mediante `reserve_pantry` (`pantry_free` queda en `0`).
  3. A llega primero: su primera llamada a `take_food` borra `_pantry_held[A]` y retira 1 nabo; la segunda llamada dentro del `while more > 0` ya no tiene reserva, pero `take_food` solo mira `d["nabo"] > 0` y **se lleva el nabo reservado por B**.
  4. B camina hambriento hasta la puerta de la casa o del puesto, llega a `"despensa"`, `take_food` devuelve `false` y B falla el plan (`_fail(B)`).
  5. Idéntico con el agua de la casa: si quedan 2 tragos y dos convivientes sedientos reservan con `reserve_water`, el primero bebe 2 tragos (`people_sim.gd:914` comprueba `water_of > 0`, no `water_free > 0`) y deja al segundo fallando en la puerta.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Violación de reserva / carrera por último recurso.
- **Cómo se comprobaría:** Prueba GUT sobre `Sites`: poner 2 `"nabo"` en la despensa de una casa, llamar `sites.reserve_pantry(id, "nabo", 1)` y `sites.reserve_pantry(id, "nabo", 2)`, luego llamar `sites.take_food(id, "nabo", 1)` dos veces seguidas. La segunda llamada devuelve `true` y deja `0` nabos, haciendo que `sites.take_food(id, "nabo", 2)` devuelva `false`.

---

### Hallazgo 4 — `Storage.next_haul` comprueba `CAMP_FILL` sin sumar `store_coming` ni acotar `n`: dos despenseros con carretillas llenan el granero hasta 196/200 con provisiones del campamento

- **Archivo y líneas:** `src/work/storage.gd:27-31, 76-78, 129, 135, 144`, `src/work/barrows.gd:14, 50`
- **Código citado:**
```gdscript
# src/work/storage.gd:27-31
## solo hasta CAMP_FILL de su tope: el resto queda para lo que se produce (la auditoría del 7-dic: el granero que
## se puso al lado de la recolectora se llenó con 196 galletas del campamento y no le entraba nada más). PROPUESTO
const CAMP_HAUL_M: float = 30.0
const HOME_NEAR_M: float = 45.0   ## o a menos de esto de una casa: el granero del barrio (la mudanza)
const CAMP_FILL: float = 0.75
```
```gdscript
# src/work/storage.gd:123-145
	var left := room(s, stocks, sites)
	if left <= 0: return {}
	...
	var camp_ok := serves_people(s, stocks, sites) and stored(stocks, int(s.id)) < int(float(cap_of(s)) * CAMP_FILL)
	...
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		if _skip(pile, mine, stores, users, stocks) != "": continue
		if int(pile.get("obra", -1)) < 0 and not camp_ok: continue   # lo del campamento: solo cerca de donde se come, y hasta CAMP_FILL
		...
		best = {"almacen": int(s.id), "origen": i, "destino": int(mine[kind]), "tipo": kind, "n": mini(mini(load, free), left), "libres": free, "lugar": left}
```
- **Qué falla y escenario concreto:**
  `CAMP_FILL = 0.75` reserva 50 de las 200 plazas de un granero (`cap_of = 200`, límite de campamento = `150`) para la comida producida en la aldea. Sin embargo, `next_haul` comete dos omisiones sobre ese límite:
  1. `camp_ok` compara solo `stored(stocks, id) < 150`, **sin sumar `sites.store_coming(id)`** (a diferencia de `room()` en la línea 78).
  2. Cuando la pila elegida es del campamento (`pile.obra < 0`), `n` se acota a `left` (`200 - stored - coming`), **no a `150 - stored - coming`**.
  **Escenario:** Un granero junto al campamento tiene `stored = 148`, 2 despenseros con sus 2 carretillas (`Barrows.load_for(Storage.CARRY) = 24`) y quedan 80 galletas en el campamento. Despensero 1 decide: `148 < 150` → `camp_ok = true`, y pide `mini(24, left=52) = 24` (`store_coming` sube a 24). Enseguida decide Despensero 2: `stored` sigue en `148 < 150` → `camp_ok` sigue en `true`, y pide otros `24` (`mini(24, left=28)`). Al llegar ambos, el granero queda con **196/200** ocupados por provisiones del campamento (solo 4 lugares para comida perecedera), reproduciendo exactamente el caso de la auditoría del 7-dic que `CAMP_FILL` pretendía evitar.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Violación de techo de capacidad por omitir el tránsito (`store_coming`) y el acotado por origen.
- **Cómo se comprobaría:** Prueba GUT sobre `Storage.next_haul`: granero cerca del campamento con `stored = 148`, pila de campamento con 60 galletas. Llamar `Storage.next_haul(s, stocks, sites, 24)` → devuelve `n = 24`; registrar `sites.expect_granary(s.id, "galleta", 24, 1)` y volver a llamar `Storage.next_haul(s, stocks, sites, 24)` → vuelve a devolver `n = 24`, sumando `148 + 48 = 196 > 150`.

---

### Hallazgo 5 — `Sites.deliver` rechaza toda la carga cuando `got + n > want` y el portador no está en `_haulers`, aunque la obra todavía necesite parte de esa carga

- **Archivo y líneas:** `src/work/sites.gd:1748-1760`, `src/people/people_sim.gd:963-972`
- **Código citado:**
```gdscript
# src/work/sites.gd:1748-1760
func deliver(id: int, kind: String, n: int, who: int) -> bool:
	var had: Array = _haulers.get(who, [])
	release(who)
	var s := get_site(id)
	if not in_works(s): return false
	var want: int = int(asks_of(s).get(kind, 0))
	var got: Dictionary = got_of(s)
	if int(got.get(kind, 0)) + n > want and not (had.size() >= 2 and had[0] == id): return false
	last_taken = mini(n, want - int(got.get(kind, 0)))
	if last_taken <= 0: return false
	got[kind] = int(got.get(kind, 0)) + last_taken
	changed.emit(id)
	return true
```
```gdscript
# src/people/people_sim.gd:963-971
			if p.carry != "" and sites and sites.deliver(SaveGame.whole(st, "obra", -1), p.carry, p.carry_n, p.id):
				stats.hauled += 1
				var left := p.carry_n - sites.last_taken   # con la carretilla puede sobrar (la obra ya tenía casi todo): vuelve a su pila
				if left > 0 and stocks: stocks.put_back(p.carry, left, p.position)
				p.carry = ""
				p.carry_n = 0
			else:   # la obra ya no lo necesitaba: vuelve a la pila (en _drop) y decide otra cosa
				_fail(p)
				return t - need
```
- **Qué falla y escenario concreto:**
  Las líneas `1756-1758` de `sites.gd` y `965-966` de `people_sim.gd` ya están preparadas para entregas parciales (`last_taken = mini(n, want - got)` y devolver `left` a la pila). Pero la guardia de la línea `1755` exige que `had[0] == id` si `got + n > want`.
  **Escenario:** Un peón con carretilla lleva `n = 4` troncos (o un boyero con buey arrastra `n = 8`) hacia una obra que pide `6` troncos y ya recibió `4` (le faltan `2`). Si `_haulers` no tiene al portador —algo garantizado tras guardar y cargar la partida en medio del viaje (porque `_haulers` no se guarda)—, al llegar a `"entregar"`: `got (4) + n (4) = 8 > want (6)` y `had == []`. `deliver` devuelve **`false`**, el peón ejecuta `_fail(p)` y devuelve los **4 troncos completos** a la pila (sin entregar los 2 que la obra sí necesitaba), y luego debe salir otro viaje nuevo por esos 2 troncos.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Condición de rechazo excesiva que bloquea entregas parciales válidas.
- **Cómo se comprobaría:** Prueba GUT sobre `Sites`: colocar una choza (`pide = {"madera": 6}`), entregar 4 troncos (`got["madera"] == 4`), y sin llamar `reserve_haul`, llamar `sites.deliver(id, "madera", 4, 99)`. Devuelve `false` y deja `got["madera"] == 4` pese a faltar 2 troncos.

---

### Hallazgo 6 — El puesto de `"paños"` no contabiliza la ropa en camino: `_stall_stock` lo considera vacío y `_count_idle_stalls` lo cuenta como ocioso mientras su mercader trabaja

- **Archivo y líneas:** `src/people/decider.gd:711-720`, `src/main/main.gd:780-805, 808-813, 827-834`, `src/people/stocks.gd:250-257`
- **Código citado:**
```gdscript
# src/people/decider.gd:711-720
				"ropa":   # el puesto de paños (5.51): de la pila de afuera a la suya, junto al mostrador
					var src: Dictionary = stocks.piles[int(stall_fill.pila)]
					var dst: Dictionary = stocks.piles[int(stall_fill.destino)]
					var item: String = Stocks.catalog(String(stall_fill.tipo)).get("varios", String(stall_fill.tipo))
					reserve = int(stall_fill.pila)
					reserve_n = n
					plan = [Plan.go_to(free_spot(beside(src.uso, src.centro), taken), "va a buscar %s para el puesto" % item),
						Plan.take(int(stall_fill.pila), src.centro, "agarra %s" % item, n),
						Plan.go_to(dst.uso, "lleva %s al puesto" % item),
						Plan.drop(dst.centro, "acomoda %s en el puesto" % item, int(stall_fill.destino))]
```
```gdscript
# src/main/main.gd:808-813 y 827-834
func _count_idle_stalls() -> void:
	if sites == null or stocks == null: return
	for x in sites.sites:
		if not x.has("mercado_de") or not Market.is_stall(x): continue
		if Market.fill_job(x, sites, stocks, people_sim.water).is_empty() and Market.delivery_job(x, sites).is_empty(): x["ocioso"] = int(x.get("ocioso", 0)) + 1
...
## Lo que tiene un puesto, contando lo que ya le traen (el revisor: cambiaba de rubro con el mercader en camino y lo que
## traía quedaba en un puesto que no lo reparte). ...
func _stall_stock(st: Dictionary) -> int:
	var id := int(st.id)
	var n := Sites.pantry_total(st) + int(floor(Sites.fuel_bundles(st))) + sites.food_coming(id) + sites.firewood_coming(id)
	for i in Market.clothes_piles(st, stocks).values(): n += int(stocks.piles[i].n)
	return n
```
- **Qué falla y escenario concreto:**
  Al despachar al mercader de `"paños"`, `Decider.choose` (`decider.gd:711-720`) solo reserva la pila de origen en `Stocks`, pero **no** registra `reserve_granary` ni ningún contador de tránsito en `Sites`.
  1. Mientras el mercader de `"paños"` camina a buscar los últimos abrigos/zapatos de la curtiduría o sastrería (dejando `free_of == 0` en esa pila), `Market.fill_job` devuelve `{}` y `Market.delivery_job` devuelve `{}` (paños nunca reparte). Cada hora de juego del viaje, `_count_idle_stalls` (`main.gd:812`) le suma `+1` a `x["ocioso"]` **como si el puesto estuviera sin hacer nada**.
  2. Si a medianoche el puesto tenía `cambia_a != ""` o acumuló `ocioso >= 18` y todavía tiene `0` prendas en el mostrador mientras el mercader vuelve cargado, `_stall_stock(st)` (`main.gd:830-834`) devuelve `0` (contradiciendo el comentario `"contando lo que ya le traen"`). `_rebalance_markets` cambia el rubro del puesto y `_ensure_stall_piles` cierra sus pilas (`cerrada = true`). Cuando el mercader llega y ejecuta `"dejar"`, `stocks.deposit_at` (`stocks.gd:251-253`) ve la pila cerrada y devuelve las prendas a la pila de origen, perdiendo el viaje entero.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Estado en tránsito no registrado / contradicción con invariante documentado.
- **Cómo se comprobaría:** Sonda o prueba GUT: puesto de `"paños"` vacío con `cambia_a = "verduras"` (o `ocioso = 18`), curtiduría con 2 abrigos. El mercader decide `"ropa"` y recoge los 2 abrigos (`p.carry = "abrigo"`). Comprobar que `_count_idle_stalls()` incrementa `ocioso` durante el viaje y que `_stall_stock(st)` devuelve `0`, provocando que `_rebalance_markets()` cierre sus pilas de ropa antes de que llegue el mercader.

---

### Hallazgo 7 — `Stocks` carece de bloqueo de pilas inalcanzables (`_blocked`) y `"comer"` / `"despensa"` no filtran pilas peligrosas ni tras muros

- **Archivo y líneas:** `src/people/stocks.gd:110-119`, `src/people/decider.gd:79-91, 464-478, 1064-1073, 1571-1592`, `src/people/people_sim.gd:326-337, 459-481, 3251-3268, 3273-3345`
- **Código citado:**
```gdscript
# src/people/stocks.gd:110-119
func pile_of(kind: String, from: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in piles.size():
		if piles[i].tipo != kind or free_of(i) <= 0: continue
		var d: float = from.distance_to(piles[i].uso)
		if d < best_d:
			best_d = d
			best = i
	return best
```
```gdscript
# src/people/decider.gd:89-91 y 1582-1592
	if stocks and Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT:
		var near := nearest_food(stocks, from)
		if near != "": food = near
...
static func nearest_food(stocks: Stocks, from: Vector3) -> String:
	var best := ""
	var best_d := INF
	for kind in stocks.available():
		var i := stocks.pile_of(kind, from)
		if i < 0: continue
		var d: float = from.distance_squared_to(stocks.piles[i].uso)
		if d < best_d:
			best_d = d
			best = kind
	return best
```
```gdscript
# src/people/people_sim.gd:3273-3345 (_unreachable_work)
func _unreachable_work(p: Person) -> bool:
	...
	for i in range(p.step, p.plan.size()):
		var st: Dictionary = p.plan[i]
		match st.get("k"):
			"trabajar": ...
			"plantar": ...
			"apisonar", "piedra_camino": ...
			"campo": ...
			"entregar", "construir", "rastrillar", "salar", "guardar_sal", "trillar", "taller", "cargar_horno", "carbonera", "corral", "vigilar": ...
			"levantar": ...
			"enterrar": ...
			"guardar", "despensa":   # solo si es puesto de mercado
			"ir": continue
		return false
```
- **Qué falla y escenario concreto:**
  Todos los demás sistemas de objetivos tienen un mapa `_blocked` (`Sites`, `Harvest`, `Fields`, `Roads`, `Burials`) y `Decider` les aplica `_dangerous(ctx, pos)` (territorio de lobos/jabalí). `Stocks` **no tiene `_blocked`**, `_unreachable_work` **no tiene rama para `"tomar"`**, y ni `Decider.choose` (líneas `80-91, 464-478, 1064`) ni `nearest_food`/`near_foods` filtran por `_dangerous`.
  **Escenario:** Hay cientos de raciones en el campamento/granero, pero la pila de comida geométricamente más cercana al aldeano (p. ej. una choza de pescador, granja o cabaña del cazador) quedó dentro del territorio de lobos/jabalíes o detrás de una empalizada sin portón (o en otra orilla).
  - Cuando su saciedad baja de `URGENT`, `nearest_food` elige **siempre** esa pila más cercana.
  - Si hay lobos/jabalí en la pila o en el acceso, el aldeano huye al acercarse y, al volver a decidir, vuelve a elegir la misma pila en bucle hasta morir de hambre pese a las raciones en otras pilas.
  - Si un muro bloquea la ruta en el paso de avance (`_hits_wall`), tras `WALL_HITS_MAX = 3` choques (`people_sim.gd:333-336`) ejecuta `_fail(p)` sin marcar la pila inalcanzable, y en el siguiente cuadro `nearest_food` vuelve a mandar al aldeano a la misma pila en bucle.
  - Si la malla no llega y `_on_path` agota `TARGET_TRIES = 3` (`people_sim.gd:3255-3268`), el aldeano camina hasta el borde del agua/muro y luego ejecuta `"tomar"` (`people_sim.gd:459-481`), que **no comprueba la distancia a la pila** y retira comida a distancia desde la otra orilla.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Bucle de inanición por falta de filtrado de peligro/accesibilidad en pilas (y toma remota tras `TARGET_TRIES`).
- **Cómo se comprobaría:** Prueba GUT sobre `Decider.choose`: colocar dos pilas de comida, la más cercana a 10 m dentro de `ctx.danger` (devuelve `true` ahí) y la otra a 40 m segura (`danger == false`), con `p.satiety = 15`. `Decider.choose` devuelve `d.reserve == pila_peligrosa` en cada llamada. En sonda con empalizada sin portón rodeando la pila más cercana, el aldeano repite `muro_deja` sin cambiar nunca a la segunda pila.

---

### Hallazgo 8 — `Fields.next_job` no incluye en `committed` las franjas de `"sembrar"` ya reservadas en `_strips`: dos labradores arrancan dos campos con semilla para uno solo

- **Archivo y líneas:** `src/work/fields.gd:100-124`
- **Código citado:**
```gdscript
# src/work/fields.gd:102-118
	# La semilla que todavía piden los campos que ya se empezaron a sembrar: un campo nuevo se empieza
	# solo si alcanza para él entero (el revisor: con semilla para uno, se sembraban dos a medias)
	var committed := {}
	for f in fields:
		if String(f.stage) == "arado" and float(f.work) > 0.0 and not f.get("rest", false):
			var c := Farming.planned(f)
			committed[c] = float(committed.get(c, 0.0)) + Farming.seed_need(f, c) * (1.0 - float(f.work))
	var best := {}
	var best_key := Vector2(-INF, 0.0)
	for f in fields:
		...
		if task == "sembrar" and float(f.work) <= 0.0 and float(seeds.get(crop, 0.0)) - float(committed.get(crop, 0.0)) < Farming.seed_need(f, crop) - 0.001: continue
		var left := int(round((1.0 - float(f.work)) * Farming.cell_count(f))) - taken(int(f.id), task)
```
- **Qué falla y escenario concreto:**
  `committed` solo cuenta campos con `float(f.work) > 0.0`, pero `f.work` recién sube cuando el labrador termina el paso `"campo"` (`people_sim.gd:580`). Mientras el primer labrador camina hacia el Campo A con su franja reservada en `_strips`, `A.work` sigue en `0.0`.
  **Escenario:** Una granja tiene 2 labradores, 2 campos arados de 4 celdas (o 2 campos de 4×2 = 8 celdas) del mismo cultivo y semilla exacta para 1 solo campo. Labrador 1 llama `next_job`: `committed == 0`, reserva la primera franja del Campo A (`_strips[L1] = [A, "sembrar", 4]`). Antes de que L1 llegue y termine su franja, Labrador 2 llama `next_job`: como `A.work == 0.0`, `A` no entra en `committed`; si A tenía 4 celdas (`left == 0`) o si B está más cerca de L2, L2 toma `"sembrar"` en el Campo B (`B.work == 0.0`, `seeds - 0 >= seed_need`). Con campos de 8 celdas, ambos siembran 4 celdas (gastando media semilla cada uno) y **los dos campos quedan a medio sembrar sin semilla para terminar ninguno**, exactamente lo que el comentario de las líneas `102-103` declara haber corregido.
- **Certeza:** **Seguro.**
- **Severidad:** **Baja.**
- **Clase de error:** Ventana en la reserva de semilla entre decisión y ejecución.
- **Cómo se comprobaría:** Prueba GUT sobre `Fields`: crear 2 campos arados de 4 celdas de `"nabo"` dentro del radio de la granja y `seeds = {"nabo": Farming.seed_need(f1, "nabo")}`. Llamar `var j1 := fields.next_job(...)`, luego `fields.reserve(j1.campo, j1.tarea, j1.celdas, 1)`, y enseguida `var j2 := fields.next_job(...)`. `j2` devuelve `"sembrar"` en el segundo campo pese a no quedar semilla para los dos.

---

### Hallazgo 9 — `Storage.wait_why` y `Storage.skip_why` no excluyen los puestos de `"paños"`, dando avisos contradictorios con `Storage.next_haul`

- **Archivo y líneas:** `src/work/storage.gd:125-128, 152-155, 178-189`
- **Código citado:**
```gdscript
# src/work/storage.gd:125-128 (next_haul)
	var mine := piles_of(stocks, int(s.id))
	var stores := ids_of(sites)
	for x in sites.sites: if x.has("rubro"): stores[int(x.id)] = true   # la ropa de un puesto del mercado (5.51) no se la lleva: es para la gente
```
```gdscript
# src/work/storage.gd:152-155 (skip_why) y 178-188 (wait_why)
static func skip_why(s: Dictionary, stocks: Stocks, sites: Sites, i: int) -> String:
	if not is_store(s) or stocks == null or i < 0 or i >= stocks.piles.size(): return "no la guarda"
	return _skip(stocks.piles[i], piles_of(stocks, int(s.id)), ids_of(sites), input_users(sites), stocks)
...
static func wait_why(s: Dictionary, stocks: Stocks, sites: Sites) -> String:
	if not is_store(s): return ""
	if room(s, stocks, sites) <= 0: return "está lleno (%d de %d)" % [stored(stocks, int(s.id)), cap_of(s)]
	if not next_haul(s, stocks, sites).is_empty(): return ""
	var mine := piles_of(stocks, int(s.id))
	var stores := ids_of(sites)
	var users := input_users(sites)
	for i in stocks.piles.size():   # lo que traería, pero queda a más de HAUL_MAX_M (7-dic)
		if stocks.free_of(i) > 0 and _skip(stocks.piles[i], mine, stores, users, stocks) == "lejos":
			return "lo que hay queda lejos (a más de %d m, o %d lo que se pudre): hacé otro %s cerca de donde se produce" % [roundi(HAUL_MAX_M), roundi(PERISH_HAUL_M), "almacén" if String(s.tipo) == "almacen" else "granero"]
	return "no hay nada que traer de los talleres"
```
- **Qué falla y escenario concreto:**
  `next_haul` añade los puestos de mercado (`x.has("rubro")`) al diccionario `stores` para no vaciar las pilas de ropa de un puesto de `"paños"`. Pero ni `skip_why` ni `wait_why` aplican ese mismo filtro.
  **Escenario:** El jugador tiene un almacén vacío (sin talleres con stock) y un puesto de `"paños"` a 150 m (`> HAUL_MAX_M = 130 m`) con 2 abrigos en su mostrador. `next_haul` devuelve `{}` (correcto), pero `wait_why` evalúa `_skip` sin el puesto en `stores`, obtiene `"lejos"` y muestra al jugador *"lo que hay queda lejos (a más de 130 m...): hacé otro almacén cerca de donde se produce"*. Si el jugador construye ese segundo almacén al lado del mercado, tampoco traerá nada del puesto. Asimismo `skip_why` devuelve `""` (en vez de `"otro almacén"`) para un puesto de `"paños"` cercano.
- **Certeza:** **Seguro.**
- **Severidad:** **Baja.**
- **Clase de error:** Regla duplicada incompleta (divergencia entre lógica y explicación).
- **Cómo se comprobaría:** Prueba GUT: crear un `almacen` en `(0,0,0)` y un puesto con `rubro = "panos"` en `(150,0,0)` con 1 `"abrigo"` en su pila. `Storage.next_haul` devuelve `{}`, `Storage.skip_why` devuelve `"lejos"` (en lugar de `"otro almacén"`) y `Storage.wait_why` recomienda construir otro almacén.

---

## Respuestas a las preguntas de la FASE 5

### 1. Auditoría de reservas (muerte, cambio de plan, cancelación y demolición)

Todas las reservas por persona se liberan en un punto único (`PeopleSim._drop`, `src/people/people_sim.gd:3070-3131`), que se ejecuta al morir (`die:3038`), al ser interrumpido (`interrupt:3007`) y antes de cada nueva decisión (`_decide:1622`). Por obra demolida o cancelada, `Sites._forget_site` (`sites.gd:1468-1475`), `Sites.cancel` (`1334-1347`) y `Sites.cancel_upgrade` (`1668-1680`) limpian sus mapas. Ninguna reserva queda colgada permanentemente al morir, cambiar de plan, cancelar o demoler, **pero existen las asimetrías y ventanas documentadas arriba**:

| Sistema / Estructura | Quién reserva | Quién suelta | Muerte / Interrupción | Cancelar / Demoler obra | Problema encontrado |
|---|---|---|---|---|---|
| `Stocks._held`, `_held_n`, `_reserved` | `_decide:1640` → `stocks.reserve` | `stocks.take` (149), `_drop` (3120) | Limpio (`_drop`) | Limpio (`forget_sites` → `interrupt` → `_drop`) | **Hallazgo 2:** `despensa`, `abastecer`, `saladero` reservan 1 en vez de `n`; `hunt_equip` no reserva flechas si también busca arco |
| `Sites._incoming`, `_haulers` | `_decide:1642` → `reserve_haul` | `deliver` (1750), `release` (1851) | Limpio (`_drop`) | Limpio (`cancel`, `cancel_upgrade`, `_forget_site`) | **Hallazgo 5:** `deliver` rechaza parciales si `_haulers` está vacío (p. ej. tras cargar) |
| `Sites._builders`, `_building` | `_decide:1643` → `reserve_build` | `work` (1794), `release` (1856) | Limpio (`_drop`) | Limpio (`cancel`, `mark_demolish(false)`, `_forget_site`) | Sin fugas |
| `Sites._firewood_coming`, `_heat_coming`, `_firewood_carriers` | `_decide:1644` → `expect_firewood` | `"guardar"` (`848`), `release` (1846) | Limpio (`_drop`) | Limpio (`_forget_site`) | **Hallazgo 2:** `expect_firewood` promete 2 bultos aunque `Stocks` solo reservó 1 |
| `Sites._food_coming`, `_food_carriers` | `_decide:1649` → `expect_food` | `"guardar"` (`848`), `release` (1842) | Limpio (`_drop`) | Limpio (`_forget_site`) | **Hallazgo 2:** `expect_food` promete 4 raciones aunque `Stocks` solo reservó 1 |
| `Sites._water_coming`, `_water_carriers` | `_decide:1648` → `expect_water` | `"guardar"` (`848`), `release` (1837) | Limpio (`_drop`) | Limpio (`_forget_site`) | Sin fugas |
| `Sites._pantry_held`, `_water_held` | `_decide:1646-1647` → `reserve_pantry`/`reserve_water` | `take_food` (802), `take_water_from` (946), `release` (1835-1836) | Limpio (`_drop`) | Limpio (`_forget_site`) | **Hallazgo 3:** `take_food`/`take_water_from` ignoran reservas ajenas en tomas múltiples |
| `Sites._granary_carriers` | `_decide:1650` → `expect_granary` | `"dejar"` (`950`), `release` (1841) | Limpio (`_drop`) | Limpio (`_forget_site`) | **Hallazgo 4:** `Storage.next_haul` no lo suma en `camp_ok`. **Hallazgo 6:** `"paños"` no lo usa |
| `Sites._rakers` | `_decide:1645` → `reserve_rake` | `rake` (1082), `release` (1834) | Limpio (`_drop`) | Limpio (`_forget_site`) | Sin fugas |
| `Harvest._held`, `_by_person` | `_decide:1641` → `harvest.reserve` | `take` (302), `plant` (404), `release` (284) | Limpio (`_drop`) | N/A (`unmark` llama `_drop_hold`) | Sin fugas |
| `Fields._strips` | `_decide:1651` → `fields.reserve` | `"campo"` (`562`), `_drop` (3082) | Limpio (`_drop`) | `fields.remove` (43-44) | **Hallazgo 8:** no se descuenta en `committed` al empezar a sembrar |
| `Roads._held`, `_incoming`, `_haulers` | `_decide:1652-1653` | `roads.release`, `deliver_stone`, `tamp` | Limpio (`_drop`) | Limpio en `remove`/`cancel_upgrade` | Sin fugas |
| `Barrows._users` y `Oxen._guides` | `_decide:1654-1655` | `give_back` en `_drop` (3076, 3078) y paso `dejar` | Limpio (`_drop`) | `forget_sites` (2973) y `corral_gone` | Sin fugas |

*(Nota sobre `Sites.release` en `_decide`: cada `sites.reserve_*` / `sites.expect_*` llama a `release(who)` al inicio. Se verificó que ninguna rama de `Decider.choose` combina dos reservas simultáneas sobre `Sites` —las combinaciones siempre cruzan módulos distintos, p. ej. `Stocks` + `Sites` + `Barrows`/`Oxen`—, por lo que ninguna sobrescribe a otra.)*

---

### 2. Conteo doble, pérdida y transmutación de bienes

- **Transmutación (Hallazgo 1):** `Stocks.put_back` cae en `piles[0]` (`"galleta"`) cuando no queda ninguna pila abierta del tipo `kind`, destruyendo el tipo original e inventando galletas.
- **Pérdida en cancelación sin pila abierta (`main.gd:991-993`):** si se demolió el único productor vacío de un material sin `almacen` (p. ej. `aserradero` de `"tablones"`) y luego se cancela una obra/mejora que ya tenía ese material entregado, `deposit_at(drop_pile(...))` devuelve `false` y el material se pierde sin aviso.
- **Rechazo de entregas parciales (Hallazgo 5):** `Sites.deliver` rechaza toda la carga cuando `got + n > want` sin entrada en `_haulers` (el bien no se pierde porque `_drop` lo devuelve, pero se pierde el viaje entero).
- **Contabilidad revisada y coherente:**
  - `trabajar`, `rastrillar`, `partir`, `campo` (cosechar apartando `keep` en `seeds` y solo `h.n - keep` en `produced`), `trillar`, `taller`, `corral` (`recoger`/`alimentar`), `carbonera` (`apilar` cuenta en `firewood_total` hasta `abrir`, que llama `converted`), `cargar_horno` (`leña` → `sites.burned`; `sal`/`carbon`/`lino` → `stocks.consumed`), `guardar_sal`, `salar`, `curtir`, `ponerse` y `equipar` cierran todas las cuentas de `Stocks` (`produced`, `used`, `eaten`, `spoiled`, `spoiled_items`) y `Sites` (`burned`, `burned_charcoal`) sin doble conteo.
  - `Sites.product_total` (`sites.gd:516-520`) suma pilas + despensas de casas habitadas + puestos de mercado + `hands` (sin doble conteo).
  - `Sites.firewood_total` (`sites.gd:612-617`) suma leña y carbón (`× CHARCOAL_HEAT`) de pilas + casas/puestos (`is_store`) + leña apilada en carboneras (`carga`).

---

### 3. El almacén y el granero: comportamiento solos, juntos, llenos y demolidos

| Escenario | Qué ocurre en el código | Observaciones / Problemas |
|---|---|---|
| **Solo granero** | Guarda 12 comidas (`sites.gd:242`, `tope = 200`, `techo = true` → pudre a `HOME_ROT` y sin lluvia, `stocks.gd:336-337`) con 2 despenseros y 2 carretillas (`Barrows.PER_BUILDING.granero = 2`). Prioriza perecederos (`urgency`, `storage.gd:111-114`) dentro de `PERISH_HAUL_M = 80 m`, y durables hasta `HAUL_MAX_M = 130 m`. | **Omisiones de diseño documentadas:** `"huevos"` (`ALDEANOS.md:1489`), `"leche"` y `"grano"` no están en `granero.almacena`; quedan al aire en gallinero/corral/granja (los huevos sí los puede traer el mercado porque `vida = 14 >= 10`). **Bug (Hallazgo 4):** dos despenseros con carretillas desbordan `CAMP_FILL` (150) hasta 196/200 con provisiones del campamento. |
| **Solo almacén** | Guarda 10 no-comidas (`sites.gd:254`: `leña, tablones, tejas, piel, abrigo, tela, ropa, zapatos, carbon, lingote`, `tope = 200`, `techo = true`) con 2 almaceneros y 2 carretillas. Respeta `INPUT_NEAR_M = 30 m` (`storage.gd:82-107`) para no robar insumos a talleres vecinos (incluida la leña de la carbonera). | **Bug (Hallazgo 9):** `wait_why` y `skip_why` no excluyen los puestos de `"paños"` (`x.has("rubro")`), sugiriendo construir otro almacén si un puesto queda a > 130 m. No guarda materias intermedias (`sal`, `harina`, `lino`, `arcilla`, `mineral`, `arco`, `flechas`, `hierbas`), que permanecen en su productor. |
| **Ambos juntos** | `Storage.ids_of(sites)` incluye a todos los edificios con `almacena`; `next_haul` añade además los puestos con `rubro`. Como sus listas `almacena` son disjuntas y `_skip` devuelve `"otro almacén"`, nunca se pasan cosas entre ellos ni con otro granero/almacén. El mercado (`Market.fill_job`) sí retira de ambos (`granaries := {}`, `market.gd:125`), y `Jobs.FIRST` prioriza ambos (`jobs.gd:18`). | Sin conflictos directos entre sí; se mantienen las limitaciones de rango (`80 m` / `130 m`) y el bug de `CAMP_FILL`. |
| **Almacén o granero lleno** | `Storage.room(s, stocks, sites) <= 0` detiene `next_haul` (`storage.gd:123-124`) y `wait_why` informa `"está lleno (N de 200)"`. En paralelo, `Stocks.drop_pile(..., cap=true)` consulta `owner_full(owner)` (que suma `coming_of` = `sites.store_coming`, `stocks.gd:227-236`) para que recolectores/peones desvíen entregas a otra pila si existe. | Si no hay otra pila de ese tipo (p. ej. el productor fue demolido), `drop_pile` cae en `any` (`stocks.gd:224`) y supera 200 para no perder ítems. Si un recolector salió antes de llenarse, `"dejar"` usa `drop_pile(..., false)` (`people_sim.gd:952`) y deja donde llegó (superando ligeramente 200, intencional según `stocks.gd:197-198`). |
| **Almacén o granero demolido** | `Demolition.why_not` bloquea la demolición si alguna de sus pilas con `n > 0` no tiene otra pila abierta de ese tipo (`demolition.gd:26-37, 56-64`). Al demolerse (`main.gd:1019-1036`), cierra sus pilas (`cerrada = true`), vacía sus contenidos con `drop_pile(..., false)` (sin `cap`) a la pila más cercana de cada tipo y reembolsa el costo de construcción. | **Observación 1:** `drop_pile(..., false)` ignora el tope del almacén/granero destino, por lo que demoler un granero lleno (200) junto a otro granero lleno (200) lo deja en 400/200 (evita perder comida, a costa de violar el `tope` visual y operativo hasta que se consuma). **Observación 2 (Hallazgo 1):** si se demuele el almacén/granero cuando su pila de un tipo sin taller estaba en `0`, pero alguien llevaba ese bien en la mano, `put_back` lo transmuta en `"galleta"`. |

---

### 4. ¿Por qué alguien podría pasar hambre con comida en las pilas? (conexión económica con Delfina, FASE 1)

Más allá de las prioridades de decisión e interrupciones vistas en FASE 1, la capa económica introduce cuatro causas concretas por las que un aldeano puede quedarse sin comer aunque haya cientos o miles de raciones en las pilas:

1. **La pila de comida más cercana es inaccesible o está en zona peligrosa (Hallazgo 7):** cuando la saciedad cae bajo `URGENT`, `Decider.choose` (`decider.gd:89-91`) fuerza `nearest_food(stocks, from)` usando `Stocks.pile_of` (`stocks.gd:110-119`), que no conoce `_blocked` ni `_dangerous`. Si hay una pila cercana tras un muro sin portón o junto a lobos/jabalíes, el aldeano reintenta esa misma pila en bucle mientras las 1945 raciones del campamento o de otro granero quedan sin tocar.
2. **Despensa doméstica permanentemente vacía por los cortes de distancia y conservación:**
   - Ninguna casa abastece su despensa desde pilas a más de `HOME_STOCK_M = 70 m` (`decider.gd:471, 478`).
   - El mercado solo distribuye alimentos con `vida >= MIN_SHELF_DAYS` (`10.0` días, `market.gd:25, 399`, excluyendo `bayas`, `pan`, `carne`, `pescado_fresco` y `leche`) y solo el excedente sobre `PILE_FLOOR_FOOD = 6` (`market.gd:22, 394`).
   - El granero solo acerca comida de talleres a ≤ `80 m` si es perecedera o ≤ `130 m` si dura (`storage.gd:23-24, 163`), y puede saturarse con galletas del campamento (Hallazgo 4).
   - Un aldeano cuya casa queda a > 70 m de toda pila (o cuyo trabajo queda a > 150 m) no acumula despensa y debe hacer viajes de 5–8 horas de juego por cada comida, quedando expuesto a que la sed, el frío o el sueño lo corten antes de comer.
3. **Desperdicio de viajes por sub-reserva y robo de la última ración (Hallazgos 2 y 3):** al abastecer la despensa (`decider.gd:1075-1081`), `expect_food` anuncia 4 raciones mientras solo se reserva 1 en la pila (pudiendo volver con 1 y dejar la casa desabastecida); y en la despensa de casa o puesto, `Sites.take_food` (`sites.gd:801-810`) permite que un conviviente con hambre retire la última ración reservada por otro (`people_sim.gd:518-522`), haciendo fallar al segundo cuando ya está crítico.
4. **Comida inmovilizada en despensas ajenas:** las raciones en `s.despensa` de casas ajenas se suman en el total global (`Sites.stored_food()`, `main.gd:260`), pero quien duerme al raso o vive en otra casa solo puede comer de las pilas o del puesto de mercado (`decider.gd:76, 100-105`), no de despensas ajenas (aunque con 1945 raciones *en las pilas* esto no explica a Delfina, sí explica hambrunas con total global positivo).

---

## Lo que se revisó y estaba bien

- **Limpieza centralizada de reservas en `PeopleSim._drop` (`people_sim.gd:3070-3131`):** al morir (`die`), interrumpirse (`interrupt`) o re-decidir (`_decide`), se liberan consistentemente `harvest`, `sites`, `barrows`, `oxen`, `fields`, `roads`, `burials` y `stocks`, y se devuelven al suelo/puesto/pila los cuerpos, heridos, presas y cargas en mano. No se encontraron fugas permanentes de reservas por muerte ni por cambio de plan.
- **Limpieza por obra al cancelar o demoler (`Sites.cancel`, `cancel_upgrade`, `_forget_site`):** todos los diccionarios de estado por obra (`_incoming`, `_builders`, `_blocked`, `_firewood_coming`, `_heat_coming`, `_food_coming`, `_water_coming`) y por persona asociada (`_haulers`, `_building`, `_rakers`, `_pantry_held`, `_water_held`, `_firewood_carriers`, `_food_carriers`, `_water_carriers`, `_granary_carriers`) se purgan al borrar la obra.
- **Conservación en conversiones y talleres (`PeopleSim` + `Stocks` + `Ledger`):** todas las cadenas productivas (`partir`, `campo`, `trillar`, `taller`, `corral`, `carbonera`, `cargar_horno`, `guardar_sal`, `salar`, `curtir`, `ponerse`, `equipar`) contabilizan exactamente entradas y salidas sin doble conteo.
- **Protección de insumos junto a talleres (`Storage.input_users`, `storage.gd:82-107`):** excluye correctamente insumos de todas las recetas de `Crafts.recipes` (incluyendo ambas recetas del ahumadero y la arquería), la piel de la curtiduría, la leña de la carbonera y los insumos del saladero dentro de `INPUT_NEAR_M = 30 m`.
- **Protección contra robo de carretillas y bueyes (`Barrows`, `Oxen`):** el reparto de bueyes (`Oxen.hold`) evita que los peones fragmenten entregas grandes mientras hay un boyero libre, y la demolición del corral reubica correctamente a los bueyes (`corral_gone`).
- **Metas de producción (`Limits` + `Sites.check_limits` + `product_total`):** incluyen pilas, despensas habitadas, puestos de mercado y bienes en mano (`hands`), con histéresis (`tope` / `minimo`) y reactivación automática (`_back_to_work`) y de `set_limit` al subir el tope.
- **Descomposición y putrefacción (`Stocks.rot` y `Sites.rot_pantries`):** solo pudren raciones libres (no reservadas), aplican `HOME_ROT` bajo techo sin penalización por lluvia, y llevan cuentas separadas para comida (`spoiled`) y gavillas (`spoiled_items`).
- **Asignación de oficios (`Jobs.assign`):** respeta `KEEP_FREE = 2`, no toca cupos manuales (`auto == false`), prioriza comida y logística (`FIRST`), reduce granjas en invierno (`WINTER_FARMERS`) y asigna por cercanía a la casa (`Homes.home_of`).
