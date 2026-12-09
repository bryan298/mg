# Revisión de código — Fase 14: Dos personas en el mismo cuadro

Auditoría de solo lectura sobre el árbol de trabajo actual (rama `gemini/arreglos-fases-7-10`, sin modificar ningún otro archivo del repositorio), siguiendo la sección 0 y la Fase 14 de [docs/AUDITORIA_GEMINI.md](docs/AUDITORIA_GEMINI.md).

Resumen de hallazgos: **9 hallazgos** (**8 seguros**, **1 sospecha**): **0 alta**, **5 media**, **4 baja**.

- **Pregunta 1 (doble toma y cachés viejas del mismo cuadro):** Hallazgos 1, 2, 3 y 4.
- **Pregunta 2 (reservas sin soltar al fallar, interrumpir, irse, morir, demoler o cargar):** Hallazgos 5, 6 y 7.
- **Pregunta 3 (señales cuyo resultado depende del orden de conexión):** Hallazgo 8.
- **Pregunta 4 (`call_deferred` / `CONNECT_DEFERRED` / `await` con blanco cambiado o ausente):** Hallazgo 9 (y nota sobre `SaveFlow._on_day_changed` en la tabla de diferidos).

---

## Hallazgos

### 1. `_fallen_cache` y `_rescues_cache` quedan viejas en el mismo cuadro al soltar un herido (`_drop`/`_bleed`) o fallar un rescate (`_fail`)

- **Archivo y líneas:**
  - `src/people/people_sim.gd:2836-2848` (`fallen_people`)
  - `src/people/people_sim.gd:3378-3384` (`_drop`) y `src/people/people_sim.gd:2856-2858` (`_bleed`)
  - `src/people/people_sim.gd:1570-1574` (`_fail`), `src/people/people_sim.gd:1261-1265` (`"rescatar"`), `src/people/people_sim.gd:397-401` (`_hits_wall`), `src/people/people_sim.gd:533` (`_run`), `src/people/people_sim.gd:1754` (`_decide`) y `src/people/people_sim.gd:2802-2814` (`_rescues_for`)

```gdscript
# src/people/people_sim.gd:2836-2848
func fallen_people() -> Array:
	if frame > 0 and _fallen_frame == frame:
		var ok := true
		for q in _fallen_cache:
			if (q as Person).fallen < 0.0 or (q as Person).carried_by >= 0:
				ok = false
				break
		if ok: return _fallen_cache
	var list := people.all().filter(func(q): return q.fallen >= 0.0 and q.carried_by < 0)
	if frame > 0:
		_fallen_frame = frame
		_fallen_cache = list
	return list
```

```gdscript
# src/people/people_sim.gd:3378-3384 (_drop)
	if p.carry == "herido":   # interrumpido con el herido al hombro (12c): queda en el suelo, donde estaba, y otro lo levanta
		for q in people.all():
			if q.carried_by == p.id:
				q.carried_by = -1
				q.position = p.position
		p.carry = ""
		p.carry_n = 0
```

```gdscript
# src/people/people_sim.gd:1570-1574 (_fail)
func _fail(p: Person) -> void:
	_drop(p)
	p.plan = []
	p.step = 0
	p.step_t = 0.0
```

```gdscript
# src/people/people_sim.gd:1754 (_decide)
	if not fallen.is_empty() and _plan_has(p, ["rescatar", "acostar"]): _rescues_frame = -1
```

```gdscript
# src/people/people_sim.gd:2802-2811 (_rescues_for)
func _rescues_for(p: Person) -> Dictionary:
	var base: Dictionary
	if frame > 0 and _rescues_frame == frame:
		base = _rescues_cache
	else:
		base = rescues()
		if frame > 0:
			_rescues_frame = frame
			_rescues_cache = base
	var out := base.duplicate()
```

- **Qué falla (escenarios concretos):**
  - **Parte A (`_fallen_cache`):** `fallen_people()` solo invalida la caché si algún elemento *ya listado* dejó de estar caído o pasó a ser llevado (`L2839-2842`), nunca detecta que alguien volvió a quedar en el suelo. Ni `_drop` (`L3381`), ni `interrupt` (`L3285-3292`), ni `_set_plan` (`L2203-2211`), ni `_bleed` (`L2857`) reinician `_fallen_frame = -1`. Si el aldeano C decide al inicio del cuadro `F` mientras el rescatador R lleva al herido H al hombro, `fallen_people()` cachea `[]` (`_fallen_frame = F`). Luego, en el mismo cuadro `F`, R se interrumpe (por frío extremo en `_urgent`, ataque de lobo o demolición) y `_drop(R)` deja a H en el suelo (`H.carried_by = -1`). Cuando el aldeano B decide más adelante en el mismo bucle de `step()` del cuadro `F`, `fallen_people()` recorre `_fallen_cache` (vacía), mantiene `ok = true` y devuelve `[]`: B ignora al herido desangrándose y toma un trabajo largo.
  - **Parte B (`_rescues_cache`):** A diferencia de `interrupt` (`L3290`) y `_set_plan` (`L2208`), `_fail(p)` no pone `_rescues_frame = -1`. Y si `p` vuelve a decidir en el mismo paso, `_decide(p)` (`L1754`) solo invalida `_rescues_frame` cuando el *nuevo* plan incluye `"rescatar"` o `"acostar"`. Si en el cuadro `F` el aldeano C ya pobló `_rescues_cache = {H.id: A.id}`, y luego en el mismo cuadro el rescatador A falla `"rescatar"` (`L1264`, veta `"h<H.id>"` y elige un plan que no es rescate) o choca 3 veces con un muro (`_hits_wall` `L400` -> `_fail(A)` con retorno `0.0` en `L533`), `_rescues_cache` sigue marcando `{H.id: A.id}` durante todo el resto del cuadro `F`. Cualquier aldeano libre B que decida después en ese cuadro lee `_rescues_for(B)` viejo, cree que A sigue yendo por H y no sale a rescatarlo.
- **Estado:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Dos en el mismo cuadro.
- **Cómo se comprobaría:** Prueba GUT sobre `PeopleSim` con `sim.frame = 10`:
  1. Con `H.fallen = 1.0`, `H.carried_by = R.id`, `R.carry = "herido"`, llamar `sim.fallen_people()` (devuelve `[]`), luego `sim.interrupt(R)` y otra vez `sim.fallen_people()` sin cambiar `sim.frame`: hoy devuelve `[]` en lugar de `[H]`.
  2. Con `H.fallen = 1.0`, `H.carried_by = -1` y `A.plan = [Plan.rescue(H.id, ...)]`, llamar `sim._rescues_for(B)` (devuelve `{H.id: A.id}`), luego `sim._fail(A)` y otra vez `sim._rescues_for(B)` en el mismo `frame`: hoy sigue devolviendo `{H.id: A.id}` en lugar de `{}`.

