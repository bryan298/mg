# Revisión de código — Fase 10: Rendimiento

- **Proyecto:** Salmar (Godot 4.7.2, GDScript 2.0)
- **Rama auditada:** `reinicio` (estado actual del árbol de trabajo)
- **Alcance:** Todos los `_process()` de `src/`, `PeopleSim.step()`, `Decider.choose()`, `Jobs.assign()`, `Homes.plan()`, `WildlifeRun.tick()`, `OxenRun._process()`, `RoadRoutes`, `PathQueue`, `NavBuilder`, `PeopleView`, `SitesView`, `FellingView`, `HealthBars`, `MourningView`, `WallsView`, y todos los manejadores de señales (`sites.changed`, `people.changed`, `stocks.changed`, `harvest.changed`, `roads.changed`).
- **Contexto de velocidad (`×5`):** Según `src/core/clock.gd:26-27, 50-52`, a velocidad `×5` de día `Engine.time_scale = 5.0` (`delta ≈ 0,083 s` a 60 FPS), y **de noche** (`hour < 6` o `hour >= 20`) se multiplica por `NIGHT_PACE = 20 / 9 ≈ 2,22`, llegando a **`Engine.time_scale ≈ 11,11`** (`delta ≈ 0,185 s` a 60 FPS). Todo temporizador medido en tiempo de juego (`delta`) corre **5× más seguido de día y 11,1× más seguido de noche** por segundo real.

---

## Resumen de hallazgos y tabla de escalado (100 vs 300 personas)

Para estimar órdenes de magnitud en una aldea real a `×5`:
- Con **N = 100** personas: aprox. `S ≈ 50` obras (`W ≈ 25` lugares de trabajo, `H ≈ 25` casas), `A ≈ 50` animales, `G ≈ 250` árboles/rocas talados, `R ≈ 25` tramos de camino.
- Con **N = 300** personas: aprox. `S ≈ 140` obras (`W ≈ 65` lugares de trabajo, `H ≈ 75` casas), `A ≈ 50` animales, `G ≈ 500` talados, `R ≈ 40` tramos de camino.

| ID | Severidad | Certeza | Archivo | Complejidad | Costo con 100 personas (×5) | Costo con 300 personas (×5) |
|---|---|---|---|---|---|---|
| F10-01 | **Alta** | Seguro | `src/work/homes.gd:141-170` | $O(N^3)$ por llamada | ~`3 600` pares/pasada; ~`108 000` evals en reacomodo | ~`22 500` pares/pasada; **~1,7–3,4 M** evals en 1 cuadro |
| F10-02 | **Alta** | Seguro | `src/main/main.gd:849-888` | $O(N)$ `find_path` síncronos + cancelación global | `100+` `find_path` síncronos (**50–180 ms** en 1 cuadro) + `100` re-pedidos | `300+` `find_path` síncronos (**150–540 ms**; hasta **>1 s** con aislados) + `300` re-pedidos |
| F10-03 | **Alta** | Seguro | `src/people/people.gd:104, 148` | Tormenta de `N` caminos + `PeopleView.rebuild()` por bote | Borra los `100` caminos activos y recarga `100` poses al desembarcar | Borra los `300` caminos activos (cola `PathQueue` saturada varios segundos) y recarga `300` poses |
| F10-04 | **Alta** | Seguro | `src/main/main.gd:384`, `src/work/jobs.gd:74-94`, `src/world/felling_view.gd:57, 290-356` | $O(W \cdot N \log N \cdot S)$ + $O(G \cdot (S + R))$ en cada `sites.changed` | Varias veces/s: `~15 000` filtros + `~25 000` dists de tocones | Casi cada cuadro: `~39 000` filtros (hasta millones al reasignar con `get_site` lineal) + `~150 000` dists y recarga de `MultiMesh` |
| F10-05 | **Alta** | Seguro | `src/people/people_sim.gd:1667-1676, 1704, 2999` | $O(D \cdot (N + S))$ en el mismo cuadro ($O(N^2)$ en picos) | `~20 000` iteraciones en picos de 100 decisiones (amanecer / `_rethink_idle`) | **`~180 000`** iteraciones en picos de 300 decisiones + invalidaciones repetidas de `_ox_hold()` |
| F10-06 | **Media** | Seguro | `src/work/wildlife_run.gd:97-142, 416, 662` | $O(A \cdot N)$ **en cada cuadro** (LOD `_near`) + $O(A \cdot N)$ cada `0,4 s` | `5 000` `length()`/cuadro (`300 000/s`) + `_think*` | **`15 000`** `length()`/cuadro (**`900 000/s`** a 60 FPS) solo para decidir LOD |
| F10-07 | **Media** | Seguro | `src/work/road_routes.gd:85-186`, `src/people/people_sim.gd:3222-3318` | $O(9 \cdot V \cdot E \cdot R)$ + hasta 3 consultas `nav` por viaje | ~20 viajes/s × `~90 000` ops de grafo + 2–3 pedidos `PathQueue` | ~60 viajes/s × `~450 000` ops de grafo (`get_road` lineal) + saturación de `PathQueue` |
| F10-08 | **Media** | Seguro | `src/people/people_sim.gd:2259-2314`, `src/world/sites_view.gd:97-111`, `src/world/mourning_view.gd:30-38` | $O(S^2)$ en `SitesView`, $O(N \cdot S)$ en `MourningView` y `_bell_tick` | `2 500`–`5 000` ops cada 0,5 s de juego (`10–22×/s`) | `19 600` (`SitesView`) + `42 000` (`MourningView`) cada 0,5 s; `42 000` por tick de campana (`20–44×/s`) |
| F10-09 | **Baja** | Seguro | `src/people/health_bars.gd:54-80`, `src/world/walls_view.gd:117-137` | Subida GPU cada cuadro sin cambios + $O(G \cdot N)$ a 33–74 Hz | `200` iteraciones + subida `buffer` a 60 FPS; ~`33 000/s` en portones | `600` iteraciones + subida `20 KB` GPU aunque `n == 0`; ~`100 000–220 000/s` en portones |

