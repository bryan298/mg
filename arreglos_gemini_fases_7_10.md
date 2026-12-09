# Arreglos de la auditoría — Fases 7 a 10

- **Proyecto:** Salmar (Godot 4.7.2 / GDScript 2.0)
- **Rama de trabajo:** `gemini/arreglos-fases-7-10` (creada desde `reinicio` en commit `212bae8`; `reinicio` sin tocar y sin `push`)
- **Reglas aplicadas:** secciones `0` y `0b` de `docs/AUDITORIA_GEMINI.md`

---

## Resumen general

| Fase | Informe base | Hallazgos revisados | Reales y arreglados | Ya resueltos (total o parcial) en `212bae8` | Anotados sin tocar (decisión de diseño / pipeline de arte) | Pruebas nuevas | Commit de la fase |
|---|---|---:|---:|---:|---:|---:|---|
| **Fase 7** | `revision_gemini_fase_7.md` | 10 | 9 completos + 1 resto (`roads.returned`) | 1 parcial (F7-02 `_on_site_cancelled` resuelto en Fase 5) | 1 subcaso de diseño (F7-10 Caso B: fusión con tramo corto ya mejorado) | 11 (`test_revision_fase7.gd`) | `640b345` |
| **Fase 8** | `revision_gemini_fase_8.md` | 7 | 7 | 0 | 0 | 7 (`test_revision_fase8.gd`) | `a350ac5` |
| **Fase 9** | `revision_gemini_fase_9.md` | 8 | 7 + fallback de tarjeta en `SiteCard` | 0 | 1 de arte (F9-08: 4 archivos `.glb`/`.png` ausentes cubiertos por fallback) | 7 (`test_revision_fase9.gd`) | `463b653` |
| **Fase 10** | `revision_gemini_fase_10.md` | 9 | 8 nuevos + 1 compartido con F8-05 | 0 | 0 | 9 (`test_revision_fase10.gd`) | Commit de cierre (Fase 10) |
| **Total** | — | **34** | **33** | **1 parcial** | **2 notas (diseño / arte)** | **34** | **4 commits (1 por fase)** |

---

## Fase 7 — Obras: construir, mejorar, demoler (`revision_gemini_fase_7.md`)

- **Commit:** `640b345` — `fix(obras): fase 7 de la auditoría (carretillas/bueyes bloqueados, demoler atómico, colocación y mejoras)`
- **Archivo de pruebas:** `test/unit/test_revision_fase7.gd` (11 pruebas: 0/11 antes → 11/11 después)

### F7-01 — `Barrows.near_free` ignora `sites.blocked`
- **Verificación en `212bae8`:** **Real y vigente.** Un depósito marcado inalcanzable seguía siendo elegido en cada cuadro para `"acarrear"` y `"piedra_camino"`, atrapando al peón en bucle.
- **Qué se cambió:**
  - `src/work/barrows.gd:75-87`: `near_free` recibe `now: float = -1.0` y saltea depósitos con `sites.blocked(int(s.id), now)`.
  - `src/people/decider.gd:1156` y `src/people/decider.gd:1230`: ambas llamadas (`"acarrear"` y `"piedra_camino"`) pasan `Barrows.PICKUP_M, now`.
- **Prueba GUT:** `test_f7_01_barrows_near_free_saltea_deposito_bloqueado` (`test/unit/test_revision_fase7.gd:38-51`).

### F7-02 — Cancelar obra/mejora o devolver piedra de camino sin pila abierta pierde recursos
- **Verificación en `212bae8`:** **Parcialmente ya resuelto en Fase 5.** `Main._on_site_cancelled` ya había sido corregido en `212bae8` usando `stocks.keep_loose`, pero el conector de `roads.returned` (`src/main/main.gd:241-242`) todavía descartaba la piedra devuelta si todas las pilas de `"piedra"` estaban cerradas.
- **Qué se cambió:**
  - `src/people/stocks.gd:221-225`: nuevo método `deposit_or_loose(kind, n, at)` que deposita en `drop_pile` o resguarda en `keep_loose`.
  - `src/main/main.gd:241-242` y `src/main/main.gd:1041-1043`: unificados `roads.returned` y `_on_site_cancelled` sobre `stocks.deposit_or_loose`.