---

### 2. `_taken_grid` queda vieja en el mismo cuadro tras `_next`, `_fail`, `assign` y cambios de `carried_by`

- **Archivo y líneas:**
  - `src/people/people_sim.gd:3140-3179` (`_sync_taken_person`, `_taken_near`)
  - `src/people/people_sim.gd:1719-1723` (`_next`)
  - `src/people/people_sim.gd:1570-1574` (`_fail`)
  - `src/people/people_sim.gd:3348-3352` (`assign`)
  - `src/people/people_sim.gd:1266-1271` (`"rescatar"`) y `src/people/people_sim.gd:3378-3384` (`_drop`)

```gdscript
# src/people/people_sim.gd:1719-1723 (_next)
func _next(p: Person) -> void:
	_walks.erase(p.id)
	p.walking = false
	p.step += 1
	p.step_t = 0.0
```

```gdscript
# src/people/people_sim.gd:3348-3352 (assign)
func assign(p: Person, plan: Array, why: Array = []) -> void:
	interrupt(p)
	_serial[p.id] = _serial.get(p.id, 0) + 1
	p.plan = Plan.sanitize(plan)
	p.why = why
```

```gdscript
# src/people/people_sim.gd:1266-1271 ("rescatar")
			who.carried_by = p.id
			p.carry = "herido"
			p.carry_n = 1
			p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
			Events.say("%s levantó a %s y %s lleva a la cama más cerca." % [p.name.get_slice(" ", 0), who.name.get_slice(" ", 0), "la" if who.sex == "f" else "lo"], "info")
			_next(p)
```

- **Qué falla (escenario concreto):** Confirma y amplía la sospecha del 8-dic. `_sync_taken_person(p)` solo se invoca en `_decide` (`L1753`), `_set_plan` (`L2209`) e `interrupt` (`L3291`). Quedan cuatro caminos vivos que cambian el punto ocupado o la elegibilidad (`not out_of_reach() and carried_by < 0`) sin actualizar `_taken_grid`:
  1. **`_next(p)`:** En el cuadro `F`, el aldeano X decide y arma `_taken_grid` mientras A está en el paso `"tomar"` en una pila (su entrada en la grilla es `A.position`). En el mismo cuadro `F`, A termina `"tomar"`, `_next(A)` avanza al paso `"ir"` hacia un asiento `S` del campamento, y `_run` pide el camino devolviendo `0.0` (`L526`) sin volver a `_decide`. Un aldeano B que decide más tarde en el cuadro `F` lee en `_taken_near(B)` la posición vieja de A en la pila, no `S`, y `Decider.free_spot` le asigna el mismo asiento `S` (y lo mismo al pasar de `"ir"` a `"vigilar"`, donde `out_of_reach()` pasa a `true` pero el pie de la torre sigue figurando ocupado ese cuadro).
  2. **`_fail(p)`:** Si A falla sin re-decidir en ese mismo paso (por ejemplo `_hits_wall` `L400` con retorno `0.0` en `L533`), `_taken_grid` conserva su viejo objetivo `"ir"` en lugar de `A.position`.
  3. **`assign(p, plan)`:** Llama a `interrupt(p)` (que sincroniza con `p.plan = []`, dejando `p.position`), y luego pisa `p.plan = Plan.sanitize(plan)` sin volver a llamar a `_sync_taken_person(p)`.
  4. **`"rescatar"` (`L1266`) y `_drop` (`L3381`):** Al levantar (`who.carried_by = p.id`) o soltar (`q.carried_by = -1`) a un herido, no se llama a `_sync_taken_person(who)` / `_sync_taken_person(q)`, dejando al herido cargado todavía en `_taken_grid` (o al soltado ausente de ella) por el resto del cuadro.
- **Estado:** Seguro.
- **Gravedad:** Baja.
- **Clase de error:** Dos en el mismo cuadro.
- **Cómo se comprobaría:** Prueba GUT en `PeopleSim` con `sim.frame = 5`: poblar la grilla con `sim._taken_near(p2)`, luego ejecutar en ese mismo cuadro `sim.assign(p1, [Plan.go_to(destino, "ir")])`, `sim._next(p1)` (de `"esperar"` a `"ir"`), `sim._fail(p1)` y `sim.interrupt(rescatador)` (que suelta a `herido`), verificando que `sim._taken_near(p2)` devuelve las coordenadas anteriores en los cuatro casos.

---

### 3. `hunt_equip` no reserva las flechas cuando el cazador o vigía necesita arco y flechas a la vez

- **Archivo y líneas:**
  - `src/people/decider.gd:991-1006`
  - `src/people/stocks.gd:152-159` (`reserve` llama a `release(who)`)
  - `src/people/people_sim.gd:568-571` (`"tomar"`)

```gdscript
# src/people/decider.gd:991-1006
		"oficio" when not hunt_equip.is_empty():   # el cazador (7-dic, Archery): antes de salir, el arco y las flechas
			plan = []
			if int(hunt_equip[0]) >= 0:
				var bpile: Dictionary = stocks.piles[int(hunt_equip[0])]
				reserve = int(hunt_equip[0])
				plan += [Plan.go_to(free_spot(beside(bpile.uso, bpile.centro), taken), "va a buscar un arco"),
					Plan.take(int(hunt_equip[0]), bpile.centro, "agarra un arco", 1),
					Plan.equip("se cuelga el arco")]
			if int(hunt_equip[1]) >= 0 and int(hunt_equip[2]) > 0:
				var apile: Dictionary = stocks.piles[int(hunt_equip[1])]
				if reserve < 0:
					reserve = int(hunt_equip[1])
					reserve_n = int(hunt_equip[2])
				plan += [Plan.go_to(free_spot(beside(apile.uso, apile.centro), taken), "va a buscar flechas"),
					Plan.take(int(hunt_equip[1]), apile.centro, "agarra %d flechas" % int(hunt_equip[2]), int(hunt_equip[2])),
					Plan.equip("llena el carcaj")]
```

```gdscript
# src/people/stocks.gd:152-159
func reserve(pile: int, who: int, n: int = 1) -> bool:
	release(who)
	var k := mini(maxi(n, 1), _loose(pile))
	if k <= 0: return false
	_held[who] = pile
	_held_n[who] = k
	_reserved[pile] += k
	return true
```

