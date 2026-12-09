# Revisión de código — Fase 7: Obras (construir, mejorar, demoler)

- **Proyecto:** Salmar (Godot 4.7.2 / GDScript 2.0, rama `reinicio`, árbol de trabajo actual).
- **Alcance:** `src/work/sites.gd`, `demolition.gd`, `house_levels.gd`, `town_hall.gd`, `roads.gd`, `road_routes.gd`, `oxen.gd`, `oxen_run.gd`, `barrows.gd`, `walls.gd`, `marketplace.gd`; `src/ui/build_tool.gd`, `build_menu.gd`, `wall_tool.gd`, `market_tool.gd`, `road_tool.gd`, `site_card.gd`, `road_card.gd`, `toolbar.gd`; integración en `src/main/main.gd`, `src/people/decider.gd`, `src/people/people_sim.gd` y `src/nav/nav_builder.gd`.
- **No se repiten** los 10 hallazgos ya corregidos de `revision_gemini.md` ni los ya documentados en las fases 1 a 6.

## Resumen ejecutivo

Se encontraron **10 hallazgos verificados (`Seguro`)**: **2 de gravedad alta**, **6 de gravedad media** y **2 de gravedad baja**.

| # | Gravedad | Estado | Clase de error | Resumen |
|---|----------|--------|----------------|---------|
| 1 | Alta | Seguro | Bucle de decisión / filtro incompleto | `Barrows.near_free` ignora `sites.blocked`: un depósito inalcanzable atrapa en bucle infinito el acarreo con carretilla y la piedra de caminos |
| 2 | Alta | Seguro | Pérdida silenciosa de recursos | Cancelar una obra o mejora cuando ya no existe pila abierta de un material (p. ej. `tablones` tras demoler el último aserradero) destruye los materiales devueltos sin aviso |
| 3 | Media | Seguro | Orden de mutación / estado a medias | `Main.demolish_site` ejecuta `people_sim.forget_sites` antes de la segunda comprobación de `Demolition.why_not`: si falla, desaloja/despide y deja la obra trabada al 100 % repitiendo el ciclo cada día |
| 4 | Media | Seguro | Bucle de decisión / bloqueo de reserva | El boyero no contempla corrales inalcanzables (`Decider` no mira `sites.blocked` ni `_unreachable_work` maneja `"buey"`), y `Oxen.hold` sigue reteniendo el acarreo manual de los peones |
| 5 | Media | Seguro | Validación omitida en interfaz | `BuildTool` y `FieldTool` no reciben `ruins`; `check_trace` (cementerio) omite `wildlife`; `MarketTool.check` omite `roads`, `wildlife`, cruce de aristas y `card.tools` omite `market_tool` |
| 6 | Media | Seguro | Filtro incompleto en colocación | `WallTool._blocked_why` no saltea pilas cerradas (`cerrada: true`), dejando bloqueadores invisibles permanentes tras demoler; `gate_spot` no filtra muros en demolición |
| 7 | Media | Seguro | Inconsistencia geométrica de navegación | `Sites.fence_obstacles` del `"mercado"` agrega cajas `2,9 × 2,2 m` redundantes que se superponen con las de cada `"puesto"` y tapan `Market.COUNTER` (`z = −0,5`) |
| 8 | Media | Seguro | Regla sin guardia en el dominio / ventana de refresco | `Sites.start_upgrade` y `Sites.start_town_upgrade` no validan los requisitos de nivel y `SiteCard` solo refresca cada 0,25 s reales, permitiendo iniciar mejoras sin cumplir requisitos |
| 9 | Baja | Seguro | Filtro de entrada incompleto | `BuildTool._unhandled_input` compara `event.keycode == o[2]` sin excluir `KEY_NONE` (`0`): teclas muertas o sin mapear activan `"almacen"` |
| 10 | Baja | Seguro | Caso borde en fusión de tramos | `Roads._merge_small` al partir un camino puede degradar un tramo mejorado o dejar piedra atrapada (`piedra > 0` con `nivel == meta`) que `cancel_upgrade` nunca devuelve |

---

## Matriz de transiciones del ciclo de una obra (Pregunta 1)

| Transición | Materiales (`llego` / pilas) | Peones en camino / construyendo | Habitantes y trabajadores | Reservas y marcas (`talar`, bueyes, carretillas) |
|---|---|---|---|---|
| **Puesta (`estado = "obra"`)** | `llego = {}`. Pide `Sites.asks_of(s)`. | `next_haul` y `Oxen.drag_for` empiezan a llevar; `next_build` espera `supplied` y `cleared`. | Ninguno. | `BuildTool`/`WallTool`/`MarketTool` marcan árboles/rocas en `talar` y `marcados`. |
| **Con materiales (`supplied == true`)** | `got_of(s)` completo; sobrantes de carretilla/rastra vuelven vía `stocks.put_back` (`people_sim.gd:989`). | `next_build` asigna hasta `constructores` peones. | Ninguno. | `_incoming`/`_haulers` se sueltan al entregar (`sites.gd:1750`). |
| **Cancelar obra (`obra → borrada`)** | `sites.cancel` devuelve `s.llego`; `Main._on_site_cancelled` deposita en `drop_pile` (**Hallazgo 2**: si no hay pila abierta del tipo, se pierden silenciosamente). | Quien iba a entregar falla en `deliver()` → `_fail` → `_drop` devuelve lo que lleva; quien construía termina el bloque de 10 s y `work()` devuelve `false` sin efecto. | Ninguno. | `SiteCard` llama `release_marks` → `roads.adopt_marks` → `harvest.mark(false)`. `_incoming`, `_builders`, `_haulers`, `_building`, `_blocked` borrados. |
| **Construyéndose → Lista (`estado = "lista"`)** | `s.llego` queda como costo invertido; `Main._on_site_changed` crea las pilas propias y los puestos del `mercado`. | `_builders.erase(id)`; `finished` emitido. | `rehouse()` muda gente si tiene camas; `Jobs` llena puestos; `OxenRun` muda bueyes al corral. | `nav.add_obstacle_entry` recorta la cerca/planta (**Hallazgo 7**: `mercado` recorta doble y tapa `COUNTER`). |
| **Lista → Mejorándose (`s["mejora"]`)** | `mejora.llego = {}`; se pide `HouseLevels`/`TownHall.upgrade_cost`. | `in_works(s)` es `true` → `next_haul`, `Oxen.drag_for` y `next_build` la toman. | Sigue operativa (la familia duerme/come adentro; el ayuntamiento mantiene su nivel actual). | `start_upgrade`/`start_town_upgrade` reinician `prioridad = 0` (**Hallazgo 8**: no revalidan requisitos). |
| **Cancelar mejora (`mejorándose → lista`)** | `sites.cancel_upgrade` devuelve `mejora.llego`; `SiteCard` emite `cancelled` (**Hallazgo 2**: misma pérdida si no hay pila abierta). | Quien iba a entregar falla en `deliver()` → `_drop` devuelve a pila; constructor en curso termina su chunk y `work()` devuelve `false`. | Sin cambios. | `_incoming`, `_builders`, `_haulers`, `_building` limpiados para `id`. |
| **Mejorándose → Lista (nuevo nivel)** | `work()` suma `mejora.llego` a `s.llego` (`sites.gd:1811`), así una demolición posterior devuelve todo lo invertido. | `_builders.erase(id)`; emite `upgraded(id, lvl)`. | Nuevas camas/abrigos/desbloqueos activos. | `s.erase("mejora")`; `s["nivel"] = lvl`. |
| **Lista → Demoliéndose (`s["demoler"] = 0.0`)** | Sin cambios todavía. | `next_build` manda peones a desarmar (`demolish_work`). | Sigue en pie y operativa mientras la desarman (excepto vigías de torre: `decider.gd:303`). | `mark_demolish` bloquea mejoras simultáneas (`s.has("mejora")`); **Hallazgo 6**: `WallTool.gate_spot` no filtra muros en demolición; **Fase 6 Hallazgo 4**: entierros no filtran cementerios en demolición. |
| **Cancelar demolición (`demoliéndose → lista`)** | Sin cambios. | Quien desarmaba termina su bloque y `work()` devuelve `false`. | Sin cambios. | `s.erase("demoler")`, `_builders.erase(id)`, `_building` limpiado. |
| **Demoliéndose → Borrada (`Main.demolish_site`)** | Pilas propias marcadas `cerrada = true` y vaciadas a pilas vecinas; `demolish_yield` devuelve `llego` + despensa + leña/carbón y registra `lost`. | `forget_sites` interrumpe a quien iba a la obra, sus pilas o tenía su carretilla (**Hallazgo 3**: ocurre antes del segundo `why_not`). | `forget_sites` pone `p.home = -1`, `p.job = -1` y marca `homes_dirty`/`jobs_dirty`. | `nav.remove_obstacle_entry` saca obstáculos; `oxen_run.corral_gone()` reubica bueyes; `sites._forget_site` limpia reservas. **Hallazgo 6**: pilas cerradas siguen bloqueando `WallTool`. |
| **Camino: quitar / cancelar mejora / partir** | `Roads.remove`, `cancel_upgrade` y `split` emiten `returned(back, at)` → `Main` deposita en `drop_pile("piedra", at)`. | Quien apisonaba o llevaba piedra falla en `work`/`deliver_stone` → `_drop` devuelve la piedra a pila. | Ninguno. | `RoadCard.remove` pasa marcas por `sites.adopt_marks` antes de desmarcar. **Hallazgo 10**: `_merge_small` puede degradar tramo o atrapar `piedra`. |

