# Auditoría de código — FASE 4: Guardar y cargar

Rama: `reinicio` (árbol de trabajo actual, sin modificar archivos del proyecto).
Alcance: `src/core/save_flow.gd`, `src/core/save_game.gd`, `src/core/save_store.gd`, `src/main/main.gd` (registro en `partidas.add`, orden de restauración y `restore_*`), y todos los `save_state` / `load_state` y sistemas con estado en memoria de `src/`.
Nota: no se repite ninguno de los 10 hallazgos ya corregidos de `revision_gemini.md` (los parientes nuevos que siguen presentes en el código actual sí se informan).

---

## Resumen de hallazgos

| # | Gravedad | Estado | Clase de error | Título |
|---|---|---|---|---|
| 1 | **Alta** | Seguro | Orden de carga / Estado que se pierde | `ArrivalsRun._process` corre antes de que la malla termine de hornearse y borra `arrivals.pending`, perdiendo la familia que venía en bote |
| 2 | **Media** | Seguro | Estado que no se guarda (`Plan.sanitize`) | `Plan.sanitize` descarta `"pila"` del paso `"dejar"`: al cargar, el mercader de `"paños"` devuelve la ropa al taller en vez de dejarla en su puesto |
| 3 | **Media** | Seguro | Estado que no se guarda (`Plan.sanitize`) | `Plan.sanitize` descarta `"casa"` del paso `"reposar"`: un rescatado acostado en una casa ajena con fuego se congela al cargar |
| 4 | **Media** | Seguro | Estado que no se guarda | `WildlifeRun._bodies` reinicia el estado de toda la fauna al cargar: un lobo herido que huía se echa en medio de la aldea durante días y los combates/cargas se cortan |
| 5 | **Media** | Seguro | Estado que no se guarda (reservas) | Las reservas en camino (`sites._incoming`, entregas a casas, `harvest._held`, `fields._strips`, `roads._incoming`, `oxen` pedidos) no se rearman al cargar y duplican viajes |
| 6 | **Baja** | Seguro | Orden de inicialización al cargar | `sites_view.stocks` y `stocks.changed` se conectan después de `partidas.restore`: los puestos de `"paños"` se dibujan vacíos al cargar |
| 7 | **Baja** | Seguro | Estado que no se guarda (`restore_mantas`) | `restore_mantas()` solo anota a quienes están acostados o yendo a la manta: al cargar de día, las mantas del campamento desaparecen hasta que vuelvan a decidir |
| 8 | **Baja** | Seguro | Estado que no se guarda | Al cargar con la campana sonando y sin terminar de tocar, se pierde `s["tocador"]` y `_bell_since`: reinicia los 14 s de toque o manda un segundo tocador |
| 9 | **Baja** | Seguro | Estado que no se guarda | Dos pérdidas puntuales al cargar: `Plan.sanitize` descarta `"fuego"` de `"guardar"` y `Stocks.load_state` descarta las gavillas podridas de `_rot_news` |

---

## Hallazgos detallados

### 1. `ArrivalsRun._process` corre antes de hornear la navegación y borra `arrivals.pending`, perdiendo la familia en camino

- **Archivo y líneas:**
  - `src/people/arrivals_run.gd:62-75, 101-109`
  - `src/main/main.gd:353-356, 397-400, 649-657, 887-890`
  - `src/core/clock.gd:70-75`
- **Código citado:**
```gdscript
# src/people/arrivals_run.gd:62-75
func landing() -> Dictionary:
	if not _landing_done:
		_landing = Arrivals.landing(terrain, people_sim.camp, _reachable)
		_landing_done = not _landing.is_empty()   # vacía se vuelve a buscar (la malla de caminos recién cargada todavía no llega)
	return _landing

func _reachable(beach: Vector3) -> bool:
	var path: PackedVector3Array = people_sim.query.call(people_sim.camp, beach)
	if path.is_empty(): return false
```
```gdscript
# src/people/arrivals_run.gd:101-109
func _process(_delta: float) -> void:
	if arrivals == null or arrivals.pending.is_empty() or boats_view.sailing() or not Clock.running: return
	var due := float(arrivals.pending.day) + (Arrivals.ARRIVE_HOUR - Arrivals.SAIL_S / GameClock.SECONDS_PER_DAY_HOUR) / 24.0
	if float(Clock.day) + Clock.hour / 24.0 < due: return
	var l := landing()
	if l.is_empty():   # sin playa (no debería pasar: no se avisa sin ella)
		arrivals.pending = {}
		return
	boats_view.sail(l.sea, shore(l), Arrivals.SAIL_S)
```
```gdscript
# src/core/clock.gd:70-75
func load_state(d: Dictionary) -> void:
	...
	running = true
```
```gdscript
# src/main/main.gd:887-890
	if _nav_baked and nav_has_mesh_at(Game.terrain.spawn):
		_nav_baked = false
		people_sim.running = true   # la gente camina recién con la malla en el mapa
		Events.world_ready.emit()
```
- **Qué falla (escenario concreto):**
  El día N a las 09:00 se anuncia un bote para el día siguiente (`arrivals.pending = {"day": N + 1, "size": 3, "seed": ...}` y `arrivals.last_season = season_n`). Al día siguiente entre las 08:45 (`10.0 - 25/20 = 8.75`) y las 10:00 —mientras el bote está por salir o navegando hacia la playa, incluso con el juego en pausa— el jugador guarda con F5 y recarga con F9. Al recargar, `Clock.load_state` deja `Clock.running = true` mientras `NavBuilder.build` hornea la malla en hilos aparte (`people_sim.running` todavía es `false`). En el primer cuadro, a diferencia de `OxenRun._process` (`186`) y `WildlifeRun._process` (`93`), `ArrivalsRun._process` **no espera** `people_sim.running`: calcula `due <= ahora`, llama a `landing()`, `_reachable()` pregunta un camino sobre una malla todavía vacía y devuelve `false` para todas las playas, `landing()` devuelve `{}` y la línea 107 ejecuta `arrivals.pending = {}`. La familia anunciada desaparece para siempre sin aviso, y como `arrivals.last_season` ya quedó marcado para esa estación, no vuelve a llegar nadie en toda la estación.
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Alta** (se pierde permanentemente una llegada de población anunciada y toda la cuota de la estación al cargar entre las 08:45 y las 10:00 del día de llegada).
- **Clase de error:** Orden de carga / estado que se pierde.
- **Cómo se comprobaría:** Prueba GUT que instancie `ArrivalsRun` con `people_sim.running = false` y un `query` que devuelva `PackedVector3Array()` (malla sin hornear), `Clock.day = 10`, `Clock.hour = 9.0`, `Clock.running = true` y `arrivals.pending = {"day": 10, "size": 3, "seed": 7}`, llame `arrivals_run._process(0.016)` y compruebe que `arrivals.pending` quedó vacío (`{}`) antes de que `people_sim.running` pase a `true`.

---

### 2. `Plan.sanitize` descarta `"pila"` del paso `"dejar"`: al cargar, el mercader de `"paños"` devuelve la ropa al taller en vez de dejarla en su puesto

- **Archivo y líneas:**
  - `src/people/plan.gd:129-132, 383`
  - `src/people/decider.gd:699, 706, 720`
  - `src/people/people_sim.gd:951-952`
  - `src/main/main.gd:229`
  - `src/people/stocks.gd:199-224`