- **Qué falla (escenario concreto):** `Stocks` solo guarda una pila reservada por persona (`_held[who] = pile`, liberando la anterior en `L153`). Por eso `Decider` tiene un único campo `reserve` y, cuando un cazador o vigía necesita arco y flechas a la vez (`hunt_equip[0] >= 0` y `hunt_equip[1] >= 0`), `reserve` guarda la pila de arcos (`L995`), la condición `if reserve < 0:` (`L1001`) da falso y **las flechas quedan sin reservar**.
  Escenario: la aldea tiene 2 arcos y 10 flechas (un solo carcaj). En el mismo cuadro —o mientras el cazador A camina hacia los arcos—, un vigía B que ya tenía arco y se quedó sin flechas decide, ve `stocks.free_of(flechas) == 10`, reserva las 10 flechas (`L1001-1003`) y las retira. Cuando A termina de equipar el arco y camina hasta la pila de flechas, `stocks.take_n` devuelve `0` (`people_sim.gd:568-571`) y `_fail(A)` aborta el paso tras perder el viaje.
- **Estado:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Dos en el mismo cuadro.
- **Cómo se comprobaría:** Prueba GUT con `Stocks` (2 arcos en pila 0, 10 flechas en pila 1), un cazador A sin arco ni flechas y un vigía B con arco y 0 flechas: invocar `Decider.choose` + `stocks.reserve` para A y luego para B en el mismo cuadro; verificar que tras reservar A, `stocks.free_of(1)` sigue siendo `10` y B reserva las 10 flechas que A ya incluyó en su plan.

---

### 4. `_ox_hold` (`_hold_frame`) queda vieja en el mismo cuadro tras depósitos, entregas, reservas no-obra y liberación de bueyes

- **Archivo y líneas:**
  - `src/people/people_sim.gd:3798-3813` (`_ox_hold`)
  - `src/people/people_sim.gd:1772-1774` (`_decide`)
  - `src/people/people_sim.gd:1046` (`"dejar"`), `L1057-1060` (`"entregar"`), `L1441` (`"buey"` `"dejar"`), `L1755` (`stocks.reserve`), `L3359, L3362, L3404` (`_drop`)

```gdscript
# src/people/people_sim.gd:3798-3813
func _ox_hold() -> Dictionary:
	if oxen == null or sites == null or stocks == null: return {}
	if _hold_frame == frame: return _hold
	_hold_frame = frame
	_hold = {}
	if Decider.is_evening(Clock.hour) or not oxen.oxen.any(func(ox): return int(ox.corral) >= 0): return _hold
	var boyeros := {}
	for p in people.all():
		if p.job < 0 or oxen.holding(p.id) >= 0 or not Decider.is_laborer(p, Clock.day): continue
		var s := sites.get_site(p.job)
		if s.is_empty() or String(s.estado) != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): continue
		if not boyeros.has(p.job): boyeros[p.job] = []
		boyeros[p.job].append(p.position)
	if boyeros.is_empty(): return _hold
	_hold = oxen.hold(sites, stocks, boyeros, now_hours())
	return _hold
```

```gdscript
# src/people/people_sim.gd:1772-1774
	var rh: Array = d.get("reserve_haul", [])
	if oxen != null and (d.get("reserve_ox", -1) >= 0 or (not rh.is_empty() and String(rh[1]) in Oxen.DRAG_KINDS)):
		_hold_frame = -1   # solo si hay bueyes y cambió un buey o un material que arrastran los bueyes (fase 10 de Gemini)
```

- **Qué falla (escenario concreto):** `_ox_hold()` depende de tres cosas que cambian dentro del mismo cuadro: `stocks.free_of(pile)` para `"madera"`/`"piedra"`, `sites.missing(obra, kind)`, y qué boyeros/bueyes están libres (`oxen.holding`/`oxen.free_in`). Sin embargo, `_hold_frame = -1` solo corre en `L1774` cuando alguien reserva un buey o un acarreo a obra.
  Escenario 1: Una obra pide 8 troncos y la pila tiene 5 (`< DRAG_MIN = 6`). En el cuadro `F`, el peón A decide primero y `_ox_hold()` cachea `{}`. En ese mismo cuadro `F`, un leñador ejecuta `"dejar"` (`L1046`) dejando 2 troncos (la pila sube a 7, ya alcanza para buey) o un boyero desata al buey (`L1441`). El peón B decide más tarde en el cuadro `F`, lee `_hold == {}` vieja y toma un acarreo con carretilla de 4 troncos, bajando la pila a 3 e impidiendo que el buey arrastre la carga.
  Escenario 2 (inverso): La pila tiene 6 troncos (`_ox_hold()` cachea `{obra: {"madera": 6}}`). En el mismo cuadro un aserrador o peón de camino reserva troncos/piedra (`L1755`, donde `rh` está vacío) y `free_of` baja a 5; un peón que decide después en ese cuadro sigue viendo `_hold` activo y no acarrea a mano ese cuadro.
- **Estado:** Seguro.
- **Gravedad:** Baja.
- **Clase de error:** Dos en el mismo cuadro.
- **Cómo se comprobaría:** Prueba GUT en `PeopleSim` con `corral` + buey libre + boyero libre + obra pidiendo 8 de madera + pila con 5 de madera: en el mismo `sim.frame`, llamar `sim._ox_hold()` (devuelve `{}`), luego `stocks.deposit_at(0, "madera", 2)` (pila llega a 7) y llamar otra vez `sim._ox_hold()` sin avanzar `frame`: devuelve `{}` en vez de `{obra_id: {"madera": 7}}`.

---

### 5. `die(p)` no libera al rescatador que lleva a `p` al hombro ni su reserva de cama en la curandera

- **Archivo y líneas:**
  - `src/people/people_sim.gd:3317-3346` (`die`) — comparar con `src/people/people_sim.gd:1837-1844` (`leave`)
  - `src/people/people_sim.gd:2865-2868` (`_bleed`), `L1273-1277` (`"acostar"`), `L1696` (`URGENT_KEEP`), `L1948-1955` (`_care_taken`)

```gdscript
# src/people/people_sim.gd:1837-1844 (leave — sí lo arregló en fase 8)
		if q.carried_by >= 0:   # si se va mientras un rescatador lo llevaba al hombro, libera al rescatador (fase 8 de Gemini)
			var rescuer := people.get_person(q.carried_by)
			q.carried_by = -1
			if rescuer and not (rescuer.id in ids):
				if rescuer.carry == "herido":
					rescuer.carry = ""
					rescuer.carry_n = 0
				if not rescuer.plan.is_empty(): interrupt(rescuer)
```

```gdscript
# src/people/people_sim.gd:3317-3328 (die — no revisa p.carried_by)
func die(p: Person, cause: String) -> void:
	if people.get_person(p.id) == null: return
	_drop(p)   # suelta lo reservado y devuelve lo que tenía en la mano
	_fallen_frame = -1
	_rescues_frame = -1
	_taken_frame = -1
	stats.deaths += 1
	var who := p.name
	var id := p.id
	var years := int(p.age(float(Clock.day)))
	var old := "vieja" if p.sex == "f" else "viejo"
	p.health = 0.0   # muerto también para quien tenga una referencia vieja (la Crónica, el funeral: el revisor)
```