- **Prueba GUT:** `test_f7_02_piedra_de_camino_sin_pila_abierta_va_a_loose` (`test/unit/test_revision_fase7.gd:55-63`).

### F7-03 — `Main.demolish_site` ejecuta `forget_sites` antes del segundo `Demolition.why_not`
- **Verificación en `212bae8`:** **Real y vigente.** Si alguien afectado por la demolición llevaba en la mano un bien cuya única pila era la del edificio demolido, `forget_sites` ya había desalojado/despedido antes de que el segundo `why_not` abortara.
- **Qué se cambió:**
  - `src/people/people_sim.gd:3214-3240`: extraído `_hits_sites` y añadido `carried_by_affected(ids, piles)` para listar qué bienes en mano volverían a pila si se interrumpiera a los afectados.
  - `src/work/demolition.gd:46-58`: `Demolition.why_not(sites, stocks, id, extra_kinds = [])` incluye `extra_kinds` al comprobar `no_place`.
  - `src/main/main.gd:1051-1067`: `demolish_site` valida `Demolition.why_not(sites, stocks, id, carried)` **antes** de ejecutar `people_sim.forget_sites(ids, own)`.
- **Prueba GUT:** `test_f7_03_demoler_comprueba_carga_antes_de_forget_sites` (`test/unit/test_revision_fase7.gd:67-96`).

### F7-04 — El boyero no contempla corrales inalcanzables y `Oxen.hold` bloquea el acarreo manual
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/people_sim.gd:3605-3613`: añadido el caso `"buey"` en `_unreachable_work`, marcando inalcanzable el corral del buey (`sites.mark_unreachable(pen_id, until)`).
  - `src/people/decider.gd:389-394`: si `ctx_sites.blocked(int(job_site.id), now)` es verdadero, el boyero no intenta sacar el buey y pasa a ayudar como peón.
  - `src/work/oxen.gd:144`: `Oxen.hold` saltea corrales con `sites.blocked(int(pen_id), now)` para que los peones libres puedan acarrear a mano.
- **Prueba GUT:** `test_f7_04_corral_inalcanzable_bloquea_buey_y_suelta_ox_hold` (`test/unit/test_revision_fase7.gd:100-136`).

### F7-05 — Validaciones omitidas en herramientas de colocación (`BuildTool`, `FieldTool`, `MarketTool`, `WallTool`, `VillagerCard`)
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/main/main.gd:564-607`: `ruins` se calcula antes de configurar `build_tool` y `field_tool` (y `field_tool` recibe además `VeinsView.obstacles`); `market_tool` recibe `roads` y `wildlife`; `card.tools` incluye `market_tool`.
  - `src/ui/build_tool.gd:295-297, 319-321`: `check_trace` (cementerio) valida `sites.build_locked(tipo)` y `wildlife.danger_place`.
  - `src/ui/market_tool.gd:14-15, 188-245`: `MarketTool.check` valida `sites.build_locked("mercado")`, `roads` (bordes, puestos y puntos interiores), `wildlife.danger_place` y cruce de aristas (`_polys_overlap` con `Walls.cross_t`) contra campos y otros mercados.
  - `src/ui/wall_tool.gd:198-200, 267-271`: `WallTool.check` y `WallTool.gate_spot` validan `sites.build_locked`.
- **Pruebas GUT:** `test_f7_05_market_tool_cruce_caminos_fauna_y_candado` y `test_f7_05_cementerio_check_trace_fauna_y_candado` (`test/unit/test_revision_fase7.gd:140-180`).