---

## Auditoría interfaz vs. reglas (Pregunta 2)

| Herramienta / ficha | Candados ayuntamiento | Agua y pendiente | Huella / obras / campos / caminos | Ruinas / campamento / vetas | Fauna (lobos/jabalí) | Otros controles |
|---|---|---|---|---|---|---|
| `BuildTool` (obra normal) | OK (`set_active:150` y `check:205`) | OK (centro + 8 pts a radio `r` y `piles_on_water`) | OK (`edge_dist`, `on_field`, `roads.near`) | **FALTA `ruins`** (`main.gd:556`, Hallazgo 5) | OK (`check:221-223`) | **Bug `KEY_NONE`** (`build_tool.gd:556`, Hallazgo 9) |
| `BuildTool` (`cementerio`, `check_trace`) | Solo en `set_active:150` (omitido en `check_trace`/`place_trace`) | OK (grilla cada 1,5 m) | OK (`edge_dist`, `on_field`, `roads.near`) | **FALTA `ruins`** (`main.gd:556`, Hallazgo 5) | **FALTA `wildlife.danger_place`** (`build_tool.gd:294-326`, Hallazgo 5) | — |
| `WallTool` (`empalizada` / `porton`) | Solo en `BuildTool.set_active:150` (omitido en `WallTool.check`/`place`/`place_gate`) | OK (`_ground_why` cada 0,75 m) | OK (`edge_dist`, `on_field`; cruza caminos con aviso) | OK (`main.gd:579`) | Permitido por diseño (cercar lobos) | **Pilas cerradas bloquean** (`wall_tool.gd:182`); **`gate_spot` no filtra `demoler`** (Hallazgo 6) |
| `MarketTool` (`mercado`) | Solo en `BuildTool.set_active:150` (omitido en `MarketTool.check`/`place`) | OK (borde cada 1 m + `slots`) | **FALTA `roads`** y **FALTA cruce de aristas** con campos/mercados (`market_tool.gd:185-216`, Hallazgo 5) | OK (`main.gd:588`) | **FALTA `wildlife.danger_place`** (`market_tool.gd:185-216`, Hallazgo 5) | **`card.tools` omite `market_tool`** (`main.gd:596`, Hallazgo 5) |
| `RoadTool` (`caminos`) | Sin candado | OK (`Roads.check` cada 1 m) | OK (obras, campos, bayas) | OK (`main.gd:574`) | Sin restricción | OK |
| `SiteCard` (mejorar / demoler / cancelar) | `grow_text` mira `house_level_allowed` | N/A | N/A | N/A | N/A | **Ventana de 0,25 s sin revalidar** en `_grow_btn` y `Sites.start_*upgrade` (Hallazgo 8); cancelar no valida pila abierta (Hallazgo 2) |
| `Toolbar` (`BuildMenu`) | OK (`_refresh_locks` cada 0,5 s y en `BuildTool.set_active`) | N/A | N/A | N/A | N/A | OK |

---

## Hallazgos

### Hallazgo 1 — `Barrows.near_free` ignora `sites.blocked`: un depósito inalcanzable entra en bucle infinito y paraliza el acarreo con carretilla y la mejora de caminos

- **Archivos y líneas:** `src/work/barrows.gd:76-85`, `src/people/decider.gd:1150-1157`, `src/people/decider.gd:1224-1234`, `src/people/people_sim.gd:3341-3345`.
- **Código citado:**

```gdscript
# src/work/barrows.gd:76-85
func near_free(sites: Sites, tipo: String, at: Vector3, max_m: float = PICKUP_M) -> Dictionary:
	var best := {}
	var best_d := max_m
	for s in sites.sites:
		if String(s.tipo) != tipo or free_of(s) <= 0: continue
		var d := Vector2(s.pos.x - at.x, s.pos.z - at.z).length()
		if d <= best_d:
			best_d = d
			best = s
	return best
```

```gdscript
# src/people/decider.gd:1150-1156 ("acarrear")
			var loads: int = mini(sites.missing(haul[0], kind) - int(ctx.get("ox_hold", {}).get(int(haul[0]), {}).get(kind, 0)), stocks.free_of(reserve))
			var depot: Dictionary = sites.barrows.near_free(sites, "deposito", pile.uso) if Barrows.worth(float(loads)) else {}
			if not depot.is_empty():
				var n: int = mini(Barrows.load_for(1), loads)
				var park := free_spot(_beside_barrows(Barrows.stand_point(depot)), taken)
```

```gdscript
# src/people/decider.gd:1224-1233 ("piedra_camino")
			var loads: int = mini(roads.stone_missing(rid, k), mini(stocks.free_of(reserve), road_stone_free(stocks, sites)))
			var depot: Dictionary = sites.barrows.near_free(sites, "deposito", pile.uso) if sites and Barrows.worth(float(loads)) else {}
			var n := 1
			if not depot.is_empty():
				n = mini(Barrows.load_for(1), loads)
				var park := free_spot(_beside_barrows(Barrows.stand_point(depot)), taken)
				...
				plan = [Plan.go_to(park, "va a buscar la carretilla del depósito"),
					Plan.barrow(int(depot.id), "tomar", depot.pos, "saca la carretilla"),
```

```gdscript
# src/people/people_sim.gd:3341-3345 (_unreachable_work)
			"entregar", "construir", "rastrillar", "salar", "guardar_sal", "trillar", "taller", "cargar_horno", "carbonera", "corral", "vigilar", "llenar_tinas", "curtir", "carnear", "huerta", "carretilla", "curarse", "curar", "paciente", "tocar_campana":
				var id := SaveGame.whole(st, "obra", -1)
				if sites and sites.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
```

