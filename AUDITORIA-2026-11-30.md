# Auditoría — Medieval Village 3D

**Fecha:** 30 de noviembre de 2026
**Versión auditada:** repositorio `mg`, rama `main`, commit `5e9232d1` (19 de abril de 2026)
**Motor:** Godot 4.7.2 (el proyecto venía de la 4.6)
**Tamaño:** unas 44,000 líneas de GDScript en 138 scripts, más 1,166 líneas de C++ en la extensión

**Cómo se hizo:**
- Se compilaron todos los scripts sin interfaz (headless) y se corrió la suite de GUT, dos veces: una tal como está y otra en una copia con la librería C++ repuesta.
- Siete revisiones de código, una por sistema.
- Los hallazgos marcados con ✔ además se verificaron a mano en las líneas citadas. Los demás vienen de la lectura de código y no se probaron jugando.

**Gravedad:**
- **CRÍTICO:** el juego no arranca, o una mecánica central no funciona nunca.
- **ALTO:** falla que se ve jugando.
- **MEDIO:** falla en casos puntuales o pérdida menor.
- ✔ = resuelto (al 30 de noviembre de 2026; detalle en `SALMAR_DEVLOG.md`).
- **BAJO:** detalle, rendimiento o código muerto.

---

## 0. Por qué hoy el juego no arranca bien

| # | Qué falla | Dónde | Arreglo |
|---|---|---|---|
| 0.1 ✔ | **No carga la extensión C++.** El `.gdextension` pide `bin/libmedievalvillage.macos.template_debug.universal.dylib`. Ese archivo venía en el zip y se descomprimió, pero desapareció del disco después de abrir Godot (lo más probable es que macOS lo bloqueara por la cuarentena). Sin la extensión no existe `VillagerNeedsCpp` y `Villager3D.gd:91` no compila. En cascada caen todos los estados, `BuildingManager3D`, `ConstructionManager` y 70 de los 246 tests. **No hay aldeanos.** | `gdextension/medieval_village.gdextension:7` | Reponer el `.dylib` desde el zip y quitar la cuarentena, o agregar `macos.debug.arm64 = "res://bin/libmedievalvillage.macos.template_debug.arm64.dylib"`. Además, `gdextension/godot-cpp/` está vacío: así no se puede recompilar. |
| 0.2 ✔ | **`static const` no es válido en GDScript 2.0** (nunca lo fue). Se cae `IslandState`, y con él `BoatManager` (13 líneas) y `Main.gd`. | `scripts/naval/IslandState.gd:49` y `:73` | Cambiar `static const` por `const`. |
| 0.3 ✔ | **`_make_order_button()` recibe 4 argumentos y acepta 3.** La descripción cae en el parámetro `bg: Color`: de ahí salen los errores "Invalid color name: Comercio entre islas…" y "Conquistar islas…". | `scripts/ui/helpers/HUDDockPanel.gd:194`, `:201` (definida en `:747`) | Agregar un parámetro `desc: String` y usarlo como `tooltip_text`. |
| 0.4 ✔ | **Tres variables infieren su tipo de `Dictionary.get()`** (que devuelve Variant), y el proyecto trata ese aviso como error. | `HUDDockPanel.gd:412`, `:540`, `:541` | Tipar explícito (`: String`, `: Dictionary`). |
| 0.5 | `Main.gd:32` usa el autoload `Services` por nombre. En el juego compila; solo falla en la verificación headless. Es el único script que no usa `get_node("/root/Services")`. | `scripts/core/Main.gd:32` | Por consistencia, `get_node("/root/Services")`. |

**Comprobado:** en una copia del proyecto con el `.dylib` repuesto, compilan todos los scripts menos los de los puntos 0.2 a 0.4, y **pasan 244 de 246 tests**. Los 2 que fallan son inestables, no bugs del juego (ver la sección 9).

---

## 1. Fallas críticas de mecánica