Totales: **9 hallazgos confirmados (`Seguro`)** — 5 Alta, 3 Media, 1 Baja.

---

## Hallazgos detallados

### [F10-01] `Homes.plan`: algoritmo de intercambio casa-a-casa en $O(N^3)$ en un solo cuadro

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Bucle anidado sobre toda la gente ($O(N^3)$)
- **Archivo y líneas:** `src/work/homes.gd:141-170` y `src/people/people_sim.gd:137, 223, 256`

```gdscript
# src/work/homes.gd:141-163
	var housed: Array = people.filter(func(p): return lives.has(p.id) and not in_family.has(p.id) and (not movable.is_valid() or bool(movable.call(p))))
	var guard := 0
	while guard < people.size() + 1:
		guard += 1
		var best_gain := PeopleBalance.MOVE_GAIN - 0.001
		var best: Array = []   # [p, casa nueva] o [p, q] (cambian)
		for p in housed:
			var a: Vector3 = anchors[p.id]
			var c_now := _flat(door[p.home], a)
			if c_now < PeopleBalance.MOVE_GAIN * 0.5: continue   # ni cambiando ahorra tanto: el otro tendría que poner el resto
			for h in homes:   # una cama libre (no en la casa de una familia)
				if int(h.id) == p.home or int(free[h.id]) <= 0 or family_house.has(int(h.id)): continue
				var g := c_now - _flat(door[h.id], a)
				if g > best_gain:
					best_gain = g
					best = [p, int(h.id)]
			for q in housed:   # cambiar con otro (no con alguien de la casa de una familia)
				if q == p or q.home == p.home or family_house.has(q.home) or family_house.has(p.home): continue
				var g: float = c_now + _flat(door[q.home], anchors[q.id]) - _flat(door[q.home], a) - _flat(door[p.home], anchors[q.id])
				if g > best_gain:
					best_gain = g
					best = [p, q]
		if best.is_empty(): break
```

- **Qué falla (escenario concreto):**
  El paso 2 de `Homes.plan` busca de forma golosa el mejor intercambio individual entre todos los pares `(p, q)` de solteros alojados, y tras aplicar un solo intercambio vuelve a evaluar todos los pares desde cero, hasta `people.size() + 1` veces. Como `rehouse()` corre cada `HOMES_EVERY = 30 s` de juego (cada 6 s reales a `×5`, cada 2,7 s de noche) y además de forma inmediata cada vez que cambia un puesto (`jobs_changed`, `people_sim.gd:223`), muere alguien (`people.removed`, `people_sim.gd:137`) o se termina/mejora una casa (`main.gd:302, 938`):
  - **Con 100 personas** (~60 en `housed`): cada pasada del `while` evalúa hasta `3 600` pares (3 `Vector2.length()` por par); con 30 intercambios tras una reorganización de oficios son `~108 000` pares (~`324 000` raíces cuadradas) en un cuadro.
  - **Con 300 personas** (~150 en `housed`): cada pasada evalúa **`22 500` pares** (`67 500` llamadas a `_flat`). Incluso cuando ya no hay ningún intercambio que ahorre `MOVE_GAIN`, **cada llamada a `rehouse()` paga una pasada completa de `22 500` pares**; y si hay 80–150 intercambios en una oleada de construcción, escala a **`1,8–3,4 millones` de pares** en un solo cuadro (bloqueando el juego durante cientos de milisegundos).
  - Además, en el bucle interno se evalúa cada par dos veces (`(p, q)` y `(q, p)`) y se recalcula `_flat(door[q.home], anchors[q.id])` en cada iteración del bucle interno.

- **Cómo comprobarlo:**
  Prueba GUT o sonda con 300 personas alojadas en 100 chozas con oficios asignados al azar: medir `Time.get_ticks_usec()` en una sola llamada a `Homes.plan(...)` (decenas a cientos de milisegundos en GDScript en un solo cuadro).

---

### [F10-02] `Main._check_enclosure`: $N$ consultas síncronas a `nav.find_path()` en el hilo principal seguidas de `world_changed()`

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Caminos pedidos sin necesidad / sin presupuesto por cuadro
- **Archivo y líneas:** `src/main/main.gd:849-888` y `src/main/main.gd:917-920`