### F7-06 — `WallTool._blocked_why` no saltea pilas cerradas y `gate_spot` no filtra muros en demolición
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/wall_tool.gd:183`: `_blocked_why` ignora pilas con `cerrada == true`.
  - `src/ui/wall_tool.gd:282-286`: `gate_spot` rechaza tramos con `Sites.demolishing(...)` informando `"esa empalizada se está desarmando"`.
- **Prueba GUT:** `test_f7_06_wall_tool_pilas_cerradas_y_muro_en_demolicion` (`test/unit/test_revision_fase7.gd:184-202`).

### F7-07 — `Sites.fence_obstacles` del `"mercado"` duplica cajas y tapa `Market.COUNTER`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/sites.gd:2011-2022`: cuando el mercado por área ya abrió sus puestos (`abierto == true`), `Sites.fence_obstacles` devuelve `[]` (cada `"puesto"` ya aporta su propia caja sólida); antes de abrir, calcula las cajas con las dimensiones y `solid_center` reales de `"puesto"`, dejando `Market.COUNTER` (`z = -0.5`) libre en la malla.
- **Prueba GUT:** `test_f7_07_mercado_fence_obstacles_no_tapa_mostrador` (`test/unit/test_revision_fase7.gd:206-222`).

### F7-08 — Ventana de 0,25 s en `SiteCard` permite iniciar mejoras sin cumplir requisitos
- **Verificación en `212bae8`:** **Real y vigente.** (`Sites.start_upgrade` y `Sites.start_town_upgrade` se mantienen puros de estado para pruebas/sondas, como indica su contrato, y su único llamador en el juego es `SiteCard`).
- **Qué se cambió:**
  - `src/ui/site_card.gd:1868-1881, 1936, 1971-1982`: extraído `_grow_tx_for(s, is_town)` y reevaluado en el instante del clic de `_grow_btn` antes de llamar a `start_town_upgrade` o `start_upgrade`.
- **Prueba GUT:** `test_f7_08_site_card_revalida_al_pulsar_mejorar` (`test/unit/test_revision_fase7.gd:226-247`).

### F7-09 — `BuildTool._unhandled_input` no excluye `KEY_NONE` (`0`)
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/build_tool.gd:562`: exige `int(o[2]) != KEY_NONE and event.keycode == o[2]`.
- **Prueba GUT:** `test_f7_09_build_tool_ignora_key_none` (`test/unit/test_revision_fase7.gd:251-262`).

### F7-10 — `Roads._merge_small` y `Roads.cancel_upgrade` con piedra sobrante / degradación de tramo corto
- **Verificación en `212bae8`:** **Parcialmente real + subcaso de diseño.**
  - **Caso A (bug real, arreglado):** si al fusionar dos pedazos el tramo resultante quedaba en `nivel >= meta`, conservaba `mejora = true`; y si un tramo tenía `meta <= nivel` con `piedra > 0`, `cancel_upgrade` lo saltaba sin devolver la piedra.
    - Cambiado en `src/work/roads.gd:534-538` (`merged_up` falso cuando `merged_meta <= merged_lvl`) y `src/work/roads.gd:851-855` (`cancel_upgrade` devuelve cualquier `piedra > 0` aunque `meta <= nivel`).
    - **Prueba GUT:** `test_f7_10_roads_merge_small_y_cancel_upgrade_no_atrapan_piedra` (`test/unit/test_revision_fase7.gd:266-285`).
  - **Caso B (decisión de diseño — NO tocado para no facilitar el juego, regla `0b.4`):** cuando un empalme parte un tramo ya mejorado (`nivel 1`) dejando una punta de `< 3 m` que se fusiona con un tramo vecino largo sin mejorar (`nivel 0`), el código actual aplica la regla explícita del comentario (`"el nivel del más largo"`, `nivel 0`).
    - *Opción 1 (actual):* mantener el nivel del tramo más largo sin reembolso.
    - *Opción 2:* mantener el nivel del más largo y reembolsar en `split` la piedra proporcional de los `< 3 m` degradados.
    - *Opción 3:* no fusionar pedazos que tengan distinto `nivel` ya construido (permitir tramos `< 3 m` si cambia el pavimento).

---

## Fase 8 — Familias y población (`revision_gemini_fase_8.md`)

- **Commit:** `a350ac5` — `fix(familias): fase 8 de la auditoría (cuentas, una casa por familia, cunas, botes y partidas)`
- **Archivo de pruebas:** `test/unit/test_revision_fase8.gd` (7 pruebas: 0/7 antes → 7/7 después)

### F8-01 — `Ledger` omite materiales de obras/caminos en `usado` y despensas/puestos en `hay`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/ledger.gd:126-154`: `Ledger.counters(stocks, sites, roads = null)` suma en `usado` los materiales entregados a obras (`llego`), mejoras en curso (`mejora.llego`) y caminos (`t.piedra` más la piedra asentada en niveles `1..t.nivel`), evitando doble conteo con `r.lost` al demoler.
  - `src/work/ledger.gd:172-193`: `Ledger._piles_now(stocks, sites = null)` suma pilas abiertas, `stocks.loose`, despensas (`Sites.pantry_of`), leña/carbón en casas y puestos (`Sites.is_store`) y carga de carboneras.
  - `src/main/main.gd:254, 257`: pasa `roads` a `ledger.record` y `ledger.start`.