| # | Qué pasa en el juego | Dónde | Arreglo |
|---|---|---|---|
| 1.1 ✔ | **Desde la primera noche, nadie da por terminada la jornada.** `SleepingState.exit()` pone `_just_woke_up = true` y nunca llama a `on_wake_up()`, que es lo único que lo vuelve a `false`. Por eso `is_work_done_time()` devuelve `false` para siempre: los trabajadores no vuelven a casa ni la abastecen. | `states/SleepingState.gd:52` y `Villager3D.gd:503`, `:514` | En `exit()`, llamar a `villager.on_wake_up()`. |
| 1.2 ✔ | **Quien tiene casa no puede comer del granero.** Si la casa está vacía, el aldeano va al granero, no puede comer, vuelve a Idle y repite cada ~2 s. Sumado a 1.1, mueren de hambre con el granero lleno. | `helpers/VillagerFood.gd:47` | Si la casa no tiene comida, usar `fm.villager_eat()`. |
| 1.3 ✔ | **No nacen bebés.** El género está fijo en `"male"` (hay un TODO) y la reproducción exige `"female"`. | `Villager3D.gd:203`, `VillagerManager3D.gd:254` | Restaurar el género aleatorio. |
| 1.4 ✔ | **No se puede reclutar milicia.** `var barracks: Dictionary` recibe un `BuildingInstance`: error de ejecución antes de `is_militia = true`. | `helpers/VillagerCombat.gd:67`, `:81` | `var barracks: BuildingInstance = null`. |
| 1.5 ✔ | **Las empalizadas no defienden y la oleada no termina.** `_attack_palisade(wall: Dictionary)` recibe un `BuildingInstance`. El bandido queda trabado y nunca muere, así que no hay recompensa y la alarma no se apaga. Además, al terminar una muralla no se copia `wall_hp`, que queda en -1. | `enemies/Bandit3D.gd:532`; `buildings/ConstructionManager.gd:149-160` | Tipar `BuildingInstance`, usar `wall.wall_hp` y copiar `wall_hp` al completar la obra. |
| 1.6 ✔ | **Los barcos que vuelven quedan trabados y el comercio destruye recursos.** Nadie llama a `_handle_return_completed`: la carga ya se descontó y la recompensa no llega nunca. | `naval/BoatManager.gd:350` | Si el barco está en `RETURNING` y llegó, llamar a `_handle_return_completed(boat)`. |
| 1.7 ✔ | **El autoguardado pisa el slot 0 con una partida vacía.** Corre también en el menú principal: 10 minutos ahí y se pierde tu guardado. F5, la pausa y el autoguardado usan el mismo slot. | `autoload/SaveManager.gd:31-35` | Autoguardar solo si existe `/root/Main`, y en un slot propio. |
| 1.8 ✔ | **Dos caminos de carga compiten.** El temporizador de 3 s de SaveManager puede cargar antes de que termine de generarse el mundo (tarda ~3.2 s): edificios a altura 0, ciervos duplicados, islas pisadas. | `SaveManager.gd:8`, `:22-29`; `Main.gd:14-27` | Que la carga la dispare solo `Main.gd` cuando el mundo esté listo. |

## 2. Aldeanos