- **Código citado:**
```gdscript
# src/people/plan.gd:129-132
static func drop(look_at: Vector3, what: String, pile: int = -1) -> Dictionary:
	var st := {"k": "dejar", "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if pile >= 0: st["pila"] = pile
	return st
```
```gdscript
# src/people/plan.gd:383
			"dejar": out.append(drop(face, SaveGame.text(st, "que", "deja lo que trae")))
```
```gdscript
# src/people/decider.gd:718-720
				return [Plan.go_to(src.uso, "va a buscar %s para el puesto" % item), Plan.take(int(stall_fill.fuente), src.centro, "carga %s" % item, int(stall_fill.n)),
					Plan.go_to(dst.uso, "lleva %s al puesto" % item),
					Plan.drop(dst.centro, "acomoda %s en el puesto" % item, int(stall_fill.destino))]
```
```gdscript
# src/people/people_sim.gd:951-952
			var to_pile := SaveGame.whole(st, "pila", -1)   # la del almacén o el granero (5.35); deposit_at cae en la más cerca si no es de lo que lleva
			if p.carry != "" and stocks and stocks.deposit_at(to_pile if to_pile >= 0 and to_pile < stocks.piles.size() and String(stocks.piles[to_pile].tipo) == p.carry else stocks.drop_pile(p.carry, p.position, false), p.carry, p.carry_n):
```
```gdscript
# src/main/main.gd:229
	stocks.drop_skip = func(owner: int) -> bool: return sites.get_site(owner).has("mercado_de")   # las pilas de un puesto las llena su mercader (5.51, el revisor)
```
- **Qué falla (escenario concreto):**
  El mercader de un puesto de `"paños"` retira abrigos, ropa o zapatos de la curtiduría/sastrería/zapatería y camina hacia su puesto con `Plan.drop(..., int(stall_fill.destino))`. El jugador guarda y recarga en ese viaje. `Person.load_state` pasa el plan por `Plan.sanitize`, que en la línea 383 **no copia `"pila"`** (`pile` queda en `-1`). Al llegar al puesto, `people_sim.gd:952` ve `to_pile == -1` y cae en `stocks.drop_pile(p.carry, p.position, false)`. Como `stocks.drop_skip` devuelve `true` para todos los puestos del mercado (`main.gd:229`), `drop_pile` ignora la pila del puesto que tiene delante y elige la pila del taller o almacén (`any`). El mercader ejecuta `"acomoda abrigo en el puesto"` parado frente al mostrador, pero los abrigos reaparecen en la curtiduría o el almacén a 100 m. Lo mismo afecta a un almacenero/granero (`decider.gd:699, 706`) si alguna otra pila del mismo tipo está más cerca del punto donde se paró (además, al igual que `"tomar"`, si los índices de pila se corrieron por demoler una obra o terminar depósitos fuera de orden, conservar `"pila"` solo funcionaría si además se verifica `mx/mz`).
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Media** (el viaje del mercader queda anulado al cargar y la ropa vuelve a la pila de origen en lugar de entrar al puesto).
- **Clase de error:** Estado que no se guarda (`Plan.sanitize`).
- **Cómo se comprobaría:** Prueba GUT que haga `var raw := [Plan.drop(Vector3(10, 0, 10), "acomoda abrigo en el puesto", 12)]`, pase por `Plan.sanitize(raw)` y compruebe que el paso resultante perdió la clave `"pila"`, y que al ejecutarlo en `PeopleSim` con `stocks.drop_skip` activo sobre el puesto deposita el abrigo en la pila de la curtiduría en lugar de la del puesto.

---

### 3. `Plan.sanitize` descarta `"casa"` del paso `"reposar"`: un rescatado acostado en una casa ajena con fuego pierde su abrigo al cargar

- **Archivo y líneas:**
  - `src/people/people_sim.gd:1194-1198, 2874-2877`
  - `src/people/plan.gd:406-412`
- **Código citado:**
```gdscript
# src/people/people_sim.gd:1194-1198
			else:
				var lay := Plan.rest(REST_S, "repone sus heridas en " + (bed_name(who) if hut_id < 0 or hut_id == who.home or hut.is_empty() else Sites.named(String(hut.tipo))))
				if hut_id < 0: lay["raso"] = true   # sin casa: en su manta, a la vista (8-dic)
				else: lay["casa"] = hut_id   # la casa donde lo acostaron (shelter_of: su abrigo es el de esa)
				_set_plan(who, [lay])
```
```gdscript
# src/people/plan.gd:406-412
			"reposar":
				var lay := rest(SaveGame.num(st, "s", 60.0), SaveGame.text(st, "que", "repone sus heridas"))
				if st.get("raso", false) == true: lay["raso"] = true
				if st.has("mx"):
					lay["mx"] = face.x
					lay["mz"] = face.z
				out.append(lay)
```
```gdscript
# src/people/people_sim.gd:2874-2877
	var cur := p.current_step()
	var here: Dictionary = sites.get_site(SaveGame.whole(cur, "casa", -1)) if sites and cur.has("casa") else {}
	var home: Dictionary = here if not here.is_empty() and Sites.is_home(here) else _home_of(p)
	return {"lugar": "carpa" if home.is_empty() else ("casa" if Sites.heat_of(home) > 0.0 else "casa_fria"), "casa": home}
```
- **Qué falla (escenario concreto):**
  En invierno, un aldeano sin casa (`p.home == -1`) —o cuya propia choza está sin leña— cae herido y un compañero lo rescata y lo acuesta en la choza con fuego más cercana (`hut_id`). El paso `"acostar"` arma `lay["casa"] = hut_id` para que `shelter_of(who)` use el fuego de esa choza. Si el jugador guarda y recarga mientras el herido sigue en `"reposar"`, `Plan.sanitize` (`plan.gd:406-412`) **descarta `"casa"`**. Tras cargar, `shelter_of(p)` encuentra `cur.has("casa") == false`, cae en `_home_of(p)` (`{}` si no tiene casa, o su propia choza fría) y le asigna `"carpa"` o `"casa_fria"`, haciendo que pierda calor y pueda resfriarse o morir de frío mientras está acostado adentro de una choza encendida.
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Media** (regresión directa del arreglo de `shelter_of` al pasar por guardar/cargar; en invierno puede matar o enfermar al herido rescatado).
- **Clase de error:** Estado que no se guarda (`Plan.sanitize`).
- **Cómo se comprobaría:** Prueba GUT que cree un `Person` con `home = -1` y `plan = [{"k": "reposar", "s": 60.0, "que": "repone sus heridas en la choza", "casa": 5}]`, haga `save_state()` → `load_state()`, y compruebe que `p.current_step().has("casa")` es `false` y `people_sim.shelter_of(p).lugar` devuelve `"carpa"` en vez de `"casa"`.

---

### 4. `WildlifeRun._bodies` no se guarda: un lobo herido que huía se echa en medio de la aldea durante días y los combates/cargas se cortan al cargar

- **Archivo y líneas:**
  - `src/work/wildlife_run.gd:41, 82-90, 370-375, 420-423, 620-624`
  - `src/people/people_sim.gd:1959, 2707`
