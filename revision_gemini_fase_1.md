# Auditoría de código — FASE 1: El aldeano (vida básica)

**Estado auditado:** rama `reinicio`, código actual en el árbol de trabajo (con los 10 arreglos de `revision_gemini.md` aplicados; no se repite ninguno).  
**Archivos revisados:** `src/people/person.gd`, `src/people/needs.gd`, `src/people/mood.gd`, `src/people/plan.gd`, `src/people/people_balance.gd`, `src/people/decider.gd`, `src/people/people_sim.gd`, `src/people/people.gd`, `src/people/stocks.gd`, `src/people/families.gd`, `src/people/families_run.gd`, `src/people/arrivals.gd`, `src/people/arrivals_run.gd`, `src/world/climate.gd`, `src/work/jobs.gd`, `src/work/sickness.gd`, `src/work/healing.gd`, `src/work/hunting.gd`, `src/work/crafts.gd`, `src/work/market.gd`, `src/work/storage.gd`, `src/core/sim_step.gd`, `docs/ALDEANOS.md`, `docs/ARQUITECTURA.md`, `docs/POR_MEDIR.md`.  
**Modo:** solo lectura (ningún archivo del proyecto fue editado).

---

## Hallazgos de la Fase 1

### 1. El LOD lejano (`_walk_only`) congela necesidades, clima, enfermedad, ánimo y `_urgent` al caminar, e ignora `corre`/`lento` y `_prey_moved`

- **Archivo y líneas:** `src/people/people_sim.gd:269-283`, `src/people/people_sim.gd:297-307`, `src/people/people_sim.gd:338-383`, `src/people/people_sim.gd:415-426`, `docs/ARQUITECTURA.md:92-94`.
- **Código citado:**

`src/people/people_sim.gd:269-283`
```gdscript
		var every := 1
		if cam != Vector3.INF and Vector2(p.position.x, p.position.z).distance_to(Vector2(cam.x, cam.z)) > FAR_DIST:
			every = FAR_EVERY
		var lod: SimStep.Lod = _lods.get(p.id)
		if lod == null:
			lod = SimStep.Lod.new(p.id)
			_lods[p.id] = lod
		if every == 1:
			think(p, lod.take(delta, frame, 1))
		else:
			lod.acc += delta - _walk_only(p, delta)
			if SimStep.due(frame, lod.slot, every):
				var dt := lod.acc
				lod.acc = 0.0
				think(p, dt)
```

`src/people/people_sim.gd:297-307`
```gdscript
func _walk_only(p: Person, delta: float) -> float:
	if not p.walking or delta <= 0.0: return 0.0
	var w := _walk_of(p)
	if w == null or w.done(): return 0.0
	var before := p.position
	var rest_t := w.advance_time(delta, p.speed)   # cada pedazo con su factor (13b: sobre el camino, más rápido)
	if _hits_wall(p, before, w.position): return delta
	p.position = w.position
	p.walking = not w.done()
	if p.walking: p.heading = w.heading()
	return delta - rest_t
```

`src/people/people_sim.gd:338-339`
```gdscript
func think(p: Person, dt: float) -> void:
	if dt <= 0.0 or p.health <= 0.0: return
```

`src/people/people_sim.gd:415-420`
```gdscript
			if st.has("presa") and _prey_moved(st):   # la caza (12b): la presa huyó o se fue: el paso "cazar" vuelve a mirar
				_next(p)
				return t
			var pace: float = p.speed * float(st.get("lento", 1.0)) * float(st.get("corre", 1.0))
			var before := p.position
			var rest_t := w.advance_time(t, pace)   # cada pedazo con su factor (13b: sobre el camino, más rápido)
```

`docs/ARQUITECTURA.md:94`
```markdown
- **Lo lejano piensa menos, con todo el tiempo (`SimStep.Lod`):** cada `every` cuadros, repartido por `slot` para que no piensen todos juntos, con TODO el tiempo juntado desde la última vez. Nunca se pierde ni se duplica tiempo (en el juego viejo lo lejano caminaba a 1/8).
```

- **Qué falla (escenario concreto):**
  El jugador mira el campamento mientras un aldeano camina a más de `FAR_DIST` (`90 m`) de la cámara (por ejemplo, una salinera en la costa, un cazador acechando o alguien huyendo de lobos lejos). En cada cuadro de la caminata, `_walk_only(p, delta)` consume todo `delta` (`rest_t == 0.0`) y devuelve `delta`, de modo que `lod.acc += delta - delta` suma **0,0**. Al llegar el cuadro `SimStep.due` (1 de cada 8), `dt` vale `0.0` y `think(p, 0.0)` sale en la línea 339. Consecuencias:
  1. **Todo el tiempo caminado se pierde para las necesidades y la simulación:** mientras camina lejos de la cámara, nunca corren `Needs.tick`, `Needs.warm`, `_sickness_tick`, `Needs.harm`, `heal_per_hour`, `Mood.smooth`, `combat_left` ni `_urgent(p)`. Un aldeano puede caminar horas de juego bajo −10 °C sin perder nada de calor, hambre, sed ni descanso — y al revés, alguien herido/hambriento que huye a 120 m de la cámara queda congelado en sus necesidades, rompiendo el determinismo frente a la posición de la cámara (regla 11 y `docs/ARQUITECTURA.md:94`).
  2. **Velocidad y caza equivocadas:** `_walk_only` avanza con `p.speed` pelado, sin multiplicar por `st.get("corre", 1.0)` ni `st.get("lento", 1.0)`, y sin revisar `_prey_moved(st)`. Alguien que **huye de lobos o un jabalí** (`FLEE_PACE = 1.75`) a más de 90 m de la cámara camina al paso normal (`1.0×`), por lo que el animal lo alcanza y lo muerde o mata. Un cazador que acecha (`STALK_SLOW = 0.4`) corre al paso normal y no corta el tramo cuando la presa huye.
  3. **También al chocar con un muro** (`_hits_wall` en línea 303 devuelve `delta`), ese cuadro se descuenta de `lod.acc` y se pierde.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (cambia supervivencia y huida según dónde mire la cámara; viola el invariante central del LOD).
- **Clase:** Error de LOD / pérdida de tiempo de simulación + Doc que contradice al código.
- **Cómo se comprobaría:** Prueba GUT sobre `PeopleSim` con `camera` a 150 m del aldeano: darle un plan `[Plan.flee(pos_a_60m, "huye")]` y avanzar 30 s de juego con `step(0.1)`. Verificar que: (a) `p.needs["saciedad"]` y `p.needs["hidratacion"]` casi no bajaron respecto a un gemelo con `camera = null` (pierde todo el tiempo de caminata); y (b) el aldeano lejano recorre ~45 m (`1.5 m/s`) en vez de ~78 m (`1.5 * 1.75 m/s`) porque `_walk_only` ignoró `corre`.

---

### 2. Bucle infinito cada 0,5 s al buscar carbón para una casa fría con aire entre ~3 °C y 8 °C

- **Archivo y líneas:** `src/people/people_sim.gd:1456-1467`, `src/people/decider.gd:434, 447-448, 914-921, 1336-1340, 1417-1434`.
- **Código citado:**

