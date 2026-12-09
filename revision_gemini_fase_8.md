# Revisión de código — Fase 8: Familias y población

- **Proyecto:** Salmar (Godot 4.7.2 / GDScript 2.0, rama `reinicio`, árbol de trabajo actual).
- **Alcance:** `src/people/families.gd`, `families_run.gd`, `arrivals.gd`, `arrivals_run.gd`, `mourning.gd`, `mood.gd`, `people.gd`, `person.gd`, `deaths.gd`; `src/work/homes.gd`, `jobs.gd`, `ledger.gd`; `src/world/cradles_view.gd`, `mourning_view.gd`; integración en `src/people/people_sim.gd`, `src/main/main.gd` y `src/ui/ledger_window.gd`.
- **No se repiten** los 10 hallazgos ya corregidos de `revision_gemini.md` ni los ya documentados en las fases 1 a 7.

## Resumen ejecutivo

Se encontraron **7 hallazgos verificados (`Seguro`)**: **2 de gravedad alta**, **4 de gravedad media** y **1 de gravedad baja**.

| # | Gravedad | Estado | Clase de error | Resumen |
|---|----------|--------|----------------|---------|
| 1 | Alta | Seguro | Contabilidad incompleta (`Ledger`) | `Ledger` nunca registra en `usado` los materiales entregados a obras/mejoras/caminos, y `_piles_now` ignora despensas de casas y puestos de mercado en `hay` |
| 2 | Alta | Seguro | Invariante de vivienda rota | `Homes.plan` (paso 0) y `FamiliesRun.home_for` meten dos familias distintas en la misma casa (y asignan/emparejan hacia casas en demolición), violando «una casa, una familia» |
| 3 | Media | Seguro | Caso borde de bebé / casa demolida | Al demoler la casa de una familia con bebé sin otra casa donde entren todos, el bebé sigue `in_cradle = true` con `home = -1`: desaparece (sin personaje ni cuna) varado en el lote vacío hasta los 2 años |
| 4 | Media | Seguro | Desajuste de reglas de vivienda | `ArrivalsRun.free_beds()` y `Families.room_for_waiting` / `Main._check_waiting()` ignoran `family_house`: invitan botes mientras hay solteros al raso y silencian el aviso de gente sin techo |
| 5 | Media | Seguro | Señal demasiado amplia al llegar un bote | `People.add_family` emite `changed` (en vez de `added`), reseteando caminos, colas y LODs de toda la aldea, reconstruyendo todas las mallas 3D y cerrando `VillagerCard` |
| 6 | Media | Seguro | Caché sin invalidación | `ArrivalsRun._landing` se cachea para siempre (`_landing_done = true`) y nunca revalida si una empalizada o nueva obra bloqueó la playa |
| 7 | Baja | Seguro | Estado a medias al abandonar la isla | `PeopleSim.leave` remueve a un familiar caído/llevado al hombro sin liberar al rescatador (`carry = "herido"` queda hasta `"acostar"`) |

---

## Respuestas directas a las preguntas de Fase 8

### 1. Edades (¿un niño con puesto? ¿un bebé fuera de la cuna?)
- **¿Puede un niño tener puesto?** **No:** `Jobs.can_work` (`jobs.gd:53-54`) exige `p.stage(day) in ["adulto", "anciano"]` (edad ≥ `ADULT_AGE = 16.0`), y `Jobs.assign` (`jobs.gd:67-69`) quita `p.job` a cualquiera que no cumpla `can_work`. `Decider.is_laborer` también exige `ADULT_AGE`.
- **¿Puede un bebé quedar fuera de la cuna?** **Sí, al demolerse su casa sin otra casa con camas suficientes para la familia (Hallazgo 3):** `p.in_cradle` sigue en `true` porque solo mira `Families.is_baby(p, day)`, `PeopleView` oculta al bebé, pero `CradlesView` exige `p.home >= 0` y elimina la cuna; el bebé desaparece por completo hasta los 2 años y queda congelado en las coordenadas de la casa demolida.