- **Código citado:**
```gdscript
# src/work/wildlife_run.gd:82-90
func _body(id: int) -> Dictionary:
	if not _bodies.has(id):
		var a: Dictionary = wildlife.animals.get(id, {})
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([wildlife.seed, id, "cuerpo"])
		_bodies[id] = {"yaw": float(a.get("yaw", 0.0)), "v": 0.0, "w": 0.0, "estado": {"lobo": "echado", "jabali": "hoza"}.get(String(a.get("especie", "")), "pasta"), "t": 0.0,
			"wait": rng.randf_range(GRAZE.x, GRAZE.y) * 0.5, "dest": Vector3.INF, "pts": PackedVector3Array(), "s": 0.0,
			"mira": -1, "think": rng.randf() * THINK_S, "lod": SimStep.Lod.new(id), "rng": rng, "de": Vector3.INF}
	return _bodies[id]
```
```gdscript
# src/work/wildlife_run.gd:373-375
	if float(a.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE and est in ["echado", "quieto"]:
		if float(b.t) >= float(b.wait) and est == "quieto": _enter(b, "echado")
		return   # herido, descansa junto a la guarida: ni ronda ni ataca hasta reponerse
```
```gdscript
# src/people/people_sim.gd:1959, 2707
	var close: bool = String(a.especie) == "jabali" and d < Hunting.CLOSE_M and wildlife_run != null and wildlife_run.state(id) == "carga"
...
	if p.step_t > 4.0 and not (wildlife_run and wildlife_run.hunted(p.id)):   # ya no lo atacan: vuelve a lo suyo
		_next(p)
```
- **Qué falla (escenario concreto):**
  `Wildlife.save_state` guarda `pos`, `yaw` y `vida` de cada animal, pero `WildlifeRun._bodies` (donde viven `estado`, `mira`, `provocado`, `dest`) no se guarda ni se restaura. Al recargar una partida:
  1. **Lobo herido echado en la aldea:** si un lobo con `vida <= Fight.WOLF_FLEE` (15) estaba huyendo (`"huye"`) desde la aldea hacia su guarida, al cargar `_body(id)` lo pone en `"echado"` en su posición guardada (en medio de la aldea). En `_think_wolf`, la guarda de las líneas 373-375 devuelve antes de comprobar `_flat(a.pos, den) > LAIR_M * 2.0` (`422`), asumiendo que un lobo herido en `"echado"` está junto a su guarida. El lobo queda echado en la aldea curándose a `WOLF_HEAL = 0.004/s` (si tenía 10 de vida, tarda 1250 s de juego ≈ **2,6 días** en pasar `WOLF_FLEE`), tras lo cual se levanta y vuelve a acechar/atacar desde ahí.
  2. **Combate y carga cortados:** si se guarda durante una pelea (`"pelear"`, `step_t > 4.0`) o mientras un jabalí provocado carga contra un cazador (`"carga"`, `provocado = true`), al cargar el animal vuelve a `"echado"`/`"hoza"` con `mira = -1`: el aldeano abandona `"pelear"` porque `wildlife_run.hunted(p.id)` devuelve `false`, y el cazador pierde el modo `close` (`1959`) contra el jabalí.
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Media** (comportamiento incoherente y visible al cargar durante una incursión o cacería: lobo herido acostado días en la aldea sin volver a la guarida).
- **Clase de error:** Estado que no se guarda.
- **Cómo se comprobaría:** Prueba GUT que coloque un lobo con `vida = 10.0` a 60 m de su guarida (en la aldea), cree un `WildlifeRun` nuevo (como al cargar), corra varios `tick(0.5)` y compruebe que el lobo permanece en `state(id) == "echado"` en la aldea sin pedir camino `"huye"` ni `"vuelve"` hacia su guarida.

---

### 5. Las reservas en camino no se rearman al cargar: guardar a mitad de un acarreo (buey, carretilla, casa, granero, camino, campo o tala) duplica viajes

- **Archivo y líneas:**
  - `src/work/sites.gd:2217-2232`
  - `src/world/harvest.gd:351-352`
  - `src/work/fields.gd:231`
  - `src/work/roads.gd:1012-1015`
  - `src/work/oxen.gd:270`
  - `src/people/people_sim.gd:151-152, 3409-3422`
- **Código citado:**
```gdscript
# src/work/sites.gd:2217-2232
	_incoming.clear()
	_haulers.clear()
	barrows.clear()
	_firewood_coming.clear()
	_heat_coming.clear()
	_firewood_carriers.clear()
	_rakers.clear()
	_food_coming.clear()
	_food_carriers.clear()
	_pantry_held.clear()
	_water_held.clear()
	_water_coming.clear()
	_water_carriers.clear()
	_granary_carriers.clear()
	_builders.clear()
	_building.clear()
```
```gdscript
# src/people/people_sim.gd:3409-3422
func _sync_barrows() -> void:
	_barrows_synced = true
	for p in people.all():
		if p.barrow < 0 or sites.barrows.holding(p.id) == p.barrow: continue
		var bs := sites.get_site(p.barrow)
		if bs.is_empty() or not sites.barrows.take(bs, p.id): p.barrow = -1

func _sync_oxen() -> void:
	_oxen_synced = true
	for p in people.all():
		if p.ox < 0 or oxen.led_by(p.id) == p.ox: continue
		if not oxen.take(p.ox, p.id): p.ox = -1
```
- **Qué falla (escenario concreto):**
  Al cargar una partida, `PeopleSim` rearma únicamente quién empuja una carretilla (`_sync_barrows`), quién lleva un buey con el yugo (`_sync_oxen`), los entierros cavándose (`restore_burials`), las presas/heridos al hombro (`restore_hunts`) y las mantas ocupadas (`restore_mantas`). Ninguna reserva de materiales en tránsito ni de trabajo reservado se rearma a partir de los planes cargados:
  - **Buey cargado / acarreo de obra (`sites._incoming`):** un boyero arrastra 8 troncos con su buey hacia una obra que pide 8 (`p.ox = 1`, `p.carry = "madera"`, `p.carry_n = 8`, paso `"ir"` → `"entregar"`). Al cargar, `_incoming` está vacío, así que `sites.missing(id, "madera")` vuelve a devolver `8`. De inmediato, los peones libres (o el otro boyero) salen a acarrear 8 troncos más a la misma obra. Cuando el segundo grupo llega (o el boyero llega tarde), `deliver` falla o sobra y el excedente se devuelve con `put_back` (no se pierde material, pero se desperdician viajes largos y tiempo de buey/peones).
  - **Entregas a casas y puestos (`_firewood_coming`, `_heat_coming`, `_food_coming`, `_water_coming`, `_granary_carriers`):** guardar cuando alguien lleva leña/carbón, comida o agua a una casa o puesto hace que otro vecino (o el mercader) salga con el mismo viaje duplicado; en el caso del agua (`people_sim.gd:855`), el excedente del segundo balde directamente se tira.
  - **Cosecha, campos y caminos (`harvest._held`, `fields._strips`, `roads._held`/`_incoming`, `oxen.claim` / `barrows.claim`):** guardar mientras alguien va caminando a talar un árbol, trabajar una franja de campo, apisonar o llevar piedra a un tramo de camino, o buscar una carretilla/buey hace que otro aldeano elija el mismo objetivo y el segundo falle al llegar (`_fail`). En `sites._builders`, también se puede superar `BUILDERS_MAX` en una obra/demolición.
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Media** (al cargar en medio de obras, acarreos con buey/carretilla o reparto a casas, la aldea duplica viajes y desperdicia jornadas; no corrompe el balance de bienes porque `deliver`/`store_*` devuelven el sobrante con `put_back`, salvo el agua).
- **Clase de error:** Estado que no se guarda.
- **Cómo se comprobaría:** Prueba GUT que coloque una obra pidiendo 8 troncos, un boyero con `p.ox = 1`, `p.carry = "madera"`, `p.carry_n = 8` y plan `[ir(obra), entregar(obra)]`, guarde y cargue `sites` + `people` + `oxen`, corra un `step()`, y compruebe que `sites.missing(obra_id, "madera") == 8` en vez de `0`, haciendo que un peón libre decida `"acarrear"` a la misma obra.

---

### 6. `sites_view.stocks` y la conexión de `stocks.changed` ocurren después de `partidas.restore`: los puestos de `"paños"` se dibujan vacíos al cargar

- **Archivo y líneas:**
  - `src/main/main.gd:290-296, 353-356, 447-451`
  - `src/world/sites_view.gd:35-44, 217-227`