`src/people/decider.gd:914-921`
```gdscript
			var fuel := String(pile.tipo)
			var word := "carbón" if fuel == "carbon" else "leña"
			reserve_firewood = [int(home.id), PeopleBalance.FIREWOOD_CARRY, PeopleBalance.FIREWOOD_CARRY * PeopleBalance.fuel_heat(fuel)]   # los demás vecinos ya la cuentan
			var bed: String = ctx.get("bed", "su choza")
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar %s para %s" % [word, bed]),
				Plan.take(wood_pile, pile.centro, "agarra " + word, PeopleBalance.FIREWOOD_CARRY),
				Plan.go_to(Sites.door_of(home), "lleva %s a %s" % [word, bed]),
				Plan.store_home(int(home.id), home.pos, "guarda %s en %s" % [word, bed])]
```

`src/people/decider.gd:447-448` y `1427-1428`
```gdscript
				if have <= 0.0 and air < PeopleBalance.HOME_COLD_C:
					scores["abastecer"] = wood_first_score(a, float(scores.abrigarse))
```
```gdscript
static func wood_first_score(a: float, warm_here: float) -> float:
	return maxf(a, warm_here + 0.05)
```

`src/people/people_sim.gd:1456-1467`
```gdscript
	if Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING and tent_of(p) != Vector3.INF and Decider.warms_there(air_c, _home_of(p), _weather, p.traits):
		var warming := false
		var mine := int(_home_of(p).get("id", -1))
		for st in p.plan:
			if st.get("k") in ["abrigarse", "dormir"] and st.get("suelo", false) != true: warming = true   # dormir en el suelo no calienta (7-dic)
			elif st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine and ((String(st.get("que", "")).begins_with("guarda leña") and Sites.heat_of(_home_of(p)) <= 0.0) or p.carry != ""): warming = true
		if not warming: return true
```

- **Qué falla (escenario concreto):**
  Una tarde fresca de otoño o inicio de invierno (`air_c = 5 °C`, por debajo de `HOME_COLD_C = 8.0 °C`), la choza de un adulto se queda sin leña ni carbón (`Sites.heat_of == 0.0`), hay una pila de carbón de la carbonera (que `Decider.fuel_pile` prefiere sobre la leña hasta al doble de distancia) y el aldeano tiene `WARMTH = 12` (`< FREEZING = 15`).
  1. En su casa sin fuego (`"casa_fria"`, `+9 °C`), `Climate.felt(5.0, "casa_fria", ...)` = `14.0 °C > COMFORT_LOW (12.0)`, así que `Decider.warms_there` devuelve **`true`**.
  2. `Decider.choose` calcula `scores["abrigarse"] = warm_score(12, true) = 1.42` y `scores["abastecer"] = wood_first_score(0.67, 1.42) = 1.47`. Gana `"abastecer"` hacia la pila de carbón, con el paso final `"guarda carbón en su choza"`.
  3. Al cabo de `NEED_STEP` (`0.5 s` de juego), `PeopleSim._urgent` entra en la línea 1456 (`WARMTH < 15` y `warms_there == true`). En la línea 1466 pregunta `String(st.get("que", "")).begins_with("guarda leña")` — que es **`false`** porque dice **`"guarda carbón en su choza"`** (y `p.carry == ""` todavía). Por eso `_urgent` interrumpe el plan!
  4. En el cuadro siguiente, `_decide` vuelve a elegir exactamente `"abastecer"` (carbón, `1.47 > 1.42`), y 0,5 s después `_urgent` lo vuelve a cortar. El aldeano queda trabado en un bucle infinito de `interrupt` + `_decide` cada 0,5 s sin avanzar hacia el carbón ni entrar a calentarse.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (traba al aldeano en bucle cada 0,5 s cuando más necesita combustible).
- **Clase:** Bucle de decisión + Resto de algo que cambió (se agregó el carbón en `Decider` y `_urgent` siguió mirando el texto literal `"guarda leña"`).
- **Cómo se comprobaría:** Prueba GUT: choza con `heat_of == 0`, pila de `"carbon"` a 30 m, `air_c = 5.0`, aldeano con `WARMTH = 12.0` sin rasgos de frío. Correr 10 s de `step(0.1)` y comprobar que `stats.interrupts` y `stats.decisions` suben unas ~20 veces y el aldeano nunca llega a la pila de carbón.

---

### 3. Muerte por sed o hambre en cama de la curandera (`"paciente"`): `URGENT_KEEP` bloquea el corte y `_urgent` solo libera `"reposar"`

- **Archivo y líneas:** `src/people/people_sim.gd:1084-1090`, `src/people/people_sim.gd:1168-1170`, `src/people/people_sim.gd:1475-1486`, `src/people/people_sim.gd:1547`, `src/people/people_sim.gd:2021`, `src/people/decider.gd:931-935`.
- **Código citado:**

`src/people/people_sim.gd:1084-1090`
```gdscript
		"paciente":   # en una cama de la curandera (12d): se repone cuidado; adentro
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			_next(p)
			return t - need
```

`src/people/people_sim.gd:1475-1486`
```gdscript
	if _starving(p) and not p.plan.any(func(x): return String(x.get("k", "")) in URGENT_KEEP) and not _bringing_home(p) and not _hunt_to_finish(p) and now_hours() - float(_urgent_cut.get(p.id, -99.0)) >= 1.0:
		_urgent_cut[p.id] = now_hours()
		return true
	var resting := false
	for st in p.plan:
		if st.get("k") == "reposar": resting = true
		elif st.get("k") != "ir" and st.get("k") != "esperar": return false
	if resting:
		return (has_water() and Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT) or (Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT and _food_left())
```

`src/people/people_sim.gd:1547`
```gdscript
const URGENT_KEEP := ["comer", "beber", "despensa", "dormir", "abrigarse", "reposar", "paciente", "curarse", "curar", "rescatar", "acostar", "caido",
	"pelear", "refugiarse", "tocar_campana", "levantar", "enterrar"]
```

- **Qué falla (escenario concreto):**
  Un aldeano cae por mordida de lobo o colmillazo de jabalí (queda con vida `<= 15`, `Fight.NEAR_DEATH`, y por ejemplo `hidratacion = 6` o `saciedad = 4`). Otro aldeano lo rescata y lo acuesta en una cama de la curandera (`"acostar"` le asigna `[Plan.patient(..., REST_S)]`, `160 s` = **8 horas de juego**).
  Mientras está en `"paciente"`:
  1. `Needs.tick` sigue bajando hidratación (`1,5/h`) y saciedad (`1,75/h`), llegando a `0` en pocas horas.
  2. Con hidratación o saciedad `< 20`, `Needs.heal_per_hour` devuelve `0.0`: **no recupera nada de vida**, aunque la curandera lo haya curado.
  3. Al llegar a `0`, `Needs.harm` le quita `4 HP/h` por sed (o `2 HP/h` por hambre).
  4. Como `"paciente"` está en `URGENT_KEEP` (línea 1547), el corte de la línea 1475 no dispara; como el bucle de cama (líneas 1481-1486) solo reconoce `"reposar"` y retorna `false` en `"paciente"`, tampoco lo levanta; y `"paciente"` no llama a `_eat_drink_inside`.
  Con `health <= 15`, muere de sed en ~3,75 horas adentro de la choza de la curandera (mucho antes de cumplir las 8 horas de `REST_S`), teniendo el pozo y comida afuera.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (mata a un aldeano rescatado adentro de la curandera teniendo agua y comida).
- **Clase:** Paso sin salida de urgencia (omisión de `"paciente"` en el escape de cama de `_urgent`).
- **Cómo se comprobaría:** Prueba GUT: poner a `p` en `[Plan.patient(hut_id, 0, PeopleSim.REST_S, "...")]` con `health = 12.0`, `THIRST = 2.0`, pozo disponible en `water`. Avanzar 6 horas de juego (`120 s`): `p` muere de `"sed"` sin que `_urgent` lo interrumpa jamás.