```gdscript
# src/main/main.gd:849-861, 872-888
func _check_enclosure() -> void:
	if people_sim == null or nav == null: return
	var camp: Vector3 = people_sim.camp
	var camp_out := _has_exit(camp)
	var apart: Array = []   # los que no llegan al campamento
	var alive := 0
	for p in people.all():
		if p.health <= 0.0 or p.in_cradle: continue
		alive += 1
		var path := nav.find_path(p.position, camp)
		if path.size() > 0 and Vector2(path[path.size() - 1].x - camp.x, path[path.size() - 1].z - camp.z).length() < 3.0: continue
		apart.append(p)
	var trapped: Array = apart.filter(func(p): return not _has_exit(p.position)) if camp_out else []
...
func _has_exit(pos: Vector3) -> bool:
	var t: TerrainData = Game.terrain
	for r in [45.0, 80.0]:
		for k in 12:
			...
			var path := nav.find_path(pos, q)
			if path.size() > 0 and Vector2(path[path.size() - 1].x - q.x, path[path.size() - 1].z - q.z).length() < 4.0: return true
	return false

func _process(_delta: float) -> void:
	if _walls_check and nav and nav.idle() and people_sim and people_sim.running:
		_walls_check = false
		_check_enclosure()
		people_sim.world_changed()   # caminos de nuevo y lo que quedó de lado vuelve a probarse (fase 3 de Gemini, 8-dic)
```

```gdscript
# src/main/main.gd:917-919
	if nav and nav.tiles > 0:
		for ob in Sites.fence_obstacles(s): nav.add_obstacle_entry(ob)
		if not Sites.fence_obstacles(s).is_empty(): _walls_check = true   # con la malla al día, los caminos de nuevo (world_changed)
```

- **Qué falla (escenario concreto):**
  Cada vez que se termina un tramo de empalizada/portón (`_walls_changed`, línea 843) **o cualquier edificio que recorta obstáculos de cerca en la malla** (línea 919: casas, corrales, cementerios, etc.), en cuanto `nav.idle()` vuelve a ser `true`, `Main._process` ejecuta **en un solo cuadro, sin pasar por `PathQueue`**:
  1. `_check_enclosure()`: llama a `nav.find_path(p.position, camp)` de forma **síncrona** para cada uno de los `N` aldeanos vivos, más hasta `24` llamadas a `nav.find_path` por `camp` y por cada aldeano en `apart`. Según la medición documentada en `src/nav/path_queue.gd:9` (`~1,8 ms` un camino largo en la malla de la isla):
     - **Con 100 personas:** `100+` llamadas síncronas → **`50–180 ms` de congelamiento** en un único cuadro.
     - **Con 300 personas:** `300+` llamadas síncronas → **`150–540 ms` de congelamiento** en un único cuadro (y si un cerco deja aisladas a 20 personas, `300 + 20 × 24 = 780` `find_path` → **hasta ~1,4 segundos congelado**).
  2. Inmediatamente después, la línea `887` llama a `people_sim.world_changed()` (`people_sim.gd:322-336`), que **cancela TODOS los caminos activos y pedidos en cola** de los `N` aldeanos (incluso de los que caminaban a 200 m de la obra recién terminada). En el cuadro siguiente, los `100–300` aldeanos que estaban caminando re-piden su camino a la vez, saturando el presupuesto de `PATH_BUDGET_US = 2000 µs` (`1–4` caminos/cuadro) durante decenas de cuadros.

- **Cómo comprobarlo:**
  Sonda con 100 y 300 personas caminando al terminarse una empalizada o un corral: medir `Time.get_ticks_usec()` del cuadro en que `nav.idle()` dispara `_check_enclosure()` + `world_changed()`, y observar `people_sim.queue.size()` y `people_sim.queue.max_wait` en los cuadros siguientes.

---

### [F10-03] `People.add_family` y `People.add_arrivals`: emiten `people.changed` y borran todos los caminos y poses de la aldea en cada desembarco

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Señal que rearma algo pesado / caminos pedidos sin necesidad
- **Archivo y líneas:** `src/people/people.gd:104, 148, 174`, `src/people/people_sim.gd:128, 3604-3613` y `src/people/people_view.gd:110, 116-118`

```gdscript
# src/people/people.gd:104, 148, 174
	changed.emit()   # add_arrivals (l. 104)
...
	changed.emit()   # add_family (l. 148)
...
	added.emit(p.id)   # no `changed`: rearmaba a todo el pueblo en cada nacimiento (el revisor) (l. 174)
```

```gdscript
# src/people/people_sim.gd:128-135, 3604-3613
	people.changed.connect(_forget)
	people.changed.connect(_cradles_now)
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

```gdscript
# src/people/people_view.gd:110, 116-118
	people.changed.connect(rebuild)
...
func rebuild() -> void:
	for id in _near.keys(): _release(id)
	_state.clear()