```gdscript
# src/people/people_sim.gd:1948-1955 (_care_taken)
func _care_taken(hut: int) -> Array:
	var out: Array = []
	for q in people.all():
		for i in range(q.step, q.plan.size()):
			var st: Dictionary = q.plan[i]
			if (String(st.get("k", "")) == "paciente" and SaveGame.whole(st, "obra", -1) == hut) or (String(st.get("k", "")) == "acostar" and SaveGame.whole(st, "casa", -1) == hut and st.has("cama")):
				out.append(SaveGame.whole(st, "cama", -1))
	return out
```

- **Qué falla (escenario concreto):** Un aldeano herido H cae lejos de la aldea; el rescatador R lo levanta (`H.carried_by = R.id`, `R.carry = "herido"`) y emprende la caminata lenta hacia una cama libre `bed = 0` de la choza de la curandera (`R.plan = [ir(choza), acostar(H.id, hut, bed)]`). En el camino, H muere desangrado en `_bleed` (`L2865-2867` -> `die(H, ...)`): su cadáver queda en `deaths` donde murió, pero `die()` nunca suelta a R.
  Durante todo el resto del viaje hasta la choza:
  1. R sigue con `carry == "herido"` (caminando a velocidad reducida de carga y dibujado llevando un herido que ya murió y ya tiene mortaja en el suelo).
  2. La cama `bed = 0` de la curandera sigue reservada en `_care_taken(hut)` (`L1953`), impidiendo que otro herido o rescatador la use.
  3. Como `"acostar"` está en `URGENT_KEEP` (`L1696`) y `carry == "herido"` lo excluye de la campana (`L2384`, `L2601`) y del gruñido/carga de jabalí (`L2648`, `L2668`), R tampoco corta el viaje fantasma por hambre, sed ni alarma hasta llegar a la puerta y fallar `"acostar"` (`L1275-1276`).
- **Estado:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Reserva sin soltar (pariente directo del fallo en `leave` corregido en fase 8).
- **Cómo se comprobaría:** Prueba GUT con una choza de curandera terminada, un caído `vic` con `vic.carried_by = res.id`, y `res` con `res.carry = "herido"` y `res.plan = [Plan.go_to(door, "lleva"), Plan.lay_down(vic.id, hut_id, "acuesta", 0)]`: llamar `sim.die(vic, "heridas")` y comprobar que `res.carry` sigue en `"herido"`, `res.plan` sigue intacto y `sim._care_taken(hut_id)` todavía contiene `[0]`.

---

### 6. Demoler una cabaña del cazador con una presa en la mesa deja `c.mesa` trabado para siempre

- **Archivo y líneas:**
  - `src/people/people_sim.gd:1335-1342` (`"carnear"`), `L3250-3271` (`forget_sites`), `L3385-3392` (`_drop`), `L2918-2939` (`restore_hunts`)
  - `src/work/hunting.gd:171-185` (`carcass_for`)
  - `src/world/wildlife_view.gd:93-94` (`_process`)
  - `src/work/wildlife.gd:189-191` y `L212-214` (`save_state`/`load_state`)

```gdscript
# src/people/people_sim.gd:1335-1342 ("carnear")
				c.por = -1
				c.mesa = site_id
				c.pos = Sites.table_of(s)
				c.yaw = float(s.yaw) + PI * 0.5
				if p.carry.begins_with("presa_"):
					p.carry = ""
					p.carry_n = 0
					p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
```

```gdscript
# src/people/people_sim.gd:3385-3392 (_drop)
	if p.carry.begins_with("presa_"):   # interrumpido con la presa al hombro (12b): queda en el suelo, para volver a buscarla
		if wildlife:
			for c in wildlife.carcasses.values():
				if int(c.por) == p.id:
					c.por = -1
					c.pos = Vector3(p.position.x, terrain.ground_height(p.position.x, p.position.z) if terrain else p.position.y, p.position.z)
		p.carry = ""
		p.carry_n = 0
```

```gdscript
# src/work/hunting.gd:174-178
	for id in wild.carcasses:
		var c: Dictionary = wild.carcasses[id]
		if taken.has(id) or int(c.por) >= 0: continue
		if int(c.get("mesa", -1)) == int(site.id): return id
		if int(c.get("mesa", -1)) >= 0: continue   # en la mesa de otra cabaña: es de ese cazador (el revisor)
```

```gdscript
# src/world/wildlife_view.gd:93-94
			var y: float = terrain.ground_height(c.pos.x, c.pos.z) + (TABLE_H if int(c.get("mesa", -1)) >= 0 else 0.0)
			node.transform = Transform3D(Basis(Vector3.UP, float(c.yaw)), Vector3(c.pos.x, y, c.pos.z))
```

- **Qué falla (escenario concreto):** Un cazador lleva un ciervo a su cabaña #1 y empieza a carnearlo: `"carnear"` pone `c.por = -1`, `c.mesa = 1` y vacía `p.carry = ""`. Mientras está a mitad del despiece (o si dejó la presa en la mesa para ir a comer/calentarse), los peones terminan de desarmar la cabaña #1 y `Main.demolish_site(1)` llama a `people_sim.forget_sites([1], own)` y `sites.demolish(1)`.
  `forget_sites` interrumpe al cazador, pero `_drop` no toca el cadáver porque `p.carry` ya era `""` y `c.por` ya era `-1`; tampoco `forget_sites` limpia `c.mesa` para los cadáveres cuya mesa estaba en `ids`. Además, `restore_hunts()` (`L2918-2939`) solo repara `c.por`, nunca comprueba si la obra `c.mesa` sigue existiendo.
  Resultado:
  1. Ninguna otra cabaña del cazador puede recoger ni carnear jamás esa presa, porque `Hunting.carcass_for` (`L178`) salta todo cadáver con `c.mesa >= 0` que no coincida con su propio `site.id`.
  2. La presa queda dibujada flotando en el aire a altura `TABLE_H` (`wildlife_view.gd:93`) sobre el lote vacío.
  3. El campo `mesa` se guarda y recarga intacto (`wildlife.gd:191, 214`), así que la presa fantasma persiste para siempre en la partida.
- **Estado:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Reserva sin soltar (al demoler).
- **Cómo se comprobaría:** Prueba GUT con dos cabañas de cazador (`cab1`, `cab2`) y un cadáver `99` en `wildlife.carcasses` con `mesa = cab1`, `por = -1`: llamar `sim.forget_sites([cab1], [])` y `sites.demolish(cab1)`, y comprobar que `wildlife.carcasses[99].mesa == cab1`, `Hunting.carcass_for(cab2, ...)` devuelve `-1`, y tras `sim.restore_hunts()` `mesa` sigue siendo `cab1`.