---

### 4. Espera infinita hasta morir de sed/hambre dentro de `"refugiarse"` si la puerta cae dentro de `danger_at(pos, -8.0)`

- **Archivo y líneas:** `src/people/people_sim.gd:975-986`, `src/people/people_sim.gd:1475`, `src/people/people_sim.gd:1547-1548`, `src/work/wildlife_run.gd:504-507`.
- **Código citado:**

`src/people/people_sim.gd:975-986`
```gdscript
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if wildlife_run and (wildlife_run.hunted(p.id) or wildlife_run.danger_at(p.position, -8.0)):   # todavía hay lobos cerca de la puerta
				p.step_t = maxf(SaveGame.num(st, "s") - 6.0, 0.0)
				return 0.0
			if sites and sites.ringing_bell() >= 0:   # suena la campana: se queda (sin salir y volver a entrar: el revisor)
				st["campana"] = sites.ringing_bell()
				return 0.0
			_next(p)
			return t - need
```

`src/work/wildlife_run.gd:504-507`
```gdscript
func danger_at(pos: Vector3, margin: float = 8.0, kinds: Array = ["lobo", "jabali"]) -> bool:
	for pl in wildlife.places:
		if not String(pl.especie) in kinds or not String(pl.especie) in ["lobo", "jabali"] or wildlife.count(int(pl.i)) == 0: continue
		if _flat(pos, pl.centro) <= float(pl.radio) + margin: return true
```

- **Qué falla (escenario concreto):**
  El jugador construye una choza cerca de una guarida de lobos (o de un revolcadero de jabalíes: `danger_at` incluye `"jabali"` por defecto), de modo que la puerta queda a distancia `<= pl.radio - 8.0` del centro del lugar (en una guarida de radio 24–28 m son 16–20 m; en un revolcadero de 14–18 m son 6–10 m). Un aldeano huye de lobos (`_flee_home`, sin `"campana"`) hacia esa choza y entra en `"refugiarse"`.
  - Cada vez que se cumplen los `40 s` (`SHELTER_S`), `wildlife_run.danger_at(p.position, -8.0)` devuelve **`true`** de forma permanente (mientras viva algún animal del lugar, aunque esté durmiendo o sea un jabalí pacífico).
  - La línea 980 rebobina `p.step_t` a `s - 6.0` sin tope máximo de tiempo y sin salida por hambre/sed (a diferencia de la rama `st.has("campana")` de las líneas 967-970, donde sí se agregó el escape por `< URGENT` con el comentario `# el revisor: se moría adentro`).
  - `"refugiarse"` está en `URGENT_KEEP` (línea 1548), así que `_urgent` no lo corta, y tampoco llama a `_eat_drink_inside`. El aldeano queda encerrado para siempre hasta morir de sed o hambre.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (paso que nunca termina y mata de sed/hambre al refugiado).
- **Clase:** Espera sin tope.
- **Cómo se comprobaría:** Prueba GUT: `wildlife` con un lugar `"lobo"` o `"jabali"` de radio `24.0` con 1 animal vivo en `(0, 0, 0)`, aldeano en `(10, 0, 0)` con plan `[Plan.shelter(home_id, 40.0, "se refugia", Vector3(10, 0, 0))]`, pozo disponible. Avanzar 40 horas de juego: el aldeano nunca sale de `"refugiarse"` y muere de `"sed"`.

---

### 5. Sin casa en invierno, `"abrigarse"` al raso puntúa hasta 1,00 aunque no caliente nada (iguala exactamente trabajar afuera) y desplaza construir, trabajar, dormir y comer

- **Archivo y líneas:** `src/people/decider.gd:119, 1417-1422, 1432-1434`, `src/world/climate.gd:21, 29, 61-70`, `src/people/people_sim.gd:1489, 2843`.
- **Código citado:**

`src/world/climate.gd:21, 29, 61-70`
```gdscript
const SHELTER_C := {"afuera": 0.0, "carpa": 2.0, "casa": 20.0, "casa_fria": 9.0}   ## casa_fria: sin leña, las paredes solas; "carpa" es al raso sobre la manta (8-dic: sin carpas; antes la lona daba 8)
const ACTIVE_C: float = 2.0        ## caminando o trabajando
```
```gdscript
static func felt(air_c: float, shelter: String, w: Dictionary, traits: Array, active: bool) -> float:
	var t := air_c + float(SHELTER_C.get(shelter, 0.0))
	if shelter == "casa": t = maxf(t, HEARTH_C)
	if shelter == "afuera" or shelter == "carpa":   # al raso, la lluvia y el viento pegan igual (8-dic)
		t -= float(w.get("gale", 0.0)) * WIND_CHILL
		t -= float(w.get("rain", 0.0)) * WET_CHILL
		if active: t += ACTIVE_C
	for tr in TRAIT_C:
		if tr in traits: t += float(TRAIT_C[tr])
	return t
```

`src/people/decider.gd:1414-1422`
```gdscript
## `warms`: si su refugio de verdad le sube el calor (warms_there). La emergencia es solo entonces: en
## una carpa con helada, o en su casa sin leña, abrigarse no sube el calor y le ganaba siempre a comer,
## tomar y dormir (el revisor).
static func warm_score(p: Person, warms: bool = true) -> float:
	var w := Needs.value(p, Needs.WARMTH)
	if w >= PeopleBalance.FIND_WARMTH: return 0.0
	var v := 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55
	if warms and w < PeopleBalance.FREEZING: v = PeopleBalance.FREEZING_SCORE + 0.1 * (1.0 - w / PeopleBalance.FREEZING)
	return v
```

`src/people/people_sim.gd:1489`
```gdscript
	if not tents.is_empty() and Needs.value(p, Needs.WARMTH) < PeopleBalance.COLD: return true   # helado: deja de esperar y va a calentarse
```

- **Qué falla (escenario concreto):**
  Llega el frío (`air_c = -2 °C`, o lluvia fría en otoño) con aldeanos todavía sin casa (duermen en mantas al raso, `shelter = "carpa"`), mientras hay una choza a medio construir que los salvaría.
  1. Desde que se sacaron las carpas (`SHELTER_C["carpa"]` bajó de `8.0` a `2.0` y lluvia/viento pegan igual que afuera), echarse en la manta con `"abrigarse"` (`active = false`) da `air_c + 2.0 - viento - lluvia`, **exactamente la misma temperatura sentida** que estar trabajando afuera (`"afuera"` + `ACTIVE_C = 2.0` = `air_c + 2.0 - viento - lluvia`). No calienta ni un décimo de grado más y pierde `~10,8` calor/hora a −2 °C.
  2. Pese a que `Decider.warms_there(...)` devuelve **`false`**, `Decider.warm_score(p, false)` solo apaga el bono de emergencia (`FREEZING_SCORE`), pero **sigue devolviendo entre `0.45` y `1.00`** (`0.656` en `WARMTH = 25`, `0.93` en `WARMTH = 5`, **`1.00`** en `WARMTH = 0`).
  3. Eso supera:
     - `BUILD_SCORE = 0.57`, `HAUL_SCORE = 0.56`, `HARVEST_SCORE = 0.55`, `JOB_SCORE = 0.60`: los peones sin casa **abandonan la obra de la choza** para ir a "calentarse" 50 s (2,5 h) sobre la manta al raso donde se congelan igual.
     - `sleep_score = 0.95` (cuando `WARMTH < 3.6`, `warm_score` supera `0.95`), aunque dormir da `BLANKETS_C = +4 °C` y `"abrigarse"` en manta da `0 °C` extra.
     - `RESCUE_SCORE = 0.97` (con `WARMTH < 2.2`) y `eat_score` hasta `SATIETY ~ 13` (`0.999 < 1.00`), contradiciendo el propio comentario de `decider.gd:1415` (*"en una carpa con helada, o en su casa sin leña, abrigarse no sube el calor y le ganaba siempre a comer, tomar y dormir"*).
  4. Además, `PeopleSim._urgent:1489` corta cualquier espera con `WARMTH < COLD` usando `not tents.is_empty()` sin revisar `warms_there` (ni si `tents` sigue existiendo como resto de las carpas).
