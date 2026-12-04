# Salmar: arquitectura del reinicio (desde el 2 de diciembre de 2026)

El juego se reescribe desde cero para que cada sistema nazca probado. El código viejo quedó en `legacy_reference/` (Godot lo ignora) y se consulta puntualmente.

## Reglas
1. **Un módulo a la vez, terminado antes de seguir.** Cada módulo tiene tres cosas:
   - pruebas GUT de su lógica pura en `test/unit/`;
   - una sonda en `tools/sondas/` que lo ejecuta en el motor y saca fotos;
   - la medición de FPS a velocidad ×1.
2. **Lógica pura separada de los nodos.**
   - Lo que decide (fórmulas, reglas, generación) va en clases `RefCounted` o en funciones `static`, sin escena, para poder probarlo.
   - Los nodos solo dibujan y conectan.
3. **Todo en GDScript.** Nada de C++ hasta que una medición lo justifique: el C++ viejo de las necesidades no se podía recompilar y escondía errores.
4. **Determinista por semilla.** El mundo y las decisiones al azar salen de un `RandomNumberGenerator` con semilla, para poder reproducir un bug.
5. **Sin acoplamiento escondido.**
   - Los módulos se hablan por señales (`Events`) o por referencias explícitas registradas en `Game`.
   - Nada de `get_node("/root/Main/...")` desperdigado.
6. **Los gráficos se cuidan desde el primer módulo:** luz, cielo, agua, niebla y profundidad de campo con el estilo diorama de `docs/referencias/`.
7. **Nombres:** archivos en `snake_case`, clases en `PascalCase`, comentarios en castellano.
8. **Las sondas no nombran tipos del juego ni autoloads.**
   - Con `-s`, el script de la sonda se compila antes de que existan `Clock`, `Events` y `Game`.
   - Si nombra un tipo que los usa, esa clase queda rota toda la ejecución.
   - Se usan variables sin tipo y `root.get_node("/root/Game")`.
9. **El jugador emulado crece con el juego:** cada módulo nuevo se suma a la partida emulada (`tools/sondas/partida_emulada.gd`, a portar).
10. **Todo lo que tiene estado se guarda desde que nace:** `save_state` / `load_state`, anotado en `SaveFlow` y con su prueba de ida y vuelta (ver "Guardar y cargar").
12. **Todo lo que se apoya en el suelo usa el suelo que se ve:** `TerrainData.ground_height` / `ground_normal` (las facetas de `TerrainFacets`), nunca `get_height`. `get_height` (la grilla lisa de 2 m) es para lo que CLASIFICA el terreno (agua, playa, pendiente, caminable) y para la navegación (ver "El suelo que se ve").
11. **Un solo tiempo de juego, y el resultado no depende de la velocidad:** lo que simula avanza con el `delta` de `_process`, sin física, gastando distancia y sin perder tiempo cuando piensa menos seguido. La sonda mide a ×1 y a ×5 (ver "El tiempo").
13. **Lo que se reparte sobre el mapa saca su azar del LUGAR, no de lo que se repartió antes.** Con una sola secuencia de azar, cualquier cambio en un lugar (una zona libre, un lago, una casa) corre todo lo que viene después en el recorrido: las carpas del 8.1 movían árboles a cientos de metros. `VegetationPlanner` siembra cada celda con `cell_seed(semilla, i, j)`; el pasto, en una zona libre, gasta el mismo azar y lo tira. Lo cuida `test_una_zona_libre_nueva_no_mueve_el_bosque_de_afuera`.