- **Qué falla (escenario concreto):** El jugador tiene un depósito terminado a menos de 40 m de una pila de madera o piedra y levanta una empalizada sin portón (o queda el estacionamiento lateral `Barrows.SLOTS` del depósito inaccesible en la malla, p. ej. contra agua o un muro). Cuando un peón libre decide `"acarrear"` (a cualquier obra a la que le falten ≥ 2 unidades) o `"piedra_camino"` (tramo que pida ≥ 2 piedras), `Decider` llama `sites.barrows.near_free(sites, "deposito", pile.uso)` y arma el plan yendo primero al depósito (`Plan.go_to(park)` → `Plan.barrow`). Al pedir camino, la malla no llega, `_unreachable_work` reconoce `"carretilla"` y marca el depósito con `sites.mark_unreachable(depot.id, until)`, y `_on_path` ejecuta `_fail(p)`. En el cuadro siguiente, el peón vuelve a decidir `"acarrear"` o `"piedra_camino"`, pero `Barrows.near_free` **no consulta `sites.blocked(int(s.id), now)`** (ni recibe `now`), así que vuelve a elegir exactamente el mismo depósito bloqueado. El peón queda en un bucle infinito de `re-decide → pedir camino → _unreachable_work → _fail`, sin ir nunca a mano y dejando paradas las obras y mejoras de caminos de toda la zona.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Alta.
- **Clase de error:** Bucle de decisión / filtro incompleto (`blocked` ignorado).
- **Cómo se comprobaría (GUT):** Crear un `Sites` con un `"deposito"` terminado en `estado = "lista"`, marcarlo inalcanzable con `sites.mark_unreachable(depot_id, 10.0)` y comprobar que `sites.barrows.near_free(sites, "deposito", depot.pos)` igualmente lo devuelve (y en `PeopleSim`, con `query` devolviendo camino corto hacia el depósito, verificar que `stats.decisions` crece cada cuadro sin entregar ningún material a una obra alcanzable).

---

### Hallazgo 2 — Cancelar una obra o mejora sin pila abierta de algún material destruye los recursos devueltos sin aviso

- **Archivos y líneas:** `src/main/main.gd:991-993`, `src/people/stocks.gd:199-224`, `src/people/stocks.gd:250-265`, `src/work/demolition.gd:49-65`, `src/ui/site_card.gd:505-507`, `src/ui/site_card.gd:1835-1836`.
- **Código citado:**

```gdscript
# src/main/main.gd:991-993
## Una obra cancelada: lo que ya le habían llevado vuelve a la pila más cerca.
func _on_site_cancelled(back: Dictionary, at: Vector3) -> void:
	for k in back:
		stocks.deposit_at(stocks.drop_pile(k, at), k, int(back[k]))
```

```gdscript
# src/people/stocks.gd:250-265
func deposit_at(pile: int, kind: String, n: int) -> bool:
	...
	if pile < 0 or pile >= piles.size() or piles[pile].tipo != kind or n <= 0: return deposit(kind, n)
	piles[pile].n = int(piles[pile].n) + n
	changed.emit(pile)
	return true

func deposit(kind: String, n: int) -> bool:
	var to := pile_for(kind)
	if to < 0 or n <= 0: return false
	piles[to].n = int(piles[to].n) + n
	changed.emit(to)
	return true
```

```gdscript
# src/work/demolition.gd:56-64
	var own := own_piles(stocks, ids)
	var kinds: Array = piles_hold(stocks, own).keys()
	for x in ids:
		var xs := sites.get_site(int(x))
		kinds += (Sites.demolish_yield(xs).back as Dictionary).keys()
		if xs.has("mejora"): kinds += (xs.mejora.llego as Dictionary).keys()
	var nowhere := no_place(stocks, kinds, own)
	if nowhere.is_empty(): return ""
```

```gdscript
# src/ui/site_card.gd:1834-1837
			var s := sites.get_site(selected)
			var back := sites.cancel_upgrade(selected)
			if not s.is_empty(): cancelled.emit(back, s.pos)
			Events.say("Mejora cancelada: lo que le habían llevado vuelve a la pila.", "info")
```

- **Qué falla (escenario concreto):** El jugador construye un único aserradero (la única pila de `"tablones"` de la aldea, ya que el almacén es opcional), produce 6 tablones y empieza a mejorar una choza o el ayuntamiento; los peones llevan los 6 tablones a `s.mejora.llego`, dejando la pila del aserradero en `n = 0`. Ahora el jugador decide reubicar el aserradero y lo demuele: `Demolition.why_not` revisa únicamente las pilas del aserradero (`n = 0`, vacío) y su `demolish_yield` (`madera`/`piedra`), así que permite demolerlo y marca la única pila de `"tablones"` como `cerrada = true` (`main.gd:1019`). Si antes de reconstruir el aserradero el jugador cancela la mejora (o cancela una obra que ya había recibido tablones o tejas), `SiteCard` emite `cancelled(back, s.pos)` y avisa *"lo que le habían llevado vuelve a la pila"*, pero en `Main._on_site_cancelled`: `stocks.drop_pile("tablones", at)` devuelve `-1` (todas las pilas de `"tablones"` están cerradas), `stocks.deposit_at(-1, "tablones", 6)` cae en `deposit("tablones", 6)` que devuelve `false` sin depositar nada y el valor de retorno se descarta. **Los 6 tablones desaparecen definitivamente** y rompen la conservación de materiales. (El mismo descarte silencioso ocurre en `main.gd:241-242` para `roads.returned` si no quedase ninguna pila abierta de `"piedra"`.)
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Alta.
- **Clase de error:** Pérdida silenciosa de recursos / asimetría de validación (`demolish` valida `no_place`, `cancel` y `cancel_upgrade` no).
- **Cómo se comprobaría (GUT):** Crear un `Stocks` con una única pila de `"tablones"` marcada `cerrada = true` (como deja `demolish_site`), llamar `sites.start_upgrade(choza_id)` + `sites.deliver(choza_id, "tablones", 4, 1)` + `var back := sites.cancel_upgrade(choza_id)` y ejecutar `stocks.deposit_at(stocks.drop_pile("tablones", pos), "tablones", back["tablones"])`: devuelve `false` y `stocks.amount("tablones")` sigue en `0`, con los 4 tablones perdidos de `sites` y de `stocks`.

---

### Hallazgo 3 — `Main.demolish_site` ejecuta `people_sim.forget_sites` antes del segundo `Demolition.why_not`: si falla, desaloja/despide y deja la obra trabada al 100 % repitiendo el ciclo cada día

- **Archivos y líneas:** `src/main/main.gd:1001-1017`, `src/main/main.gd:1055-1066`, `src/main/main.gd:251`, `src/people/people_sim.gd:2991-3021`, `src/people/people_sim.gd:3150-3154`.
- **Código citado:**

```gdscript
# src/main/main.gd:1001-1017
func demolish_site(id: int) -> String:
	var s := sites.get_site(id)
	var why := Demolition.why_not(sites, stocks, id)
	if why != "": return _demolish_stuck(s, why)   # la ficha no la deja marcar así, pero mientras la desarmaban pudo cambiar
	var ids := Demolition.ids_of(sites, id)
	var own := Demolition.own_piles(stocks, ids)
	...
	if people_sim: people_sim.forget_sites(ids, own)
	why = Demolition.why_not(sites, stocks, id)   # lo que tenían en la mano volvió a una pila: quizás a una de las suyas
	if why != "": return _demolish_stuck(s, why)
	var r := sites.demolish(id)
```