- **Prueba GUT:** `test_f8_01_ledger_cuenta_construccion_y_despensas` (`test/unit/test_revision_fase8.gd:26-52`).

### F8-02 — `Homes.plan` (paso 0) y `FamiliesRun.home_for` mezclan dos familias en una casa y aceptan casas en demolición
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/homes.gd:64, 82-130`: filtra `not Sites.demolishing(s)` y lleva `house_fam` (`casa → familia`) en el paso 0 para que una familia nunca ocupe la vivienda de otra familia.
  - `src/people/families_run.gd:67, 92, 102-110`: excluye casas en demolición y casas donde ya vive otra familia (`Homes.family_members`).
- **Prueba GUT:** `test_f8_02_una_casa_una_familia_y_no_en_demolicion` (`test/unit/test_revision_fase8.gd:56-93`).

### F8-03 — Bebé sin casa tras demolición desaparece hasta cumplir 2 años
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/people_sim.gd:429-433`: si `p.in_cradle` y `p.home < 0` (con `sites != null`), ubica al bebé en `manta_of(p)` (o `camp`) en lugar de dejarlo en el lote demolido.
  - `src/world/cradles_view.gd:33-66`: dibuja una cuna en el campamento (`_nodes[-p.id]`) para cada bebé en cuna sin vivienda válida, y la retira al mudarse o cumplir 2 años.
- **Prueba GUT:** `test_f8_03_bebe_sin_casa_tiene_cuna_en_campamento` (`test/unit/test_revision_fase8.gd:97-123`).

### F8-04 — `ArrivalsRun.free_beds` y `Main._check_waiting` ignoran `family_house`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/arrivals_run.gd:46-68`: `free_beds()` excluye casas en demolición y casas que ya pertenecen a una familia, y descuenta a quienes hoy duermen sin techo de las camas abiertas.
  - `src/people/families_run.gd:71-88` y `src/main/main.gd:1196-1200`: nuevo `FamiliesRun.waiting_notice()` (usado por `Main._check_waiting()`) que evalúa `Families.waiting_text` únicamente con las camas libres de casas sin familia ni demolición (conservando `free_by_house()` intacto para nacimientos dentro de la propia casa familiar).
- **Prueba GUT:** `test_f8_04_cupo_botes_y_aviso_respetan_casas_de_familia` (`test/unit/test_revision_fase8.gd:127-155`).

### F8-05 — `People.add_family` emite `changed` en vez de `added`
- **Verificación en `212bae8`:** **Real y vigente** (también reportado en Fase 10 como `F10-03` junto con `add_arrivals`).
- **Qué se cambió:**
  - `src/people/people.gd:104, 148`: `add_arrivals` y `add_family` emiten `added.emit(p.id)` por cada persona nueva en lugar de `changed.emit()`.
  - `src/people/people_sim.gd:148-151`: `people.added` marca `_speed_day = -1`, `homes_dirty = true` y `jobs_dirty = true` sin llamar a `_forget()`.