## Estructura
```
src/
  core/      reloj del juego (Clock), bus de eventos (Events), registro (Game)
  world/     generación de la isla (TerrainData, IslandGenerator), mallas del terreno,
             agua, cielo y luz (Atmosphere), vegetación, clima (ver "El clima")
  camera/    cámara RTS
  main/      escena principal que arma el mundo
  nav/       navegación horneada (después)
  entities/  aldeanos, animales (después)
  ai/        tareas y decisiones (después)
  ui/        interfaz (después)
  cinematics/ inicio y escenas (después)
test/unit/   pruebas GUT del código nuevo
tools/sondas/ sondas del código nuevo (+ hoja.py y recorte.py para juntar fotos)
assets/      modelos, texturas, sonidos y shaders (se conservan)
tools/blender/ pipeline del arte (se conserva)
legacy_reference/ el juego viejo, solo para consultar
```

## Orden de los módulos
1. **Base:** reloj, eventos, registro, guardar y cargar, y pruebas.
2. **Terreno:** isla, mallas por trozos, colisión y shader.
3. **Agua, cielo y luz:** día y noche, niebla y profundidad de campo.
4. **Cámara RTS.**
5. **Vegetación:** árboles, matas, rocas y pasto.
6. **Navegación horneada** y un agente de prueba que rodea lagos y sube colinas (`NavWalkers`, también el banco de la regla del tiempo).
7. **Aldeano que camina bien** (100 a la vez). El diseño completo de la gente (estructura, IA, trabajo, objetos, vida) y su hoja de ruta, en `docs/ALDEANOS.md`.
8. **Necesidades** (hambre, sed, frío, energía) en GDScript. El 8.1 (el campamento del arranque, comer, tomar y dormir, la carta del aldeano) está hecho: ver "El campamento y las necesidades".
9. **Sistema de tareas** (oficios, acarreo, obras) con prioridades. **El jugador manda** (como en Manor Lords y Farthest Frontier): marca, pone obras y sube o baja cupos; la gente sola solo cuida lo suyo. El 9.1 (Cosechar: `Harvest`, `HarvestTool`) y el 9.2 (obras: `Sites`, `SitesView`, `BuildTool`, `SiteCard`) están hechos. Lo que se ve al cosechar (el árbol que cae, el tocón, la roca que se achica y se parte, las astillas) lo dibuja `FellingView`, que solo lee: tocones y piedritas salen de `Harvest.gone`. Las rocas tienen forma (`Harvest.rock_shape`, elipse girada) y la malla recorta la misma (`NavBuilder.shape_of`, también la "caja" de una casa). El 9.3 (puestos) está hecho: `Jobs` (puro) reparte los cupos y escribe `Person.job`; `PeopleSim` lo corre cada 6 s o cuando algo cambia; el `Decider` tiene la opción "oficio"; `SiteCard` (con `Portraits` y `ZoneRing`) y `ProfessionsWindow` son la interfaz. El 11a (la leña) suma la leñera (`Sites` "parte", el paso `partir`), la leña de cada casa (`Sites.burn`, `Climate.burn_rate`) y la opción "abastecer"; lo que se ve: la nieve y la escarcha encima de lo construido (`SnowCover`, un `material_overlay` compartido que leen `SitesView` y `CampView`), la ventana encendida y la luz del fuego (`SitesView`), las pilas en capas enteras (`CampView.layers_shown`) y la casa en `SiteCard`. La leña partida de los modelos sale de `tools/blender/salmar_lena.py`.
10. **Economía y almacenamiento.**
11. **Estaciones e invierno.**
12. **Amenazas** (lobos, saqueadores) y combate.
13. **Interfaz.**
14. **Inicio y cinemáticas.**
15. **Contenido** portado del juego viejo: historia, regiones, rival, barcos, ganado.