```gdscript
# src/main/main.gd:251 y 1064-1066
	Clock.day_changed.connect(func(_d: int): _finish_torn_down())   # una desarmada que no tenía dónde dejar lo suyo (8-dic): se vuelve a probar cada día
...
func _finish_torn_down() -> void:
	for s in sites.sites.duplicate():
		if Sites.demolishing(s) and float(s.demoler) >= Sites.demolish_work(s) - 0.001: demolish_site(int(s.id))
```

```gdscript
# src/people/people_sim.gd:3001-3021
	for p in people.all():
		var hit := gone.has(int(p.barrow))
		if gone.has(int(p.home)):
			p.home = -1
			out.casa += 1
		if gone.has(int(p.job)):
			p.job = -1
			out.puesto += 1
		...
		if hit and not p.plan.is_empty(): interrupt(p)
	homes_dirty = true
	jobs_dirty = true
```

- **Qué falla (escenario concreto):** El jugador demuele su único taller de un bien especializado (p. ej. el único `aserradero`, `horno_tejas`, `curtiduria` o `tejedor`, sin almacén) mientras su pila propia está vacía (`n = 0`) y el trabajador (o un peón/mercader) lleva en la mano 1 unidad de ese producto (`p.carry = "tablones"` o `"abrigo"`) hacia esa pila:
  1. Los peones terminan de desarmar el taller y se dispara `Main.demolish_site(id)`.
  2. El primer `Demolition.why_not` (`main.gd:1003`) pasa porque la pila propia está en `0`.
  3. La línea `1013` ejecuta `people_sim.forget_sites(ids, own)`: **muta el estado antes de saber si la demolición procede** — pone `p.job = -1` (y `p.home = -1` si tuviera camas), interrumpe al trabajador y `_drop(p)` llama `stocks.put_back`, que devuelve el producto a la pila propia del taller (aún abierta porque la línea `1019` no corrió).
  4. La línea `1014` vuelve a evaluar `Demolition.why_not`: ahora la pila propia tiene `n > 0` y no existe otra pila abierta de ese tipo → devuelve `"no hay otra pila donde dejar ..."`.
  5. La línea `1015` aborta con `_demolish_stuck`: el taller queda en pie trabado al 100 % de demolición, pero su trabajador ya fue despedido; acto seguido `jobs_dirty` lo vuelve a asignar al taller trabado (porque `estado` sigue siendo `"lista"`), el taller sigue produciendo y cada medianoche `_finish_torn_down` vuelve a llamar `demolish_site` (que en el primer `why_not` falla mientras haya stock, o vuelve a despedir cada vez que se vacíe la pila mientras alguien lleve algo en la mano).
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Orden de mutación / aborto a mitad de transacción.
- **Cómo se comprobaría (GUT):** Configurar un `aserradero` terminado marcado para demoler al 100 %, con su pila de `"tablones"` en `0` y sin otra pila de `"tablones"`; darle a su trabajador `p.carry = "tablones"`, `p.carry_n = 1` y un paso de plan apuntando a esa pila (`"pila": own[0]`). Llamar `main.demolish_site(id)` y comprobar que devuelve un error no vacío, el aserradero sigue en `sites.sites`, `stocks.piles[own[0]].n == 1`, y sin embargo `p.job` quedó en `-1` y `people_sim.jobs_dirty == true`.

---

### Hallazgo 4 — El boyero no maneja corrales inalcanzables (`Decider` no mira `sites.blocked` ni `_unreachable_work` maneja `"buey"`), y `Oxen.hold` sigue bloqueando el acarreo manual

- **Archivos y líneas:** `src/people/decider.gd:385-392`, `src/people/decider.gd:753-774`, `src/people/people_sim.gd:3325-3395`, `src/people/people_sim.gd:442-459`, `src/work/oxen.gd:101-153`.
- **Código citado:**

```gdscript
# src/people/decider.gd:385-392
		elif info.get("corral", false):   # el boyero (10·3b): con algo pesado que arrastrar, va a buscar al buey
			var ctx_oxen: Oxen = ctx.get("oxen")
			var free: Array = ctx_oxen.free_in(job_site) if ctx_oxen else []
			if not free.is_empty() and ctx_sites:
				ox_drag = Oxen.drag_for(job_site, ctx_sites, stocks, now)
				if not ox_drag.is_empty(): ox_drag["buey"] = int(free[0].id)
			if ox_drag.is_empty(): peon = laborer   # sin nada que arrastrar, ayuda como peón (no espera parado)
			else: scores["oficio"] = JOB_SCORE
```

```gdscript
# src/people/decider.gd:767-768
			plan = [Plan.go_to(gate, "va al corral a buscar a " + String(ox.nombre)),
				Plan.ox(int(ox.id), "tomar", ox.pos, "le pone el yugo a %s y le engancha la rastra" % String(ox.nombre)),
```

```gdscript
# src/people/people_sim.gd:3325-3395 (_unreachable_work)
		match String(st.get("k", "")):
			"trabajar": ...
			"plantar": ...
			"apisonar", "piedra_camino": ...
			"campo": ...
			"entregar", "construir", "rastrillar", "salar", "guardar_sal", "trillar", "taller", "cargar_horno", "carbonera", "corral", "vigilar", "llenar_tinas", "curtir", "carnear", "huerta", "carretilla", "curarse", "curar", "paciente", "tocar_campana": ...
			"acostar": ...
			"rescatar": ...
			"levantar": ...
			"enterrar": ...
			"guardar", "despensa": ...
			"ir": continue
		return false
```

```gdscript
# src/work/oxen.gd:140-153
func hold(sites: Sites, stocks: Stocks, boyeros: Dictionary, now: float) -> Dictionary:
	var held := {}
	for pen_id in boyeros:
		var pen := sites.get_site(int(pen_id))
		if pen.is_empty(): continue
		var oxen_left := free_in(pen).size()
		for from in boyeros[pen_id]:
			if oxen_left <= 0: break
			var job := drag_for(pen, sites, stocks, now, held)
			if job.is_empty(): break
			oxen_left -= 1
			if not held.has(job.obra): held[job.obra] = {}
			held[job.obra][job.que] = int(held[job.obra].get(job.que, 0)) + int(job.n)
	return held
```