- **Prueba GUT:** `test_f8_05_add_family_emite_added_sin_borrar_caminos` (`test/unit/test_revision_fase8.gd:159-178`).

### F8-06 — `ArrivalsRun._landing` se cachea sin revalidar cuando cambia la malla
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/people_sim.gd:122, 347`: `world_version` se incrementa en cada `world_changed()`.
  - `src/people/arrivals_run.gd:25-27, 75-89`: `landing()` guarda `_landing_ver` y revalida `_reachable(_landing.beach)` cuando `people_sim.world_version` cambia (empalizadas u obras nuevas).
- **Prueba GUT:** `test_f8_06_arrivals_landing_revalida_si_se_bloquea_la_playa` (`test/unit/test_revision_fase8.gd:182-206`).

### F8-07 — `PeopleSim.leave` no libera al rescatador si un familiar se va mientras lo llevan al hombro
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/people_sim.gd:1837-1844`: si `q.carried_by >= 0`, limpia `rescuer.carry` e interrumpe al rescatador que permanece en la isla.
- **Prueba GUT:** `test_f8_07_leave_libera_al_rescatador_del_familiar_caido` (`test/unit/test_revision_fase8.gd:210-231`).

---

## Fase 9 — La interfaz (`revision_gemini_fase_9.md`)

- **Commit:** `463b653` — `fix(ui): fase 9 de la auditoría (velocidad, scroll de oficios, puestos por rubro, almacenes, bueyes e íconos)`
- **Archivo de pruebas:** `test/unit/test_revision_fase9.gd` (7 pruebas: 0/7 antes → 7/7 después)

### F9-01 — `TopBar`: sincronizado de `_speed_btns` inalcanzable después de `return` en `_face()`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/top_bar.gd:142-143, 183`: movido el bucle de sincronización `set_pressed_no_signal` desde después del `return` de `_face()` al final de `_refresh()`.
- **Prueba GUT:** `test_f9_01_top_bar_sincroniza_botones_de_velocidad` (`test/unit/test_revision_fase9.gd:25-40`).

### F9-02 — `ProfessionsWindow`: 31 filas sin `ScrollContainer` se salen de la pantalla
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/professions_window.gd:136-203`: anclado `_panel` con margen inferior (`offset_bottom = -96.0`) y envuelta la lista de 31 oficios en un `ScrollContainer` (`ListaOficios`), manteniendo fijos arriba `"Peones libres"` y abajo `"Construyen ahora"`.
- **Prueba GUT:** `test_f9_02_professions_window_tiene_scroll_y_entra_en_pantalla` (`test/unit/test_revision_fase9.gd:44-53`).

### F9-03 — `SiteCard.stall_text` muestra `"0 de 0"` fuera de rubro y oculta la ropa de `"panos"`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/site_card.gd:744-750, 1140-1160`: `stall_text` formatea únicamente los bienes con cupo en el rubro del puesto y recibe el inventario `clothes` (`Market.clothes_piles`) para mostrar abrigos, túnicas y zapatos en los puestos de `"panos"`.
- **Prueba GUT:** `test_f9_03_stall_text_por_rubro_y_ropa_de_panos` (`test/unit/test_revision_fase9.gd:57-85`).

### F9-04 — `SiteCard.store_pickup_note` corta con `break` en el primer almacén/granero
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/site_card.gd:947-991`: evalúa todos los almacenes/graneros terminados priorizando `insumo` > cercano con trabajadores > cercano pegado / sin trabajadores > lejano.
- **Prueba GUT:** `test_f9_04_store_pickup_note_elige_almacen_cercano_con_gente` (`test/unit/test_revision_fase9.gd:89-110`).

### F9-05 — Botones `+` de `SiteCard` y `ProfessionsWindow` permiten más boyeros que bueyes
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/site_card.gd:729-731, 1441-1450`: limita `_plus` a `mini(max_n, oxen.in_pen(id).size())` en corrales.
  - `src/ui/professions_window.gd:16, 32-63, 97, 214` y `src/main/main.gd:629`: `ProfessionsWindow` recibe `oxen` y limita `max_cupo_of`, `summary` y `raise` por la cantidad de bueyes del corral.