- **Estado:** **seguro**.
- **Gravedad:** **alta** (en invierno o lluvia fría, los sin casa dejan de construir sus chozas y eligen congelarse en la manta en lugar de trabajar, dormir o comer).
- **Clase:** Puntajes invertidos + Resto de algo que ya no existe (las carpas abrigaban +8 °C; la manta +2 °C no mejora a trabajar) + Doc que contradice al código.
- **Cómo se comprobaría:** Prueba GUT sobre `Decider.choose`: peón sin casa (`home = {}`), `air = -2.0`, `WARMTH = 10.0`, `SATIETY = 15.0`, `REST = 20.0`, con una choza lista para construir (`BUILD_SCORE = 0.57`) y comida en las pilas. Verificar que `warms_there` es `false`, pero `scores["abrigarse"] = 0.8625` le gana a `construir` (0.57); y con `WARMTH = 0.0`, `scores["abrigarse"] = 1.00` le gana incluso a `dormir` (0.95) y `comer` (0.968).

---

### 6. `_food_left()` y `has_water()` ignoran la despensa y el agua de la propia casa: no despiertan ni cortan trabajo/cama aunque haya comida y agua adentro

- **Archivo y líneas:** `src/people/people_sim.gd:1363-1369`, `src/people/people_sim.gd:1475`, `src/people/people_sim.gd:1485-1490`, `src/people/people_sim.gd:1553-1565`.
- **Código citado:**

`src/people/people_sim.gd:1363-1369`
```gdscript
		"dormir":   # en su cama, o en el suelo donde está, hasta que esté descansado (o la sed o el hambre lo despierten)
			if p.step_t == 0.0: _lie_around_camp(p, st)
			p.step_t += t
			if Decider.wakes(p, _food_left(), has_water()):
				stats.sleeps += 1
				_next(p)
			return 0.0
```

`src/people/people_sim.gd:1552-1565`
```gdscript
## ¿Tiene hambre o sed fuertes, con qué comer o tomar? (lo que corta el trabajo)
func _starving(p: Person) -> bool:
	return (has_water() and Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT) or (Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT and _food_left())

## ¿Hay comida para ir a comer? En las pilas o, si no, en un puesto de mercado al que se llega (10·4: el
## revisor del pulido; si no, el hambre no cortaba la espera ni despertaba con el puesto lleno).
func _food_left() -> bool:
	if stocks != null and not stocks.available().is_empty(): return true
	return sites != null and not Market.stall_to_eat(sites, Vector3.ZERO, now_hours()).is_empty()

## ¿Hay de dónde tomar agua? El pozo viejo y los lagos, o un pozo que puso el jugador (10c; el
## revisor: sin esto, en un mapa sin pozo viejo la sed no despertaba ni cortaba el ocio).
func has_water() -> bool:
	return not water.is_empty() or (sites != null and not sites.water_points().is_empty())
```

- **Qué falla (escenario concreto):**
  A fines del invierno las pilas comunitarias y los puestos de mercado se vacían (`stocks.available()` queda vacío), pero las familias que juntaron reservas en otoño todavía tienen comida en su despensa (por ejemplo, 12/12 raciones en su choza, o agua en sus tinas en un mapa sin pozo accesible).
  1. Un aldeano con 12 raciones en su despensa duerme (`"dormir"`), guarda cama por resfrío (`"reposar"`), espera en su puesto o trabaja en una tarea larga (talar, construir, cazar).
  2. Su saciedad cae por debajo de `URGENT (25)` y luego de `WAKE_THIRST (12)` hasta `0`.
  3. Porque `_food_left()` no mira `sites.pantry_free_all(p.home)` (ni `has_water()` mira `sites.water_free(p.home)`):
     - `Decider.wakes(p, false, ...)` **no lo despierta** hasta que llegue a `WAKE_REST (85)` (horas perdiendo vida con comida en la misma casa);
     - `_starving(p)` devuelve `false`, por lo que `_urgent(p)` **no le corta el trabajo, ni `"reposar"` (cama de enfermo/herido), ni la espera (`"esperar"`)**, dejándolo perder vida de hambre con la despensa llena.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (en el momento más crítico del invierno —cuando las pilas se acaban pero las casas guardaron comida— los aldeanos no se despiertan ni interrumpen tareas para comer de su propia despensa).
- **Clase:** Omisión en predicado de disponibilidad.
- **Cómo se comprobaría:** Prueba GUT: `stocks` sin comida, `p` con casa cuya despensa tiene 6 galletas (`sites.store_food`), `SATIETY = 5.0`, `REST = 30.0`, en paso `"dormir"` o `"reposar"` o `"construir"`. Verificar que `Decider.wakes(p, sim._food_left(), sim.has_water())` y `sim._urgent(p)` devuelven `false` pese a que `Decider.choose` sí le daría `"comer"` de su despensa.

---

### 7. `wood_first_score` llega a 1,05 (y hasta 1,55 con aire 3–8 °C), empatando o ganando a comer/beber en cero, y `_bringing_home` impide cortar el viaje

- **Archivo y líneas:** `src/people/decider.gd:443-448`, `src/people/decider.gd:1417-1428`, `src/people/decider.gd:1437-1452`, `src/people/people_sim.gd:1475`, `src/people/people_sim.gd:1536-1542`.
- **Código citado:**

`src/people/decider.gd:443-448`
```gdscript
				# Le gana a abrigarse con lo que abrigarse VALE ahí (su casa sin leña no calienta), no con la
				# emergencia del helado: con warm_score(p) valía 1,45 y le ganaba a tomar con la sed en cero;
				# salía a la pila (un viaje que no se corta) y se moría de sed o de hambre llevando leña
				# (el año emulado del 6-dic: 2 de las 23 muertes de sed o hambre de tres semillas, llevando leña).
				if have <= 0.0 and air < PeopleBalance.HOME_COLD_C:
					scores["abastecer"] = wood_first_score(a, float(scores.abrigarse))
```

`src/people/decider.gd:1424-1428`
```gdscript
## La leña primero (puro): con la casa sin leña y frío, llevarla le gana a calentarse adentro por poco;
## nada más. Si la casa sin leña no calienta, abrigarse vale como mucho 1 y la sed o el hambre fuertes
## le ganan a los dos (el trago está más cerca que el viaje a la pila y el que se muere de sed no llega).
static func wood_first_score(a: float, warm_here: float) -> float:
	return maxf(a, warm_here + 0.05)
```