### 2. Casas (mudanzas, casa llena, casa demolida)
- **Casa llena / «una casa, una familia»:** `Homes.plan` solo construye `family_house` **después** del paso 0 (familias), y `FamiliesRun.home_for` nunca consulta si una casa ya pertenece a otra familia (**Hallazgo 2**). En casas mejoradas (6–8 camas) o con camas libres, dos familias distintas terminan hacinadas en la misma casa.
- **Casa en demolición:** `Sites.is_home(s)` sigue siendo `true` mientras la casa se desarma (`estado == "lista"`), por lo que `Homes.plan`, `FamiliesRun._pair` y `ArrivalsRun.free_beds()` mudan, emparejan e invitan familias hacia una casa marcada para demoler (**Hallazgo 2**).
- **Solteros al raso frente a casas de familia:** `Homes.plan` prohíbe a los solteros entrar en `family_house`, pero `ArrivalsRun.free_beds()` y `Main._check_waiting()` cuentan esas camas como disponibles (**Hallazgo 4**).

### 3. Cuentas de la aldea (`src/work/ledger.gd`)
- **Gente (`nac`, `lleg`, `fueron`, `muertes`):** `people_change` clasifica bien nacimientos (`padres` no vacío y `edad < 1.0`) frente a niños llegados por mar (`edad ≥ 2.0`), muertos del mismo día y recortes pasados `KEEP_DAYS = 168`.
- **Bienes (`usado` y `hay`):** **Falla en dos puntos centrales (Hallazgo 1):**
  1. `usado` solo lee `stocks.used` (conversiones de talleres, combustible no-leña, herramientas/ropa/hierbas), pero **nunca suma los materiales gastados en construir o mejorar obras (`sites.deliver`) ni la piedra de caminos (`roads.deliver_stone`)**.
  2. `hay` (`_piles_now`) suma únicamente `stocks.piles`, **ignorando las despensas de las casas y los puestos de mercado**, haciendo que la comida, la leña y el carbón parezcan caer a `0 ↓` cuando la gente abastece sus hogares.

---

## Hallazgos

### Hallazgo 1 — `Ledger` omite en `usado` los materiales de construcción/caminos y en `hay` lo guardado en despensas y puestos de mercado

- **Archivos y líneas:** `src/work/ledger.gd:125-131`, `src/work/ledger.gd:154-159`, `src/work/ledger.gd:189-190`, `src/work/sites.gd:1748-1760`, `src/work/roads.gd:934-948`.
- **Código citado:**

```gdscript
# src/work/ledger.gd:125-131
static func counters(stocks: Stocks, sites: Sites) -> Dictionary:
	var spoiled: Dictionary = stocks.spoiled.duplicate() if stocks else {}
	if stocks:
		for k in stocks.spoiled_items: spoiled[k] = int(spoiled.get(k, 0)) + int(stocks.spoiled_items[k])
	return {"hecho": stocks.produced.duplicate() if stocks else {}, "usado": stocks.used.duplicate() if stocks else {},
		"comido": stocks.eaten.duplicate() if stocks else {}, "podrido": spoiled,
		"quemado": {"leña": snappedf(sites.burned, 0.01), "carbon": snappedf(sites.burned_charcoal, 0.01)} if sites else {}}
```

```gdscript
# src/work/ledger.gd:154-159
static func _piles_now(stocks: Stocks) -> Dictionary:
	var out := {}
	if stocks == null: return out
	for p in stocks.piles:
		if int(p.n) > 0 and not bool(p.get("cerrada", false)): out[p.tipo] = int(out.get(p.tipo, 0)) + int(p.n)
	return out
```

```gdscript
# src/work/sites.gd:1748-1760 (deliver)
func deliver(id: int, kind: String, n: int, who: int) -> bool:
	...
	last_taken = mini(n, want - int(got.get(kind, 0)))
	if last_taken <= 0: return false
	got[kind] = int(got.get(kind, 0)) + last_taken
	changed.emit(id)
	return true   # nunca llama stocks.consumed(kind, last_taken)
```