**ALTO**
- ✔ **El contagio no funciona nunca.** `try_contagion` se llama sobre el aldeano sano, y el C++ sale enseguida porque ese no está enfermo (`VillagerManager3D.gd:470`). Además, el filtro por frame deja elegible solo a ~1/60 de los enfermos.
- ✔ **Los aldeanos lejos de la cámara (LOD2) caminan a 1/8 de velocidad.** La posición avanza un frame de cada 8, pero los temporizadores corren con `ai_delta`, así que se les acaba el tiempo antes de llegar. Tampoco huyen de lobos (`Villager3D.gd:283-286`). Arreglo: integrar la posición con `ai_delta`.
- **El C++ solo conoce los estados 0–24.** Granjero, minero, recolector, cazador, artesano, milicia y vigía no gastan energía (`villager_needs.h:83-106`, más un `state == 7` escrito a mano en `.cpp:105`). Arreglo: pasarle una categoría en vez del enum.
- ◐ **Las velocidades calculadas se tiran.** `_run_state(delta, _speed)` no usa `_speed`. Los caminos no dan bonus, y la vejez y la enfermedad no ralentizan. `get_work_efficiency()` no existe en C++, así que la eficiencia siempre es 1.0 (`Villager3D.gd:322-326`, `VillagerState.gd:73`). *(los caminos y el multiplicador de las necesidades ya se aplican; `get_work_efficiency` sigue faltando en el C++)*
- ✔ **Las raciones reservadas no se liberan.** `try_eat` no descuenta `reserved_food`. Con el tiempo la reserva siempre falla y el aldeano come de su casa a distancia (`VillagerFood.gd:30`, `FetchingFoodState.gd:15-17`).
- ✔ **La calabaza y el trigo en grano no se comen.** No están en las listas de comida, pero sí cuentan como comida disponible: el aldeano viaja al granero, no toma nada y repite (`VillagerFood.gd:19`, `FoodManager3D.gd:8`, `FetchingHomeState.gd:76`).
- ✔ **Los aldeanos sin casa mueren de frío.** El frío del C++ (0.8–2.0/s) contra la fogata (0.001/s) son escalas distintas. Los 3 aldeanos iniciales arrancan sin casa (`villager_needs.cpp:131-135`, `HomelessRestingState.gd:21`).
- ✔ **Los dormidos quedan invisibles al cargar partida.** `_ready` pisa el `SleepingState` restaurado con un `IdleState` sin llamar a `exit()` (`Villager3D.gd:236`).
- ✔ **El artesano pierde los insumos si lo interrumpen.** Los consume al empezar y `exit()` no los devuelve (`CrafterState.gd:711-713`).
- ✔ **Al depositar se pierden recursos.** `inventory.clear()` se ejecuta aunque el almacén esté lleno. `hide` y `gold_ore` no los acepta ningún edificio (`WorkerState.gd:395-414`).
- ✔ **El cazador se queda mirando un lobo para siempre.** `pending_damage` solo se descuenta en los ciervos (`HunterState.gd:295-303`, `Wolf3D.gd:550`).

**MEDIO**
- ✔ **Con casa, el viaje al granero es en vano** (`VillagerDecision.gd:147-153`).
- ✔ **Con hambre crítica se come a distancia** (`Villager3D.gd:416`).
- ✔ **Descansar en la nieve cuenta como estar bajo techo y suma el bonus de leña.**
- ✔ **La variedad de comida no funciona.** Siempre se registra `"home_food"`, y los bonus de la base de datos se leen con otros nombres de clave (`FoodManager3D.gd:98-100`).
- ✔ **La milicia no vuelve a su trabajo.** Se pone `is_militia = false` sin llamar a `dismiss_militia()` (`MilitiaState.gd:90`, `:155`, `:243`).
- ✔ **Las pilas se cuelan al almacén solas** a los 300 s **reales**, también en pausa (`VillagerManager3D.gd:122-138`).
- ✔ **Se pierde el excedente sobre la capacidad de carga (5).** Un roble grande da 6 troncos y se pierde 1. El granjero guarda la cosecha como `"food"`, que ningún edificio acepta (`WorkerState.gd:297`, `FarmerState.gd:385-386`).
- ✔ **El vigía puede quedar subiendo para siempre** y `exit()` lo teletransporta a la torre (`WatchmanState.gd:74-76`, `:105`).

## 3. Edificios y construcción

**ALTO**
- ✔ **Las parcelas no se validan.** Se pueden marcar en el mar, encima de edificios o con área cero, y quedan como obra eterna (`PlotPlacement.gd:179-212`).
- ✔ **Las empalizadas ignoran lo construido.** Atraviesan casas, y repetir un trazo duplica postes (`PalisadePlacement.gd:522-542`).
- ✔ **Hacer un plano transparente cambia materiales compartidos.** Al colocar un plano, los techos de todos los edificios terminados quedan al 25 % (`BuildingVisuals.gd:799-810`). El hover rojo del HUD tiene el mismo problema (`HUD3D.gd:1442-1463`). Arreglo: duplicar el material por instancia o usar `material_overlay`.
- ✔ **Guardar y cargar pierde estado.** Una parcela a medio hacer vuelve como casa suelta y el campamento carga sin modelo visual (`BuildingSerializer.gd:37-50`, `:103`, `:146-164`).
- ✔ **El muelle no puede ir en la costa:** se rechaza cualquier agua a menos de 2 m (`BuildPlacement.gd:194-197`).
- ✔ **Las casas de los aldeanos se desordenan al cargar.** El índice de la casa cuenta los caminos, que el serializador descarta (`Villager3D.gd:762-766`).