`src/people/decider.gd:1437-1452`
```gdscript
static func eat_score(p: Person, hour: float) -> float:
	var s := Needs.value(p, Needs.SATIETY)
	var start := 65.0 + (10.0 if "gloton" in p.traits else 0.0)
	var v := 0.0
	if s < start: v = 0.15 + 0.9 * clampf((start - s) / (start - 10.0), 0.0, 1.0)
	if s < start + 15.0 and is_meal_hour(hour): v += 0.3
	return v

static func drink_score(p: Person, hour: float = 12.0) -> float:
	var h := Needs.value(p, Needs.THIRST)
	var v := 0.0
	if h < 70.0: v = 0.18 + 0.9 * clampf((70.0 - h) / 55.0, 0.0, 1.0)
	if h < 80.0 and hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]: v += 0.3
	return v
```

- **Qué falla (escenario concreto):**
  El comentario dice que, con la casa sin leña y frío, *"abrigarse vale como mucho 1 y la sed o el hambre fuertes le ganan a los dos"*. Pero el cálculo hace exactamente lo contrario en dos escenarios:
  1. **Con helada (`air < 3 °C`, `warms_there == false`):** en `WARMTH = 0.0`, `scores["abrigarse"] = 1.00`, por lo que `wood_first_score` devuelve `1.00 + 0.05 =` **`1.05`**. Fuera de hora de comida, `eat_score` **nunca supera `1.05`** (incluso en `SATIETY == 0.0` vale exactamente `1.05`, empate al azar 50/50!), y para toda hambre fuerte con `SATIETY` entre `10.1` y `24.9` vale `0.805 .. 1.048 < 1.05`. Para sed fuerte (`THIRST` entre `16.9` y `24.9`), `drink_score` vale `0.916 .. 1.049 < 1.05`.
  2. **Con aire entre `3.1 °C` y `7.9 °C` (`< HOME_COLD_C = 8.0 °C`):** una casa sin leña (`"casa_fria"`, `+9 °C`) da `felt > 12 °C`, por lo que `warms_there` es **`true`**. Entonces `warm_score(p, true)` con `WARMTH < 15` entra en la emergencia (`1.40 .. 1.50`), y `wood_first_score` devuelve **`1.45 .. 1.55`**, ganándole incluso a `comer` en hora de comida (`1.35`) y a `beber` al atardecer (`1.38`) con hambre o sed en `0`!
  Una vez elegido `"abastecer"`, el viaje a la pila (sin límite de `HOME_STOCK_M` porque `air < HOME_COLD_C`, línea 437) queda protegido por `not _bringing_home(p)` en `_urgent:1475`: el aldeano nunca lo corta aunque muera de sed o hambre en el camino.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (reproduce exactamente el escenario de muerte por sed/hambre llevando leña que el comentario afirmaba haber cerrado).
- **Clase:** Puntajes invertidos + Doc que contradice al código.
- **Cómo se comprobaría:** Prueba GUT sobre `Decider.choose`: casa con `heat_of == 0`, pila de leña disponible, pozo y comida disponibles, `hour = 10.0`: (a) `air = -5.0`, `WARMTH = 0.0`, `SATIETY = 12.0` -> `scores["abastecer"] = 1.05 > scores["comer"] = 1.017`; (b) `air = 5.0`, `WARMTH = 10.0`, `THIRST = 0.0`, `SATIETY = 0.0` -> `scores["abastecer"] = 1.483 > scores["beber"] = 1.08`.

---

### 8. `shelter_of()` ignora la casa donde está refugiado o acostado y compara `p.home` contra `tents`: adentro de una casa ajena con fuego puede contar como `"carpa"` (al raso)

- **Archivo y líneas:** `src/people/people_sim.gd:1170-1173`, `src/people/people_sim.gd:2103-2119`, `src/people/people_sim.gd:2428-2444`, `src/people/people_sim.gd:2818-2828`.
- **Código citado:**

`src/people/people_sim.gd:2818-2828`
```gdscript
func shelter_of(p: Person) -> Dictionary:
	# En la choza de la curandera: ella tiene el fuego prendido (el revisor: se helaba en la cama), y el abrigo es el de
	# esa choza, no el de su casa (el revisor, 5.23)
	if String(p.current_step().get("k", "")) == "paciente": return {"lugar": "casa", "casa": {}}
	if bool(p.current_step().get("raso", false)) and _at_camp(p): return {"lugar": "carpa", "casa": {}}   # al raso, sobre su manta (8-dic)
	if not p.hidden(): return {"lugar": "afuera", "casa": {}}
	var home := _home_of(p)
	# Adentro de lo que está más cerca: el que se mudó durmiendo en la carpa sigue en la carpa (10c)
	var tent := Homes.tent_for(p, tents)
	if not home.is_empty() and tent != Vector3.INF and p.position.distance_to(tent) < p.position.distance_to(Sites.door_of(home)): home = {}
	return {"lugar": "carpa" if home.is_empty() else ("casa" if Sites.heat_of(home) > 0.0 else "casa_fria"), "casa": home}
```

`src/people/people_sim.gd:1170-1173` (rescate acostado en casa más cercana)
```gdscript
			else:
				var lay := Plan.rest(REST_S, "repone sus heridas en " + bed_name(who))
				if hut_id < 0: lay["raso"] = true   # sin casa: en su manta, a la vista (8-dic)
				_set_plan(who, [lay])
```

- **Qué falla (escenario concreto):**
  1. Un aldeano **sin casa** (`p.home == -1`) huye de lobos o de la campana (`_flee_home` / `_shelter_from_bell`) o es rescatado (`acostar`) hacia una **choza terminada con fuego** (`hut_id >= 0`). No tiene `raso`, así que `p.hidden()` es `true` (está adentro de la choza), pero `shelter_of(p)` mira `_home_of(p)` (que es `{}`) en vez de la casa donde realmente entró (`st.casa` en `"refugiarse"`, y `"reposar"` ni siquiera guarda `casa`). Devuelve `"carpa"` (`+2 °C`, con lluvia, viento y riesgo de resfrío) pese a estar bajo techo junto al fuego.
  2. Un aldeano que **sí tiene casa** lejos (ej. junto a la salina, a 200 m) huye por la campana o por lobos a una choza con fuego junto al campamento. Como su posición está más cerca de `Homes.tent_for(p, tents)` que de su propia choza a 200 m, la línea 2827 borra `home = {}` y también lo trata como `"carpa"` al raso. Y a la inversa: si entra a una casa ajena *sin leña* que queda más cerca de su propia casa *con leña* que de `tent`, se calienta con el fuego de su propia casa lejana.
  3. Como efecto colateral menor en línea 1171: al rescatar a un sin-casa y acostarlo en una choza terminada (`hut_id >= 0`), el texto de `lay` dice `"repone sus heridas en su manta"` (`bed_name(who)`) aunque está oculto adentro de la choza.
- **Estado:** **seguro**.
- **Gravedad:** **media** (el frío y el resfrío dentro de casas ajenas en campana/huida/rescate no corresponden al edificio donde está la persona).
- **Clase:** Resto de algo que ya no existe (`tents`) + Estado ignorado (`st.casa`).
- **Cómo se comprobaría:** Prueba GUT: choza terminada con leña (`heat_of > 0`), aldeano sin casa (`p.home = -1`) puesto en `[Plan.shelter(choza_id, 40.0, "se refugia", door)]` parado en `door`. Llamar a `sim.shelter_of(p)` y comprobar que devuelve `{"lugar": "carpa", "casa": {}}` en lugar de `"casa"`.

---

### 9. `URGENT_KEEP` incluye `"despensa"` y revisa todo el plan (`p.plan.any`): el mercader en reparto nunca se corta por hambre o sed

- **Archivo y líneas:** `src/people/people_sim.gd:1475`, `src/people/people_sim.gd:1534-1548`, `src/people/decider.gd:667-670`.
- **Código citado:**