- **Qué falla (escenario concreto):**
  1. **Construcción invisible en `Usado`:** El jugador tala 60 troncos y pica 30 piedras (`stocks.produced`), construye 4 chozas, un ayuntamiento, tramos de empalizada y mejora un camino a grava. Al abrir el libro de cuentas (`Tab → Producción`), la fila de `madera` y `piedra` muestra **`Hecho: 60`**, **`Usado: 0`** y **`Hay: 0`**: los materiales gastados en obras, mejoras y caminos nunca pasan por `stocks.used` (ni `sites.deliver` ni `roads.deliver_stone` llaman `stocks.consumed`, ni `Ledger.counters` suma lo invertido en obras/caminos).
  2. **Despensas y puestos invisibles en `Hay`:** En cuanto los aldeanos y mercaderes trasladan comida, leña y carbón de las pilas a las despensas de las casas y a los puestos del mercado, `_piles_now(stocks)` deja de verlos (`TopBar` sí suma `sites.stored_food()`). En el libro de cuentas esas filas muestran **`Hay: 0 ↓`** (flecha roja de caída) aunque la aldea tenga cientos de raciones y decenas de atados de leña guardados, mientras `Comido` y `Quemado` siguen sumando desde stock «inexistente».
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Alta.
- **Clase de error:** Contabilidad incompleta / desfase entre almacenes reales y libro de cuentas.
- **Cómo se comprobaría (GUT):**
  - Entregar 6 troncos a una choza con `sites.deliver(id, "madera", 6, 1)` y correr `ledger.record(...)`: `r.usado.get("madera", 0)` es `0`.
  - Mover toda la comida y leña de `stocks.piles` a la despensa de una choza con `sites.store_food`/`store_fuel` y correr `ledger.record(...)`: `r.hay` está vacío (`0`) pese a que `sites.stored_food() > 0` y `sites.firewood_total(stocks) > 0`.

---

### Hallazgo 2 — `Homes.plan` (paso 0) y `FamiliesRun.home_for` meten dos familias distintas en la misma casa (y aceptan casas en demolición)

- **Archivos y líneas:** `src/work/homes.gd:60, 78-116`, `src/people/families_run.gd:80-93`, `src/people/arrivals_run.gd:45-55`.
- **Código citado:**

```gdscript
# src/work/homes.gd:60 y 91-116
	var homes: Array = sites.sites.filter(func(s): return Sites.is_home(s))
	...
	# Paso 0: familias
		for h in homes:
			var here: int = members.filter(func(q): return int(lives.get(q.id, -1)) == int(h.id)).size()
			if int(free[h.id]) + here < members.size(): continue
			var d := _flat(door[h.id], a)
			if d > reach: continue
			if d < best_d:
				best_d = d
				best = int(h.id)
	...
	# A la casa de una familia no entran solteros nuevos (como Banished: una casa, una familia; si no,
	# las camas de los hijos se llenaban con vecinos). Los que ya vivían ahí pueden quedarse.
	var family_house := {}
	for q in people:
		if in_family.has(q.id) and lives.has(q.id): family_house[lives[q.id]] = true
```

```gdscript
# src/people/families_run.gd:85-93
	for h in sites.sites:
		if not Sites.is_home(h): continue
		var need := 2 - (1 if a.home == int(h.id) else 0) - (1 if b.home == int(h.id) else 0)
		if free_beds(h, res) < need + 1: continue
		var d := Vector2(h.pos.x - from.x, h.pos.z - from.z).length() - (1000.0 if need < 2 else 0.0)
		if d < best_d:
			best_d = d
			best = int(h.id)
```

- **Qué falla (escenario concreto):**
  1. **Dos familias en una misma casa:** El jugador mejora una choza a nivel 2 (`6 camas`) o nivel 3 (`8 camas`) donde vive la Familia 1 (una pareja de 2 adultos → quedan 4 camas libres). A las 8:00 de la mañana, `FamiliesRun._pair` busca casa para dos solteros con `home_for`: ve `free_beds == 4 >= 2 + 1` y **empareja y muda a la Familia 2 dentro de la casa de la Familia 1** (porque `home_for` no comprueba si la casa ya tiene otra familia). Exactamente lo mismo ocurre en `Homes.plan` paso 0 cuando llega una familia por mar o cuando otra familia se muda más cerca de su trabajo: el bucle `for h in homes:` no descarta casas ya ocupadas por otra familia (`family_house` se calcula recién después, en la línea `114`, solo para solteros). Así dos familias terminan compartiendo casa y quitándose las camas para tener hijos, rompiendo la regla «una casa, una familia» declarada en `homes.gd:112`.
  2. **Casas en demolición aceptan mudanzas, parejas y botes:** `Sites.is_home(s)` solo comprueba `estado == "lista"` y `camas > 0`, nunca `not Sites.demolishing(s)`. Mientras los peones desarman una casa vacía o con lugar, `Homes.plan`, `FamiliesRun.home_for` y `ArrivalsRun.free_beds()` la siguen tratando como vivienda disponible, mudando familias o anunciando botes hacia una casa a punto de desaparecer.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Alta.