- **Código citado:**
```gdscript
# src/main/main.gd:290-296
	sites_view = SitesView.new()
	sites_view.name = "Obras"
	add_child(sites_view)
	sites_view.harvest = harvest   # el muelle del pescador (11b): antes de cargar, así lo arma con las obras de la partida
	sites_view.terrain = t
	sites_view.setup(sites)
	sites.changed.connect(_on_site_changed)
```
```gdscript
# src/main/main.gd:353-356
	if not pending.is_empty():
		_restoring = true
		var r := partidas.restore(pending)
		_restoring = false
```
```gdscript
# src/main/main.gd:447-451
	sites_view.stocks = stocks
	stocks.changed.connect(func(i: int):   # la ropa del puesto de paños se ve según lo que tiene (5.51; el revisor: no se refrescaba)
		if i < 0 or i >= stocks.piles.size(): return
		var o := int(stocks.piles[i].get("obra", -1))
		if o >= 0 and String(sites.get_site(o).get("rubro", "")) == "panos": sites_view.refresh(o))
```
```gdscript
# src/world/sites_view.gd:221-227
		if s.has("rubro") and done:   # el mercado por área (5.51): la leña y el carbón por separado, y la ropa de sus pilas
			shown = {"comida": Sites.pantry_total(s), "leña": int(floor(Sites.firewood_of(s))), "carbon": int(floor(Sites.charcoal_of(s))), "ropa": 0}
			caps["carbon"] = caps.get("leña", 0)
			caps["ropa"] = Market.CLOTHES_CAP * Marketplace.CLOTHES.size()
			if stocks:   # sus pilas (el revisor: la pila más cerca de cada cosa podía ser otra)
				for i in Market.clothes_piles(s, stocks).values(): shown["ropa"] = int(shown["ropa"]) + int(stocks.piles[i].n)
		show_levels(e.niveles, shown, caps)
```
- **Qué falla (escenario concreto):**
  El jugador tiene un mercado con un puesto de `"paños"` lleno de abrigos, ropa y zapatos, guarda la partida y la carga. Durante `partidas.restore(pending)` (`main.gd:355`), `sites.load_state` emite `sites.changed(id)`, lo cual dispara `sites_view.refresh(id)` mientras `sites_view.stocks` todavía es `null` (se asigna recién en la línea 447): los niveles de `"ropa"` se ocultan (`shown["ropa"] = 0`). A continuación `stocks.load_state` carga las cantidades y emite `stocks.changed(i)`, pero el listener de las líneas 448-451 todavía no está conectado. A diferencia del secadero del cazador y la huerta de la curandera (que `sites_view._process` refresca cada 0,5 s), el puesto de mercado solo actualiza `show_levels` dentro de `refresh()`, por lo que el puesto de `"paños"` queda visualmente vacío hasta que alguien agregue o saque ropa de sus pilas.
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Baja** (solo visual; los abrigos siguen existiendo en `stocks.piles` y se pueden tomar).
- **Clase de error:** Orden de inicialización al cargar.
- **Cómo se comprobaría:** Sonda o prueba que guarde una partida con un puesto de `"paños"` con 6 abrigos, la recargue y compruebe que los nodos `Nivel_ropa_*` del puesto quedan `visible == false` tras `world_ready`.

---

### 7. `restore_mantas()` deja sin manta en el suelo a los sin techo que estaban despiertos al cargar

- **Archivo y líneas:**
  - `src/people/people_sim.gd:2751-2775, 2810-2815`
  - `src/world/camp_view.gd:222-231`
- **Código citado:**
```gdscript
# src/people/people_sim.gd:2751-2775
func restore_mantas() -> void:
	_manta.clear()
	if mantas.is_empty(): return
	for q in people.all():   # el acostado: la que tiene debajo (si no hay ninguna debajo, ninguna: no se dibuja una vacía en otro lado)
		if not bool(q.current_step().get("raso", false)): continue
		for k in mantas.size():
			if _flat(q.position, mantas[k]) < 0.8 and not _manta.values().has(k):
				_manta[q.id] = k
				break
	for q in people.all():
		if _manta.has(q.id) or q.step < 0: continue
		...
		if not lies or to == Vector3.INF: continue
		for k in mantas.size():
			if _flat(to, mantas[k]) < 0.5 and not _manta.values().has(k):
				_manta[q.id] = k
				break
```
```gdscript
# src/people/people_sim.gd:2810-2815
func mantas_in_use() -> Array:
	var out: Array = []
	for id in _manta:
		var q := people.get_person(int(id))
		if q != null and (q.home < 0 or bool(q.current_step().get("raso", false))): out.append(int(_manta[id]))
	return out
```
- **Qué falla (escenario concreto):**
  Durante el día 2, los 8 sobrevivientes sin casa ya tuvieron su manta tendida en el campamento (asignada por `manta_of()` la noche anterior, y visible todo el día porque `mantas_in_use()` incluye a todo `id in _manta` con `q.home < 0`). El jugador guarda de día mientras todos están talando, construyendo o comiendo, y recarga. `restore_mantas()` solo mete en `_manta` a quienes están acostados (`raso: true`) o caminando hacia una manta, dejando `_manta == {}`. `CampView.refresh_mantas()` recibe `[]` y **todas las mantas del campamento desaparecen** hasta que cada aldeano termine su plan actual y vuelva a pasar por `_decide()` (que invoca `tent_of` → `manta_of`).
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Baja** (visual: las mantas tendidas del campamento desaparecen al cargar de día y van reapareciendo de a una cuando cada aldeano decide un plan nuevo).
- **Clase de error:** Estado que no se guarda.
- **Cómo se comprobaría:** Prueba GUT con 4 personas con `home = -1` ejecutando un paso `"trabajar"` o `"esperar"` (sin `raso`), llamar `people_sim.restore_mantas()` y comprobar que `people_sim.mantas_in_use()` devuelve `[]` en lugar de 4 mantas.

---

### 8. Al cargar con la campana sonando y sin terminar de tocar, se pierden `s["tocador"]` y `_bell_since`

- **Archivo y líneas:**
  - `src/work/sites.gd:2206, 2359-2361`
  - `src/people/people_sim.gd:2202, 2218-2242, 2464-2468`
- **Código citado:**
```gdscript
# src/work/sites.gd:2359-2361
		if bool(BUILDINGS[tipo].get("campana", false)) and sd.get("suena", false) == true:   # la campana sonando (12c-3): ya tocada, nadie la vuelve a tocar al cargar
			sites[sites.size() - 1]["suena"] = true
			sites[sites.size() - 1]["tocada"] = sd.get("tocada", false) == true
```
```gdscript
# src/people/people_sim.gd:2228-2242
	var ringer: Person = people.get_person(int(s.get("tocador", -1)))
	if ringer != null and not _plan_has(ringer, ["tocar_campana"]): ringer = null
	if ringer == null and not bool(s.get("tocada", false)):   # el adulto libre más cerca corre a la soga (otro, si al de antes lo cortaron)
		var best: Person = null
		var best_d := INF
		for q in people.all():
			if not _can_ring(q): continue
			...
		if best != null:
			s["tocador"] = best.id
			_set_plan(best, [Plan.flee(spot, "corre a tocar la campana"), Plan.ring_bell(bell, s.pos, RING_S, "toca la campana")])
```
```gdscript
# src/people/people_sim.gd:2468
	return not String(q.current_step().get("k", "")) in ["pelear", "caido", "rescatar", "acostar", "curar", "curarse", "refugiarse"] and q.current_step().get("huye", false) != true
```
- **Qué falla (escenario concreto):**
  El jugador toca la campana (`suena = true`, `tocada = false`). Un aldeano A corre a la soga y lleva 8 s de los 14 s de `"tocar_campana"` (o todavía va corriendo con `huye = true`). El jugador guarda y recarga. Como `s["tocador"]` no se guarda, al cargar es `-1`; en el primer `_bell_tick()`, `ringer` es `null` y `tocada` es `false`:
  - Si A ya estaba en `"tocar_campana"`, `_can_ring(A)` devuelve **`true`** (no excluye `"tocar_campana"`) y A es el más cercano (distancia 0): `_bell_tick()` pisa su plan con un nuevo `[flee(spot), ring_bell(..., 14.0)]`, reiniciando los 14 s de toque desde cero.
  - Si A todavía corría hacia la soga (`huye == true`), `_can_ring(A)` devuelve `false` y `_bell_tick()` elige a un **segundo** aldeano B para que también corra a tocar la campana mientras A sigue yendo a lo mismo.
  - Además, `_bell_since` no se guarda y se inicializa a `now` (`2218`), reiniciando el límite de silencio automático `BELL_MAX_H` (4 horas).
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Baja** (solo ocurre si se guarda en los pocos segundos mientras alguien corre o tira de la soga, o al cargar repetidamente con la campana puesta para estirar `BELL_MAX_H`).
- **Clase de error:** Estado que no se guarda.
- **Cómo se comprobaría:** Prueba GUT con una campana en `suena = true, tocada = false` sin `tocador` y un aldeano A en paso `"tocar_campana"` con `step_t = 8.0` (o en `"ir"` con `huye = true` seguido de `"tocar_campana"`), correr `people_sim.step(0.3)` y comprobar que o bien se reinició el `step_t` de A a `0.0` o bien se asignó `"tocar_campana"` a un segundo aldeano B.