`src/people/people_sim.gd:1475`
```gdscript
	if _starving(p) and not p.plan.any(func(x): return String(x.get("k", "")) in URGENT_KEEP) and not _bringing_home(p) and not _hunt_to_finish(p) and now_hours() - float(_urgent_cut.get(p.id, -99.0)) >= 1.0:
```

`src/people/people_sim.gd:1534-1548`
```gdscript
## ¿Lleva algo a SU casa? (un paso "guardar" a su casa en lo que le queda del plan; lo del mercader a
## otras casas, no: es su trabajo)
func _bringing_home(p: Person) -> bool:
...
const URGENT_KEEP := ["comer", "beber", "despensa", "dormir", "abrigarse", "reposar", "paciente", "curarse", "curar", "rescatar", "acostar", "caido",
	"pelear", "refugiarse", "tocar_campana", "levantar", "enterrar"]
```

`src/people/decider.gd:667-670`
```gdscript
			plan = [Plan.go_to(Market.counter_spot(job_site), "va al puesto a cargar " + what),
				Plan.take_home(int(job_site.id), kind, Market.look_point(job_site), ..., n, true),
				Plan.go_to(Sites.door_of(house), "le lleva %s a una casa" % what),
				Plan.store_home(int(house.id), house.pos, "deja %s en la casa" % what)]
```

- **Qué falla (escenario concreto):**
  El mercado por área (5.51) no tiene límite de distancia: un mercader sale a llevarle comida o leña a una casa a 200 m. Su plan usa `Plan.take_home` (paso `"despensa"` con `"n"`) en el índice 1. Aunque `_bringing_home` excluye deliberadamente el reparto del mercader (*"lo del mercader a otras casas, no: es su trabajo"*), `URGENT_KEEP` contiene `"despensa"` y la línea 1475 usa `p.plan.any(...)` (sobre TODO el plan, incluidos los pasos ya terminados `0..p.step-1`). Resultado: el mercader nunca se interrumpe por hambre ni sed en todo el viaje de ida y vuelta, ni siquiera después de haber pasado el paso `"despensa"`. (El mismo `p.plan.any` también protege indefinidamente cualquier plan que contenga un paso pasado de `URGENT_KEEP`, en vez de usar `_plan_has(p, URGENT_KEEP)` sobre `p.step..plan.size()`.)
- **Estado:** **seguro**.
- **Gravedad:** **media** (un mercader del mercado por área repartiendo lejos puede llegar a 0 de hambre/sed sin cortarse).
- **Clase:** Predicado demasiado amplio (reutilización de `"despensa"` para dos fines distintos + `p.plan.any` sobre pasos pasados).
- **Cómo se comprobaría:** Prueba GUT: mercader en paso 2 (`"le lleva comida a una casa"`) del plan generado en `decider.gd:667-670`, con `SATIETY = 5.0` y comida en las pilas. Llamar a `sim._urgent(p)` y verificar que devuelve `false` porque el paso 1 (ya cumplido) es `"despensa"`.

---

### 10. `RESCUE_SCORE` (0,97) y `sleep_score` (0,95) ganan al hambre fuerte (15–24,9) y a la sed fuerte (22–24,9)

- **Archivo y líneas:** `src/people/decider.gd:44`, `src/people/decider.gd:1437-1461`, `src/people/people_balance.gd:415`.
- **Código citado:**

`src/people/decider.gd:44`
```gdscript
const RESCUE_SCORE: float = 0.97   ## levantar a un caído (12c): le gana a todo, también a dormir, menos al hambre o la sed fuertes (la queja de Farthest Frontier: los heridos quedan en el suelo)
```

`src/people/decider.gd:1437-1461`
```gdscript
static func eat_score(p: Person, hour: float) -> float:
	var s := Needs.value(p, Needs.SATIETY)
	var start := 65.0 + (10.0 if "gloton" in p.traits else 0.0)
	var v := 0.0
	if s < start: v = 0.15 + 0.9 * clampf((start - s) / (start - 10.0), 0.0, 1.0)
	if s < start + 15.0 and is_meal_hour(hour): v += 0.3
	return v

static func drink_score(p: Person, hour: float = 12.0) -> float:
	var h := Needs.value(p, Needs.THIRST)
	var v := 0.0
	if h < 70.0: v = 0.18 + 0.9 * clampf((70.0 - h) / 55.0, 0.0, 1.0)
	if h < 80.0 and hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]: v += 0.3
	return v

static func sleep_score(p: Person) -> float:
	var r := Needs.value(p, Needs.REST)
	var at := PeopleBalance.SLEEP_AT * (0.8 if "noctambulo" in p.traits else 1.0)
	if r >= at: return 0.0
	return 0.95
```

- **Qué falla (escenario concreto):**
  El umbral de hambre/sed fuertes es `PeopleBalance.URGENT = 25.0`. Sin embargo, fuera de las horas de comida y del atardecer:
  - En `SATIETY = 24.9 .. 15.0`, `eat_score` vale `0.806 .. 0.968`: **por debajo de `RESCUE_SCORE` (`0.97`)** (y hasta `16.1`, también por debajo de `sleep_score = 0.95`).
  - En `THIRST = 24.9 .. 21.8`, `drink_score` vale `0.918 .. 0.969`: también por debajo de `RESCUE_SCORE` (`0.97`).
  Un aldeano con `SATIETY = 16` (`< URGENT`) al que `_urgent` acaba de cortar el trabajo para que vaya a comer puede elegir `"rescatar"` (`0.97 > 0.952`), saliendo a recorrer hasta 180 m ida y vuelta cargado a paso lento (`carry_slow`) en un plan que `URGENT_KEEP` (`"rescatar"`, `"acostar"`) **no vuelve a cortar**, llegando a `SATIETY = 0` durante el rescate. Lo mismo si `REST < 25`: `_urgent` corta el trabajo por hambre fuerte (`SATIETY = 20`), pero `Decider` elige `"dormir"` (`0.95 > 0.886`) en lugar de comer (y recién se despierta al bajar a `12`).
- **Estado:** **seguro**.
- **Gravedad:** **media** (contradice la regla documentada y puede mandar a alguien con hambre fuerte a un rescate largo que no se interrumpe).
- **Clase:** Puntajes invertidos + Doc que contradice al código.
- **Cómo se comprobaría:** Prueba GUT sobre `Decider.choose`: `hour = 10.0`, `SATIETY = 16.0`, comida en pilas y un caído a 150 m -> comprobar que `best == "rescatar"` (`0.97 > 0.952`).

---

### 11. Inconsistencias menores de la vida básica (gravedad baja)

1. **El bebé al cumplir 2 años queda afuera con el plan `"duerme en su cuna"` durante 600 s (30 h de juego):**
   - `src/people/people_sim.gd:343-353`:
     ```gdscript
     p.in_cradle = Families.is_baby(p, float(Clock.day) + Clock.hour / 24.0)
     if p.in_cradle:
         ...
         if p.current_step().get("k") != "esperar":
             p.plan = [Plan.wait(600.0, "duerme en su cuna")]
             p.step = 0
         p.step_t = 0.0
     ```
   - Al cruzar los 2 años (`in_cradle` pasa a `false`), no se limpia `p.plan`: el niño queda visible afuera, en la puerta de la casa, ejecutando `Plan.wait(600.0, "duerme en su cuna")` durante horas (hasta que alguna necesidad dispare `_urgent` o pasen 30 h de juego).
   - **Estado:** **seguro**, **gravedad: baja**, **clase:** Transición de estado incompleta.
   - **Prueba GUT:** bebé con `age == 1.99`, correr un paso (queda con `"duerme en su cuna"`), subir `Clock.day` a `age == 2.01`, correr un paso -> `p.in_cradle == false` pero `p.current_step().que == "duerme en su cuna"`.