- **Prueba GUT:** `test_f9_05_botones_mas_no_superan_bueyes_del_corral` (`test/unit/test_revision_fase9.gd:114-140`).

### F9-06 — `Toolbar.ITEM_ICON` omite 10 bienes cuyos PNG ya existen en `assets/ui/icons/resources/`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/toolbar.gd:14`: añadidos `pescado`, `galleta`, `queso`, `manzanas`, `nabo`, `habas`, `grano`, `agua`, `gavilla` y `lino` apuntando a sus PNG existentes.
- **Prueba GUT:** `test_f9_06_toolbar_item_icon_cubre_todos_los_bienes` (`test/unit/test_revision_fase9.gd:144-150`).

### F9-07 — `ProfessionsWindow` cuenta enfermos/caídos como `"Peones libres"` y demoliciones como `"Construyen ahora"`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/ui/professions_window.gd:51, 109-134`: `summary` filtra `not p.in_cradle and p.sick == "" and p.fallen < 0.0`, y `_refresh` separa quienes desarman obras en demolición (`"desarman: %d"`) e incluye caminos en construcción/acarreo.
- **Prueba GUT:** `test_f9_07_professions_window_peones_libres_y_demolicion` (`test/unit/test_revision_fase9.gd:154-174`).

### F9-08 — Activos faltantes con fallback (`cinta_luto.glb`, `luto_burbuja.png`, `cards/puesto.png`, `pila_agua.glb`)
- **Verificación en `212bae8`:** **Real (nota de pipeline de arte).**
  - **En código UI:** se añadió en `src/ui/site_card.gd:1918` el mismo fallback a `Toolbar.BUILDING_ICONS % tipo` que ya tenía `Toolbar` por si un edificio sin tarjeta entra en `TownHall.LEVELS[*].desbloquea`.
  - **Activos 3D/2D (`assets/`):** no se generaron archivos provisorios (prohibido por `CLAUDE.md` *"Nada de arte provisorio"* y la sección *Arte* de `docs/AUDITORIA_GEMINI.md`, que asigna la generación en Blender a ramas `gemini/arte-<pieza>` con `contrato_modelo.py`). Los fallbacks existentes en `MourningView` y `Toolbar` cubren la ejecución sin errores.

---

## Fase 10 — Rendimiento (`revision_gemini_fase_10.md`)

- **Commit:** commit de cierre de la Fase 10 en `gemini/arreglos-fases-7-10`
- **Archivo de pruebas:** `test/unit/test_revision_fase10.gd` (9 pruebas: 0/8 nuevas antes → 9/9 después)

### F10-01 — `Homes.plan`: paso 2 de intercambios en $O(N^3)$
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/homes.gd:50-61, 159-227`: precalcula la tabla de distancias persona-casa `dist_h` una sola vez ($O(N \cdot H)$), elimina todas las llamadas a `_flat` dentro del bucle `while`, evalúa pares simétricos solo para `j > i` sobre casas no familiares y aplica la poda exacta `cp + cq <= best_gain`, produciendo las mismas mudanzas deterministas.
- **Prueba GUT:** `test_f10_01_homes_plan_intercambios_sin_flat_en_bucle_y_simetrico` (`test/unit/test_revision_fase10.gd:19-40`).

### F10-02 — `Main._check_enclosure` ($N$ `find_path` síncronos) y `world_changed()` global en cada obra con cerca
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/walls.gd:319-342`: nuevo `Walls.apart_from_camp` que deduplica consultas por celda de `2,5 m` lejos de muros y marca como alcanzables las celdas recorridas por caminos exitosos.
  - `src/people/people_sim.gd:346-378`: `world_changed(areas: Array = [])` conserva las caminatas activas que no tocan las áreas `[centro, radio]` de obras no-muro recién terminadas o demolidas (limpiando igualmente `_veto` y `clear_unreachable`).
  - `src/main/main.gd:876-901, 922-934, 963-968, 1098-1100`: separa `_walls_check` (solo muros/portones) de `_nav_world_dirty` (obras comunes con `fence_obstacles`, que ya no disparan `_check_enclosure` ni cancelan caminos lejanos).