- **Qué falla (escenario concreto):** El jugador cerca una zona con empalizada sin portón (o deja la tranquera de un corral bloqueada/del otro lado de un obstáculo), con un buey adentro del corral y su boyero afuera. Cuando hay cualquier obra que pida ≥ 6 troncos o piedras:
  1. A diferencia de `cazador`, `curandera`, `almacen`, `mercado` y `vigia`, la rama `info.get("corral", false)` en `decider.gd:385-392` **no comprueba `ctx_sites.blocked(int(job_site.id), now)`**.
  2. El boyero elige `"oficio"` y arma el plan `[Plan.go_to(gate), Plan.ox(ox_id, "tomar"), ...]`.
  3. El camino hacia la tranquera no llega (`not reached`). En `_unreachable_work`, el paso siguiente tiene `"k": "buey"`, que **no tiene caso en el `match`** (`people_sim.gd:3325-3395`), así que devuelve `false` y nunca marca el corral como inalcanzable ni avisa al jugador.
  4. Tras `TARGET_TRIES` (`3`) reintentos fallidos (`people_sim.gd:3302`), el boyero camina hasta el muro, llega a `"buey"` con `"lejos": true`, `_far_step` ejecuta `_fail(p)` (`people_sim.gd:442, 458`) y el boyero vuelve a elegir exactamente el mismo `"oficio"` en un bucle infinito (sin pasar nunca a ayudar como peón).
  5. Mientras tanto, `Oxen.hold` (`oxen.gd:140-153`) tampoco consulta `sites.blocked(pen_id, now)` y sigue reservando `DRAG_LOAD = 8` troncos/piedras de la obra en `ox_hold`, **impidiendo que los peones libres los lleven a mano** (`decider.gd:528`, `sites.gd:1714`).
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Bucle de decisión / caso faltante en `_unreachable_work` / reserva fantasma (`ox_hold`).
- **Cómo se comprobaría (GUT):** Crear un `PeopleSim` con un corral terminado, un buey adentro, un boyero afuera, una obra que pida 8 troncos, y un `query` que devuelva un camino truncado a > 3 m de `Oxen.gate_points(corral)[0]`. Avanzar varios ciclos: `sites.blocked(corral.id, now)` permanece `false`, el boyero cicla indefinidamente entre `retargets` y `lejos`, y `oxen.hold(...)` sigue reteniendo los 8 troncos impidiendo que un peón libre elija `"acarrear"`.

---

### Hallazgo 5 — Validaciones omitidas en colocación: `BuildTool`/`FieldTool` no reciben `ruins`; `check_trace` (cementerio) omite fauna; `MarketTool.check` omite caminos, fauna y cruce de aristas (y `card.tools` omite `market_tool`)

- **Archivos y líneas:** `src/main/main.gd:556, 566, 573-574, 579, 588, 596`, `src/ui/build_tool.gd:203-224, 294-336`, `src/ui/market_tool.gd:185-216`, `src/ui/villager_card.gd:83-91`.
- **Código citado:**

```gdscript
# src/main/main.gd:556-596
	build_tool.setup(sites, harvest, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + VeinsView.obstacles(sites.deposits), self)
	...
	field_tool.setup(fields, sites, harvest, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]], people_sim.soil_ceiling, self)
	...
	var ruins: Array = hitos["obstacles"].map(func(o): return [o[0], float(o[1]), "las ruinas"])
	road_tool.setup(roads, sites, harvest, fields, t, camp.obstacles + ruins + VeinsView.obstacles(sites.deposits), self)
	...
	wall_tool.setup(sites, harvest, fields, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + ruins + VeinsView.obstacles(sites.deposits), self)
	...
	market_tool.setup(sites, harvest, fields, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + ruins + VeinsView.obstacles(sites.deposits), self)
	...
	card.tools = [harvest_tool, build_tool, field_tool, road_tool, wall_tool]
```

```gdscript
# src/ui/build_tool.gd:294-326 (check_trace del cementerio)
func check_trace(t: Dictionary) -> String:
	...
	for q in pts:
		if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
		if terrain.slope_deg(q.x, q.z) > MAX_SLOPE: return "mucha pendiente"
		for bl in blocked: ...
		for st in sites.sites: ...
		if fields and on_field(fields.fields, q, 0.5): return "pisa un campo"
		if roads and roads.near(q, 0.75): return "pisa un camino"
	if harvest: ...
	return ""   # no consulta wildlife.danger_place ni sites.build_locked("cementerio")
```

```gdscript
# src/ui/market_tool.gd:185-216
func check(poly: Array) -> String:
	var why := Marketplace.shape_why(poly)
	if why != "": return why
	...
	if sites:
		for s in sites.sites:
			if s.has("puntos"):
				for q in s.puntos: if Marketplace.inside(poly, q): return "pisa otro mercado"
				for q in poly: if Marketplace.inside(s.puntos, q): return "pisa otro mercado"
				continue
			...
	if fields:
		for f in fields.fields:
			var o: Array = Fields.outline(f)
			for q in o: if Marketplace.inside(poly, q): return "pisa un campo"
			for q in poly: if Marketplace.inside(o, q): return "pisa un campo"
	return ""   # no consulta roads, no consulta wildlife.danger_place, no comprueba cruce de aristas
```

- **Qué falla (escenarios concretos):**
  1. **Obras y campos sobre ruinas (`main.gd:556, 566`):** `var ruins` recién se construye en la línea `573` (después de inicializar `build_tool` y `field_tool`). Aunque `nav.build` recorta `hitos["obstacles"]` de la malla (`main.gd:657`) y `road_tool`/`wall_tool`/`market_tool` reciben `ruins`, `build_tool` y `field_tool` no lo reciben (y `field_tool` tampoco recibe `VeinsView.obstacles`), de modo que el jugador puede colocar cualquier edificio o campo de cultivo encima de las ruinas y círculos de menhires.
  2. **Cementerio y mercado dentro de guaridas de lobos o revolcaderos (`build_tool.gd:294-326`, `market_tool.gd:185-216`):** `BuildTool.check` prohíbe poner edificios en territorio de fauna peligrosa (`build_tool.gd:221-223`: *"nadie iría"*), pero ni `BuildTool.check_trace` (cementerio) ni `MarketTool.check` consultan `wildlife.danger_place`. El jugador puede trazar un cementerio o un mercado dentro de un revolcadero o guarida, creando una obra que `Sites.next_haul`/`next_build` ignoran indefinidamente por peligro.
  3. **Mercado sobre caminos o cruzando un campo/mercado en cruz (`market_tool.gd:185-216`):** `MarketTool` ni siquiera tiene referencia a `roads`, permitiendo trazar un mercado (y sus puestos sólidos) encima de caminos existentes. Además, las líneas `205-206` y `214-215` solo prueban si un vértice de un polígono cae dentro del otro, nunca si se cruzan sus aristas (`Walls.cross_t`): dos rectángulos cruzados en `+` (sin ningún vértice dentro del otro) pasan `MarketTool.check` y superponen un mercado sobre un campo de cultivo o sobre otro mercado.
  4. **Clics robados al trazar un mercado (`main.gd:596`):** `card.tools` omite `market_tool`. Mientras el jugador traza un mercado, `VillagerCard._unhandled_input` (`villager_card.gd:84-90`) no ve ninguna herramienta activa; si el jugador hace clic cerca de un aldeano para poner una esquina, abre la carta del aldeano y consume el clic en lugar de marcar el punto del mercado.
  5. **Candado ausente en `check`/`place` de subherramientas:** `BuildTool.check_trace`/`place_trace`, `MarketTool.check`/`place` y `WallTool.check`/`place`/`place_gate` no llaman `sites.build_locked(...)` (a diferencia de `BuildTool.check:205`); dependen únicamente de que la entrada haya pasado por `BuildTool.set_active:150`.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Validación omitida en interfaz / geometría incompleta.
- **Cómo se comprobaría (GUT):**
  - Pasar dos rectángulos que se cruzan en `+` (p. ej. `[(-2,-8),(2,-8),(2,8),(-2,8)]` y `[(-8,-2),(8,-2),(8,2),(-8,2)]`) como campo y mercado a `market_tool.check(poly)`: devuelve `""` en lugar de `"pisa un campo"`.
  - Llamar `build_tool.check_trace(...)` y `market_tool.check(...)` en el centro de una guarida de lobos en `wildlife`: ambos devuelven `""`.
  - En `Main`, comprobar que `hitos["obstacles"]` no aparece en `build_tool.blocked` ni `market_tool` aparece en `villager_card.tools`.

---