```

- **Qué falla (escenario concreto):**
  El comentario de `add_baby` (`people.gd:174`) documenta exactamente el problema que ya se arregló para nacimientos: emitir `changed` rearmaba a todo el pueblo. Sin embargo, **`add_family` (que corre cada vez que desembarca un bote en `ArrivalsRun`) y `add_arrivals` siguen emitiendo `changed.emit()`**.
  Cada vez que baja una sola familia de 2–4 personas en la playa:
  1. `PeopleSim._forget()` destruye `_walks`, `_routes`, `_waiting`, `_lods`, `_serial`, `_path_credit` y la `PathQueue` entera de **los 100 o 300 habitantes existentes**, obligando a todos los caminantes a quedarse quietos esperando nuevos caminos en una cola de `2 ms/cuadro` (con 200 caminantes activos, tarda `50–150` cuadros en vaciarse).
  2. `PeopleView.rebuild()` libera los 24 esqueletos cercanos al pool y borra `_state` de los `100–300` aldeanos, forzando en el siguiente cuadro el recálculo completo de modelo, color, escala, altura de faceta (`terrain.facets.height_hint`) y adquisición de esqueletos para toda la población.
  3. `VillagerCard` (`villager_card.gd:51`) se cierra de golpe aunque el jugador estuviera siguiendo a otro aldeano.

- **Cómo comprobarlo:**
  Prueba GUT con 100 personas caminando (`people_sim._walks.size() > 0`): llamar a `people.add_family(3, ...)` y comprobar que `people_sim._walks.is_empty()` y `people_view._state.is_empty()` quedan vaciados por completo.

---

### [F10-04] `sites.changed`: reconstruye `Jobs.assign` ($O(W \cdot N \log N \cdot S)$ por `Sites.get_site` lineal) y `FellingView._rebuild_leftovers` en cada tick de obra, combustible o salina

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Señal que rearma algo pesado / búsqueda lineal dentro de ordenamiento
- **Archivo y líneas:** `src/work/sites.gd:350-353, 658, 690, 983, 991, 1051, 1062, 1086, 1764, 1805, 1820, 1828`, `src/main/main.gd:384`, `src/work/jobs.gd:74-103` y `src/world/felling_view.gd:57, 290-356`

```gdscript
# src/work/sites.gd:350-353
func get_site(id: int) -> Dictionary:
	for s in sites:
		if s.id == id: return s
	return {}
```

```gdscript
# src/main/main.gd:384
	sites.changed.connect(func(_id: int): people_sim.jobs_dirty = true)
```

```gdscript
# src/work/jobs.gd:74-103
	for s in places:
		var here := adults.filter(func(p): return p.job == s.id)
		...
		here.sort_custom(func(a, b): return _d2(a, s, sites) > _d2(b, s, sites))
		...
	for s in places:
		var missing: int = int(want[s.id]) - adults.filter(func(p): return p.job == s.id).size()
		if missing <= 0: continue
		var free := adults.filter(func(p): return p.job < 0)
		free.sort_custom(func(a, b):
			var da := _d2(a, s, sites)
			var db := _d2(b, s, sites)
			return da < db or (da == db and a.id < b.id))
...
static func base_of(p: Person, sites: Sites) -> Vector3:
	var h := Homes.home_of(p, sites)   # llama a sites.get_site(p.home): O(S)
	return Sites.door_of(h) if not h.is_empty() else p.position
```

```gdscript
# src/world/felling_view.gd:57, 290-298, 324-356
	sites.changed.connect(func(_id: int): _dirty = true)
...
static func leftovers(h: Harvest, base_of: Callable, clear: Array) -> Array:
	var out: Array = []
	for id in h.gone:
		var n: Dictionary = h.nodes[id]
		var at: Vector3 = n.get("c", n.pos)
		var hidden := false
		for c in clear:
			if Vector2(at.x - c[0].x, at.z - c[0].z).length() < float(c[1]): hidden = true
		if hidden: continue
```

- **Qué falla (escenario concreto):**
  `sites.changed.emit(id)` se dispara por decenas de eventos operativos que **no crean/terminan edificios ni alteran cupos ni cambian huellas**: cada tanda de construcción (`work()` cada `10 s` de juego por constructor), cada entrega de material (`deliver()`), cada atado de leña guardado (`store_fuel()`), cada casa que se queda sin fuego (`burn()`), cada kilo de sal evaporado/rastrillado/usado (`evaporate()`, `rake()`, `store_salt()`, `use_salt()`) y cada ciclo de corral (`tend()`).
  A `×5` con varias obras y talleres activos, `sites.changed` se dispara **varias veces por segundo real** (y casi todos los cuadros con 300 habitantes), provocando en el cuadro siguiente:
  1. **`Jobs.assign(people.all(), sites, day)` (`main.gd:384`):** aunque ningún cupo haya cambiado, recorre los `W` lugares de trabajo filtrando `adults` **dos veces por edificio** ($2 \cdot W \cdot N$: `5 000` filtros con 100 personas, `39 000` filtros con 300 personas). Cuando hay vacantes (`missing > 0`), ordena `free` llamando a `_d2` → `Homes.home_of` → `sites.get_site(p.home)` (**búsqueda lineal $O(S)$**) en **cada comparación de `sort_custom`**, disparando la complejidad a **$O(W \cdot N \log N \cdot S)$** (con `W = 65, N = 300, S = 140`, cientos de miles a millones de iteraciones de `sites`).
  2. **`FellingView._rebuild_leftovers()` (`felling_view.gd:57, 324-356`):** reconstruye desde cero la lista `clear` de TODAS las obras y TODOS los tramos/muestras de caminos, compara **todos** los árboles/rocas talados (`harvest.gone`, `G ≈ 250–500`) contra **todos** los círculos `clear` (**sin siquiera hacer `break` al encontrar `hidden = true`** en la línea 297!), consulta `terrain.ground_height` por cada tocón/piedrita y reescribe los `MultiMesh` completos (`mm.instance_count = xfs.size()`).
  3. Además, `sites.load_state()` (`sites.gd:2402`) emite `changed.emit(s.id)` en bucle para los `S` edificios al cargar, disparando `S` veces `SitesView.refresh`, `WallsView.refresh`, `CemeteryView.refresh`, `MarketsView.refresh` y `Main._on_site_changed` (que llama a `_cover_fishing()`).

- **Cómo comprobarlo:**
  Sonda a `×5` con 300 personas, 100 obras, 400 árboles talados y 10 constructores activos: instrumentar contadores en `Jobs.assign` y `FellingView._rebuild_leftovers` durante 10 segundos reales y medir cuántas veces corren innecesariamente sin que haya terminado ninguna obra ni cambiado ningún cupo.

---

### [F10-05] `PeopleSim._decide(p)`: múltiples recorridos $O(N)$ y $O(S)$ sin caché por cuadro dentro del bucle de personas ($O(N^2)$ en picos)

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Bucle sobre toda la gente adentro de otro bucle sobre toda la gente
- **Archivo y líneas:** `src/people/people_sim.gd:267, 1667-1676, 1704, 2719-2732, 2896-2918, 2999-3009, 3581-3596`

```gdscript
# src/people/people_sim.gd:1667-1676, 1704
func _decide(p: Person) -> void:
	if people.get_person(p.id) == null: return
	_drop(p)
	var fallen := fallen_people()   # O(N) sin caché por cuadro
	var d := Decider.choose(p, {"hour": Clock.hour, "camp": camp, "from": p.position, "taken": _taken_near(p),   # O(N) por decisión
		"stocks": stocks, "water": water + sites.water_points() if sites else water,   # O(S) + copia de Array por decisión
		"tent": tent_of(p), "bed": bed_name(p), "harvest": harvest, "sites": sites, "fields": fields, "roads": roads, "oxen": oxen,
		"ox_hold": _ox_hold() if Decider.is_laborer(p, Clock.day) else {},   # se invalida en la línea 1704
		...
		"fallen": fallen, "rescues": _rescues_for(p) if not fallen.is_empty() else {}, ...})   # O(N) por decisión si hay caídos