---

### 9. Pérdidas menores al cargar: `Plan.sanitize` descarta `"fuego"` de `"guardar"` y `Stocks.load_state` descarta las gavillas podridas de `_rot_news`

- **Archivo y líneas:**
  - `src/people/decider.gd:931` vs `src/people/plan.gd:362` vs `src/people/people_sim.gd:1530-1534`
  - `src/people/stocks.gd:345-347, 484-487`
- **Código citado:**
```gdscript
# src/people/decider.gd:931
			plan[3]["fuego"] = true   # el viaje de combustible (PeopleSim._urgent lo reconocía por "guarda leña" y cortaba el de carbón en bucle: revisión de Gemini, 8-dic)
# src/people/plan.gd:362
			"guardar": out.append(store_home(SaveGame.whole(st, "casa", -1), face, SaveGame.text(st, "que", "guarda leña")))
```
```gdscript
# src/people/stocks.gd:345-347
			if is_food(pile.tipo): spoiled[pile.tipo] = int(spoiled.get(pile.tipo, 0)) + gone
			else: spoiled_items[pile.tipo] = int(spoiled_items.get(pile.tipo, 0)) + gone
			_rot_news[pile.tipo] = int(_rot_news.get(pile.tipo, 0)) + gone
# src/people/stocks.gd:484-487
	var today = d.get("podrido_hoy", {})
	if today is Dictionary:
		for k in today:
			if PeopleBalance.FOODS.has(k): _rot_news[k] = maxi(int(today[k]), 0)
```
- **Qué falla (escenario concreto):**
  1. Para evitar depender del texto `"guarda leña"`, `decider.gd:931` agregó la marca `fuego = true` al paso `"guardar"`. Sin embargo, `Plan.sanitize` (`plan.gd:362`) no preserva `st["fuego"]`; hoy queda disimulado porque `_fuel_trip` (`people_sim.gd:1531-1534`) todavía tiene el respaldo de texto (`begins_with("guarda leña")` / `"guarda carbón"`), pero si algún texto cambia o si se quita el respaldo, cualquier carga durante un viaje de combustible perderá la marca.
  2. Las gavillas (`"gavilla"`, en `PeopleBalance.ITEMS` con `"vida"`) se pudren en las pilas y se anotan en `_rot_news` (`stocks.gd:347`) para el aviso del final del día (`Stocks.rot_words` las nombra usando `Stocks.catalog`). Al guardar y cargar antes de medianoche, `Stocks.load_state` (`487`) filtra `"podrido_hoy"` solo por `PeopleBalance.FOODS.has(k)`, descartando silenciosamente las gavillas podridas del aviso del día.
- **Certero o sospecha:** **Seguro.**
- **Gravedad:** **Baja** (la primera está cubierta hoy por el respaldo de texto; la segunda solo omite las gavillas en el aviso nocturno de podredumbre).
- **Clase de error:** Estado que no se guarda.
- **Cómo se comprobaría:** Prueba GUT que pase `{"k": "guardar", "casa": 1, "fuego": true, "que": "guarda carbón en su choza"}` por `Plan.sanitize` y compruebe que `fuego` desaparece; y prueba que pudra una gavilla en `Stocks`, haga `save_state()` → `load_state()`, y compruebe que `take_rot_news()` devuelve `{}` en vez de `{"gavilla": 1}`.

---

## Tabla completa de variables de estado

### Sistemas registrados en `partidas.add` (en su orden de carga)