### Hallazgo 6 — `WallTool._blocked_why` no ignora pilas cerradas (`cerrada: true`), dejando bloqueadores invisibles permanentes tras demoler; `gate_spot` no filtra muros en demolición

- **Archivos y líneas:** `src/ui/wall_tool.gd:181-185`, `src/main/main.gd:1019`, `src/ui/wall_tool.gd:261-292, 295-307`, `src/work/sites.gd:1178`.
- **Código citado:**

```gdscript
# src/ui/wall_tool.gd:181-185
	if stocks:   # a una pila se va de a varios, en dos filas al costado (Decider.beside: hasta 1,6 m de lado y 1,1 atrás)
		for pile in stocks.piles:
			var u: Vector3 = pile.uso
			var c: Vector3 = pile.get("centro", pile.uso)
			if Vector2(u.x - q.x, u.z - q.z).length() < r + 2.6 or Vector2(c.x - q.x, c.z - q.z).length() < r + 1.2: return "una pila"
```

```gdscript
# src/main/main.gd:1019 (al demoler cualquier edificio con pilas)
	for i in own: stocks.piles[i]["cerrada"] = true   # primero cerradas: lo suyo no vuelve a ellas
```

```gdscript
# src/ui/wall_tool.gd:265-275 y 304-307
	for w in walls():
		var d := Walls.dist_to(w[1], w[2], p)
		if d >= best_d: continue
		if String(w[3]) == "porton": ...
		best_d = d
		why_not = ""
		best = {"obra": int(w[0]), "t": Walls.project_t(w[1], w[2], p), "pedazos": Walls.gate_cut(w[1], w[2], Walls.project_t(w[1], w[2], p))}
...
	var out := sites.cut_for_gate(int(g.obra), float(g.t))
	if out.is_empty():
		why_not = "el tramo es muy corto para un portón"
		return -1
```

```gdscript
# src/work/sites.gd:1178
	if s.is_empty() or String(s.tipo) != "empalizada" or not s.has("a") or demolishing(s): return {}
```

- **Qué falla (escenarios concretos):**
  1. **Fantasmas de pilas demolidas:** Al demoler cualquier edificio con pilas (depósito, granero, almacén, leñera, cabaña, aserradero, puesto de paños, etc.), `Main.demolish_site` cierra las pilas (`cerrada = true`) pero **nunca las quita de `stocks.piles`** para no desplazar índices (`main.gd:998, 1019`), y `camp_view.remove_pile(i)` borra su malla visual. Como `WallTool._blocked_why` no comprueba `if bool(pile.get("cerrada", false)): continue`, el terreno aparentemente vacío donde estuvo ese edificio conserva para siempre círculos invisibles de 3,1 m de radio (`0,5 + 2,6 m`) que rechazan cualquier empalizada con `"pasa por una pila"`. Lo mismo ocurre cuando un puesto de mercado cambia de rubro `"panos"` a otro (cierra sus pilas de ropa en `main.gd:820`).
  2. **Portón sobre empalizada en demolición:** `WallTool.gate_spot` consulta `Sites.wall_list(sites.sites)` sin filtrar `Sites.demolishing(s)`. El fantasma del portón se dibuja en **verde** (válido) sobre un tramo marcado para demoler; al hacer clic, `sites.cut_for_gate` devuelve `{}` por `demolishing(s)`, y `place_gate` muestra el motivo falso `"el tramo es muy corto para un portón"`.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Filtro de estado faltante (`cerrada`, `demolishing`).
- **Cómo se comprobaría (GUT):** Añadir una pila a `stocks`, marcar `stocks.piles[0]["cerrada"] = true` y llamar `wall_tool._blocked_why(stocks.piles[0].uso, 0.5)`: devuelve `"una pila"` en lugar de `""`. Para el portón, marcar un tramo de 10 m con `sites.mark_demolish(id)` y comprobar que `wall_tool.gate_spot(mid)` devuelve un diccionario no vacío (`valid == true`) y `wall_tool.place_gate(mid)` falla con `why_not == "el tramo es muy corto para un portón"`.

---

### Hallazgo 7 — `Sites.fence_obstacles` del `"mercado"` agrega cajas `2,9 × 2,2 m` redundantes que se superponen con las de cada `"puesto"` y tapan `Market.COUNTER` (`z = −0,5`)

- **Archivos y líneas:** `src/work/sites.gd:271-272`, `src/work/sites.gd:1942-1952`, `src/nav/nav_builder.gd:419-423`, `src/main/main.gd:656, 911-917`, `src/work/market.gd:12-16, 36-37`, `src/work/marketplace.gd:9-13`.
- **Código citado:**

```gdscript
# src/work/sites.gd:271-272
	"puesto": {"nombre": "puesto de mercado", "fem": false, "pide": {"madera": 5}, "trabajo": 45.0, "radio": 1.8, "constructores": 2,
		"mercado": true, "armazon": "armazon_puesto", "solido": [2.3, 0.6], "solido_c": [0.0, 0.55],
```

```gdscript
# src/work/sites.gd:1942-1952
	if info.get("mercado_area", false):   # el mercado (7-dic): cada puesto, una caja; los pasillos quedan libres
		var out_m: Array = []
		for sl in market_slots(s):
			var c: Vector3 = Vector3(sl[0].x, float(s.pos.y), sl[0].z)
			out_m.append([c, 1.9, c, 1.45, 1.1, Marketplace.yaw_of(sl[1]), "caja"])
		return out_m
	if info.has("solido"):   # una casa: su planta, girada como el edificio (NavBuilder.shape_of, "caja")
		var hx: float = float(info.solido[0]) * 0.5 + SOLID_PAD
		var hz: float = float(info.solido[1]) * 0.5 + SOLID_PAD
		var c: Vector3 = s.pos + Basis(Vector3.UP, float(s.yaw)) * solid_center(info)
		return [[c, Vector2(hx, hz).length(), c, hx, hz, float(s.yaw), "caja"]]
```

```gdscript
# src/nav/nav_builder.gd:419-423
	if ob.size() >= 7 and ob[6] == "caja":
		for q in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			var w := b * Vector3(q.x * float(ob[3]), 0.0, q.z * float(ob[4]))
			pts.append(Vector3(c.x + w.x, ob[0].y, c.z + w.z))
		return pts
```

```gdscript
# src/work/market.gd:12-15
## Dónde atiende el mercader, en coordenadas del puesto (+Z es el frente: el mostrador mira para ahí),
## y hacia dónde mira. Detrás del mostrador (que va adelante, en z 0,25 … 0,85: Sites "solido_c"),
## afuera de lo que se recorta de la malla (con SOLID_PAD), bajo el toldo.
const COUNTER := Vector3(0.0, 0.0, -0.5)
```

```gdscript
# src/main/main.gd:911-917
	if String(s.tipo) == "mercado" and not bool(s.get("abierto", false)):
		...
		var ids := sites.open_market(id, Marketplace.assign_rubros(n, Market.supply(stocks, sites)), heights)
		...
	if nav and nav.tiles > 0:
		for ob in Sites.fence_obstacles(s): nav.add_obstacle_entry(ob)
```