- **Clase de error:** Invariante de dominio rota (`family_house` omitido en paso 0 y `home_for`; `demolishing` omitido en `Homes`/`FamiliesRun`/`ArrivalsRun`).
- **Cómo se comprobaría (GUT):** Crear una casa de nivel 2 (`6 camas`) con Familia 1 (`family = 0`, 2 adultos) y Familia 2 (`family = 1`, 2 adultos, `home = -1`), ejecutar `Homes.plan(...)`: ambos miembros de Familia 2 quedan con `home == casa_de_familia_1`. Con dos solteros sin pareja y la misma casa, `families_run.home_for(w, m)` devuelve `casa_de_familia_1`. Y marcando la casa con `sites.mark_demolish(id)`, `Homes.plan` igualmente muda personas a esa casa.

---

### Hallazgo 3 — Al demoler la casa de una familia con bebé sin otra vivienda donde entren todos, el bebé desaparece del mundo (ni personaje ni cuna) hasta los 2 años

- **Archivos y líneas:** `src/people/people_sim.gd:373-385`, `src/people/people_sim.gd:3003-3005`, `src/world/cradles_view.gd:34-42`, `src/people/people_view.gd:236`, `src/people/person.gd:150`.
- **Código citado:**

```gdscript
# src/people/people_sim.gd:373-385
	p.in_cradle = Families.is_baby(p, float(Clock.day) + Clock.hour / 24.0)
	if p.in_cradle:
		...
		p.step_t = 0.0
		p.walking = false
		var home := _home_of(p)   # con los suyos: si la familia se muda, la cuna y él van a la casa nueva
		if not home.is_empty(): p.position = Sites.door_of(home)
		return
```

```gdscript
# src/world/cradles_view.gd:34-42
func refresh() -> void:
	if people == null or sites == null: return
	var want := {}
	for p in people.all():
		if p.in_cradle and p.home >= 0: want[p.home] = true
	for h in want:
		if _nodes.has(h): continue
		var s := sites.get_site(int(h))
		if not Sites.is_home(s): continue
```

```gdscript
# src/people/people_view.gd:236
		st.hidden = p.in_cradle or (not walking and p.hidden())
```

- **Qué falla (escenario concreto):** Una pareja con un bebé recién nacido (`age < 2.0`, `in_cradle = true`) vive en una choza. El jugador demuele esa choza y no existe otra casa con 3 camas libres donde entre toda la familia. `Main.demolish_site` → `forget_sites` pone `p.home = -1` para padres y bebé (`people_sim.gd:3003-3005`). Como `p.in_cradle` depende solo de la edad (`Families.is_baby`), sigue en `true`: `PeopleView` oculta el modelo del bebé (`st.hidden = true`), `CradlesView.refresh()` exige `p.home >= 0` y elimina la cuna, y `PeopleSim.think` solo actualiza `p.position` cuando `not home.is_empty()`. Durante hasta 11 días de juego (hasta cumplir 2 años), **el bebé no existe visualmente en ningún lugar de la isla** (ni en una cuna en el campamento ni en brazos) y permanece congelado en la posición de la casa demolida; al cumplir 2 años, aparece de golpe solo en el terreno vacío donde estuvo aquella casa.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Caso borde de estado (`in_cradle == true` con `home == -1`).
- **Cómo se comprobaría (GUT):** Crear un bebé con `people.add_baby(...)` en una choza, demoler esa choza (`forget_sites([choza_id])`), correr un paso de `people_sim.think(baby, 0.1)` y `cradles_view.refresh()`: `baby.in_cradle == true`, `baby.hidden() == true`, `baby.home == -1` y `cradles_view.count() == 0`, mientras `baby.position` sigue en las coordenadas de la choza borrada.

---

### Hallazgo 4 — `ArrivalsRun.free_beds()` y `Main._check_waiting()` ignoran `family_house`: silencian el aviso de gente al raso e invitan botes mientras hay solteros sin techo

- **Archivos y líneas:** `src/people/arrivals_run.gd:45-55`, `src/people/families_run.gd:63-68`, `src/people/families.gd:77-103`, `src/work/homes.gd:112-128`, `src/main/main.gd:1144-1150`.
- **Código citado:**