| Sistema / archivo | Variable | Estado al cargar | ¿Qué pasa si se pierde? |
|---|---|---|---|
| `SaveFlow` (`save_flow.gd`) | `play_seconds` | **Se guarda** (`resumen.jugado_s`) | — |
| `SaveFlow` (`save_flow.gd`) | `world_ready`, `autosave_enabled`, `locked`, `_sections`, `_world` | **Se rearma** (`main._ready` / `world_ready`) | — |
| 1. `Clock` (`clock.gd`) | `day`, `hour`, `speed` | **Se guarda** (`"reloj"`) | — |
| 1. `Clock` (`clock.gd`) | `running` | **Se rearma** (`true` en `load_state`) | En portada `main.gd:721` frena `speed = 0`, no `running`; ver Hallazgo 1 |
| 2. `WeatherState` (`weather_state.gd`) | `forced`, `rain`, `wetness`, `snow`, `snowfall`, `mist`, `frost`, `gale`, `drought`, `_clock_h`, `_wind_t`, `_bolt_wait`, `_rng.state` | **Se guarda** (`"clima"`) | — |
| 2. `WeatherState` (`weather_state.gd`) | `rain_target`, `electric`, `wind`, `season_look`, `day`, `hour`, `_condition` | **Se rearma** (`load_state` llama `step(..., 0.0)`) | — |
| 2. `WeatherState` (`weather_state.gd`) | `flash`, `_bolt_t` | **Se pierde** (destello en curso, < 0,5 s) | Ningún impacto apreciable (un relámpago de medio segundo se corta) |
| 3. `Harvest` (`harvest.gd`) | `marked`, `gone`, `picked`, `rested`, `sprouts` | **Se guarda** (`"cosecha"`) | — |
| 3. `Harvest` (`harvest.gd`) | `nodes`, `_first_fish` | **Se rearma** (semilla + `VegetationPlanner` + `ShorePlanner`) | — |
| 3. `Harvest` (`harvest.gd`) | `covered` | **Se rearma** (`_on_site_changed` → `_cover_fishing()`) | — |
| 3. `Harvest` (`harvest.gd`) | `_held`, `_by_person` | **Se pierde** (limpiado en `load_state`) | Otro aldeano puede elegir el mismo árbol/roca/mata que uno ya caminaba a cosechar (Hallazgo 5) |
| 3. `Harvest` (`harvest.gd`) | `_blocked` | **Se pierde** | Lo inalcanzable se vuelve a intentar una vez al cargar (se vuelve a marcar solo) |
| 4. `Sites` (`sites.gd`) | `sites` (todos los campos de obra, niveles, mejoras, despensas, agua, leña, carbón, sal, tumbas, cuerpos, corral, carbonera, mercado, puestos, demoler, etc.), `next_id`, `burned`, `burned_charcoal`, `_wall_trace` | **Se guarda** (`"obras"`) | — |
| 4. `Sites.deposits` (`deposits.gd`) | `list` (vetas de hierro y yacimientos de piedra/arcilla con `queda`/`inicial`) | **Se guarda** (dentro de `"obras"`) | — |
| 4. `Sites` (`sites.gd`) | `occupied`, `season`, `staffed`, `homeless` | **Se rearma** (en el primer `PeopleSim.step`) | — |
| 4. `Sites` (`sites.gd`) | `_incoming`, `_haulers`, `_builders`, `_building`, `_firewood_coming`, `_heat_coming`, `_firewood_carriers`, `_rakers`, `_food_coming`, `_food_carriers`, `_pantry_held`, `_water_held`, `_water_coming`, `_water_carriers`, `_granary_carriers` | **Se pierde** (limpiados en `load_state`) | Duplicación de viajes de acarreo, combustible, despensa, agua, granero y constructores al cargar a mitad de tarea (Hallazgo 5) |
| 4. `Sites` (`sites.gd`) | `s["tocador"]`, `s["tocando"]` (en la campana) | **Se pierde** | Reinicia el toque de 14 s o manda un segundo tocador al cargar a mitad de toque (Hallazgo 8) |
| 4. `Sites` (`sites.gd`) | `s["demoler_trabado"]`, `s["aviso_demoler"]`, `s["aviso_peones"]`, `s["aviso_lento"]`, `s["aviso_peligro"]`, `s["sin_aviso"]` | **Se pierde** | Solo banderas de avisos: si sigue trabado, `_finish_torn_down` o `_check_stalled` avisa de nuevo |
| 4. `Sites` (`sites.gd`) | `_pantry_rot_h` | **Se pierde** (acumulador < 1 h de podredumbre en despensas) | Despreciable (se atrasa a lo sumo unos minutos de juego el próximo tick de podredumbre) |
| 4. `Sites` (`sites.gd`) | `_blocked` | **Se pierde** | Obras inalcanzables se vuelven a probar una vez al cargar |
| 4. `Sites.barrows` (`barrows.gd`) | `_users` (con `en_mano == true`) | **Se rearma** (`PeopleSim._sync_barrows` desde `Person.barrow`) | — |
| 4. `Sites.barrows` (`barrows.gd`) | `_users` (con `en_mano == false`, reservadas en camino) | **Se pierde** | Otro puede tomar la misma carretilla antes de que llegue el primero; el primero decide de nuevo (intencional, `barrows.gd:10-11`) |
| 5. `Stocks` (`stocks.gd`) | `piles` (`n`, `podre`), `eaten`, `produced`, `used`, `spoiled`, `spoiled_items`, `seeds`, `gear_stash` | **Se guarda** (`"provisiones"`) | — |
| 5. `Stocks` (`stocks.gd`) | `_rot_news` | **Parcial** (`"podrido_hoy"` solo recarga `FOODS`) | Se pierden las gavillas podridas del aviso nocturno (Hallazgo 9) |
| 5. `Stocks` (`stocks.gd`) | `piles` (estructura/índices de depósitos/puestos) | **Se rearma** (`_on_site_changed` en `sites.load_state`) | Los índices pueden reordenarse respecto a la sesión anterior; `"tomar"` lo detecta por `mx/mz`, `"dejar"` pierde `"pila"` en `Plan.sanitize` (Hallazgo 2) |
| 5. `Stocks` (`stocks.gd`) | `_held`, `_held_n`, `_reserved` | **Se pierde** (limpiados en `load_state`) | Quien iba a una pila toma una libre al llegar; dos pueden competir por la última ración/tronco |
| 6. `Fields` (`fields.gd`) | `fields`, `next_id`, `_season` | **Se guarda** (`"campos"`) | — |
| 6. `Fields.soil` (`field_soil.gd`) | `cells` | **Se guarda** (dentro de `"campos"`) | — |
| 6. `Fields` (`fields.gd`) | `_strips`, `_blocked` | **Se pierde** | Otro labrador puede elegir la misma franja al cargar a mitad de camino (Hallazgo 5) |
| 7. `Roads` (`roads.gd`) | `roads`, `nodes`, `next_id`, `next_node`, `spent` | **Se guarda** (`"caminos"`) | — |
| 7. `Roads` (`roads.gd`) | `_grid`, `_grid_dirty`, `version` | **Se rearma** (`_grid_dirty = true` en `load_state`) | — |
| 7. `Roads` (`roads.gd`) | `_held`, `_incoming`, `_haulers`, `_blocked` | **Se pierde** | Duplicación de acarreo de piedra o apisonado del mismo tramo al cargar (Hallazgo 5) |
| 8. `RtsCamera` (`rts_camera.gd`) | `position` (x, z), `yaw`, `target_zoom` | **Se guarda** (`"camara"`) | — |
| 8. `RtsCamera` (`rts_camera.gd`) | `follow` (seguimiento de aldeano) | **Se pierde** | Al cargar deja de seguir al aldeano seleccionado (esperable) |
| 9. `People` (`people.gd`) | `next_id`, `_by_id`, `_order`, `_list` | **Se guarda** (`"gente"`) | — |
| 9. `Person` (`person.gd`) | `id`, `name`, `sex`, `born`, `role`, `traits`, `family`, `partner`, `parents`, `home`, `build`, `look`, `position`, `health`, `needs`, `meals`, `carry` (salvo `"cuerpo"`), `carry_n`, `barrow`, `ox`, `job`, `memories`, `bonds`, `mourns`, `fallen`, `carried_by`, `wound_cause`, `coat_until`, `bow_shots`, `arrows`, `tunic_until`, `shoes_until`, `water_lake`, `sick`, `sick_until`, `sick_cause`, `cold_h`, `wounded`, `treated_until`, `treated_herbs`, `visited_day`, `visit_roll`, `mood_avg`, `despair_since`, `leave_warned`, `plan` (vía `Plan.sanitize`), `step`, `step_t`, `rng.state` | **Se guarda** (en `"gente"`) | `Plan.sanitize` pierde `"pila"` en `"dejar"` (Hallazgo 2), `"casa"` en `"reposar"` (Hallazgo 3), `"fuego"` en `"guardar"` (Hallazgo 9), y claves transitorias `"mas"`/`"fase"`/`"golpe"`/`"apunta"` (inofensivas). `"cuerpo"` en `carry` se descarta adrede y lo maneja `restore_burials` |
| 9. `Person` (`person.gd`) | `in_cradle`, `grief`, `gloom`, `speed`, `walking`, `heading` | **Se rearma** (`_cradles_now`, `_speed_day`, `refresh_grief`, `think`) | `grief`/`gloom` tardan hasta 0,5–1 s en refrescarse; `speed` aplica `speed_factor` a los 0,5 s |
| 9. `Person` (`person.gd`) | `combat_left`, `why`, `need_t` | **Se pierde** | La barrita de combate de un herido no caído se oculta; la carta pierde los puntajes de la última decisión hasta que vuelva a decidir; `need_t` (< 0,5 s) despreciable |
| 10. `Arrivals` (`arrivals.gd`) | `last_season`, `pending`, `boats` | **Se guarda** (`"llegadas"`) | `pending` se pierde al cargar entre 08:45 y 10:00 por bug en `ArrivalsRun._process` (Hallazgo 1) |
| 11. `Oxen` (`oxen.gd`) | `oxen`, `stake`, `next_id` | **Se guarda** (`"bueyes"`) | — |
| 11. `Oxen` (`oxen.gd`) | `_guides` (`en_mano == true`) | **Se rearma** (`PeopleSim._sync_oxen` desde `Person.ox`) | — |
| 11. `Oxen` (`oxen.gd`) | `_guides` (`en_mano == false`, boyero yendo a buscarlo) | **Se pierde** | Otro boyero puede reclamar el mismo buey antes de que llegue el primero (Hallazgo 5) |
| 12. `Deaths` (`deaths.gd`) | `dead` (`id`, `nombre`, `sexo`, `nacio`, `murio`, `causa`, `edad`, `pos`, `giro`, `tumba`, `enterrado`, `obra`, `enemigo`) | **Se guarda** (`"muertos"`) | — |
| 12. `Deaths` (`deaths.gd`) | `d["llevado"]` | **Se pierde** (reconciliado por `restore_burials`) | Quien llevaba un cuerpo lo deja donde estaba y otro lo levanta (diseñado así) |
| 13. `Ledger` (`ledger.gd`) | `days`, `older`, `_ids`, `_dead_seen`, `_last`, `_started`, `_hay0` | **Se guarda** (`"cuentas"`) | — |
| 14. `Wildlife` (`wildlife.gd`) | `animals`, `carcasses`, `herds`, `next_id`, `last_day` | **Se guarda** (`"fauna"`) | — |
| 14. `Wildlife` (`wildlife.gd`) | `places`, `seed`, `loaded` | **Se rearma** (`WildlifePlanner.places` + `wildlife.setup`) | — |