- **Qué falla (escenario concreto):** Al terminarse un `"mercado"` por área, `open_market` crea un `"puesto"` real en cada slot `sl[0]` y emite `changed` para cada uno (`sites.gd:1243`), recortando en la malla su caja `"solido"` (`x ∈ [−1,65, +1,65], z ∈ [−0,25, +1,35]`), diseñada expresamente para que `Market.COUNTER` (`z = −0,5`) quede **caminable** detrás del mostrador bajo el toldo. Acto seguido, `main.gd:916-917` (y al cargar, `main.gd:656`) vuelve a recortar `Sites.fence_obstacles(mercado)`, añadiendo **una segunda caja superpuesta** por cada puesto con semianchos `hx = 1,45 m` y `hz = 1,1 m` centrada en `sl[0]` (`z ∈ [−1,1, +1,1]`). Ese recorte redundante entierra por completo `Market.COUNTER` (`z = −0,5`) a 0,6 m dentro del obstáculo (1,1 m desde el borde caminable tras sumar `AGENT_RADIUS = 0,5 m`). Peor aún: entre dos filas de puestos espalda con espalda (`STALL_D + BACK_GAP = 3,6 m`, `marketplace.gd:10-13`), las cajas `hz = 1,1 m` dejan un hueco libre de `3,6 − 2,2 = 1,4 m`, que tras restar `2 × AGENT_RADIUS` (`1,0 m`) queda en `0,4 m < CELL (0,5 m)` y cierra el corredor trasero. Como resultado, los mercaderes de un mercado por área **no pueden pararse detrás del mostrador** y quedan atendiendo desde afuera del puesto (por delante o al extremo de la fila).
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Inconsistencia geométrica / duplicación de obstáculos de navegación.
- **Cómo se comprobaría (GUT):** Construir un `"mercado"` rectangular que aloje al menos una fila, llamar `sites.open_market(...)` y comprobar con `NavBuilder.shape_of(Sites.fence_obstacles(mercado)[0])` que el punto `Market.counter_spot(puesto)` cae estrictamente dentro del rectángulo proyectado `[−1,45..+1,45] × [−1,1..+1,1]`, y que `fences` contiene dos obstáculos por cada puesto (el del `mercado` y el del `puesto`).

---

### Hallazgo 8 — `Sites.start_upgrade` y `Sites.start_town_upgrade` no validan los requisitos de nivel y `SiteCard` solo refresca cada 0,25 s reales

- **Archivos y líneas:** `src/work/sites.gd:1580-1592`, `src/work/sites.gd:1653-1665`, `src/ui/site_card.gd:213-220`, `src/ui/site_card.gd:1816-1824`, `src/ui/site_card.gd:1891, 1908`.
- **Código citado:**

```gdscript
# src/work/sites.gd:1580-1592
## Empieza la mejora de una casa al nivel que sigue. false si no se puede (no es casa, ya se mejora, es
## del último nivel). Los requisitos los mira quien la pide (la ficha, con HouseLevels.check).
func start_upgrade(id: int) -> bool:
	var s := get_site(id)
	if not is_home(s) or String(s.tipo) != "choza" or s.has("mejora") or demolishing(s): return false
	var nx := HouseLevels.next_level(level_of(s))
	if nx < 0 or (nx > TownHall.house_level_allowed(town_level()) and not unlock_all): return false
	s["mejora"] = {"nivel": nx, "llego": {}, "trabajo": 0.0}
```

```gdscript
# src/work/sites.gd:1653-1665
## Empieza la mejora del ayuntamiento al nivel que sigue. false si no se puede (no está terminado, ya se mejora, se
## desarma, es el último). Los requisitos los mira quien la pide (la ficha, con TownHall.can_upgrade).
func start_town_upgrade(id: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or String(s.tipo) != TownHall.TIPO or String(s.estado) != "lista" or s.has("mejora") or demolishing(s): return false
	var nx := level_of(s) + 1
	if nx > TownHall.MAX_LEVEL: return false
	s["mejora"] = {"nivel": nx, "llego": {}, "trabajo": 0.0}
```

```gdscript
# src/ui/site_card.gd:213-220 y 1816-1824
func _process(delta: float) -> void:
	if selected < 0: return
	_draw_worker_lines()
	_tick -= _rt.step()
	if _tick > 0.0: return
	_tick = 0.25
	_refresh()
...
	_grow_btn.pressed.connect(func():
		if String(sites.get_site(selected).get("tipo", "")) == TownHall.TIPO:
			if sites.start_town_upgrade(selected):
				Events.say("Se va a mejorar el ayuntamiento: los peones traen el material y lo levantan.", "info")
		elif sites.start_upgrade(selected):
			Events.say("Se va a mejorar la casa: los peones traen el material y la levantan, con la familia adentro.", "info")
		else:
			Events.say("La casa todavía no puede crecer: mirá lo que le falta en su ficha.", "warning")
		_refresh())
```

- **Qué falla (escenario concreto):** El jugador tiene abierta la ficha (`SiteCard`) de una choza o del ayuntamiento con los requisitos recién cumplidos (`_grow_btn.disabled == false`). En la ventana de hasta 0,25 s reales entre refrescos (`_tick = 0.25`, hasta 1,25 s de juego a velocidad ×5), deja de cumplirse un requisito (por ejemplo: alguien consume las hierbas bajando del umbral, la casa quema su último atado de leña, muere un residente o cambia el día cayendo la variedad de comidas de los últimos 3 días). Si el jugador hace clic en `"Mejorar"` antes del próximo `_refresh()`, el botón sigue habilitado y el callback llama directamente a `sites.start_town_upgrade(selected)` o `sites.start_upgrade(selected)` **sin reevaluar `TownHall.can_upgrade` ni `HouseLevels.check`**. Como `Sites` delega la validación por completo en la ficha, la mejora arranca igualmente sin cumplir las reglas del juego.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Media.
- **Clase de error:** Ventana temporal en UI / falta de validación en el estado de dominio.
- **Cómo se comprobaría (GUT):** Abrir `SiteCard` sobre una choza que cumple requisitos (o el ayuntamiento), mutar el estado para que deje de cumplirlos (p. ej. vaciar `hierbas` o sacar a los residentes), emitir `_grow_btn.pressed.emit()` antes de que corra `_refresh()` y comprobar que `s.has("mejora")` pasa a `true` pese a que `HouseLevels.check` / `TownHall.can_upgrade` devuelven `false`.

---

### Hallazgo 9 — `BuildTool._unhandled_input` no filtra `KEY_NONE` (`0`): teclas muertas o sin mapear activan `"almacen"`

- **Archivos y líneas:** `src/ui/build_tool.gd:14`, `src/ui/build_tool.gd:553-559`.
- **Código citado:**

```gdscript
# src/ui/build_tool.gd:14
	["pozo", "Pozo (Z)", KEY_Z], ["granero", "Granero (O)", KEY_O], ["almacen", "Almacén", KEY_NONE], ["saladero", "Saladero (U)", KEY_U], ...
```

```gdscript
# src/ui/build_tool.gd:553-559
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		for o in OPTIONS:
			if event.keycode == o[2]:
				set_active(not (active and tipo == o[0]), o[0])
				get_viewport().set_input_as_handled()
				return
```