## El suelo que se ve
El terreno se dibuja facetado: triángulos de 6,4 m con los vértices corridos al azar y un relieve fino. La grilla de datos es lisa, de 2 m. Antes todo se apoyaba en la lisa y el suelo dibujado era otro: los pies quedaban 15 cm fuera en promedio (un tercio flotando, un tercio hundidos) y hasta 5,5 m en los acantilados, y lo mismo los árboles, las rocas, el pasto y los hitos.
- `TerrainFacets` (puro, con tests) arma esa malla una vez, al final de `IslandGenerator.generate`. De ella salen el dibujo (`TerrainView`), la colisión (los mismos triángulos: el ratón toca lo que se ve) y `ground_height` / `ground_normal`.
- Quien camina guarda la última cara donde estuvo (`height_hint`): casi siempre sigue en la misma.
- **Medido con un rayo contra la colisión nueva:** 0,000 m de diferencia (antes 0,15 m de media).
- Cuesta 0,36 s más al armar el mundo, por las 170.000 matas de pasto.
- Si se cambia algo del facetado, sube `IslandGenerator.VERSION`.

## Los caminos
`NavBuilder.find_path` es el único lugar donde se buscan caminos.
- Godot busca en qué polígono caen el inicio y el destino recorriendo TODA la malla: 29.000 polígonos, ~0,7 ms cada búsqueda, el 90 % del costo.
- Por eso se consulta con `included_regions` = las teselas entre los dos, con 16 m de más. El camino es el mismo y la consulta, 25 veces más rápida.
- Si así no llega (un lago obliga a rodear, el destino está en el agua), se repite con la malla entera y queda el que llega más cerca.
- Medido con 300 personas a ×5: 0,10 ms por camino (antes 1,77) y una espera en la fila de 7 cuadros (antes 140).

## El mundo listo
`Events.world_ready` sale cuando el MAPA de navegación ya tiene malla en el campamento, no cuando termina de hornearse. Godot arma el mapa y cada región en hilos aparte, y su primera iteración trae las 42 regiones vacías: un camino pedido ahí vuelve vacío. Medido: horneado en el cuadro ~3, malla en el mapa en el cuadro ~55. La gente (`PeopleSim.running`) arranca recién ahí.

## El tiempo
**Medido en Godot 4.7.2:** `Engine.time_scale` (la velocidad del reloj) NO multiplica los pasos de física. Son 60 por segundo real a ×1, ×5 y ×8; lo que crece es lo que abarca cada paso: 0,017 s de juego a ×1, 0,083 s a ×5. El juego viejo creía que a ×8 había 480 pasos por segundo; no es así. Lo que de verdad cuesta acelerar es que pasan más cosas por segundo real: más llegadas, más caminos pedidos, más decisiones.

- **Un solo tiempo de juego:** lo que simula (gente, animales, necesidades, tareas, clima) avanza con el `delta` de `_process`, que ya viene multiplicado por la velocidad. La cámara y la interfaz usan tiempo real. Nada simula con `Time.get_ticks_*`.
- **Sin física para la gente ni los animales:** nada de `CharacterBody3D` ni `move_and_slide`. A ×5 cada paso de física es de 0,083 s y la física pierde precisión. Se camina por la malla con `PathWalk` y la altura sale del terreno (`TerrainData.get_height`), no de la malla.
- **Mover gastando distancia (`PathWalk`):** `distancia = velocidad × tiempo` a lo largo del camino, sin pasarse ni cortar esquinas. La posición se calcula desde la esquina del tramo y los metros andados en él (64 bits), no sumando pedacitos (los Vector3 son de 32 bits).
- **Un cuadro largo se parte (`SimStep.split`):** en pasos de hasta 0,25 s de juego, para que una decisión (llegar, doblar, comer) no se saltee a ×5 o en un tirón.
- **Caminar avanza en todos los cuadros, para todos;** lo que va cada tantos cuadros es PENSAR (decidir, esperar). Si caminar también fuera cada 8 cuadros, de lejos se verían a tirones (medido: 3,2 % de los cuadros quietos y un salto). Lo que sobra al llegar se guarda para cuando piense.
- **Las animaciones caminan en el lugar:** el avance lo pone la persona, no la animación (`BoneBake.in_place`).
- **Lo lejano piensa menos, con todo el tiempo (`SimStep.Lod`):** cada `every` cuadros, repartido por `slot` para que no piensen todos juntos, con TODO el tiempo juntado desde la última vez. Nunca se pierde ni se duplica tiempo (en el juego viejo lo lejano caminaba a 1/8).
  - **Para UNA persona, el resultado es exacto.** Entre varias, cada uno decide mirando a los demás (el espacio propio), y quien piensa unos cuadros después los ve en otro lugar: lo lejano puede decidir distinto. Es aceptable para gente que nadie está mirando.