2. **`Mood.REASON_WORDS` no incluye `"sin_casa"` y `Mood.WORK_KINDS` omite los oficios nuevos:**
   - `src/people/needs.gd:137` agrega `["sin_casa", "Duerme al raso", -HOMELESS_MOOD if p.home < 0 else 0.0]`, pero `src/people/mood.gd:114` define:
     ```gdscript
     const REASON_WORDS := {"hambre": "el hambre", "sed": "la sed", "cansancio": "el cansancio", "salud": "las heridas", "frio": "el frío", "luto": "el luto", "sin_enterrar": "los muertos sin enterrar"}
     ```
     Si un desesperado sin casa avisa que se va, `Mood.warn_text` dice `"… piensa en irse de la isla: el hambre y Duerme al raso."` (falta `"sin_casa": "dormir al raso"`).
   - `src/people/mood.gd:36`:
     ```gdscript
     const WORK_KINDS := ["trabajar", "construir", "campo", "trillar", "partir", "rastrillar", "salar", "enterrar", "apisonar", "plantar"]
     ```
     Omite `"taller"`, `"curtir"`, `"carbonera"`, `"corral"`, `"carnear"` y `"huerta"`: los oficios agregados después (molinero, panadero, tejedor, sastre, zapatero, aserradero, tejero, herrero/horno, carbonero, curtidor, ganadero, carnicero, curandera en huerta) no se enlentecen por ánimo bajo, contra lo que dice `docs/ALDEANOS.md:623` (*"solo en los pasos de trabajo"*).
   - **Estado:** **seguro**, **gravedad: baja**, **clase:** Ficha o texto que miente / lista desactualizada.
   - **Prueba GUT:** llamar `Mood.warn_text(p, Mood.worst_reasons(p))` con `p.home = -1` y necesidades llenas; llamar `sim.work_factor(p)` con `p.mood_avg = 10.0` en paso `"taller"` -> devuelve `1.0` en vez de `0.85`.

3. **Comentario desactualizado en `Jobs` sobre ancianos:**
   - `src/work/jobs.gd:13` dice `## ... Los chicos y los ancianos no tienen puesto.`, mientras que `src/work/jobs.gd:53-54` hace:
     ```gdscript
     static func can_work(p: Person, day: float) -> bool:
         return p.stage(day) in ["adulto", "anciano"]   # los ancianos conservan su oficio (como Farthest Frontier: el usuario, 4-dic)
     ```
   - **Estado:** **seguro**, **gravedad: baja**, **clase:** Doc que contradice al código.

---

## Apartado especial: Caso Delfina (semilla 1234, día 56, murió de hambre con despensa 0/12 y 1945 raciones en las pilas)

Contexto de `docs/POR_MEDIR.md:17-20`:
- Murió de hambre el **día 56** (último día del **segundo invierno**, estación 3) viviendo en la **choza 11** con la despensa en **0/12** y **1945 raciones** en las pilas.
- Su último paso registrado fue `"va a buscar grano para moler"` (oficio de molinero).
- Había nacido una Delfina el día 19 (~6 años el día 56), y en una corrida anterior su madre Marina murió igual en la misma choza 11.

### A. Por qué una Delfina podía tener el puesto de molinera pese a la niña nacida el día 19

- **Código citado (`src/people/people.gd:177-180`, `src/people/people_balance.gd:51-55`):**
  ```gdscript
  static func _new_name(sex: String, used: Array[String], rng: RandomNumberGenerator) -> String:
      var pool: Array[String] = PeopleBalance.NAMES_F if sex == "f" else PeopleBalance.NAMES_M
      var free := pool.filter(func(n): return not n in used)
      return free[rng.randi() % free.size()] if not free.is_empty() else pool[rng.randi() % pool.size()]
  ```
- **Análisis:** Ni `Jobs.can_work` (`src/work/jobs.gd:53-54`) ni `Decider.is_laborer` (`src/people/decider.gd:1268-1269`) permiten que una niña de 6 años tenga puesto ni ejecute pasos de oficio (`molino`). En cambio, `PeopleBalance.NAMES_F` tiene solo **20 nombres de mujer**: con una aldea de ~31–44 habitantes (~16–22 mujeres entre náufragas, llegadas y nacidas), `free` se vacía y `_new_name` reutiliza un nombre ya existente (una adulta llegada en bote también se llama "Delfina"). **Seguro** que el código permite homónimas y **seguro** que no le da puesto a una niña de 6 años; **sospecha** (a confirmar con `EXTRA="quien=Delfina"`) de que la molinera muerta era una segunda Delfina adulta.

### B. Causas posibles en el código de morir de hambre con 1945 raciones en las pilas

#### Causa 1 — Despensa bloqueada en `0/12` por `HOME_STOCK_M` + ciclo mortal frío–hambre en invierno (**seguro** como mecanismo en el código; **sospecha** principal para Delfina y Marina por compartir la **choza 11** en pleno **día 56 de invierno**)

- **Citas:**
  - `src/people/decider.gd:462-476`:
    ```gdscript
    for k in fbk:
        var pi := stocks.pile_of(k, door)
        if pi < 0: continue
        var dk := Vector2(stocks.piles[pi].uso.x - door.x, stocks.piles[pi].uso.z - door.z).length()
        if dk > PeopleBalance.HOME_STOCK_M: continue
    ```
  - `src/people/people_sim.gd:1456-1467`:
    ```gdscript
    if Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING and tent_of(p) != Vector3.INF and Decider.warms_there(air_c, _home_of(p), _weather, p.traits):
        var warming := false
        var mine := int(_home_of(p).get("id", -1))
        for st in p.plan:
            if st.get("k") in ["abrigarse", "dormir"] and st.get("suelo", false) != true: warming = true
            elif st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine and ((String(st.get("que", "")).begins_with("guarda leña") and Sites.heat_of(_home_of(p)) <= 0.0) or p.carry != ""): warming = true
        if not warming: return true
    ```
  - `src/people/decider.gd:1417-1422` vs `1437-1443`: `warm_score(p, true)` bajo `FREEZING (15)` devuelve `1.40 .. 1.50`; `eat_score(p, hour)` en `SATIETY = 0` devuelve como máximo `1.05` (o `1.35` en hora de comida).
  - `src/people/people_sim.gd:1383-1389` y `1400-1402`:
    ```gdscript
    func warmed_up(p: Person, spent: float, cap: float) -> bool:
        var warmth := Needs.value(p, Needs.WARMTH)
        if warmth >= PeopleBalance.WARM_ENOUGH: return true
        if spent < cap: return false
        if not _by_own_fire(p) or spent >= cap * PeopleBalance.WARM_HEARTH_MAX: return true
        if _needs_outside(p): return warmth >= PeopleBalance.WARM_TO_GO_OUT
        return false
    ```
  - `src/work/market.gd:346-347`: el puesto del mercado por área ordena por `-far` (primero las casas más cercanas).