### Sistemas con estado SOLO en memoria (sin `save_state`)

| Sistema / archivo | Variable | Estado al cargar | ¿Qué pasa si se pierde? |
|---|---|---|---|
| `PeopleSim` (`people_sim.gd`) | `_manta` | **Se rearma parcialmente** (`restore_mantas`) | Se pierden las mantas de los sin techo que estaban despiertos al guardar (Hallazgo 7) |
| `PeopleSim` (`people_sim.gd`) | `burials` (`_carriers`, `_plots`, `_blocked`) | **Se rearma parcialmente** (`restore_burials`) | Los que cavaban siguen; los que llevaban cuerpo lo sueltan donde estaban y las fosas huérfanas se tapan |
| `PeopleSim` (`people_sim.gd`) | `_walks`, `_routes`, `_waiting`, `queue`, `_asked_at`, `_path_credit`, `_serial`, `_lods`, `_fails` | **Se pierde** | Quien caminaba vuelve a pedir su camino al arrancar (diseñado así, `people_sim.gd:12`) |
| `PeopleSim` (`people_sim.gd`) | `wall_lines`, `_on_wall`, `_wall_hits` | **Se rearma** `wall_lines` (`main.gd:435`); `_on_wall`/`_wall_hits` **se pierden** | Si alguien estaba parado encima de un muro recién terminado, `_on_wall` se pierde (raro); `_wall_hits` vuelve a 0 |
| `PeopleSim` (`people_sim.gd`) | `_bell_seen`, `_bell_since`, `_bell_out`, `_bell_failed` | **Se pierde** (`_bell_seen = -2` evita aviso duplicado) | `_bell_since` reinicia las 4 h máximas de campana (Hallazgo 8); `_bell_out`/`_bell_failed` se limpian |
| `PeopleSim` (`people_sim.gd`) | `_urgent_cut`, `_woken`, `_last_left`, `_rescue_wait`, `_rescue_said`, `_fallen_said`, `_boar_said`, `_stall_warned`, `_obra_still`, `_works_seen` | **Se pierde** | Pausas/enfriamientos de avisos y salidas de familias se reinician (`_stall_primed = false` evita ráfaga de avisos de puestos al cargar) |
| `PeopleSim` (`people_sim.gd`) | `_age_day`, `_speed_day`, `_stall_hour`, `_gloom`, `_barrows_synced`, `_oxen_synced`, `jobs_dirty`, `homes_dirty` | **Se rearma** en el primer `step()` | — |
| `PeopleSim` (`people_sim.gd`) | `stats`, `unreachable_log` | **Se pierde** | Solo telemetría de sondas/diagnóstico |
| `WildlifeRun` (`wildlife_run.gd`) | `barriers` | **Se rearma** (`main.gd:434`) | — |
| `WildlifeRun` (`wildlife_run.gd`) | `_bodies` (`estado`, `mira`, `provocado`, `pts`, `dest`, `bite_t`, `t`, `wait`, `rng`), `queue`, `stats` | **Se pierde** | Lobo herido que huía se echa en la aldea días enteros; peleas y cargas de jabalí se cortan (Hallazgo 4) |
| `OxenRun` (`oxen_run.gd`) | `_walks`, `_trails`, `_home_pending` | **Se rearma** (`_home_pending = true` envía a casa a los sueltos; `_follow` arma `_trails` desde `ox.pos` al boyero) | El buey con yugo traza una recta inicial entre su posición y su boyero (~2,4 m) |
| `OxenRun` (`oxen_run.gd`) | `_bodies` (`yaw`, `v`, `w`, `post`, `pt`), `_t` | **Se pierde** | Rumbo y postura (echado/de pie) se reinician al cargar (efecto menor visual) |
| `ArrivalsRun` (`arrivals_run.gd`) | `_landing`, `_landing_done`, `boats_view` (bote navegando) | **Se rearma** (varados desde `arrivals.boats`; el que navegaba vuelve a salir, **salvo** por el Hallazgo 1 que borra `pending`) | Ver Hallazgo 1 |
| `FamiliesRun` (`families_run.gd`) | Sin estado propio (todo vive en `Person` y `day_rng(seed, day)`) | **Se rearma** | — |
| `Main` (`main.gd`) | `_site_done`, `_site_cleared` | **Se rearma** (`_on_site_changed` durante `sites.load_state`) | — |
| `Main` (`main.gd`) | `_seed_warned`, `_ox_warned`, `_zone_warned`, `_store_alerted`, `_waiting_said`, `_enclosed_key` | **Se pierde** | Avisos "una vez por condición" pueden volver a mostrarse una vez tras cargar (p. ej. zona agotada, almacén lleno) |
| `Market` / `Marketplace` / `Storage` / `Jobs` / `Limits` / `Homes` / `Crafts` / `Healing` / `Hunting` / `Watchtower` / `Demolition` | Sin variables de instancia (puros; todo su estado vive en `Sites`, `Stocks` y `Person`) | — | — |
| `RoadRoutes` (`road_routes.gd`) | `static _boxes`, `_boxes_of`, `_boxes_ver` | **Se rearma** (compara instancia `roads` y `version`) | — |
| `FieldsView` (`fields_view.gd`) | `_dead` (cultivos helados tirados 3 días) | **Se pierde** | Solo visual: los cultivos helados tirados desaparecen antes de los 3 días si se recarga |

---

## Orden de `partidas.add` y dependencias entre `load_state`

El orden en `src/main/main.gd` es:
1. `reloj` (`Clock`, línea 105)
2. `clima` (`weather.state`, línea 144)
3. `cosecha` (`harvest`, línea 198)
4. `obras` (`sites`, línea 225)
5. `provisiones` (`stocks`, línea 231)
6. `campos` (`fields`, línea 234)
7. `caminos` (`roads`, línea 237)
8. `camara` (`camera_rig`, línea 325)
9. `gente` (`people`, línea 330)
10. `llegadas` (`arrivals`, línea 332)
11. `bueyes` (`oxen`, línea 334)
12. `muertos` (`deaths`, línea 336)
13. `cuentas` (`ledger`, línea 340)
14. `fauna` (`wildlife`, línea 342)

**Verificación de dependencias:**
- **Correctas:**
  - `reloj` (1) carga antes que `cosecha` (3): cuando `harvest.load_state` emite `changed`, el listener de `main.gd:186` lee `Clock.day` ya restaurado para escalar los retoños.
  - `cosecha` (3) carga antes que `obras` (4): cuando `sites.load_state` dispara `_on_site_changed` → `_cover_fishing()`, `harvest.nodes` ya tiene los puntos de pesca y cubre los tapados.
  - `obras` (4) carga antes que `provisiones` (5): `_on_site_changed` crea primero las pilas de los edificios terminados (`stocks.add_pile`), y luego `stocks.load_state` llena sus cantidades buscando por `obra` y `tipo`.
  - `obras` (4) carga antes de `nav.build` (línea 657) y de las herramientas (`556-588`), de modo que las cercas, los muros y los yacimientos cargados entran en la malla inicial y en los obstáculos.
  - `fauna` (14) carga antes de `wildlife.setup` (línea 429), que respeta `loaded == true` y no repuebla los lugares ya cargados.
  - `people_sim.setup` y `restore_burials` / `restore_mantas` / `restore_hunts` corren después de `partidas.restore`, con `people`, `sites`, `stocks`, `deaths` y `wildlife` ya restaurados.