---

### 7. Al cargar la partida, `Harvest`, `Roads` y `Sites.rake` pierden sus reservas sin `restore_*` y descartan o roban el trabajo en curso

- **Archivo y líneas:**
  - `src/world/harvest.gd:304-309` (`take`) y `L356-357` (`load_state`)
  - `src/work/roads.gd:757-763` (`work`) y `L1032` (`load_state`)
  - `src/work/sites.gd:1093-1115` (`rake_free`, `reserve_rake`, `rake`) y `L2307` (`load_state`)
  - `src/main/main.gd:382-384` (solo restaura entierros, mantas y acarreos de obras)

```gdscript
# src/world/harvest.gd:304-309 y 356-357
func take(id: int, who: int, day: int, job: bool = false, now: float = -1.0) -> Dictionary:
	if not ready(id, day, now) or (not job and not marked.has(id)): return {}
	if _held.has(id) and _held[id] != who: return {}
	release(who)
	_drop_hold(id)
...
	_held.clear()
	_by_person.clear()
```

```gdscript
# src/work/roads.gd:757-763 y 1032
func work(id: int, k: int, who: int, gone: Dictionary, a: float = -1.0) -> bool:
	var held: Array = _held.get(who, [])
	if not held.is_empty() and (int(held[0]) != id or int(held[1]) != k): return false
	if held.is_empty():
		for other in _held:
			if int(_held[other][0]) == id and int(_held[other][1]) == k: return false
	_held.erase(who)
...
	_held.clear()
```

```gdscript
# src/work/sites.gd:1109-1115 y 2307
func rake(id: int, who: int) -> bool:
	_rakers.erase(who)
	var s := get_site(id)
	if s.is_empty() or salt_in(s) < 1.0: return false
	s["sal"] = salt_in(s) - 1.0
	changed.emit(id)
	return true
...
	_rakers.clear()
```

- **Qué falla (escenarios concretos):** Al cargar una partida, `Main` restaura las reservas en curso de entierros (`restore_burials`), mantas (`restore_mantas`), acarreos a obras (`restore_hauls`), carretillas en mano (`_sync_barrows`) y bueyes con yugo (`_sync_oxen`), pero **no restaura** las de `Harvest._held`, `Roads._held` ni `Sites._rakers` (que se vacían en `load_state`):
  1. **`Harvest.take`:** El leñador A guarda la partida llevando 18 de 20 s talando el árbol #42 (`step_t = 18.0`). Al cargar, `_held` está vacío; un peón o leñador B libre decide en el primer cuadro, ve el árbol #42 sin reserva y lo toma (`_held[42] = B`). Dos segundos después A termina `"trabajar"` y `harvest.take(42, A, ...)` entra en `if _held.has(id) and _held[id] != who: return {}` (`L306`): el trabajo de A se descarta entero con `_fail(A)`.
  2. **`Roads.work`:** El comentario de `roads.gd:755-756` intenta contemplar el caso al cargar (*"Sin reserva ... lo termina si no lo tiene otro"*), pero como `_held` no se reconstruye al cargar, cualquier peón libre B reserva el tramo `k` en el primer cuadro (`_held[B] = [id, k]`), y cuando A termina de apisonar instantes después, `L761-762` devuelve `false` y el tramo queda sin apisonar hasta que llegue B.
  3. **`Sites.rake` (caso inverso):** Con 1 saco de sal (`sal = 1.0`) y el salinero A en medio de `"rastrillar"` al guardar, al cargar `_rakers` queda vacío; el segundo salinero B de la misma salina (`puestos: 2`) reserva ese saco (`reserve_rake(id, B)`). A termina primero y `sites.rake(id, A)` **no verifica `rake_free(id) <= 0`** cuando `who` no tenía reserva (a diferencia de `take_food` `L831` y `take_water_from` `L976`), así que A le roba el saco reservado por B y B falla luego con `false`.
- **Estado:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Estado que no se guarda / Dos en el mismo cuadro.
- **Cómo se comprobaría:** Tres pruebas GUT directas sobre `Harvest`, `Roads` y `Sites`: reservar con `who = 1`, hacer `save_state()` + `load_state()`, reservar lo mismo con `who = 2` (tiene éxito), y luego llamar `harvest.take(..., 1, ...)`, `roads.work(..., 1, ...)` y `sites.rake(..., 1)` comprobando que los dos primeros devuelven vacío/`false` descartando a `1` y el tercero devuelve `true` haciendo fallar después a `sites.rake(..., 2)`.

---

### 8. `MarketsView` depende silenciosamente del orden de conexión de `sites.changed` porque `open_market` no emite `changed` para el mercado padre

- **Archivo y líneas:**
  - `src/main/main.gd:295-296` y `L483-486`
  - `src/main/main.gd:959-962` (`_on_site_changed`)
  - `src/work/sites.gd:1253-1277` (`open_market`)
  - `src/world/markets_view.gd:22` y `L35-59` (`refresh`)

```gdscript
# src/main/main.gd:295-296 y 486
	sites_view.setup(sites)               # conecta sites.changed -> sites_view.refresh (1º)
	sites.changed.connect(_on_site_changed)   # conecta sites.changed -> _on_site_changed (2º)
...
	markets_view.setup(sites, t)          # conecta sites.changed -> markets_view.refresh (8º)
```

```gdscript
# src/work/sites.gd:1253-1256 y 1276
func open_market(id: int, rubros: Array, heights: Array = []) -> Array:
	var m := get_site(id)
	if m.is_empty() or not m.has("puntos") or bool(m.get("abierto", false)) or String(m.estado) != "lista": return []
	m["abierto"] = true
...
	for sid in ids: changed.emit(sid)
	return ids
```

```gdscript
# src/world/markets_view.gd:38-59
	var done: bool = String(s.estado) == "lista"
	var slots := Sites.market_slots(s)
	var built := slots.size() if done else clampi(int(floor(sites.progress(id) * slots.size())), 0, slots.size())
	var opened := bool(s.get("abierto", false))   # abierto, sus puestos son obras de verdad (SitesView los dibuja)
	var key := "%s|%d|%s|%s" % [str(s.puntos), built, str(done), str(opened)]
...
	for i in slots.size():
		if opened: break
		var c: Vector3 = slots[i][0]
		var yaw := Marketplace.yaw_of(slots[i][1])
		if i < built: _piece(rubro_of(s, i), root, c, yaw)
```