- **Prueba GUT:** `test_f10_02_world_changed_local_preserva_caminos_lejanos_y_deduplica_encierro` (`test/unit/test_revision_fase10.gd:44-75`).

### F10-03 — `People.add_family` y `People.add_arrivals` emiten `people.changed`
- **Verificación en `212bae8`:** **Real y vigente** (arreglado en `src/people/people.gd:104, 148` junto con `F8-05`).
- **Prueba GUT:** `test_f10_03_add_arrivals_emite_added_sin_borrar_caminos` (`test/unit/test_revision_fase10.gd:79-98`).

### F10-04 — `Sites.get_site` lineal, `sites.changed` → `Jobs.assign` y `FellingView._rebuild_leftovers`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/sites.gd:310, 351-373, 1171, 1207, 1239, 1265, 1366, 1486, 2292, 2360`: índice `_by_id` para `Sites.get_site(id)` en $O(1)$ con reconstrucción defensiva si cambia el tamaño de `sites`.
  - `src/work/jobs.gd:56-123` y `src/main/main.gd:385-395, 879`: `Jobs.site_sig(s)` ignora `sites.changed` operativos que no cambian puestos/cupos/estado; `Jobs.assign` precalcula `bases` una vez y agrupa por puesto en 1 pasada.
  - `src/world/felling_view.gd:47-74, 309-314`: `_site_footprints` evita reconstruir tocones cuando no cambia la huella geométrica, y `leftovers` usa `length_squared` con `break` al encontrar el primer círculo que tapa el tocón.
- **Prueba GUT:** `test_f10_04_sites_index_jobs_sig_y_felling_huella` (`test/unit/test_revision_fase10.gd:102-123`).

### F10-05 — `PeopleSim._decide(p)`: recorridos $O(N)$ y $O(S)$ sin caché por cuadro
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/people_sim.gd:123-131, 1725-1775, 2208-2209, 2718-2719, 2803-2849, 3119-3185, 3280-3281, 3310-3312`: cachés por cuadro (`frame > 0`) para `_water_sources()`, `fallen_people()`, `_rescues_for(p)` y una grilla espacial de `40 m` (`_taken_grid`, sincronizada al cambiar el plan de `p`) para `_taken_near(p)`; `_hold_frame` solo se invalida si hay `oxen` y se reservó un buey o un material de `Oxen.DRAG_KINDS`.
- **Prueba GUT:** `test_f10_05_people_sim_cachea_contexto_de_decide_por_cuadro` (`test/unit/test_revision_fase10.gd:127-148`).

### F10-06 — `WildlifeRun.tick`: `_near` en $O(A \cdot N)$ en todos los cuadros
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/wildlife_run.gd:100-158`: construye `_folks_grid` (celdas de `LOD_NEAR`) una sola vez por `tick` y evalúa `_near` sobre las 9 celdas vecinas con `absf` y `length_squared()` (sin `sqrt`), dejando a los animales lejanos en $O(1)$.
- **Prueba GUT:** `test_f10_06_wildlife_run_near_usa_grilla_espacial` (`test/unit/test_revision_fase10.gd:152-171`).

### F10-07 — `RoadRoutes._shortest` y `Roads.get_road` lineal
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/work/roads.gd:54, 403, 505, 572, 626-639, 1030, 1054`: índice `_by_id` en `Roads` para `get_road(id)` en $O(1)$ (incluyendo `split` y `remove`).
  - `src/work/road_routes.gd:130-225`: cachea la lista de adyacencia de la red (`_graph_adj`, `_graph_lens`) por `(roads, roads.version)` y parte localmente solo los caminos de entrada y salida en `_shortest`.
- **Prueba GUT:** `test_f10_07_roads_index_y_road_routes_grafo_cacheado` (`test/unit/test_revision_fase10.gd:175-186`).

### F10-08 — `SitesView._process`, `MourningView.mourning_houses` y `PeopleSim._bell_tick`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/world/sites_view.gd:88-89`: evita reasignar `mm.instance_count` cuando no cambió y aprovecha `Sites.get_site` en $O(1)$ (pasando de $O(S^2)$ a $O(S)$).
  - `src/world/mourning_view.gd:30-43`: `mourning_houses` indexa las casas válidas en $O(S)$ y recorre `ppl` en $O(N)$ ($O(N + S)$).
  - `src/people/people_sim.gd:2376-2378, 2399, 2611-2616`: `_bell_tick` prefiltra las casas terminadas una vez por tick y las pasa a `_shelter_from_bell(q, bell, bell_homes)`.