- **Dependencias rotas encontradas:**
  1. **`sites_view.stocks` y `stocks.changed` (Hallazgo 6):** `sites_view.setup(sites)` se llama en la línea 295 (antes de `partidas.restore` en 355), pero `sites_view.stocks = stocks` y la conexión de `stocks.changed` se ejecutan recién en las líneas 447-451, dejando vacíos los puestos de `"paños"` al cargar.
  2. **`ArrivalsRun._process` frente a `NavBuilder` (Hallazgo 1):** `arrivals_run` entra al árbol en la línea 399 con `Clock.running == true` mientras `nav.build` (657) hornea en segundo plano; su primer `_process` consulta la malla vacía y borra `arrivals.pending`.
  3. **`fields.load_state` y `fields_view`:** `fields.load_state` no emite `fields.changed`, aunque `fields_view._t` arranca en `0.0` y refresca en el primer `_process` (sin error visible).

---

## Comprobación de partidas guardadas a mitad de una actividad

| Actividad en curso al guardar | Qué pasa al cargar | Veredicto |
|---|---|---|
| **Obra en construcción** (`estado == "obra"`) | Se conservan `llego`, `trabajo`, `talar`, `marcados`, `prioridad`. Pero `sites._incoming` y `_builders` se pierden: otros peones duplican el acarreo de lo que ya iba en manos/carretilla/buey (Hallazgo 5). | **Parcial** (duplica viajes; no pierde materiales) |
| **Mejora en curso** (choza o ayuntamiento con `mejora`) | Se conservan `nivel`, `mejora.nivel`, `mejora.llego`, `mejora.trabajo`, y `s.llego` de niveles anteriores (`sites.gd:2265-2277, 2328-2351`). Misma duplicación de acarreo en tránsito que una obra (Hallazgo 5). | **Parcial** (duplica viajes; estado de obra intacto) |
| **Demolición en curso** (`s.demoler`) | Se guarda `s.demoler` y se reanuda. Si se guardó justo al completar el último golpe (`demoler >= demolish_work`), `_finish_torn_down.call_deferred()` (`main.gd:357`) la completa al terminar `_ready` y `nav.remove_obstacle_entry` marca la tesela sucia para rehornear (porque `nav.tiles` ya se incrementó en `nav.build`). Si estaba trabada sin pila destino, vuelve a avisar. | **Bien** (salvo duplicar constructores por `_builders` vacío) |
| **Entierro en curso** | Si iba a buscar el cuerpo o lo llevaba al hombro: `restore_burials()` deja el cuerpo en el suelo junto al peón e interrumpe su plan para que vuelva a decidir. Si ya estaba cavando la tumba (`step_t > 0`, `lugar >= 0`): `Burials.keeps_digging` lo conserva y re-reclama el lugar. Fosas huérfanas se tapan (`orphan_graves`). | **Bien** |
| **Rescate en curso** | Caído (`fallen`), cargador (`carried_by` + `carry == "herido"`) y plan (`rescatar`/`acostar`) se guardan y se concilian en `restore_hunts()`. **Pero** si el rescatado ya estaba acostado en una casa ajena (`reposar` con `"casa"`), `Plan.sanitize` pierde `"casa"` y se congela (Hallazgo 3). | **Falla en `"reposar"`** (Hallazgo 3); el traslado en sí está bien |
| **Cacería en curso** | `cazar` conserva `presa`, `obra`, `tiros`, `tramos`, `mato`, `defensa`; los cadáveres conservan `por`, `mesa`, `cabana` y `restore_hunts()` los concilia con `carry == "presa_*"`; `"carnear"` a mitad (`step_t > 0`) sigue bien. **Pero** el animal cazado pierde su estado en `WildlifeRun._bodies` (jabalí en `"carga"` vuelve a `"hoza"` y corta el modo `close`; lobo herido en `"huye"` se echa en la aldea: Hallazgo 4). | **Falla en fauna activa** (Hallazgo 4); cadáveres y carneado bien |
| **Buey cargado** | `ox.pos`, `ox.corral`, `p.ox`, `p.carry`, `p.carry_n` se guardan; `_sync_oxen` reanota el yugo en el primer `PeopleSim.step` (antes que `OxenRun._process` en el orden de hijos de `main`, así `_send_home_all` no lo manda de vuelta). **Pero** `sites._incoming` se pierde y se duplican los acarreos a esa obra (Hallazgo 5), y si el boyero solo iba a buscar el buey (`p.ox == -1`), `oxen.claim` se pierde. | **Parcial** (el buey sigue con su boyero, pero duplica acarreos: Hallazgo 5) |
| **Bote con familia llegando** | Si se guarda entre las 08:45 y las 10:00 del día de llegada, `ArrivalsRun._process` borra `arrivals.pending` antes de que hornee la malla (Hallazgo 1). Antes de las 08:45 funciona bien. | **Falla** (Hallazgo 1) |
| **Campana sonando** | Si ya terminó de tocarse (`tocada = true`), sigue bien sin repetir avisos (`_bell_seen = -2`). Si se guardó mientras alguien corría o tocaba la soga (`tocada = false`), se pierde `tocador` y reinicia los 14 s o manda otro tocador (Hallazgo 8). | **Falla a mitad de toque** (Hallazgo 8) |

---

## Lo que se revisó y estaba bien

- **Escritura atómica y respaldo (`SaveStore`, `src/core/save_store.gd`):** escribe en `.tmp`, relee el archivo completo para comprobar integridad, respalda el anterior en `.bak` y recién renombra; al leer cae al `.bak` si el principal está dañado y avisa al jugador. Carpetas separadas para juego y sondas (`-s` / `SALMAR_SONDAS`).
- **Formato, validación y semillas (`SaveGame`, `src/core/save_game.gd`):** todas las lecturas usan `num`/`whole`/`text`/`flag`/`vec2` con valores por defecto y saneo de rangos; los estados de `RandomNumberGenerator` de 64 bits se serializan como texto (`SaveGame.big`); huellas de terreno y vegetación avisan si cambió el generador.
- **Un único camino de carga (`SaveFlow` + `main.gd`):** cargar siempre recarga `main.tscn` vía `Game.pending_load` y restaura en `_ready` con `_restoring = true`, evitando mezclar estado de dos partidas ni disparar avisos de lo ya construido.
- **Portada y velocidad al continuar (`main.gd:719-752`):** conserva `_title_cam` y `_title_speed` (una partida guardada en pausa sigue en pausa al pulsar «Continuar»), bloquea F5/F9 y el autoguardado en la portada, y desbloquea todo al salir.
- **Clima (`WeatherState`, `src/world/weather_state.gd`):** guarda `_clock_h` y al cargar llama `step(..., 0.0)` con esa misma hora para que el siguiente cuadro no cuente como salto del reloj ni pise la nieve acumulada en el suelo.
- **Libro de cuentas (`Ledger`, `src/work/ledger.gd`):** guarda días, resumen de días recortados (`older`), `_ids`, `_dead_seen`, `_last`, `_started` y `_hay0`, evitando que `Events.world_ready` reinicie la foto de partida en partidas ya con cuentas, y permitiendo inicializarla limpiamente en partidas viejas sin sección `"cuentas"`.
- **Terreno cultivado y campos (`Fields` + `FieldSoil`):** la fertilidad persiste por celda del mundo (no por campo), se guardan rotación, etapa, trabajo, crecimiento, salud, `ripe_at`, `early` e historia; la carga valida polígonos y soporta el formato rectangular anterior.
- **Caminos (`Roads`):** guarda cruces, puntos, tramos (`nivel`, `meta`, `trabajo`, `tapan`, `piedra`, `mejora`), `spent`, limpia cruces huérfanos y emite `changed(-1)` para redibujar `RoadsView`.
- **Conciliación de entierros, cunas y bueyes sueltos:** `restore_burials()` tapa fosas huérfanas y baja al suelo cuerpos a medio trasladar; `_cradles_now()` pone `in_cradle` antes del primer cuadro; `OxenRun` manda de vuelta a su corral o estaca a cualquier buey suelto que haya quedado fuera al guardar.
- **Protección de índices de pila en `"tomar"` (`people_sim.gd:468`):** verifica `centro` contra `mx/mz` y falla limpiamente si los índices de `stocks.piles` cambiaron entre sesiones.