- **Lo que pasa más seguido a ×5 va con presupuesto de tiempo por cuadro:** los caminos, con `PathQueue` (2 ms por cuadro, al menos uno; un camino largo cuesta ~1,7–3,3 ms). Lo que llegue después (decisiones, tareas) va igual.
- **Un bucle por tipo de entidad, no un `_process` por nodo**, y dibujo con MultiMesh.
- **Pausa:** `time_scale` 0 y `delta` 0. Nada divide por `delta`.
- **De noche todo dura el doble de horas:** una hora de día son 20 s y una de noche 9 s (la noche pasa rápido, como en Farthest Frontier), pero caminar, comer o esperar duran segundos de juego. Una cena que empezaba a las 20 terminaba a las 23, y un paseo empezado un minuto antes de acostarse, pasadas las 22. Por eso la gente cena antes de que oscurezca, se acuesta con la última luz (19:30), de noche solo come o toma si es algo que la despertaría, y la hora de dormir corta lo que no importa. Todo lo que se agregue con hora (turnos, guardias, misa) tiene que contar con esto.
- **Cómo se prueba:** `test_tiempo.gd` (el mismo lugar con el mismo tiempo de juego a ×1, a ×5, a pocos FPS y con LOD) y `sonda_tiempo.gd` (100 agentes en el juego: tienen que terminar donde mismo a ×1, a ×5 y a ×5 con LOD, y se miden FPS, costo del bucle, caminos por segundo y agua pisada).

## El campamento y las necesidades (paso 8.1)
- **El campamento (`CampPlanner`, puro):** tres carpas mirando al centro, una pila por comida (lo salvado del naufragio) y el pozo viejo a 12–32 m, en el claro, donde hay más agua subterránea dulce. Sus lugares son zonas libres (sin vegetación) y obstáculos de la navegación. Se arma de la semilla: no se guarda; lo que se guarda son las raciones.
- **Las raciones (`Stocks`, sección "provisiones"):** se RESERVAN al decidir (nadie va por la de otro), se SACAN al llegar y quedan en la mano (`Person.carry`) hasta comerlas. Interrumpido, la reserva se suelta y lo que tiene en la mano vuelve a la pila (`PeopleSim._drop`). Siempre: lo que hay + lo que está en las manos + lo comido = lo del principio (lo vigilan los tests, la sonda y la partida emulada).
- **Las necesidades (`Needs`, puro):** saciedad, hidratación y descanso de 0 a 100 en `Person.needs`. Se aplican cada 0,5 s de juego con el tiempo juntado (en cada cuadro costaban ~1 ms con 300 personas; el total es el mismo). Sin comer o sin tomar se pierde vida SIN barrita (la barrita es solo para un enemigo).
- **Las decisiones (`Decider`):** comer, tomar agua, dormir, pasear y quedarse, cada una con su curva. La regla que despierta y la que manda a dormir son la misma (`Decider.rested`), si no el madrugador se acostaba y se levantaba en el acto. Lo urgente (hambre o sed fuerte, la hora de dormir) corta solo lo que no importa (`PeopleSim._urgent`).
- **Pasos nuevos de `Plan`:** tomar, comer, beber y dormir, con hacia dónde mira (`mx`, `mz`). Durmiendo no se dibuja, no tiene barrita ni se puede elegir (`Person.hidden`).