- **Qué falla (escenario concreto):** En Godot 4, `KEY_NONE` vale `0`. Varias teclas del sistema operativo (teclas muertas como `´`, `` ` ``, `^` en distribuciones en español, teclas multimedia o de composición IME) entregan `InputEventKey` con `event.keycode == KEY_NONE` (`0`). Al no verificar `int(o[2]) != KEY_NONE`, el bucle `for o in OPTIONS` coincide siempre con la primera entrada sin atajo (`"almacen"`, línea 14) y llama `set_active(..., "almacen")`: si aún no hay ayuntamiento de nivel 1 dispara el aviso *"Pide el ayuntamiento de nivel 1"*, y si ya está desbloqueado prende o apaga el fantasma del almacén inesperadamente.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Baja.
- **Clase de error:** Condición de frontera en entrada (`KEY_NONE == 0`).
- **Cómo se comprobaría (GUT):** Crear un `InputEventKey` con `pressed = true`, `keycode = KEY_NONE`, pasarlo a `build_tool._unhandled_input(ev)` con `sites.unlock_all = true` y verificar que `build_tool.active == true` y `build_tool.tipo == "almacen"`.

---

### Hallazgo 10 — `Roads._merge_small` al partir un camino puede degradar un tramo mejorado o dejar piedra atrapada que `cancel_upgrade` nunca devuelve

- **Archivos y líneas:** `src/work/roads.gd:516-536`, `src/work/roads.gd:828-847`.
- **Código citado:**

```gdscript
# src/work/roads.gd:517-535
static func _merge_small(pieces: Array) -> Array:
	var out := pieces.duplicate()
	var k := 0
	while k < out.size() and out.size() > 1:
		var t: Dictionary = out[k]
		if float(t.b) - float(t.a) >= MIN_PIECE:
			k += 1
			continue
		var j := k - 1 if k > 0 else k + 1
		var o: Dictionary = out[j]
		var longer: Dictionary = o if float(o.b) - float(o.a) >= float(t.b) - float(t.a) else t
		...
		var merged := {"a": minf(float(t.a), float(o.a)), "b": maxf(float(t.b), float(o.b)), "nivel": int(longer.nivel), "meta": maxi(int(t.meta), int(o.meta)), "trabajo": 0.0, "tapan": tapan,
			"piedra": int(t.get("piedra", 0)) + int(o.get("piedra", 0)), "mejora": bool(t.get("mejora", false)) or bool(o.get("mejora", false))}
		out[mini(k, j)] = merged
		out.remove_at(maxi(k, j))
		k = 0
	return out
```

```gdscript
# src/work/roads.gd:833-841 (cancel_upgrade)
	for k in (r.tramos as Array).size():
		var t: Dictionary = r.tramos[k]
		if not bool(t.get("mejora", false)): continue
		t.mejora = false
		if int(t.meta) <= int(t.nivel): continue
		t.meta = maxi(int(t.nivel), 0)
		var n := int(t.get("piedra", 0))
		t.piedra = 0
```

- **Qué falla (escenario concreto):** Un camino está a mitad de una mejora a grava (`nivel 0 → meta 1`): el tramo 0 (12 m) ya fue mejorado (`nivel = 1, meta = 1, piedra = 0`) y el tramo 1 (12 m) todavía es de tierra con piedras esperando (`nivel = 0, meta = 1, piedra = 2`). El jugador empalma otro camino formando un cruce a 2 m dentro del tramo 1 (`< MIN_PIECE = 3.0 m`). `Roads.split` crea un pedazo corto de 2 m al final de la mitad izquierda y llama `_merge_small`:
  - **Caso A (`longer` es el tramo mejorado, `nivel = 1`):** `merged` hereda `nivel = 1`, `meta = 1`, `mejora = true` y suma `piedra = 2` del tramo vecino si el pedazo corto fue el de tierra entero o viceversa; cuando `nivel == meta` y `piedra > 0`, `cancel_upgrade` ejecuta `if int(t.meta) <= int(t.nivel): continue` (`roads.gd:837`) y **nunca devuelve esas piedras** (ni el tramo las vuelve a consumir).
  - **Caso B (`longer` es el tramo sin mejorar, `nivel = 0`, y el pedazo corto es de un tramo ya mejorado, `nivel = 1`):** `merged` queda en `nivel = 0` — los metros ya mejorados a grava se degradan silenciosamente a tierra y su piedra ya gastada no se devuelve ni se descuenta.
- **Certero / Sospecha:** **Seguro.**
- **Gravedad:** Baja.
- **Clase de error:** Caso borde en fusión de tramos (`_merge_small`).
- **Cómo se comprobaría (GUT):** Llamar `Roads._merge_small([{"a": 0.0, "b": 10.0, "nivel": 1, "meta": 1, "trabajo": 0.0, "tapan": [], "piedra": 0, "mejora": true}, {"a": 10.0, "b": 12.0, "nivel": 0, "meta": 1, "trabajo": 0.0, "tapan": [], "piedra": 2, "mejora": true}])`: devuelve un único tramo con `nivel == 1, meta == 1, piedra == 2`, sobre el cual `cancel_upgrade` devuelve `0` dejando `piedra == 2` atrapada. Y con `nivel: 0` en el tramo largo y `nivel: 1` en el corto, el tramo resultante degrada `nivel` a `0`.

---

## Lo que se revisó y estaba bien

- **Contabilidad de mejoras al demoler (`sites.gd:1810-1814` y `1387-1412`):** al completarse una mejora de casa o ayuntamiento, `Sites.work` suma `s.mejora.llego` a `s.llego`, así que `demolish_yield` devuelve tanto el costo original como todos los materiales de las mejoras completadas.
- **Bloqueo mutuo entre mejora y demolición (`sites.gd:1427, 1584, 1657`, `demolition.gd:53`):** no se puede marcar para demoler una obra con mejora en curso ni iniciar una mejora sobre una obra en demolición; el ayuntamiento no se puede demoler y los puestos de un mercado se demuelen únicamente junto con su mercado padre.
- **Adopción de marcas de tala entre obras y caminos (`sites.gd:2044-2050`, `roads.gd:540-551`, `site_card.gd:503-506`, `road_card.gd:421-424`):** cancelar una obra pasa sus marcas compartidas a otras obras y luego a caminos (`roads.adopt_marks`); quitar un camino las pasa a obras (`sites.adopt_marks`) antes de desmarcar en `harvest`.
- **Conservación de troncos al cortar una empalizada para un portón (`sites.gd:1176-1198`, `walls.gd:52-64, 224-246`):** al cortar un muro terminado, `modules_of(left) + modules_of(right)` nunca supera `modules_of(l)` (el hueco del portón resta 3 m = 1,5 módulos, mayor que el redondeo máximo de 1 módulo entre ambas mitades), así que no se duplican troncos y el sobrante `left > 0` vuelve a la pila vía `wall_tool.refund`.
- **Rutas por caminos (`road_routes.gd`, `people_sim.gd:3220-3260`):** `RoadRoutes` cachea las cajas por `roads.version`, valida la ganancia real con la navegación (`still_worth`) y `PeopleSim._road_route` descarta rutas que crucen empalizadas cerradas o zonas de lobos/jabalíes.
- **Postura, rastro y vuelta al corral de bueyes (`oxen.gd`, `oxen_run.gd:290-388`):** al soltarse o interrumpirse un boyero (`_drop` → `oxen.give_back`), `_follow` borra `_trails[id]` y activa `_home_pending = true` para que el buey regrese solo; al demolerse un corral, `corral_gone()` reubica al buey en otro corral con lugar o en la estaca del campamento.
- **Candados del menú de construir (`build_menu.gd`, `toolbar.gd:446-458`, `build_tool.gd:150, 205`):** los candados por nivel de ayuntamiento, límite de torres de vigía, ayuntamiento único y vetas de hierro agotadas se reflejan en el menú cada 0,5 s y se revalidan en `BuildTool.set_active` y `BuildTool.check`.
- **Limpieza de estado de `SiteCard` y `RoadCard`:** confirmar la cancelación de mejora requiere doble clic con temporizador (`_grow_cancel_armed`, `_cancel_armed`), y al cerrar o borrarse una obra `SiteCard._refresh` cierra la ficha limpiamente.