```gdscript
# src/people/arrivals_run.gd:45-55
func free_beds() -> int:
	var beds := 0
	var res := {}
	for p in people.all():
		if p.home >= 0: res[p.home] = int(res.get(p.home, 0)) + 1
	var best := 0
	for s in sites.sites:
		if not Sites.is_home(s): continue
		beds += Sites.beds_of(s)
		best = maxi(best, Sites.beds_of(s) - int(res.get(int(s.id), 0)))
	return mini(best, beds - people.count())
```

```gdscript
# src/people/families_run.gd:63-68 y src/main/main.gd:1144-1150
func free_by_house() -> Array:
	var res := residents()
	var out: Array = []
	for s in sites.sites:
		if Sites.is_home(s): out.append(Sites.beds_of(s) - int(res.get(int(s.id), 0)))
	return out
...
func _check_waiting() -> void:
	if _restoring or sites == null or families_run == null: return
	var free := families_run.free_by_house()
	if free.is_empty(): return
	var text := Families.waiting_text(free, families_run.waiting_groups())
	if text != "" and not _waiting_said: Events.say(text, "warning")
	_waiting_said = text != ""
```

```gdscript
# src/work/homes.gd:114-126
	var family_house := {}
	for q in people:
		if in_family.has(q.id) and lives.has(q.id): family_house[lives[q.id]] = true
	...
		for h in homes:
			if family_house.has(int(h.id)): continue
```

- **Qué falla (escenario concreto):**
  1. **Aldeano al raso sin aviso:** La aldea tiene una choza (4 camas) habitada por una pareja (`family = 0`, 2 personas → 2 camas libres) y un soltero (`family = -1`) durmiendo al raso. Por `homes.gd:126`, el soltero **nunca puede entrar** a esa choza porque está en `family_house`. Sin embargo, `Main._check_waiting()` le pasa `free = [2]` y `waiting = [1]` a `Families.waiting_text` → `room_for_waiting([2], [1])` da `true` → devuelve `""` y **jamás avisa al jugador** de que hay un aldeano durmiendo a la intemperie sin casa disponible.
  2. **Invitación de botes con casas ya ocupadas por familias:** Si esa pareja vive en una choza de nivel 2 (`6 camas`, 4 libres) y hay 1 soltero sin casa (`beds - count = 6 - 3 = 3`), `ArrivalsRun.free_beds()` devuelve `mini(4, 3) = 3` y **anuncia la llegada de un bote con 3 personas nuevas**, pese a que la única casa existente pertenece a otra familia y un aldeano actual ya está bloqueado sin vivienda (y si se corrige el Hallazgo 2 para respetar «una casa, una familia», la familia del bote además desembarcaría sin dónde vivir).
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Inconsistencia entre el predicado real de asignación (`Homes.plan`) y los contadores de cupo (`ArrivalsRun.free_beds`, `Families.room_for_waiting`).
- **Cómo se comprobaría (GUT):** Crear una choza de nivel 1 con una pareja (`family = 0`) y un soltero sin casa (`home = -1, family = -1`): `Homes.plan` devuelve `[]` (el soltero queda sin techo), pero `Families.waiting_text(families_run.free_by_house(), families_run.waiting_groups())` devuelve `""`. Con nivel 2 (`6 camas`), `arrivals_run.free_beds()` devuelve `3`.

---

### Hallazgo 5 — `People.add_family` emite `changed` en lugar de `added`: resetea todos los caminos, colas, LODs y reconstruye toda la vista 3D cada vez que llega un bote

- **Archivos y líneas:** `src/people/people.gd:148` (vs. `src/people/people.gd:174`), `src/people/people_sim.gd:128-135, 3604-3613`, `src/people/people_view.gd:110`, `src/ui/villager_card.gd:51`.
- **Código citado:**

```gdscript
# src/people/people.gd:148 (add_family) vs 174 (add_baby)
	changed.emit()
	return out
...
	added.emit(p.id)   # no `changed`: rearmaba a todo el pueblo en cada nacimiento (el revisor)
```

```gdscript
# src/people/people_sim.gd:128-135 y 3604-3613
	people.changed.connect(_forget)
	people.changed.connect(_cradles_now)
	...
	people.changed.connect(func():
		_speed_day = -1
		homes_dirty = true
		_barrows_synced = false
		_oxen_synced = false)
...
func _forget() -> void:
	_fails.clear()
	_walks.clear()
	_routes.clear()
	_waiting.clear()
	_asked_at.clear()
	_path_credit.clear()
	_serial.clear()
	_lods.clear()
	queue = PathQueue.new()
```