- **Qué falla (escenario concreto):** Al terminarse un mercado por área, `sites.work` pone `s.estado = "lista"` y emite `sites.changed(market_id)` (`sites.gd:1898-1900`). El único lugar que abre el mercado es `Main._on_site_changed` (`main.gd:962`), llamando a `sites.open_market(market_id, ...)`. Pero `open_market` marca `m["abierto"] = true` y **solo emite `changed.emit(sid)` para los puestos hijos, nunca `changed.emit(market_id)` para el mercado padre**.
  Hoy no se duplica la geometría **únicamente** porque en `main.gd`, `sites.changed.connect(_on_site_changed)` (`L296`) quedó conectado antes que `markets_view.setup(sites, t)` (`L486`). Si alguien reordena los `setup()` de vistas en `main.gd` (por ejemplo, poniendo `markets_view.setup` junto a `sites_view.setup` en `L295`), `MarketsView.refresh(market_id)` corre primero viendo `abierto == false`, dibuja los modelos decorativos de todos los puestos, y cuando `_on_site_changed` abre el mercado nunca vuelve a avisar sobre `market_id`: cada puesto queda dibujado **dos veces** encima del mismo punto (`MarketsView` + `SitesView`) hasta recargar la partida.
  *(Observación pariente ya mitigada a mano por el mismo orden de `L295` antes que `L296`: `sites_view.setup` sí corre antes que `_on_site_changed`, por lo que al cargar o abrir un puesto de `"panos"`, `sites_view.refresh` lee `stocks` antes de que `_on_site_changed` cree `yard_piles`; por eso `main.gd:462-463` tuvo que agregar un bucle manual de re-refresco al cargar.)*
- **Estado:** Seguro (fragilidad comprobada por orden de listeners; no falla en el orden actual de `main.gd`, pero rompe de inmediato al invertir el orden de dos `connect`).
- **Gravedad:** Baja.
- **Clase de error:** Orden de listeners en señal (Pregunta 3).
- **Cómo se comprobaría:** Prueba GUT conectando `markets_view.setup(sites, t)` antes de un listener que llama a `sites.open_market(id, ...)` (igual que `main.gd:962`) y terminando la obra con `sites.work`: `markets_view._roots[id].key` queda terminando en `|false` (dibujando puestos duplicados) y nunca recibe un `changed` posterior para `id`.

---

### 9. `demolish_site.call_deferred(id)` no re-verifica `Sites.demolishing(s)` al ejecutarse (y `await RenderingServer.frame_post_draw` en `_save_from_pause` despausa antes de guardar)

- **Archivo y líneas:**
  - `src/main/main.gd:398` (`sites.demolish_ready`)
  - `src/main/main.gd:1053-1070` (`demolish_site`) vs `src/main/main.gd:1121-1123` (`_finish_torn_down`)
  - `src/work/demolition.gd:49-53` (`why_not`) y `src/work/sites.gd:1402-1409, 1451-1462, 1477-1479` (`demolish_why_not`, `mark_demolish`, `demolish`)
  - `src/main/main.gd:770-773` (`_save_from_pause`) y `src/ui/pause_menu.gd:94-100` (`close`)

```gdscript
# src/main/main.gd:398
	sites.demolish_ready.connect(func(id: int): demolish_site.call_deferred(id))   # al terminar de desarmarla (8-dic): después del paso de quien la desarmó
```

```gdscript
# src/main/main.gd:1053-1059 y 1121-1123
func demolish_site(id: int) -> String:
	var s := sites.get_site(id)
	var ids := Demolition.ids_of(sites, id)
	var own := Demolition.own_piles(stocks, ids)
	var carried: Array = people_sim.carried_by_affected(ids, own) if people_sim else []   # comprobar antes de desalojar o despedir (fase 7 de Gemini)
	var why := Demolition.why_not(sites, stocks, id, carried)
	if why != "": return _demolish_stuck(s, why)
...
func _finish_torn_down() -> void:
	for s in sites.sites.duplicate():
		if Sites.demolishing(s) and float(s.demoler) >= Sites.demolish_work(s) - 0.001: demolish_site(int(s.id))
```

```gdscript
# src/main/main.gd:770-773 y src/ui/pause_menu.gd:94-100
func _save_from_pause(slot: String, name: String) -> void:
	pause_menu.close()
	await RenderingServer.frame_post_draw
	partidas.save_to(slot, name)
...
func close() -> void:
	if not open: return
	open = false
	_show(false)
	Clock.set_speed(_speed_before)
```

- **Qué falla (escenario concreto):**
  - **Parte A (`demolish_site.call_deferred`, seguro en contrato, ventana acotada en juego):** `demolish_site` no exige `Sites.demolishing(s)` (para que pruebas y sondas puedan llamarla directo), y tampoco lo revisa la lambda de `main.gd:398` al ejecutar el `call_deferred` (a diferencia de `_finish_torn_down` en `L1123`). Si `sites.mark_demolish(id, false)` se invoca después de emitirse `demolish_ready(id)` y antes de que corra la cola diferida (p. ej. desde una señal, prueba o sonda), `demolish_site(id)` igual demuele la obra cuya demolición acababa de cancelarse. *(Matiz de motor: con un clic humano en `site_card.gd:500`, `_gui_input` corre antes que `_process` y el flush diferido corre al final de `_process` del mismo cuadro, así que un clic del jugador no se intercala entre `PeopleSim._process` y ese `call_deferred`.)*
  - **Parte B (`_save_from_pause` con `await RenderingServer.frame_post_draw`, sospecha):** Al pulsar "Guardar" desde el menú de pausa, `pause_menu.close()` restaura `Clock.set_speed(_speed_before)` de inmediato antes del `await RenderingServer.frame_post_draw`. Así la simulación puede avanzar un cuadro (o recibir una tecla como F9) entre que el jugador apretó Guardar en pausa y el instante en que se toma el `snapshot()` en `L773`. Si además se cambiara de escena durante esa espera (p. ej. F9), la corrutina pendiente sobre un `Main` liberado o saliendo del árbol queda en una ventana sin guarda `if is_inside_tree():` (no probado en vivo contra Godot 4.7.2, por eso se marca como **sospecha**).
- **Estado:** Parte A **Seguro** (contrato de la lambda diferida); Parte B **Sospecha**.
- **Gravedad:** Baja.
- **Clase de error:** `call_deferred` / `await` sin revalidar estado al ejecutarse (Pregunta 4).
- **Cómo se comprobaría:**
  - Parte A: Prueba GUT donde `sites.work` completa `demolish_work(s)` emitiendo `demolish_ready(id)`, se llama `sites.mark_demolish(id, false)` en el mismo cuadro y se deja correr el diferido: hoy la obra desaparece igual en lugar de quedar en pie.
  - Parte B: En juego a ×5, abrir pausa en un instante conocido, guardar desde el menú y verificar si `Clock.hour` en el JSON guardado avanzó respecto al instante en que se pulsó Guardar.

---

## Matrices de cobertura de la Fase 14

### A. Reservas × caminos de salida