**MEDIO**
- ✔ **`building_destroyed` nunca se emite.** Al demoler, la granja deja su campo, el muelle su cola y los artesanos siguen entregando a un almacén que ya no existe (`BuildingManager3D.gd:353-436`).
- ✔ **Cancelar una obra puede perder materiales** si el depósito está lleno. Además, cancelar al 95 % devuelve el 100 % y demoler devuelve el 50 % (`ConstructionManager.gd:213-216`).
- ✔ **Los reintentos se encadenan sin fin.** Cada fallo crea otro timer de 30 s, y el aviso "No hay aldeanos" se repite para siempre (`ConstructionManager.gd:527-547`).
- ✔ **El plano de una empalizada ya tiene colisión:** los constructores no llegan al punto y la obra no termina (`BuildingVisuals.gd:71`, `:76`).
- ✔ **La superposición se mide solo entre centros a 4 m.** No mira el tamaño del edificio, ni los campos, ni los árboles (`BuildPlacement.gd:207-225`).
- ✔ **El estado de las puertas no se guarda** y al cargar se abren todas (`GateController`, `Main.gd:136`).

## 4. Enemigos, combate y barcos

**ALTO**
- ✔ **La armadura se resta dos veces:** en `CombatData.calculate_damage` y otra vez en cada `take_damage`. Con cota de malla, casi todo golpe queda en 1 (`CombatData.gd:99`, `Bandit3D.gd:335`, `VillagerCombat.gd:145`).
- ✔ **No hay lobos al jugar desde el editor:** `_create_dens()` sale si es un build de debug (`WolfManager3D.gd:65-66`).
- ✔ **Hacer clic en un barco da error:** el callback recibe 2 argumentos y acepta 1 (`BoatManager.gd:227`, `:460`).
- ✔ **Cargar una partida rompe la parte naval.** No se guarda el muelle de cada barco, las colas se guardan pero no se restauran y `deserialize` no limpia la lista (`BoatInstance.gd:79-105`, `BoatManager.gd:523-553`).
- ✔ **Las oleadas llegan ~3 veces más seguido de lo pensado.** Se supone un día de 120 s y el día real dura 370 s (`BanditManager3D.gd:24`). Arreglo: contar por `day_changed`.
- ✔ **Los campamentos de bandidos no se pueden destruir:** nadie llama a su `take_damage` (`BanditCamp3D.gd:186`).

**MEDIO**
- ✔ **El ataque del lobo a un aldeano entra por la rama del ciervo.** La rabia y la causa de muerte "lobo" son código muerto (`WolfCombat.gd:171-180`).
- ✔ **La pausa no detiene el astillero ni los barcos** (`BoatManager.gd:109`, `Boat3D.gd:46`).
- ✔ **El combate naval es instantáneo:** la defensa de las islas no se regenera, y `aggression`, `economy` y `expansion` no las usa nada (no hay IA de islas). Los barcos cruzan por encima de la tierra.
- ✔ **La penalización por repetir el comercio nunca baja** (`IslandState.gd:158`).
- ✔ **Un bandido cargado mientras huía corre hacia (0,0,0)**, y no se guarda si había una oleada en curso.
- ✔ **Los lobos atraviesan paredes:** se mueven asignando la posición directamente (`Wolf3D.gd:215`).
- ✔ **Ningún edificio acepta oro ni "food".** El oro del comercio, los tributos y la recompensa de bandidos se pierden aunque el aviso diga que entraron (`ResourceManager.gd:25-35`, `BanditManager3D.gd:325-329`).

## 5. Mundo