...
	if not d.get("reserve_haul", []).is_empty() or d.get("reserve_ox", -1) >= 0: _hold_frame = -1
```

```gdscript
# src/people/people_sim.gd:2999-3009
func _taken_near(p: Person) -> Array:
	var out: Array = []
	for o in people.all():
		if o == p or o.out_of_reach() or o.carried_by >= 0 or absf(o.position.x - p.position.x) > 40.0 or absf(o.position.z - p.position.z) > 40.0: continue
		...
```

- **Qué falla (escenario concreto):**
  Mientras `_coatless()` (`people_sim.gd:2488-2501`) sí se cachea por cuadro (`_coatless_frame == frame`), varias entradas armadas en `_decide(p)` se recalculan desde cero para **cada persona que decide en el mismo cuadro**:
  - `fallen_people()` (`2732`): recorre y filtra todo `people.all()` en cada decisión, aunque nadie haya caído.
  - `_taken_near(p)` (`2999`): recorre todo `people.all()` para cada persona que decide.
  - `water + sites.water_points()`: recorre `sites.sites` (`O(S)`) y asigna un nuevo `Array` en cada decisión.
  - `_rescues_for(p)` (`2713-2729`): en cuanto hay 1 persona caída, recorre todo `people.all()` en **cada decisión de cada aldeano**.
  - `manta_of(p)` (`2896-2918`): si un aldeano sin casa aún no tiene manta asignada (o tras un cerco/carga), recorre `people.all()` y `mantas × lying`.
  - `_ox_hold()` (`1704, 3581-3596`): se cachea por cuadro, pero **cada vez que cualquier peón reserva un acarreo**, la línea `1704` resetea `_hold_frame = -1`, obligando al siguiente peón que decide en el mismo cuadro a recorrer de nuevo `people.all()` + `oxen.hold(sites, stocks, boyeros)` (`O(N + S · P)`).
  - **Escalado:** Al amanecer (`hour == DAWN`), al atardecer (`DUSK`), al aparecer una obra nueva (`_rethink_idle(people.all()...)`, línea `234`) o al callarse la campana, decenas o cientos de aldeanos deciden en **1–2 cuadros**:
    - **100 personas:** `~100` decisiones en el mismo cuadro → `~20 000` iteraciones de `people.all()` + `100` copias de `water_points` + decenas de recálculos de `_ox_hold()`.
    - **300 personas:** `~250–300` decisiones en el mismo cuadro → **`~180 000` iteraciones de `people.all()`** (o **`~270 000`** si hay 1 herido caído) + `300 × 140 = 42 000` iteraciones en `water_points()` + hasta decenas de recálculos completos de `oxen.hold(...)`, todo en un único cuadro.

- **Cómo comprobarlo:**
  Sonda con 100 y 300 personas en el instante del amanecer (`Clock.hour = 6.0`) o tras poner una obra nueva (`_rethink_idle` a todos): medir `stats.step_us` máximo de ese cuadro y el número de llamadas a `_taken_near`, `fallen_people`, `sites.water_points` y `oxen.hold`.

---

### [F10-06] `WildlifeRun.tick`: bucle $O(A \cdot N)$ en **todos** los cuadros solo para evaluar el LOD `_near()`

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Bucle sobre toda la gente adentro del bucle de animales en cada cuadro
- **Archivo y líneas:** `src/work/wildlife_run.gd:97-142, 198-207, 416, 662`

```gdscript
# src/work/wildlife_run.gd:97-125
func tick(delta: float) -> void:
	_frame += 1
	wildlife.new_day(Clock.day)
	for r in queue.process(PATH_BUDGET_US, people_sim.query, _frame, 8):
		_give_path(int(r[0]), r[1])
	var cam := camera.global_position if camera else Vector3.INF
	var folks := _folks()
	for id in wildlife.animals.keys():
		var a: Dictionary = wildlife.animals[id]
		var b := _body(id)
		var near := _near(a.pos, cam, folks)
		var dt: float = b.lod.take(delta, _frame, 1 if near else LOD_EVERY)
		for s in SimStep.split(dt):
			_step(a, b, s, folks)