| Reserva / estado | `_fail` / `interrupt` (`_drop`) | `leave` | `die` | Demoler / cancelar (`forget_sites` / `_forget_site`) | Cargar (`load_state` / `restore_*`) |
|---|---|---|---|---|---|
| `Stocks._held` / `_reserved` | Suelta (`stocks.release`) | Suelta | Suelta | Suelta en `forget_sites` (en `cancel`, al fallar `"entregar"`) | Se limpia; sin `restore_*` (un trabajador cargado toma de `free_of`) |
| `Sites._incoming` / `_haulers` | Suelta (`sites.release`) | Suelta | Suelta | Suelta (`_forget_site` / `cancel` / `cancel_upgrade`) | Restaurado por `sites.restore_hauls` (`main.gd:384`) |
| `Sites._builders` / `_building` | Suelta (`sites.release`) | Suelta | Suelta | Suelta (`_forget_site`, `mark_demolish(false)`, `cancel`) | Se limpia; sin `restore_*` (puede sumar 1 constructor extra al cargar) |
| `Sites._food/_firewood/_heat/_water_coming` y `_granary_carriers` | Suelta (`sites.release`) | Suelta | Suelta | Suelta (`_forget_site`) | Se limpia; sin `restore_*` (posible mandado duplicado al cargar) |
| `Sites._pantry_held` / `_water_held` | Suelta (`sites.release`) | Suelta | Suelta | Suelta (`_forget_site`) | Se limpia; `take_food` / `take_water_from` respetan `pantry_free` / `water_free` |
| `Sites._rakers` | Suelta (`sites.release`) | Suelta | Suelta | Suelta (`_forget_site`) | **Falla (Hallazgo 7):** `rake()` no chequea `rake_free` si no tiene reserva y roba al que reservó tras cargar |
| `Sites.barrows` | Suelta (`give_back`) | Suelta | Suelta | Suelta (`forget_sites` chequea `p.barrow` y `"obra"`) | En mano restaurado (`_sync_barrows`); en tránsito no (documentado en `barrows.gd:9-11`) |
| `Oxen._claimed` / `_led` | Suelta (`give_back`) | Suelta | Suelta | Suelta (`forget_sites` + `oxen_run.corral_gone`) | Con yugo restaurado (`_sync_oxen`); en tránsito no |
| `Harvest._held` / `_by_person` | Suelta (`harvest.release`) | Suelta | Suelta | N/A | **Falla (Hallazgo 7):** se limpia y `take()` rechaza al trabajador cargado si otro reservó el nodo |
| `Fields._strips` | Suelta (`fields.release`) | Suelta | Suelta | Campo borrado: falla al ejecutar | Se limpia; sin `restore_*` (otro labrador puede tomar la misma franja tras cargar) |
| `Roads._held` / `_haulers` / `_incoming` | Suelta (`roads.release`) | Suelta | Suelta | Camino quitado: limpia en `Roads` | **Falla (Hallazgo 7):** se limpia y `roads.work()` rechaza al trabajador cargado si otro reservó el tramo |
| `Burials` (cuerpo y tumba) | Suelta (`deaths.carry(false)`, `close_grave`, `burials.release`) | Suelta | Suelta | Suelta (`"obra"` en `SITE_KEYS`) | Restaurado por `restore_burials` (`main.gd:382`) |
| Presas (`c.por` y `c.mesa`) | Suelta `c.por`; deja `c.mesa` (intencional en pausa) | Suelta `c.por` | Suelta `c.por` | **Falla (Hallazgo 6):** demoler cabaña deja `c.mesa == demolished_id` para siempre | `restore_hunts` repara `c.por`, **no** repara `c.mesa` |
| Herido llevado (`carried_by` / `carry == "herido"`) y cama curandera (`_care_taken`) | Suelta (`q.carried_by = -1`) | Suelta (fase 8, `L1837-1844`) | **Falla (Hallazgo 5):** `die(p)` no libera al rescatador ni la cama en `_care_taken` | Suelta (`"casa"` y `"obra"` en `SITE_KEYS`, `p.hidden()` + `_near_any`) | `restore_hunts` concilia `carry == "herido"` y `carried_by` (`L2932-2938`) |
| Mantas (`_manta`) | Se mantiene mientras no tenga casa | Limpieza perezosa en `manta_of` (`q == null`) | Limpieza perezosa en `manta_of` (`q == null`) | N/A | Restaurado por `restore_mantas` (`main.gd:383`) |
| Yacimientos (`Deposits`: mina / cantera) | Sin reserva previa | N/A | N/A | N/A | Persistido en `Sites.save_state` (nota: con `queda == 1` y 2 mineros/canteros, ambos pican y el 2º falla al final; impacto mínimo) |

### B. Cachés por cuadro de `PeopleSim`

| Caché | Dónde se llena | Dónde se invalida | Estado |
|---|---|---|---|
| `_taken_grid` (`_taken_frame`) | `_ensure_taken_grid` (`L3127`) | `_decide`, `_set_plan`, `interrupt`, `leave`, `die` | **Falla (Hallazgo 2):** vieja tras `_next`, `_fail`, `assign`, `"rescatar"` y `_drop` (`carried_by`) |
| `_fallen_cache` (`_fallen_frame`) | `fallen_people` (`L2836`) | `fall`, `die`, `leave` (y revalida si uno listado ya no está caído/suelto) | **Falla (Hallazgo 1A):** vieja tras `_drop` / `_bleed` cuando un rescatador suelta un herido |
| `_rescues_cache` (`_rescues_frame`) | `_rescues_for` (`L2802`) | `interrupt`, `_set_plan`, `fall`, `die`, `leave`, y `_decide` solo si el nuevo plan rescata | **Falla (Hallazgo 1B):** vieja tras `_fail` (p. ej. `"rescatar"` fallado o `_hits_wall`) |
| `_hold` (`_hold_frame`) | `_ox_hold` (`L3798`) | `_decide` solo con `reserve_ox >= 0` o `reserve_haul` en `DRAG_KINDS` | **Falla (Hallazgo 4):** vieja tras `"dejar"`, `"entregar"`, `"buey"` `"dejar"`, `_drop` y otras reservas de `madera`/`piedra` |
| `_water_cache` (`_water_frame`) | `_water_sources` (`L1725`) | Solo al cambiar `frame` | Menor: a lo sumo 1 cuadro de demora si un pozo se termina o demuele en mitad de `step()` |
| `_coatless_cache` (`_coatless_frame`) | `_coatless` (`L2574`) | Solo al cambiar `frame` | Menor: a lo sumo 1 cuadro al ponerse un abrigo o morir alguien sin abrigo |
| `_zones_cache` (`_zones_frame`) | `_danger_zones` (`L3691`) | Solo al cambiar `frame` | Menor: a lo sumo 1 cuadro al morir el último depredador de una guarida |