- ✔ **ALTO: los árboles talados reviven al cargar.** `deserialize()` no restaura el estado `"dead"`, y además TreeManager se inicializa después de cargar (`TreeManager.gd:421-459`, `Main.gd:93`, `:166`).
- ✔ **ALTO: los aldeanos van a beber a pozos secos.** El relleno de microlagos nunca corre: `is_lake_at` cuenta hoyos sin agua (`WaterClassifier.gd:194-203`).
- **MEDIO:**
  - ✔ **Partidas viejas:** el tamaño del mapa pasó de 500 a 700 sin subir `SAVE_VERSION`. Los slots 1 y 4 probablemente regeneran otra isla.
  - ✔ **El tipo de árbol y la calidad de las bayas se sortean de nuevo al cargar** (`TreeManager.gd:132`, `BerryPatchManager.gd:272`).
  - ✔ **El clima y la estación no se ven en la luz.** `DayNightCycle3D` pisa cada 4 frames lo que ponen `WeatherSystem` y `SeasonVisuals`, y los tintes de estación no se usan.
  - ✔ **De invierno a primavera el follaje pasa por otoño y verano** (`SeasonVisuals.gd:136`).
  - ✔ **La nieve se acumula según los FPS** (`SeasonVisuals.gd:326-341`).
  - ✔ **La lluvia parpadea:** cambiar `amount` reinicia las partículas; hay que usar `amount_ratio`.
  - ✔ **La marea visual (±0.35 m) no la ve la lógica** (`DayNightCycle3D.gd:463`).
  - ✔ **La aldea puede quedar dentro del bosque** y construir no quita árboles.
  - ✔ **Los granjeros nunca ven lluvia:** `FarmManager` se inicializa antes que el clima (`Main.gd:32`, `:51`, `:63`).
  - ✔ **La partida nueva muestra 0 recursos** hasta el primer depósito (`Main.gd:103-104`).
  - ✔ **El cielo nocturno salta cada hora:** se supone 20 s por hora y de noche son 9 s (`GameManager3D.gd:114-117`).
- **BAJO:**
  - El C++ `world_gen` no se usa y está desactualizado.
  - No existe código que use `user://world_cache`: sus 5 archivos de marzo son basura.
  - ✔ Solo hay 2 parches de bayas en todo el mundo.
  - — Los árboles de los cayos no se pueden talar. *(no aplica: a los cayos no se llega a pie; si algún día se llega en barco, registrar sus árboles al cargarse la isla)*
  - La niebla de guerra entera es código muerto.

## 6. Granjas y fauna

- ✔ **ALTO: las parcelas se agotan para siempre.** Se aran apenas entran en barbecho y nunca recuperan fertilidad (`FarmManager.gd:509-529`).
- **MEDIO:**
  - ✔ **Los ciervos reciclados quedan lisiados:** `reset()` no reinicia la velocidad por herida.
  - ✔ **Los ciervos no detectan cazadores:** leen `current_job`, que no existe.
  - ✔ **Los ciervos lejanos se congelan segundos enteros y todos van a media velocidad.**
  - ✔ **`supply_status` se escribe en el diccionario compartido del catálogo** (`CrafterState.gd:1009`).
  - ✔ **El guardado de granjas no incluye el monocultivo ni la sequía**, y dos granjas cercanas pueden quedar ligadas al mismo edificio.

## 7. Interfaz

- **ALTO:**
  - ✔ **Los clics en el panel del muelle se pierden:** `_input` lo cierra antes de que el botón actúe. La barra de velocidad también cierra paneles (`HUD3D.gd:1084-1117`). Arreglo: salir si `gui_get_hovered_control()` no es null.
  - ✔ **El panel del muelle nunca se refresca** (`HUD3D.gd:1036-1039`).
  - ✔ **El contador "Casas" siempre marca 0:** llama a `get_buildings()`, que no existe (`HUD3D.gd:1004`).
  - ✔ **El panel de edificio se reconstruye entero cada 0.5 s:** parpadea y borra "Reubicar zona" (`HUDPanelHelper.gd:306`, `:523-531`).
  - ✔ **F9 con el juego en pausa congela la partida ~8 horas** (`HUD3D.gd:813`, `:1141`).