- **Prueba GUT:** `test_f10_08_mourning_houses_indexado_y_exacto` (`test/unit/test_revision_fase10.gd:190-211`).

### F10-09 — `HealthBars._process` y `WallsView._process`
- **Verificación en `212bae8`:** **Real y vigente.**
- **Qué se cambió:**
  - `src/people/health_bars.gd:18, 56-73, 90`: sale temprano cuando `mode == NONE` o `n == 0` sin recorrer por segunda vez `people.all()` ni subir `multimesh.buffer` a la GPU en cada cuadro.
  - `src/world/walls_view.gd:133-140`: `_someone_near` descarta por caja `absf` y `length_squared`, con `Sites.get_site` en $O(1)$.
- **Prueba GUT:** `test_f10_09_health_bars_no_sube_buffer_cuando_esta_vacio` (`test/unit/test_revision_fase10.gd:215-232`).

---

## Verificación final: compilación, pruebas GUT y sondas

### 1. Compilación completa
```text
$ Godot --headless --path . -s tools/sondas/compilar_todo.gd
COMPILADOS=355 FALLAS=0
```

### 2. Suite completa de pruebas GUT (`tools/pruebas.sh`)
```text
$ SALMAR_TMP=/tmp/salmar_gemini tools/pruebas.sh
PRUEBAS: 1101 de 1101 bien · 0 fallan · 100 de 100 archivos · 6 procesos · 24 s
```
*(34 pruebas nuevas respecto a las 1067 de `212bae8`: 11 en Fase 7 + 7 en Fase 8 + 7 en Fase 9 + 9 en Fase 10).*

### 3. Sondas de paso fijo de las áreas tocadas (`tools/sondas/sondas_fijo.sh`)
```text
demoler fijo 27 s salida=0 oks=19 fallas=0 errores=0 timeout=0
carretilla fijo 31 s salida=0 oks=15 fallas=0 errores=0 timeout=0
caminos_mejora fijo 51 s salida=0 oks=29 fallas=0 errores=0 timeout=0
mercado_area fijo 20 s salida=0 oks=13 fallas=0 errores=0 timeout=0
bueyes fijo 71 s salida=0 oks=57 fallas=0 errores=0 timeout=0
empalizada fijo 46 s salida=0 oks=40 fallas=0 errores=0 timeout=0
encierro fijo 50 s salida=0 oks=13 fallas=0 errores=0 timeout=0
familias fijo 13 s salida=0 oks=18 fallas=0 errores=0 timeout=0
llegadas fijo 16 s salida=0 oks=25 fallas=0 errores=0 timeout=0
cuentas fijo 13 s salida=0 oks=11 fallas=0 errores=0 timeout=0
casa_crece fijo 28 s salida=0 oks=12 fallas=0 errores=0 timeout=0
interfaz fijo 15 s salida=0 oks=4 fallas=0 errores=0 timeout=0
almacen fijo 29 s salida=0 oks=12 fallas=0 errores=0 timeout=0
campana fijo 28 s salida=0 oks=15 fallas=0 errores=0 timeout=0
puestos fijo 57 s salida=0 oks=26 fallas=0 errores=0 timeout=0
mudanza fijo 107 s salida=0 oks=19 fallas=0 errores=0 timeout=0
SONDAS_FIJO_LISTAS
```
**Total en las 16 sondas:** **328 OK · 0 fallas · 0 errores de script · 0 timeouts.**