### C. Todos los `call_deferred` / `CONNECT_DEFERRED` / `await` en `src/`

| Archivo:línea | Llamada | Resultado de la revisión |
|---|---|---|
| `src/main/main.gd:398` | `sites.demolish_ready.connect(func(id): demolish_site.call_deferred(id))` | **Hallazgo 9A:** no re-verifica `Sites.demolishing(s)`. Si el `id` ya se borró, `demolish_why_not({})` devuelve `"ya no está"` sin error. |
| `src/main/main.gd:358` | `_finish_torn_down.call_deferred()` | **Bien:** `nav.build` en `L671` incrementa `nav.tiles` sincrónicamente antes del diferido; `nav.remove_obstacle_entry` encola rebake tras `pending == 0`; `_finish_torn_down` sí chequea `Sites.demolishing(s)` y `demolish_work(s)`. |
| `src/main/main.gd:255` | `ledger_window.refresh.call_deferred()` | **Bien:** aunque se cerrara la ventana antes del diferido, `refresh()` solo reconstruye los hijos ocultos sin cambiar `_root.visible`. |
| `src/core/save_flow.gd:31` | `Clock.day_changed.connect(_on_day_changed, CONNECT_DEFERRED)` | **Bien en flujo normal** (corre al final del cuadro tras `ledger.record` y demás listeners de `day_changed`). *Sospecha menor no verificada en motor:* si el jugador pulsa F9 (`change_scene_to_file.call_deferred`) en el mismo cuadro que cruza medianoche, depende de si Godot 4.7.2 descarta callbacks diferidos sobre nodos del `current_scene` encolados para borrado dentro del mismo flush. |
| `src/core/save_flow.gd:101` | `get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)` | **Bien:** evita cambiar de escena dentro de `_unhandled_input` o señales de UI. |
| `src/ui/villager_card.gd:299` | `camera_rig.get_parent().add_child.call_deferred(_ring)` | **Bien:** `_ring` se instancia antes (`L284`) y solo se le asignan `.visible` y `.position` (locales, no `global_position`), que funcionan antes de entrar al árbol. |
| `src/main/inicio.gd:13` | `get_tree().change_scene_to_file.call_deferred(SaveFlow.MAIN_SCENE)` | **Bien:** transición inicial de arranque. |
| `src/main/main.gd:772` | `await RenderingServer.frame_post_draw` en `_save_from_pause` | **Hallazgo 9B (Sospecha):** `pause_menu.close()` despausa el reloj antes de esperar el cuadro siguiente. |

---

## Lo que revisaste y estaba bien

- **Doble comida / doble toma en pilas y despensas:** `Stocks.take_n` (`stocks.gd:188-196`) y `Sites.take_food` (`sites.gd:825-836`) respetan `_reserved` / `_pantry_held` al sacar raciones adicionales para "comer hasta llenarse"; un aldeano con hambre no le roba la ración reservada a otro.
- **`Sites.withdraw` del mercader frente a aldeanos hambrientos:** `sites.gd:841-865` descuenta respetando `pantry_free` y `water_free`, y `"puesto"` tiene `"puestos": 1`, por lo que dos mercaderes no compiten por el mismo puesto y un mercader nunca le saca la comida ya reservada a un aldeano que come en el puesto.
- **Doble rescate en el mismo cuadro cuando el primer rescatador SÍ decide rescatar:** `PeopleSim._decide` (`people_sim.gd:1754`) invalida `_rescues_frame = -1` apenas el plan elegido contiene `"rescatar"` o `"acostar"`, por lo que el segundo aldeano del mismo cuadro ve inmediatamente la reserva del primero (el bug original del doble rescate está bien cerrado en el camino feliz).
- **`Barrows` y `Oxen` en demolición de depósito/granero/corral:** `forget_sites` (`people_sim.gd:3233, 3238, 3240`) interrumpe a quien sostiene una carretilla del edificio demolido, a quien va a buscarla (`"obra"` en `SITE_KEYS`) y al boyero cuyo plan vuelve a la tranquera del corral (`_near_any`), liberando la carretilla y el buey en `_drop`, y `oxen_run.corral_gone()` realoja a los bueyes.
- **Entierros (`Burials`) en `_fail`, `interrupt`, `die`, `leave`, demolición y carga:** `_drop` (`people_sim.gd:3368-3374`) devuelve el cuerpo al suelo, cierra la fosa empezada (`sites.close_grave`) y libera `burials`; `forget_sites` atrapa `"enterrar"` vía `"obra"` en `SITE_KEYS`; `restore_burials` (`people_sim.gd:2971-2995`) limpia tumbas huérfanas y cuerpos a medio levantar al cargar.
- **Mantas (`_manta`) al morir o irse:** aunque `_forget_one` no borra `_manta[id]`, tanto `mantas_in_use()` (`L3008`) como `manta_of()` (`L3020`) filtran y purgan entradas con `people.get_person(id) == null`, por lo que ninguna manta queda bloqueada tras una muerte o partida.
- **Orden de las demás señales con varios listeners en `main.gd`:**
  - `Clock.day_changed`: `main.gd:190` (retoños) -> `L250` (rebalanceo de mercados) -> `L251` (`_finish_torn_down`) -> `L252` (`ledger.record`) -> `L259` (avisos y `take_rot_news`) -> `cemetery_view` / `felling_view` -> `SaveFlow._on_day_changed` (`CONNECT_DEFERRED`, al final del cuadro con el libro ya actualizado).
  - `Clock.hour_changed`: avisos de `main.gd:245-249, 258`, `arrivals_run` y `families_run` no rompen invariantes entre sí.
  - `harvest.changed`: `main.gd:182` (`vegetation.hide_instance`) corre antes que `felling_view._on_changed` (`L494`), pero `VegetationView.base_of` lee `_plan` (no el `MultiMesh` ocultado), así que el árbol que cae toma su transform original correctamente.
  - `roads.changed`: `Roads._init` (`roads.gd:68`) incrementa `version` primero, antes de `roads_view`, `people_sim._on_roads_changed`, `felling_view` y `road_card`.
  - `sites.removed`: todos los listeners corren después de `sites.erase(s)` y `_forget_site(id)` y son independientes entre sí.
  - `stocks.changed` y `Events.world_ready`: listeners independientes sin dependencia de orden.
- **`_finish_torn_down.call_deferred()` en `Main._ready()` (`main.gd:358`) con `NavBuilder`:** como `nav.build()` (`main.gd:671`) incrementa `nav.tiles` sincrónicamente antes del cierre del cuadro, al ejecutarse el diferido `nav.tiles > 0` es verdadero y `nav.remove_obstacle_entry(ob)` marca las teselas en `_dirty` para rehornearlas apenas termina el horneado inicial (`pending == 0`).