- **MEDIO:**
  - ✔ **La pausa por `time_scale` congela las notificaciones:** "Partida guardada" nunca aparece.
  - ✔ **Los clics atraviesan el menú de pausa.**
  - ✔ **Esc cancela una colocación y además abre la pausa.**
  - ✔ **La bandeja de construcción no hace 2 filas** (`HBoxContainer`), y el botón "Construir" del tooltip no se puede usar.
  - ✔ **"Cargar partida" de la pausa solo carga el slot 0.**
  - ✔ **GameManager3D no se reinicia en una partida nueva:** después de un Game Over, el tiempo arranca congelado.
- **BAJO:**
  - ✔ Se muestra "45%%".
  - ✔ **"Créditos" no hace nada:** ahora abre un panel con lo que el juego usa de verdad (Godot, Cinzel, Kenney, GUT; modelos y sonido hechos para el juego).
  - ✔ Borrar un slot no pide confirmación.
  - ✔ **El volumen no se guarda:** ahora hay General, Ambiente y Efectos, en Ajustes y en la pausa, guardados en `user://graphics_config.cfg` (sección `[audio]`).
  - Hay callbacks vacíos y helpers duplicados.

## 8. Rendimiento y limpieza

- ✔ **`print` en cada decisión de cada aldeano en debug** (`VillagerDecision.gd:45`) y logs que también salen en release (`FetchingHomeState._log`).
- **Búsquedas por frame:**
  - empalizada que bloquea, por bandido (`Bandit3D.gd:522`);
  - ✔ consulta espacial por lobo (`Wolf3D.gd:191`);
  - ✔ `add_theme_color_override` en cada frame (`HUD3D.gd:952-967`).
- **`wait_to_finish()` en el hilo principal al cargar decoraciones:** tirón al acercarse a dos islas.
- **EntityTracker conserva en su grilla a los ciervos muertos del pool.**
- **Código muerto:**
  - `ExhaustedState`, `VillagerMultiMesh` (que igual carga 2 GLB) y `world_gen.cpp`;
  - la niebla de guerra, varios helpers de `WorldGenerator3D` y `Services.construction_manager`.
- **Los `.obj` de compilación de Windows en `gdextension/src` se importan como mallas.** Conviene sacarlos del repo.

## 9. Tests

- **Resultado con la extensión cargada:** 246 tests, 244 pasan.
- **`test_decision_flow` es inestable.** El rasgo del aldeano es aleatorio (`Villager3D.gd:201`), y un NIGHT_OWL se acuesta a las 22, no a las 21. Arreglo: fijar `villager_trait` en `before_each`.
- **`test_villager_logic.gd` y `test_construction_flow.gd` prueban mocks, no el juego.** Reimplementan las fórmulas, y los `MockGM` devuelven el total en vez del sobrante.
- **No hay tests** de SaveManager, GameManager, ResourceManager ni EntityTracker, y no se prueba guardar → cargar.
- **GUT 9.6.0 avisa que no es compatible con Godot 4.7.2.**

## 10. Lo que está bien hecho

- **Arquitectura clara:** estados como clases, helpers por responsabilidad y `_check_schedule` que devuelve el estado en vez de cambiarlo.
- **Generación del mundo en un hilo**, con buffers `Packed*`, RNG por subsistema y resultado determinista por semilla.
- **IA escalonada por frame**, LOD por tandas y grilla espacial de árboles.
- **Reservas con vencimiento** en pilas, árboles y obras, y `is_instance_valid` en casi todas partes.
- **Guardado centralizado**, con versión, migraciones y valores por defecto en cada lectura.

## Orden sugerido para arreglar

1. **Sección 0**, para que el juego compile y arranque.
2. **Sección 1**: las ocho fallas críticas de mecánica son arreglos de 1 a 5 líneas cada uno.
3. **Guardar y cargar:** 1.7, 1.8, los árboles que reviven, la casa de cada aldeano y la parte naval.
4. **Lo ALTO de aldeanos y comida:** es lo que más se nota jugando.
5. **Fijar el rasgo en los tests** y agregar un test de guardar → cargar.