...
func _near(pos: Vector3, cam: Vector3, folks: Array) -> bool:
	if cam != Vector3.INF and Vector2(cam.x - pos.x, cam.z - pos.z).length() < LOD_NEAR * 1.5: return true
	for p in folks:
		if Vector2(p.position.x - pos.x, p.position.z - pos.z).length() < LOD_NEAR: return true
	return false
```

- **Qué falla (escenario concreto):**
  El LOD de animales (`LOD_EVERY = 4`) existe para ahorrar trabajo cuando un animal está lejos de la cámara y de la gente, pero la función `_near(a.pos, cam, folks)` que decide si aplicar LOD se ejecuta **en todos los cuadros para todos los animales**, recorriendo todos los aldeanos exteriores `folks` (`Vector2.length()` con `sqrt`). En particular, justamente los animales **lejanos** (los que deberían ser baratos) recorren la lista completa de `folks` sin encontrar a nadie cerca y terminan siendo los más caros en `_near()`.
  Además, cuando `b.think <= 0` (`THINK_S = 0,4 s` de juego → cada `4,8` cuadros a `×5` de día, cada `2,1` cuadros a `×5` de noche), `_think` (`nearest`), `_think_wolf` (`416`) y `_think_boar` (`662`) vuelven a recorrer todo `folks`.
  - **Con 100 personas y 50 animales:** `5 000` llamadas a `Vector2.length()` **cada cuadro** (`300 000/s` a 60 FPS) solo en `_near()`, más `~1 250–2 500`/cuadro en `_think*`.
  - **Con 300 personas y 50 animales:** **`15 000` llamadas a `Vector2.length()` cada cuadro** (**`900 000/s`** a 60 FPS) solo en `_near()`, más otros `~3 750–7 500`/cuadro en `_think*`.

- **Cómo comprobarlo:**
  Sonda con 300 personas en el campamento y 50 animales lejos de la cámara (`> 135 m`): medir el tiempo de `wildlife_run.tick(0.083)` con `Time.get_ticks_usec()` y observar que el costo crece linealmente con `N × A` incluso cuando ningún animal está cerca de nadie.

---

### [F10-07] `RoadRoutes._shortest` y `PeopleSim._deliver`: Dijkstra $O(V \cdot E \cdot R)$ repetido hasta 9 veces por viaje y hasta 3 consultas de navegación por desplazamiento

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Búsqueda lineal en grafo + caminos pedidos sin necesidad
- **Archivo y líneas:** `src/work/road_routes.gd:85-186`, `src/work/roads.gd:619-622` y `src/people/people_sim.gd:3222-3318`

```gdscript
# src/work/road_routes.gd:88-104, 148-179
	var ins := nearest_entries(roads, a, ENTRIES)   # ENTRIES = 3
	var outs := nearest_entries(roads, b, ENTRIES)  # ENTRIES = 3
	...
	for i in ins:
		for o in outs:
			...
			var l := _shortest(roads, i, o, speed)   # hasta 9 ejecuciones por viaje
...
	while not todo.is_empty():
		var u = todo[0]
		var ui := 0
		for i in todo.size(): ...   # cola de prioridad lineal O(V)
		todo.remove_at(ui)
		...
		for e in edges:   # escanea TODAS las aristas para cada nodo poppeado: O(E)
			...
			var r := roads.get_road(int(e[2]))   # búsqueda lineal O(R) en roads.roads!
			var nd := float(dist[u]) + time_along(r, sa, sb, speed)
```

```gdscript
# src/people/people_sim.gd:3226-3231, 3277-3290, 3315-3318
	var ruta := _road_route(p, st, to)
	if not ruta.is_empty():   # pedido 1: hasta la entrada
		_routes[p.id] = {"key": _key(p), "ruta": ruta, "etapa": 1, "hasta": to}
		_request(p, p.position, ruta.entrada)
...
		# etapa 1 ok → pedido 2: desde la salida hasta el destino
		_request(p, ruta.salida, rt.hasta)
...
	# etapa 2 descartada por still_worth o llegada → pedido 3: directo pos → hasta
	_route_off(p, rt)   # llama a _request(p, p.position, rt.hasta)