- **Qué falla (escenario concreto):** Al nacer un bebé (`add_baby:174`), ya se corrigió el uso de `changed.emit()` sustituyéndolo por `added.emit(p.id)` precisamente porque `changed` está pensada para cargas completas de partida. Sin embargo, `People.add_family` (`people.gd:148`, ejecutada cada estación cuando desembarca un bote) **sigue llamando `changed.emit()`**. Cada llegada de un bote:
  1. Vacía `_walks`, `_routes`, `_waiting`, `_lods`, `_serial` y `queue` de **todos los aldeanos** (`PeopleSim._forget`), congelando a todo el pueblo hasta volver a calcular todas sus rutas desde cero.
  2. Destruye y vuelve a instanciar los modelos 3D de **todos los aldeanos** (`PeopleView.rebuild`, `people_view.gd:110`).
  3. Cierra bruscamente la carta del aldeano si el jugador estaba mirando a alguien (`VillagerCard.close`, `villager_card.gd:51`).
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Señal incorrecta / regresión parcial de corrección previa (`add_baby` corregido, `add_family` olvidado).
- **Cómo se comprobaría (GUT):** Conectar un contador a `people.changed` y a `people.added`, llamar `people.add_family(2, 1, Vector3.ZERO, null, 10.0)` con aldeanos caminando en `PeopleSim`: `people.changed` se dispara, `people_sim._walks` se vacía por completo y `villager_card.selected` pasa a `-1`.

---

### Hallazgo 6 — `ArrivalsRun._landing` se cachea de por vida (`_landing_done = true`) sin revalidar si una empalizada o nueva obra cerró el acceso a la playa

- **Archivos y líneas:** `src/people/arrivals_run.gd:25-26`, `src/people/arrivals_run.gd:61-75`, `src/people/arrivals_run.gd:105-109`, `src/people/arrivals_run.gd:121-139`.
- **Código citado:**

```gdscript
# src/people/arrivals_run.gd:25-26 y 61-75
var _landing := {}            ## la playa (se busca hasta encontrarla: el terreno no cambia)
var _landing_done := false
...
func landing() -> Dictionary:
	if not _landing_done:
		_landing = Arrivals.landing(terrain, people_sim.camp, _reachable)
		_landing_done = not _landing.is_empty()
	return _landing

func _reachable(beach: Vector3) -> bool:
	var path: PackedVector3Array = people_sim.query.call(people_sim.camp, beach)
	if path.is_empty(): return false
	var last := path[path.size() - 1]
	if Vector2(last.x - beach.x, last.z - beach.z).length() >= 3.0: return false
	var run: WildlifeRun = people_sim.wildlife_run
	return run == null or not Arrivals.path_crosses(path, func(q: Vector3) -> bool: return run.danger_at(q, SAFE_MARGIN))
```

- **Qué falla (escenario concreto):** En el día 8, `ArrivalsRun.landing()` encuentra una playa alcanzable y fija `_landing_done = true` bajo la premisa de que *"el terreno no cambia"*. Pero la malla de navegación **sí cambia** cuando el jugador construye una empalizada alrededor de la aldea (sin un portón hacia esa costa) o cerca un frente entero con edificios. Como `ArrivalsRun` nunca escucha cambios de muros ni vuelve a verificar `_reachable(_landing.beach)` antes de anunciar o desembarcar, todos los botes futuros siguen desembarcando en la playa bloqueada y las familias recién llegadas quedan varadas del lado de afuera de la empalizada.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Caché sin invalidación ante cambios dinámicos de navegación.
- **Cómo se comprobaría (GUT):** Llamar `arrivals_run.landing()` con `people_sim.query` devolviendo un camino válido hasta la playa (fija `_landing_done = true`), luego cambiar `people_sim.query` para que devuelva un camino truncado (simulando un muro cerrado) y volver a llamar `arrivals_run.landing()`: sigue devolviendo la playa vieja en lugar de buscar una alternativa alcanzable o `{}`.

---

### Hallazgo 7 — `PeopleSim.leave` no libera al rescatador si un familiar que abandona la isla está siendo llevado al hombro

- **Archivos y líneas:** `src/people/people_sim.gd:1757-1770`, `src/people/people_sim.gd:1224-1228`, `src/people/mood.gd:90-96`.
- **Código citado:**