## Guardar y cargar
El juego viejo perdió partidas por todos lados: el autoguardado pisaba la partida con una vacía, la carga corría antes de que el mundo terminara de armarse, los árboles talados revivían, los dormidos quedaban invisibles, y no había ninguna prueba de guardar → cargar. Esto lo evita desde la base:

- **Tres piezas:**
  - `SaveGame` (puro): el formato. JSON legible con versión, migraciones y un resumen para la lista de partidas.
  - `SaveStore`: los archivos. Escribe a un temporal, lo relee, deja la anterior como `.bak` y recién ahí la reemplaza; si la principal está dañada, carga el `.bak` y avisa.
  - `SaveFlow` (el nodo "Partidas"): junta las secciones, F5 / F9, autoguardado.
- **El mundo no se guarda:** sale de la semilla. Se guardan la semilla, `IslandGenerator.VERSION` y dos huellas, de la isla y de la vegetación. Si al cargar la isla sale distinta, avisa. **Subir `IslandGenerator.VERSION` cada vez que un cambio hace que la misma semilla dé otra isla.**
- **Un solo camino de carga:** `SaveFlow.load_from` deja la partida en `Game.pending_load` y recarga la escena. `main.gd` arma el mundo con la semilla guardada, anota los sistemas y, ya armado todo, llama a `restore`. Nada se carga en caliente ni con temporizadores.
- **Cada sistema con estado** tiene `save_state() -> Dictionary` y `load_state(d)`, y se anota con `partidas.add("clave", objeto)` en `main.gd`, en el orden en que tiene que cargarse. Hoy: `reloj` (Clock), `clima` (WeatherState), `camara` (RtsCamera), `gente` (People: cada persona con su plan y el paso en que va; los caminos se vuelven a pedir).
- **Reglas de `load_state`:**
  - lee con `SaveGame.num/whole/text/flag/vec2`, que tienen tipo y valor por defecto, y corrige lo imposible (un día negativo, una velocidad que no existe);
  - lo cargado no se recalcula después. Ejemplo: el clima guarda `reloj_h` para que el primer paso no cuente como un salto del reloj, que rearmaría la nieve del suelo;
  - un entero de 64 bits (el estado de un `RandomNumberGenerator`) va como texto (`SaveGame.big`).
- **Lo que la partida no trae** (un sistema que llegó después de guardarla) queda como en una partida nueva, sin romper nada.
- **Carpetas:** el juego guarda en `user://salmar/partidas/`. Lo que corre con `-s` (sondas y pruebas) guarda solo en `user://salmar/sondas/`: una sonda no puede pisar una partida del jugador aunque se olvide. Las del juego viejo (`user://saves/`) no se tocan.
- **Ranuras:** `rapido` (F5 guarda, F9 carga), `auto` (al empezar cada día, solo con el mundo listo y el reloj andando; este nodo solo existe dentro de la partida) y las que traiga el menú (módulo 13).
- **Cada módulo nuevo:** su sección, su prueba de ida y vuelta en `test/unit/` y una línea en la sonda `sonda_guardado.gd`, que guarda, recarga la escena y compara valor por valor y la foto.

## El clima
Tres capas, de lo puro a lo que se ve:
1. **Qué toca** (puro, determinista por semilla, con tests):
   - `Seasons.look(día, hora)`: las rampas de cada estación (flor, fresco, seco, otoño, invierno);
   - `WeatherPlanner`: el frente de cada día (lluvia, tormenta eléctrica o vendaval), la niebla matinal, la helada, la sequía y la nieve del suelo (`snow_at` repasa el invierno, `snow_step` avanza).
2. **Cómo está ahora**: `WeatherState` (RefCounted, con tests).
   - Sigue a lo de arriba de a poco: la lluvia en 18 s, lo mojado en 20 s, la nieve con las horas de juego.
   - Se puede forzar un clima (`force`, `settle`).
   - Avisa por señales (`lightning`, `condition_changed`).
   - Lo avanza el nodo `Weather` cada cuadro y lo registra en `Game.weather`. `Weather` pasa sus señales a `Events.weather_changed` y `Events.lightning_struck` y publica los uniformes globales.
   - **El juego lee el clima de `Game.weather`** (`condition()`, `rain`, `snow`, `frost`, `gale`…), nunca de los nodos que lo dibujan.