```

- **Qué falla (escenario concreto):**
  En una aldea avanzada con una red de `R = 25–40` tramos de camino:
  1. Cada vez que cualquier aldeano inicia un viaje de `≥ 25 m`, `RoadRoutes.best` ejecuta hasta `9` veces `_shortest()`. Cada `_shortest()` reconstruye `edges` desde cero, usa una cola lineal en `todo`, recorre **todas** las aristas en cada nodo (`O(V · E)`) y dentro de ese bucle interno llama a `roads.get_road(id)` (`src/work/roads.gd:619-622`, un bucle `for r in roads:` de largo `R`) más `time_along()` (bucle sobre los tramos del camino). Con `R = 40, V ≈ 30, E ≈ 42`, una sola llamada a `best()` puede realizar hasta **`9 × 30 × 42 × 40 ≈ 450 000`** iteraciones del bucle de `get_road()`.
  2. Luego, el viaje por camino genera **2 pedidos** en `PathQueue` (`pos → entrada` y `salida → destino`) — y **3 pedidos** si la segunda etapa falla `still_worth()` y cae en `_route_off()`. Como cada pedido pasa además por `SafeRoute.route`, que puede hacer varios `nav.find_path` si hay guaridas/revolcaderos en medio, el consumo de `PATH_BUDGET_US = 2000 µs` se duplica o triplica respecto a caminar sin caminos.
  - **Escalado:** A `×5` con **100 personas** (~15–20 inicios de viaje/s real) el costo de red + cola es notable; con **300 personas** (~50–60 inicios de viaje/s real) se dispara a **100–180 pedidos de camino por segundo real**, formando cuello de botella en `PathQueue` (cuya capacidad a `2 ms/cuadro` y `~1 ms/camino` es de ~120 caminos/s) y haciendo crecer el tiempo de espera (`_asked_at`) de los aldeanos.

- **Cómo comprobarlo:**
  Prueba GUT con una grilla de 40 caminos (`Roads`) llamando 50 veces a `RoadRoutes.best(...)` y midiendo `Time.get_ticks_usec()`, más sonda a `×5` con 300 personas y red de caminos observando `stats.camino_descartado` y `queue.max_wait`.

---

### [F10-08] `SitesView._process` ($O(S^2)$), `MourningView` ($O(N \cdot S)$) y `PeopleSim._bell_tick` ($O(N \cdot S)$): búsquedas lineales periódicas aceleradas a `×5` / `×11`

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Bucle anidado con `get_site()` lineal en ticks frecuentes
- **Archivo y líneas:** `src/world/sites_view.gd:74-111`, `src/world/mourning_view.gd:30-47` y `src/people/people_sim.gd:195-198, 2259-2314, 2521-2541`

```gdscript
# src/world/sites_view.gd:74-76, 97-100
	_cold_t -= delta
	if _cold_t > 0.0 or _cold == null: return
	_cold_t = 0.5
...
	for id in _nodes:
		var e: Dictionary = _nodes[id]
		var s := sites.get_site(id)   # búsqueda lineal O(S) dentro de bucle de S nodos → O(S²)
```

```gdscript
# src/world/mourning_view.gd:30-38
static func mourning_houses(list: Array, ppl: Array) -> Array:
	var out: Array = []
	for p in ppl:
		if p.grief.is_empty() or p.home < 0 or p.home in out: continue
		for s in list:
			if int(s.id) == p.home and String(s.estado) == "lista" and Sites.BUILDINGS[s.tipo].has("camas"):
				out.append(p.home)
				break
	return out
```

```gdscript
# src/people/people_sim.gd:195-198, 2283, 2293, 2525
	_bell_t += delta
	if _bell_t >= 0.25:   # 20×/s reales a ×5, 44×/s de noche
		_bell_t = 0.0
		_bell_tick()
...
	for q in people.all():   # 2293
		...
		_shelter_from_bell(q, bell)   # recorre sites.sites (2525) por cada persona
```

- **Qué falla (escenario concreto):**
  1. **`SitesView._process`:** cada `0,5 s` de juego (**10×/s reales a `×5` de día, 22×/s de noche**), itera todos los `id` de `_nodes` (`S` obras) llamando a `sites.get_site(id)` (escaneo lineal $O(S)$) en cada iteración → **$O(S^2)$**. Además, en las líneas `88-93` redimensiona `mm.instance_count = cold_shown.size() + tear_shown.size()` en cada tick aunque el conteo no haya cambiado, y vuelve a llamar a `sites.get_site(all[i])`.
     - **100 personas (`S ≈ 50`):** `~2 500` iteraciones × `10–22/s`.
     - **300 personas (`S ≈ 140`):** **`~19 600` iteraciones × `10–22/s`** (`200 000–430 000` iteraciones/s) solo para localizar los diccionarios de obra que ya existen en `sites.sites`.
  2. **`MourningView.mourning_houses`:** cada `0,5 s` de juego (`10–22×/s` a `×5`), para cada persona con luto escanea linealmente `sites.sites` (`O(N · S)`); tras una epidemia o ataque con decenas de deudos y `S = 140`, hace hasta decenas de miles de comparaciones por segundo (en lugar de indexar `sites` por `id` o actualizar solo al cambiar el duelo).
  3. **`PeopleSim._bell_tick`:** cada `0,25 s` de juego (**20×/s reales a `×5`**, **44×/s de noche**), mientras la campana suena recorre `people.all()` dos veces (`2283` y `2293`), y el cuadro en que empieza a sonar llama a `_shelter_from_bell(q, bell)` para los `N` aldeanos, escaneando `sites.sites` para cada uno (`300 × 140 = 42 000` iteraciones + `300` planes nuevos y `300` pedidos simultáneos de camino en `PathQueue`).

- **Cómo comprobarlo:**
  Sonda con 300 personas y 140 edificios a `×5`: medir `SitesView._process`, `MourningView.refresh` (con duelo activo) y `_bell_tick` al tocar la campana con `Time.get_ticks_usec()`.

---

### [F10-09] `HealthBars._process` y `WallsView._process`: trabajo innecesario a 60 FPS / alta frecuencia

- **Severidad:** Baja
- **Certeza:** Seguro
- **Clase de error:** Trabajo redundante por cuadro
- **Archivo y líneas:** `src/people/health_bars.gd:54-80` y `src/world/walls_view.gd:117-137`

```gdscript
# src/people/health_bars.gd:54-80
func _process(_delta: float) -> void:
	if people == null: return
	var list: Array = people.all()
	var n := 0
	for p in list:
		if visible_for(p.combat_left, mode) and not p.hidden(): n += 1
	var mm := multimesh
	if mm.instance_count < n:
		mm.instance_count = ((n + 63) / 64) * 64
	if _buf.size() != mm.instance_count * 16: _buf.resize(mm.instance_count * 16)
	var o := 0
	var day := float(Clock.day)
	for p in list:
		if not visible_for(p.combat_left, mode) or p.hidden(): continue
		...
	mm.buffer = _buf
	mm.visible_instance_count = n
	shown = n