```gdscript
# src/people/mood.gd:90-96
static func family_of(p: Person, people: Array, now: float) -> Array:
	var out: Array = [p]
	for q in people:
		if q == p: continue
		var kid: bool = (p.id in q.parents or (p.partner >= 0 and p.partner in q.parents)) and q.age(now) < PeopleBalance.ADULT_AGE
		if q.id == p.partner or kid: out.append(q)
	return out
```

```gdscript
# src/people/people_sim.gd:1757-1766
func leave(fam: Array) -> void:
	var names: Array = []
	var ids: Array = fam.map(func(q): return q.id)
	for q in fam:
		names.append(q.name)
		_drop(q)
		q.health = 0.0
		for o in people.all():
			if o.partner == q.id and not o.id in ids: o.partner = -1
	for q in fam: people.remove(q.id)
```

- **Qué falla (escenario concreto):** Un padre desesperado cumple `DESPAIR_DAYS + WARN_DAYS` y `check_moods()` llama `leave(fam)` justo mientras su pareja o un hijo menor está caído (`fallen >= 0`) y siendo cargado al hombro por un rescatador (`q.carried_by == rescuer.id`, `rescuer.carry == "herido"`). `leave(fam)` remueve a toda la familia (incluso al miembro inconsciente) sin interrumpir ni limpiar `carry` en `rescuer`. El rescatador sigue caminando lentamente (velocidad de carga, `people_sim.gd:3574`) con un herido inexistente al hombro hasta llegar a la cama, donde recién `"acostar"` (`people_sim.gd:1226`) detecta `who == null` y ejecuta `_fail(rescuer)`. (Mismo detalle menor al cargar partida: `_last_left` no se guarda, `people_sim.gd:113`, así que recargar reinicia la pausa `PAUSE_DAYS = 5`.)
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Baja.
- **Clase de error:** Referencia cruzada no limpiada al remover entidad (`carried_by` → `rescuer.carry`).
- **Cómo se comprobaría (GUT):** Poner `spouse.fallen = 1.0`, `spouse.carried_by = rescuer.id`, `rescuer.carry = "herido"`, `rescuer.carry_n = 1` y llamar `people_sim.leave([dad, spouse])`: `people.get_person(spouse.id)` es `null`, pero `rescuer.carry` sigue siendo `"herido"` y `rescuer.plan` no fue interrumpido.

---

## Lo que se revisó y estaba bien

- **Niños y puestos de trabajo (`jobs.gd:53-69`):** `Jobs.can_work` y `Jobs.assign` garantizan que ningún menor de `ADULT_AGE = 16.0` ocupe ni conserve un puesto, y los ancianos conservan el suyo como especifica el diseño.
- **Salida de la cuna a los 2 años (`people_sim.gd:386-390`):** el fix previo de `was_crib` limpia el plan `"duerme en su cuna"` en cuanto el bebé deja de ser bebé, sin quedar esperando 600 s afuera.
- **Cálculo de parentesco y consanguinidad (`families.gd:22-37`):** `Families.related` bloquea emparejar padres con hijos, hermanos (padre en común) y miembros del mismo número de familia; `FamiliesRun._pair` filtra `not has_kids(p)` y `people_sim._movable(p)`.
- **Viudez al morir o irse (`people_sim.gd:3074-3075, 1764-1765`):** tanto `die()` como `leave()` ponen `partner = -1` en la pareja sobreviviente que queda en la isla.
- **Luto y tumba (`mourning.gd:25-71`, `people_sim.gd:375`):** `Mourning.until` acorta el luto de 6 a 3 días al enterrar en tumba (sin cortarlo antes del entierro si tardó más de 3 días), `Mourning.remember` limita a `KIN_REMEMBERED = 6`, y `PeopleSim.think` refresca el luto también en bebés en cuna para que la cinta negra de `MourningView` no quede pegada 2 años.
- **Estabilidad del libro de cuentas al recortar (`ledger.gd:196-212`):** al superar `KEEP_DAYS = 168`, `days.pop_front()` acumula `nac`, `lleg`, `fueron` y `muertes` en `older` y marca `older["recortado"] = true` para que `hay_before` devuelva `null` (sin flechas falsas) y `totals()` siga cerrando.
- **Caminata de llegada protegida (`arrivals_run.gd:136`, `people_sim.gd:2297, 3023`):** la marca `walk["llegada"] = true` impide que la campana o la asignación inicial de casa/puesto interrumpan el trayecto desde la playa al campamento.