3. **Lo que se ve**:
   - `Atmosphere`: solo la luz, el cielo y la niebla;
   - `WeatherFx`: lluvia, nevada, hojas y pétalos, rayos y líneas de viento, alrededor de la cámara;
   - los shaders, por los uniformes globales.

### Uniformes globales de los shaders
Declarados en `project.godot` (`[shader_globals]`). Un shader nuevo que necesite el clima los lee con `global uniform`; nadie más que los que figuran en la tabla los escribe.

| Uniforme | Tipo | Qué es | Lo escribe | Lo leen |
|---|---|---|---|---|
| `global_wind_strength` | float | fuerza del viento con ráfagas (0,04 … 0,75) | Weather | pasto, vegetación, lagos |
| `global_wind_dir` | vec3 | hacia dónde sopla (horizontal) | Weather | pasto, vegetación |
| `global_rain` | float | lluvia que cae (0 … 1) | Weather | terreno, mar, lagos |
| `global_wetness` | float | qué tan mojado está todo (sigue a la lluvia, más lento) | Weather | terreno, pasto, vegetación |
| `global_snow` | float | nieve en el suelo (0 … 1) | Weather | terreno, pasto, vegetación, lagos |
| `global_season` | vec4 | (fresco, seco, otoño, invierno) de `Seasons.look` | Weather | terreno, pasto, vegetación, mar, lagos |
| `global_bloom` | float | árboles en flor (primavera) | Weather | vegetación |
| `global_frost` | float | helada de la mañana | Weather | terreno, pasto, vegetación |
| `global_drought` | float | sequía (verano sin lluvia) | Weather | terreno, pasto, vegetación |
| `global_night` | float | 0 de día … 1 de noche | Atmosphere | terreno, pasto, vegetación |
| `global_soil_tex` | sampler2D | el suelo, una muestra cada 4 m: r fertilidad, g agua de abajo, b sal | SoilView | terreno, pasto |
| `global_soil_map` | vec2 | de metros a coordenadas de esa textura (escala, corrimiento) | SoilView | terreno, pasto |
| `global_soil_view` | float | la capa que se pinta: 0 ninguna, 1 fertilidad, 2 agua de pozo | SoilView | terreno, pasto |

Lo que comparten el terreno, el pasto y la vegetación (los tintes de cada estación, la regla de dónde queda la nieve, la escarcha) vive en `src/world/shaders/season.gdshaderinc`: una sola regla, así nunca se contradicen. Los colores de las capas del suelo, en `soil.gdshaderinc`.

## El suelo
`SoilPlanner` (puro, determinista por semilla, con tests) lo arma al final de `IslandGenerator.generate`, después de los lagos, y deja tres capas en `TerrainData.layers` (0 … 1 por vértice):
- `salt`: la sal del mar, plena hasta 12 m de la costa y nada desde 65 m. Un pozo con sal (más de `BRACKISH`, 0,35) da agua salobre.
- `groundwater`: qué tan cerca está el agua de abajo. Sube en lo bajo, en las hondonadas y hasta 130 m de un lago; baja en las lomas, lo alto, lo empinado y la roca.
- `fertility`: lo llano, bajo y húmedo es lo mejor (las vegas); la ladera, lo alto, la roca y la sal la bajan.

El juego las lee con `TerrainData.soil_at(x, z)` y las dice en palabras con `SoilPlanner.describe`. `SoilView` las pinta sobre el terreno y el pasto (panel F8; la interfaz les va a poner teclas). Lo que el cultivo gasta y la rotación son del módulo de economía: esto es el suelo como lo encontraron los náufragos.