- **Cómo mata:** Si la choza 11 quedó a más de `HOME_STOCK_M` (`70 m`) de las pilas con comida (o detrás de otras casas en la cola del mercado), sus habitantes **jamás llenan la despensa** (`0/12`). En invierno (`día 56`, aire a −5 °C…−11 °C), al salir con hambre a buscar comida a `> 70 m`, el frío les baja `WARMTH` por debajo de `15` a mitad de camino (~35–48 m caminados a velocidad reducida por frío y cansancio). `_urgent` **corta `"comer"` aunque `SATIETY == 0`**, vuelven a la choza 11 (`warm_score = 1.45 > eat_score = 1.05`), adentro `_eat_drink_inside` no encuentra nada (`0/12`), y `warmed_up` (con la regla actual de 5.55) los saca **antes**, al llegar a `WARM_TO_GO_OUT = 55` en vez de `85` (y antes del 8-dic salían tras 50 s con todavía menos calor). Con 55 de calor vuelven a helarse antes de llegar a la pila a `> 70 m` y repiten el ida y vuelta hasta morir de hambre. El hecho de que **tanto Delfina como Marina hayan muerto de hambre en la misma choza 11** apunta muy fuerte a un problema geográfico de esa choza (distancia > 70 m / frío en el trayecto).

#### Causa 2 — Pila más cercana de comida en zona de peligro (`_dangerous`) o detrás de un muro (`_hits_wall`) (**seguro** como hueco en el código; **sospecha** para 1234)

- **Citas:**
  - `src/people/decider.gd:89-91` y `1551-1561`:
    ```gdscript
    if stocks and Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT:
        var near := nearest_food(stocks, from)
        if near != "": food = near
    ```
    `nearest_food` no filtra por `_dangerous(ctx, pile.uso)` ni por pilas inaccesibles (`Stocks` no tiene `blocked`/`mark_unreachable`).
  - `src/people/people_sim.gd:320-327`: si el camino hacia esa pila choca 3 veces con una empalizada (`Walls.person_blocked`), `_hits_wall` llama a `_fail(p)` sin marcar la pila; `_decide` vuelve a elegir la misma pila más cercana en bucle.
  - Si la pila más cercana (por ejemplo, carne de una cabaña o grano de una granja) quedó dentro de un revolcadero de jabalí o territorio de lobos, al acercarse le gruñe/ataca (`boar_grunt` / `_flee_home`), corta `"comer"`, y al terminar vuelve a elegir exactamente la misma pila.

#### Causa 3 — Cómo pudo morir de hambre con `"va a buscar grano para moler"` como último paso (**dato clave para leer la traza `quien=Delfina`**)

- **Citas:** `src/people/decider.gd:89-91, 116, 251-269`, `src/people/people_balance.gd:116`, `src/people/people_sim.gd:372-383, 1475`.
- **Observación lógica estricta:** Para que `Decider.choose` le asigne `"va a buscar grano para moler"` (`molino`, `JOB_SCORE = 0.60`), `craft_try` exige que haya al menos 2 de `"grano"` libre en una pila. Como `"grano"` está en `PeopleBalance.FOODS` (`people_balance.gd:116`), en ese instante `stocks.available()` **no puede estar vacío**, así que `food != ""` y `scores["comer"] = eat_score(p, hour)`. Para que gane `"oficio"` (`0.60`), en el instante en que decidió ese plan **su saciedad tenía que ser `>= 37.5`** (no hambrienta).
- Para llegar desde ahí a morir de `"hambre"` (`SATIETY <= 0.0` y `health <= 0.0`) manteniendo `"va a buscar grano para moler"` en `last_seen`, solo caben estos escenarios en el código:
  1. **Vida ya casi en 0 por un ciclo previo** (por ejemplo, Causa 1 o heridas sin curar) + una comida mínima que la dejó apenas arriba de `37.5` (`huevos`/`leche`/`bayas` de una pila con 1 ración) -> eligió `"va a buscar grano para moler"` -> caminó a buscar grano (hasta `HAUL_MAX_M = 130 m`, más de 4 horas); si además había sufrido un corte `_urgent_cut` menos de 1 hora antes (`people_sim.gd:1475`), o si el desgaste de hambre la llevó a `0` justo antes de `_urgent` (línea 374 corre *antes* de línea 381), muere en ese paso.
  2. **Homónima en la lectura del registro:** `last_seen` se indexa por `p.id`, pero si en la corrida había dos Delfinas, la que murió era la adulta molinera (no la niña nacida el día 19), y la traza `EXTRA="quien=Delfina"` distinguirá enseguida qué pasó en las horas previas a su muerte (en especial `SATIETY`, `WARMTH`, `health`, distancia de choza 11 a la pila más cercana y si hubo cortes por frío o por jabalí).

---

## Lo que se revisó en la Fase 1 y estaba bien

- **Niños en oficios y acarreos:** `Jobs.can_work` (`src/work/jobs.gd:53-54`) y `Decider.is_laborer` (`src/people/decider.gd:1268-1269`) excluyen consistentemente a los menores de `ADULT_AGE (16)` de todos los puestos, obras, cosechas, caminos, entierros, abastecimiento de casa, rescates (`age >= ADULT_AGE`), tocar campana y pelear contra lobos. Solo pueden buscar abrigo de piel si sobran (`age >= 3.0`, `decider.gd:578`), ir a la curandera, visitar tumbas y juntarse en la plaza.
- **Ancianos (`>= 55`):** conservan puestos y trabajan como pide el diseño (`5.14`), caminan más lento (`WALK_SPEED_ELDER = 1.1`), tienen tirada de lastimarse solo en tareas pesadas (`Person.elder_hurts` en `trabajar` madera/piedra y `construir`, con `0.5×` si es `robusto`, y corta el paso si la herida lo mata en `people_sim.gd:916, 1350`), y la tirada de vejez corre una vez por día en `people_sim.gd:261-266` sin gastar el azar de quienes no llegan a `OLD_AGE_FROM (65)`.
- **Comer y tomar hasta llenarse (5.37):** `PeopleSim.meal_portions`, `"tomar"`/`"despensa"`, `"comer"` y `"beber"` conservan raciones (lo que sobra vuelve a la pila en `people_sim.gd:871`), cuentan una sola vez para la variedad (`p.meals.pop_back()` en línea 861) y respetan `EAT_MORE_S` / `DRINK_MAX`.
- **Conservación en interrupciones de necesidades (`_drop`):** soltar reservas de pilas, despensas y agua, devolver comida en mano a la pila más cercana y tirar el balde de agua (`sin_pila`) cuadran bien en `people_sim.gd:3021-3082`.
- **Fórmulas puras de `Needs` (`needs.gd`):** `tick`, `warm`, `harm`, `heal_per_hour`, `speed_factor`, `eat`, `drink`, `variety`, `preferred_food` y `mood`/`mood_parts` son consistentes entre sí (la suma de `mood_parts` sobre `MOOD_BASE` coincide con `mood`, sin divisiones por cero).
- **Enfermo (`Sickness`, `SICK_OPTIONS`):** cuando `p.sick != ""`, `Decider.choose:632-635` recorta correctamente las opciones a `SICK_OPTIONS`, permite ir por leña solo si la casa está vacía con frío (`decider.gd:426`), y `Sickness.exposed` / `decay_at` (`sickness.gd:54-65`) cumplen 5.40 dentro de una casa con fuego.
- **Curandera y mesa (`"curarse"` / `"curar"`):** el paciente se levanta si ya fue curado o pasa `CARE_UNTIL + 1.5` (`people_sim.gd:1075`), y `Decider.choose:606` solo manda a la mesa con `hour < CARE_UNTIL`, sin bucle entre ambos.
- **Vigía en torre en demolición:** ya corregido (`decider.gd:303`), sin bucle.