```

```gdscript
# src/world/walls_view.gd:117-137
func _process(delta: float) -> void:
	_look -= delta
	var look := _look <= 0.0
	if look: _look = LOOK_S   # 0,15 s de juego → 33×/s a ×5, 74×/s de noche
	for id in _roots:
		var e: Dictionary = _roots[id]
		if (e.hojas as Array).is_empty(): continue
		if look:
			var s := sites.get_site(int(id))   # O(S)
			e.quiere = 1.0 if not s.is_empty() and _someone_near((s.a as Vector3).lerp(s.b, 0.5)) else 0.0   # O(N)
```

- **Qué falla (escenario concreto):**
  1. En `HealthBars._process`, incluso en el modo por defecto (`COMBAT`) cuando **ningún aldeano está en combate (`n == 0`)** o en modo `NONE`, el código recorre `people.all()` dos veces por cuadro (60 FPS) y **asigna `mm.buffer = _buf` en cada cuadro**, reenviando todo el buffer a la GPU aunque `visible_instance_count` siga siendo `0` (con 300 personas y un buffer crecido a 320 slots tras pulsar F3, sube `20 KB` por cuadro innecesariamente).
  2. En `WallsView._process`, `LOOK_S = 0,15 s` está en tiempo de juego (`delta`), por lo que a `×5` corre **33 veces por segundo real de día y 74 veces por segundo real de noche**. Con 10 portones y 300 personas, realiza `3 000` `Vector2.length()` × `33–74/s` (`100 000–220 000` comprobaciones por segundo) más `10 × S` búsquedas lineales en `sites.get_site()` solo para animar la apertura visual de las hojas de los portones.

- **Cómo comprobarlo:**
  Comprobar en `HealthBars._process` con `mode = NONE` o nadie en combate que la línea 78 (`mm.buffer = _buf`) se ejecuta en cada cuadro; y en `WallsView._process` a `×5` de noche con 10 portones y 300 personas, contar las llamadas a `_someone_near` por segundo real.

---

## Lo que se revisó y estaba bien

- **`PeopleView._process` (`src/people/people_view.gd:191-287, 1518-1555`):** arquitectura bien optimizada para 300+ personas: pool de hasta `NEAR_MAX = 24` esqueletos cercanos, `MultiMesh` con animaciones horneadas (`BoneBake`) y buffers reutilizados (`_bufs`) para los lejanos, caché diario de modelo/aspecto/escala (`st.day != day`), caché de altura del suelo con hint de triángulo (`terrain.facets.height_hint`) solo si el aldeano se movió `> 0,005 m`. (Solo sufre cuando `people.changed` dispara `rebuild()`, reportado en F10-03.)
- **`PeopleSim.step` — necesidades y LOD (`src/people/people_sim.gd:267-290, 399-421`):** el bucle principal es $O(N)$ limpio, las necesidades se agrupan en `NEED_STEP = 0,5 s`, los lejanos (`> 90 m`) piensan cada `FAR_EVERY = 8` cuadros escalonados por `slot` (`SimStep.due`) mientras caminan suave cada cuadro, y `_coatless()` + `_path_zones()` están bien cacheados una vez por cuadro.
- **`PathQueue` (`src/nav/path_queue.gd`):** presupuesto real por microsegundos (`PATH_BUDGET_US = 2000 µs`), deduplicación por `id` en `_pending` y compensación de espera (`_path_credit`). Funciona muy bien salvo cuando lo desbordan tormentas de cancelación global (F10-02 y F10-03) o la multiplicación de pedidos por caminos (F10-07).
- **`NavBuilder` (`src/nav/nav_builder.gd:380-411`):** agrupa obstáculos por tesela con `REBAKE_DELAY` y rehornea en hilo asíncrono (`bake_from_source_geometry_data_async`), evitando bloquear el hilo principal en partidas normales.
- **`OxenRun._process` (`src/work/oxen_run.gd:185-256`):** la cantidad de bueyes es pequeña y acotada (pocos por aldea); el recorrido es $O(\text{bueyes})$ sin bucles sobre toda la población.
- **`CampView._process` (`src/world/camp_view.gd:140-171`) y `CradlesView._process` (`src/world/cradles_view.gd:25-53`):** ambos tienen temporizadores (`ROT_TICK = 0,5 s`, `_manta_t = 1,0 s`, `EVERY = 0,5 s`) y trabajo acotado a pilas pudribles / casas con bebés.
- **Bucles de decisión:** los casos revisados en `PeopleSim._run` y `_far_step` ya cuentan con `guard < 8`, pausa `FAR_PAUSE_S = 15,0 s` cuando un camino no llega, y los arreglos de fases anteriores (no se detectaron bucles infinitos de decisión nuevos en Fase 10).
