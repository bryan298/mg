# Salmar: Los Faros de la Bruma — registro de desarrollo

Base: Medieval Village 3D (repositorio `mg`, commit `5e9232d1`). Godot 4.7.2.
Biblia de diseño: https://claude.ai/artifact/JwvBJcRvMK5pytyHW7s13K
Auditoría: `AUDITORIA-2026-11-30.md`.

## Estado al 30 de noviembre de 2026

- Compilan los 157 scripts.
- Pasan los 290 tests de GUT.
- Partidas de prueba sin pantalla: varios días de juego sin errores de script.

## Controles nuevos

| Tecla | Qué hace |
|---|---|
| **F** | Mapa de riesgo de inundación: un mar rojo translúcido a la altura de la pleamar del próximo invierno. |
| **K** | Consejo de Salmar: estado de faros y Crecida, y el decreto de la sal-de-luz. |
| **F5 / F9** | Guardado y carga rápidos, ahora en su propio slot («Rápido», el 5). |

## Fase 0 — Saneamiento (hecho)

**Compilación**
- La extensión C++ carga: se agregó `macos.debug.arm64` al `.gdextension`.
- `static const` en `IslandState`.
- Argumentos de `_make_order_button` y tipos inferidos en `HUDDockPanel`.
- `Services` en `Main.gd`.

**Mecánicas críticas**
- Jornada sin fin después de dormir: `SleepingState.exit()` llama a `on_wake_up()`.
- Quien tiene casa puede comer del granero. La calabaza se come.
- Nacimientos: el género es aleatorio y el nombre concuerda con él. El modelo femenino no tiene esqueleto, así que por ahora todos usan el animado.
- Milicia: se puede reclutar (tipo `BuildingInstance`) y vuelve a su trabajo con `dismiss_militia()`.
- Empalizadas:
  - tienen vida (`wall_hp`) y los bandidos las rompen;
  - las puertas también bloquean;
  - al romperse se emite `building_destroyed`.
- Barcos: vuelven al muelle, pagan la recompensa y se puede hacer clic en ellos.
- El almacén acepta oro, cuero, herramientas y lingotes. El "food" genérico ya no se pierde.
- La armadura se resta una sola vez.
- Contagio:
  - contagia el enfermo, no el sano;
  - la cadencia es de unos 5 s por enfermo.
- Lobos: aparecen también desde el editor. Se apagan con `game/debug/disable_wolves`.

**Guardado**
- El autoguardado (slot 0) no corre en el menú y no pisa el guardado rápido.
- La carga la dispara solo `Main.gd`: antes había una carrera con un temporizador.
- Los árboles talados ya no reviven al cargar.
- La casa de cada aldeano se ubica por posición: los caminos corrían el índice.
- Partida nueva: el reloj se reinicia después de un Game Over, y F9 con el juego en pausa ya no lo congela.

**Juego**
- Los aldeanos lejos de la cámara caminan a velocidad normal: antes iban a 1/8.
- Las oleadas usan el día real de 370 s (antes, 120 s).
- Lo que no cabe en el almacén queda en el suelo en vez de desaparecer.
- El artesano interrumpido devuelve los insumos.
- Las parcelas agotadas descansan en barbecho antes de volver a ararse.
- HUD:
  - el contador de casas;
  - el panel del muelle se refresca y no se cierra al hacer clic;
  - el «%%» literal.

**Tests:** se fijó el rasgo del aldeano en los tests de horarios, que fallaban según el azar.

## Fase 1 — Marea, Crecida, faros y Bruma (hecho, arte provisorio)

- **`TideSystem`:**
  - es la fuente única del nivel del mar: el océano visual y la lógica usan el mismo valor;
  - pleamar a las 03 y 15, bajamar a las 09 y 21, con ±0,5 m;
  - la Crecida sube 0,45 m cada invierno, menos según la protección de los faros;
  - lo inundado pierde comida y la marea se lleva las pilas de la orilla;
  - no se construye bajo la pleamar;
  - el muelle se construye en la costa (antes era imposible).
- **`LighthouseSystem`:**
  - siete faros; el de la isla de inicio está en ruina en un alto;
  - a las 18:00 del día 1 Nerea lo señala y aparece la obra (60 de madera y 120 de piedra);
  - restaurado, Ilda lo enciende con el cristal de sal-de-luz;
  - con carbón da media luz y gasta 10 por día;
  - encendido, frena la Crecida, despeja la Bruma y revela la isla vecina.
- **Bruma:**
  - niebla volumétrica (`assets/shaders/bruma.gdshader`) que los faros despejan;
  - de noche, fuera de la luz y sin techo, hay riesgo de fiebre de la Bruma.
- **HUD:** reloj de marea junto a la estación («🌊↑ pleamar en 2 h»).

## Fase 2 — Sal, higiene y apertura (en curso)

- **Salinas** (Producción): en la costa hierven agua de mar con leña y dan sal. A veces dejan un cristal de sal-de-luz (5 %).
- **Comida que se pudre:** el sistema existente de `FoodManager3D` ahora usa la sal. Con toda la necesaria, la comida se pudre un 70 % menos.
- **Higiene:** letrina (en Vivienda). Una casa sin letrina a menos de 30 m arriesga disentería.
- **Consejo y dilema de la sal (K):**
  - la sal-de-luz va a faros, a acero de sal (espada de 22 de daño para la milicia) o a braseros (calor sin leña para 3 casas durante 30 días);
  - Ilda y Teodric reaccionan a cada decreto.
- **Apertura:**
  - el naufragio, con la elección de una caja (herramientas, comida o semillas);
  - ocho supervivientes con nombres valdoreses;
  - el almacén de 300 de todo quedó como opción de depuración (`game/debug/testing_start`).
- **Facciones** en las islas: Los del Segundo Barco, Hermanos de la Salina, Clan de Ceniza y Liga del Manglar.
- **Nombre:** «Salmar: Los Faros de la Bruma» en el menú, el HUD y la ventana. El nombre interno del proyecto no cambió, para no mover la carpeta de partidas.

## Calidad visual (en curso desde el 30 de noviembre de 2026)

Cambio de enfoque pedido por el usuario: menos sistemas nuevos, cada pieza terminada y verificada con capturas del juego.

- **Cámara:**
  - el ángulo depende del zoom: 16° de cerca, se ve el horizonte; 58° de lejos;
  - plano lejano a 2.200 m.
- **Luz y color:**
  - tonemap AgX;
  - luz ambiental más baja, así las sombras tienen volumen y son frías;
  - sol cálido y menos saturación;
  - perspectiva atmosférica, más SSAO;
  - noche azulada que se lee.
- **Un solo escritor de la luz:** `DayNightCycle3D`. El clima y la estación le pasan multiplicadores y tintes; antes se pisaban.
- **Terreno** (`assets/shaders/terrain.gdshader`):
  - normales suaves y color por vértice;
  - pasto con variación en tres escalas;
  - roca en pendientes, arena mojada hasta la pleamar;
  - pasto seco por estación y nieve.
  - Ojo: la malla sale con las normales hacia abajo; el shader usa el valor absoluto.
- **Árboles:** menos saturación, oclusión en la base de la copa y variación de tono por árbol (`stylized_foliage.gdshader`).
- **Desmonte:** construir tala los árboles de la planta y deja la madera en el suelo.
- **Ruido en pantalla:**
  - los rombos de recursos son más chicos;
  - los avisos rutinarios («depositó», «se mudó») van solo al registro (tecla L);
  - la carpa es de lona cruda.
- **Modelos propios en Blender**, por script y reproducibles (`tools/blender/`):
  - `faro.py`: faro héroe con hiladas de sillares de cuatro tonos, arco de dovelas, ménsulas, baranda, linterna con montantes y vidrio que se enciende, cúpula de cobre y casa del farero. También la versión en ruina.
  - `salmar_kit.py`: choza, casa, casa de piedra, almacén, granero, pozo, leñador, ahumadero y herrería, con la misma paleta del faro.
  - Los modelos están en `assets/buildings/salmar/`. `BuildingVisuals` usa el del kit si existe.
  - Ojo: la paleta se escribe en sRGB y se convierte a lineal al exportar.

### Kit completo (25 edificios)
- Se sumaron los 16 que faltaban: minero (con boca de mina y vagoneta), recolector, cazador (cabaña de troncos), curtiembre, molino, panadería (horno de cúpula), carbonera, fundición, aserradero, salinas, letrina, curandera (huerta de hierbas), cuartel (armero y estandarte), torre de vigía, muelle y granja (almiares).
- El molino tiene sus aspas en un nodo propio ("Aspas", con el pivote en el eje) y giran según el viento (`SpinningPart.gd`).
- La torre de vigía tiene la plataforma a 3,1 m, la altura de `WatchmanState._tower_top_y`.
- El muelle tiene la tablazón a 0,35 m y entra al mar por +Z, como el procedural de antes.
- Ojo: antes de juntar por material se aplica rotación y escala. Un nodo con escala desigual se cizalla al animarlo (las aspas salían como una vara gigante).

### Árboles propios (`tools/blender/salmar_arboles.py`)
- Pino, roble y abedul, en tres tamaños cada uno (420 a 550 triángulos).
- Los de antes medían 2–3,4 m: mallas de 1 m escaladas ×1,6–3,4. Ahora miden 5–15 m.
- **El abedul es un MultiMesh propio (`_B_`).** `TreeManager` saca la madera del nombre en vez de sortearla.
- Estaciones: un multiplicador por especie (`LEAF_MULT`). El roble se pone cobre en otoño y el abedul, oro viejo.
- `SeasonVisuals` reconoce el follaje por el nombre del material ("Hojas_*"). Antes la corteza marrón pasaba por hoja.
- **El guardado de árboles talados lleva la posición.** Si cambian los modelos y con ellos los índices, el árbol se busca por posición.
- Ojo: sin pantalla, Godot devuelve la identidad al leer los transforms de un MultiMesh. Las sondas tienen que medir con ventana o leer los datos de origen.

### Aldeanos
- **Modelo liviano (`tools/blender/aldeano_optimizar.py`): de 240.000 a 9.000 triángulos.**
  - El original traía una copia entera de la malla en un segundo esqueleto escalado al 1 % (invisible, pero se dibujaba) y un trozo blanco con el material `__DEFAULT`.
  - Archivo nuevo: `assets/characters/villager_salmar.glb`, de 27 MB a 2 MB. Las siete animaciones quedan intactas.
- **Escala 0,88 (`Villager3D.MODEL_SCALE`): miden ~1,68 m.** Antes medían 0,95 m, la mitad de una puerta.
- **Ropa por oficio y género (`VillagerOutfit.gd`, con tests):**
  - telas medievales por oficio, con un azar fijo por nombre (no cambian al cargar);
  - sombrero de paja en el campo y capacete para el vigía y la milicia;
  - las mujeres llevan falda, cofia, mentón y manos del color de la piel;
  - el tono de piel y el cuero de los guantes varían.
- Ojo: bajo la barba el modelo no tiene cara. Ocultarla dejaba ver el interior de la túnica, así que a las mujeres se les pinta del color de la piel.
- Se arregló un error previo: el material de "colores por vértice" del modelo femenino se aplicaba al masculino y dejaba blancas a todas las mujeres.
- **Herramientas en la mano:**
  - el hacha cuelga del hueso de la mano derecha (en este rig, Z cruza los nudillos);
  - el arco va cruzado en la espalda y pasa a la mano durante el disparo.
  - Antes las dos colgaban del modelo a la altura de la rodilla.

### Aldeana con esqueleto (`tools/blender/aldeana_esqueleto.py`)
- **Origen.** `medieval_villager_female.glb` era una malla suelta: 120.000 triángulos, sin esqueleto, un solo material y sin colores. Por eso todas las mujeres usaban el modelo del aldeano.
- **Ahora** usa el esqueleto y las siete animaciones del aldeano, con su propia malla (11.000 triángulos): vestido, delantal, cinturón, cofia, piel y zapatos.
- **Cómo se hizo:**
  1. **Prendas.** Se identifican midiendo la geometría, porque la malla es una sola pieza. Antes se corta en los bordes de cada prenda (ruedo y costados del delantal, cinturón, zapatos), así los límites salen rectos. Después un filtro de mayoría borra las manchas sueltas.
  2. **Pesos.** Se pone el rig en `Idle_3`, se giran los hombros hasta que las manos caen donde están las de ella (error de 1 cm) y se transfieren los pesos de la malla masculina en esa pose.
  3. **Falda y delantal.** Siguen sobre todo a la cadera: 85 % arriba y 65 % abajo. Si siguieran a las piernas, se abrirían en dos al caminar.
  4. **Reposo.** Cada vértice se "des-deforma" con la inversa de la mezcla de matrices de sus huesos. Blender solo exporta en la pose de reposo, y la de este rig es casi arrodillada. Se verifica que, de vuelta en la pose, la coronilla queda exacta.
- **Vestuario.** `VillagerOutfit` tiñe el vestido por oficio. El delantal sale de lino o lana cruda, la cofia es siempre clara (también bajo el sombrero o el capacete), y no se agrega la falda suelta.
- **Ojo:** los materiales tienen que llamarse exactamente `tunica` y `Cinturon`. Con el aldeano en la misma escena salían `tunica.001` y ningún vestido se teñía. El script renombra los del aldeano y lo comprueba con un assert.
- **LOD lejano (`tools/blender/aldeano_estatico.py`).** El MultiMesh dibujaba la malla del rig sin esqueleto, en la pose de reposo, y de lejos los aldeanos se veían arrodillados. Ahora usa mallas estáticas en `Idle` de 1.500 triángulos (`aldeano_estatico.glb` y `aldeana_estatica.glb`).
- **Otro error previo:** el MultiMesh orientaba a los aldeanos con −Z hacia donde caminaban, y de lejos iban de espaldas.

### Detalle del suelo (`tools/blender/salmar_suelo.py`, `ground_detail.gd`)
- Dónde va cada cosa:
  - matas en el borde del bosque;
  - helechos adentro;
  - manchones de flores silvestres en los claros, solo en primavera y verano;
  - rocas en pedregales agrupados por ruido.
- Se dibuja por trozos de 64 m con distancia de visibilidad.
- Construir despeja la planta, con los mismos radios que `TreeManager`.
- Matas de bayas propias, con los frutos a la vista, para que no se confundan con las decorativas.
- **Fuera el turquesa de Kenney:**
  - los pinos de montaña pasaron a ser los propios;
  - las palmeras de playa, pinos costeros (las palmeras no van en esta costa);
  - las piedras de lagos y playas, propias;
  - el pasto de la orilla, teñido.
- Terreno: lo que no es pasto ni arena pasa a roca con estratos y pasto que trepa. Las cumbres salían casi blancas, justo donde está el faro.
- Rendimiento a 1600×900 en esta Mac: entre 80 y 95 FPS con el bosque nuevo, el detalle del suelo y la aldea.

### Caminos, LOD, cerros y noche (30 de noviembre, tarde)
- **Aldeana:**
  - Los zapatos ya no siguen a la cadera. Entraban en la regla de la falda y al dar el paso estiraban la malla.
  - La falda pasa a un gradiente: 90 % de cadera en la cintura y 60 % en el ruedo.
  - El borde de las manos coincide con el corte de la malla, así que los puños salen rectos.
- **Caminos (`assets/shaders/camino.gdshader`, `RoadPlacement`):**
  - tierra apisonada con surcos de carreta, piedritas y bordes comidos por el pasto, de 2,6 m visibles;
  - cada vértice toma la altura del terreno en su punto (antes un borde se enterraba en las laderas);
  - barro con la lluvia;
  - las decoraciones son dos MultiMesh por camino (antes, ~540 nodos cada 100 m);
  - el detalle del suelo se despeja a lo largo del trazado, también en caminos cargados.
- **LOD:**
  - Los edificios ya tenían LODs generados al importar (2 a 10 niveles; el último en 25–35 %).
  - El bosque va ahora en trozos de 96 m, para que cada trozo elija su LOD. Antes un MultiMesh por especie para toda la isla siempre estaba "cerca".
  - Umbral de LOD en 2 px (`project.godot`).
- **Cerros:**
  - La regla de arena quedó limitada a la costa. El color de las cumbres secas pasaba por arena y pintaba la cima de playa.
  - La roca es gris cálido con estratos.
  - Las piedras de montaña ya no salen casi blancas.
  - La nieve en las piedras queda solo para cumbres altas (antes nevaba a los 12 m en primavera).
  - Los troncos de deriva son propios; los de Kenney eran rosados.
- **Noche:**
  - La luz pasa a ser la luna cuando el sol baja del horizonte. Antes seguía al sol por debajo e iluminaba desde abajo, y la noche era negra.
  - Luna y ambiente más altos, y una madrugada sin salto.
- **Bruma:**
  - Densidad de 0,045 a 0,014. Antes absorbía el 97 % de la luz a la distancia de la cámara.
  - Un brillo gris azulado de noche, para que se lea como niebla y no como apagón.
- **Haz del faro (`haz_faro.gdshader`):** un cono aditivo que se ve de noche y apenas de día. El `SpotLight3D` solo se ve donde hay niebla, y alrededor del faro encendido la Bruma se despeja.
- **Verificado en pantalla:**
  - la Bruma de noche;
  - el faro restaurado y encendido, con su haz;
  - el mapa de inundación (F);
  - el panel del Consejo (K).
- **Auditoría (los MEDIO que quedaban):**
  - Comida:
    - si la comida está en casa, se va a comer a casa;
    - la variedad de dieta usa categorías (`meal_category`): el favorito y la variedad funcionan.
  - Descanso a la intemperie: no cuenta como "adentro".
  - Lo que excede la carga queda en el suelo como pila.
  - Vigía: se rinde si no llega a la torre y no lo teletransporta si nunca subió.
  - Puertas:
    - se guardan, por posición;
    - el plano de empalizada no tiene colisión hasta terminarse;
    - la puerta nace abierta.
  - Superposición por huella de cada tipo (`BuildPlacement.FOOTPRINT`).
  - Lobo:
    - ataca a los aldeanos por su rama, así que la rabia y la muerte "por lobo" ocurren;
    - las paredes lo frenan (un rayo por lobo).
  - El comercio con las islas se recupera cada 3 días.
  - El bandido cargado mientras huía vuelve a su borde.
  - Bayas: guardan su calidad y la carga temprana no se pierde.
  - El cielo nocturno no salta cada hora.
  - Cada edificio tiene su propia copia de `data` (`supply_status` ya no se comparte).
  - Las granjas guardan el monocultivo y la sequía.
  - Pausa: carga cualquier slot.
  - Bandeja de construcción: grilla de 2 filas, tamaño real y botón "Construir" del cartel usable.

### Las facciones viven: IA de islas y guerra naval (30 de noviembre, noche)
- **`IslandAI` (lógica pura, `scripts/naval/IslandAI.gd`).** Cada día, por isla:
  1. su economía produce riqueza;
  2. crece: la defensa máxima sube con la expansión;
  3. la defensa y la guarnición se reparan;
  4. con 120 de riqueza bota un barco de guerra, más cuanto más agresiva (hasta 4);
  5. la relación vuelve hacia su carácter, y un faro encendido en su isla la sube para siempre;
  6. si es hostil y tiene flota, **avisa** la incursión ("velas negras", el aviso la descubre) y **al día siguiente zarpa**; o exige tributo.
  - Nadie ataca la primera semana.
  - Medido en una partida de 21 días:
    - la facción enemistada bota su barco el día 7, avisa el 9 y zarpa el 10;
    - desembarca 4 asaltantes y después 5;
    - las incursiones se cortan solas cuando la relación sube de −0,3.
- **Diplomacia en el muelle:**
  - cada isla muestra su intención (🤝 comercio · 🤨 recelosa · 😠 hostil · 🏴 incursión · 🏳️ sometida) y su flota;
  - **🎁 Presente**: un mercante lleva lo que esa isla demanda, y la relación sube según lo que vale;
  - ante el aviso, un emisario con regalos suspende la incursión;
  - ante un tributo, pagar da paz por unos días y negarse provoca una incursión.
- **Incursiones visibles:**
  - una coca de **velas negras** cruza el mar por una ruta de agua y desembarca la partida en la playa (`BanditManager.spawn_landing_party`);
  - después vuelve a su isla y el barco regresa a la flota;
  - un barco de guerra del jugador a menos de 45 m la cañonea y puede hundirla antes de que llegue.
- **Combate naval con tiempo** (antes 20 rondas en un cuadro):
  - una salva cada `cannon_reload_time`, con fogonazo y humo;
  - la flota de la isla recibe primero (120 por barco);
  - la conquista exige flota en 0 y defensa en 0;
  - el barco se retira con menos del 25 % de casco;
  - la isla se repara cada día: un barco solo no conquista una isla grande.
- **Rutas por agua (`NavalRoutes`):**
  - A* en una grilla de 16 m del mar, más un alisado por línea de vista: los barcos rodean la tierra;
  - solo se navega el mar abierto (conectado al borde del mapa): algunos lagos de la isla tienen el fondo bajo el nivel del mar y un barco de guerra apareció en uno;
  - los barcos nuevos salen a la celda de mar más cercana al muelle.
- **Barcos propios (`tools/blender/salmar_barcos.py`).** Antes no había modelos: todo barco era una caja de 5 m con una vela plana.
  - Coca mercante de 11 m:
    - casco por costillas, con tracas que siguen la curva y obra viva embreada;
    - vela cuadrada hinchada;
    - carga en cubierta y toldo de popa.
  - Coca de guerra de 15 m: castillos almenados, cañones en sus portas, escudos en la borda y estandarte.
  - Los barcos de incursión llevan velas negras y estandarte rojo.
- **Arreglos que salieron al probar:**
  - crear un barco daba error (`TorusMesh.ring_sections` en Godot 4 es `ring_segments`);
  - los barcos usaban un nivel del mar fijo y ahora siguen la marea y la Crecida (`TideSystem`);
  - el panel del muelle se rehace cuando cambia una isla.
- **Islas sometidas:**
  - La lealtad baja cada día, más rápido en las facciones agresivas.
  - El tributo se paga entero con lealtad desde 50 %, a la mitad desde 25 % y nada por debajo.
  - Con lealtad baja hay disturbios, con aviso; en 0, **rebelión**: vuelve a ser enemiga con la defensa que reconstruyó.
  - **⚓ Patrullar** (un barco de guerra) o un **🎁 Presente** la restauran.
  - En el muelle figura "Sometida 🏳️" con borde dorado; antes decía "Enemigo", porque la relación queda en −1.
- **Aliadas (relación mayor a 0,6):**
  - mandan cargamentos de lo que producen;
  - si otra facción lanza una incursión, su flota puede salirle al cruce y achicar la partida.
- Tests: `test_salmar_islas.gd` (15).

### Relieve y sonido (30 de noviembre, noche)
- **Cerros con forma (`WorldGenerator3D._generate_peaks` / `_compute_height_into`).** Antes cada pico sumaba `(1 − d/r)^1.8`: un cono perfecto. Ahora cada cerro:
  - es una loma con orientación y alargamiento propios;
  - tiene la planta deformada por ruido;
  - lleva un perfil en S (cima redondeada);
  - tiene crestas y quebradas de ruido *ridged*, fuertes a media ladera y suaves en la cima.
  - Sale de la semilla del mundo, así que guardar y cargar da el mismo relieve.
- **Sonido (no había ningún archivo de audio).** `tools/audio/salmar_sonidos.py` sintetiza todo con la biblioteca estándar de Python y ffmpeg (OGG Vorbis):
  - ambientes en bucle sin costura: mar, viento, aves, grillos y lluvia;
  - efectos: cañonazo, campana, martillo y clic.
  - Revisados por espectrograma: los grillos tenían clics (pulsos cuadrados) y el mar, una espuma demasiado aguda.
- **`SoundScape`:** mezcla los ambientes según lo que mira la cámara:
  - el mar, por cuánta agua rodea el punto que mira;
  - el viento, por la altura de la cámara, las tormentas y el invierno;
  - las aves, de día en la época cálida y sin lluvia;
  - los grillos, de noche;
  - la lluvia, según `WeatherSystem`.
  - Efectos 3D:
    - cañonazos en cada salva y en las intercepciones;
    - el martillo de los constructores;
    - la campana con la alarma y con las velas negras;
    - un clic al elegir un edificio.
  - Buses propios (Ambiente, Efectos) bajo Master.
  - Medido en el juego (día y tierra adentro: aves 0,75; costa: mar 0,43; cámara alta: viento 0,63; noche: grillos 0,55).

### Sonidos de trabajo y volumen guardado (30 de noviembre, noche)
- **Más efectos, también sintetizados** (`salmar_sonidos.py <carpeta> hacha pico` regenera solo los que se pidan):
  - un hachazo cada 0,9 s mientras el leñador tala y el árbol que cae (crujido, copa y golpe);
  - un golpe de pico cada 1,1 s del minero;
  - el chapoteo de un barco que se hunde, propio o enemigo.
- **`SoundScape.play_at` no gasta voces en lo que no se oye:**
  - lo que pasa a más del 85 % del alcance de la cámara no suena;
  - un mismo sonido suena a lo sumo 3 veces a la vez (`MAX_SAME_SOUND`): veinte leñadores no se vuelven ruido.
  - Medido: de 6 hachazos pedidos suenan 3; un pico a 5 km no ocupa voz.
- **Volumen por bus guardado** (pendiente BAJO de la auditoría):
  - `GraphicsConfig.volumes` (General, Ambiente, Efectos, de 0 a 1) se guarda en `[audio]` de `user://graphics_config.cfg`.
  - Cada bus mantiene su nivel de mezcla (`BUS_BASE_DB`), el deslizador lo escala y en 0 lo silencia.
  - Los deslizadores están en Ajustes del menú principal y en la pausa.
  - Medido: Ambiente 0,5 da −10,02 dB en el bus y queda escrito en el archivo.
- **Pausa más compacta:** los cuatro slots van en una grilla de 2×2 y el panel crece hacia los dos lados. Antes, con los deslizadores, se salía por abajo en 720 px.

### Menú principal: el cabo del faro (30 de noviembre, noche)
El menú tenía de fondo una imagen fija de una aldea soleada que venía del proyecto anterior: nada de Salmar.
- **`MenuFaroScene` (`scripts/ui/MenuFaroScene.gd`):** un cabo en 3D a la hora azul, armado en código y con semilla fija.
  - Acantilados de ruido en low poly facetado, con colores por vértice en sRGB (`vertex_color_is_srgb`; sin eso salían blancos como nieve).
  - Pasto arriba y canto rodado en la repisa.
  - Tres farallones sueltos.
  - El faro del juego (`LighthouseVisual`) con el haz girando cada 12 s.
  - La casa del farero con la ventana prendida, y pinos y matas del kit.
  - Un mercante con farol que cruza a contraluz por el camino del sol.
  - La bruma del juego, despejada alrededor del faro.
  - La cámara deriva en un arco corto y deja el faro en el tercio derecho.
  - Mar y viento en el bus Ambiente, así respetan el volumen guardado.
  - El menú entra desde negro.
- **`mar_menu.gdshader`:** el océano del juego depende de las máscaras del archipiélago y se vuelve transparente a los 600 m. En el menú hace falta horizonte, así que va un mar propio:
  - Gerstner en el vértice;
  - reflejo del cielo por Fresnel;
  - camino de brillos al sol;
  - espuma por profundidad.
  - Las olas lejanas se aplanan; de lejos dibujaban un tablero de ajedrez.
  - Las dos capas de ruido van giradas, para que no se note la baldosa.
- **Arreglos que también sirven al juego (`haz_faro.gdshader`):**
  - `fog_disabled`: la niebla del Environment le *sumaba* su color al cono aditivo, una cuña gris con el corte a la vista.
  - `pow(max(1 − along, 0), …)`: en la boca del cono, `along` pasaba apenas de 1 y el NaN dibujaba un anillo de puntos negros.
- **Pantallas de carga:**
  - `tools/render/fondos_carga.gd` renderiza tres fondos desde el mismo cabo (`assets/ui/carga_faro_1..3.png`):
    1. cerca, a contraluz;
    2. de frente al ocaso, sobre los acantilados;
    3. a ras del agua, con el mercante.
  - `LoadingOverlay` arreglado:
    - el fondo se veía como una esquina ampliada (`expand_mode`);
    - la barra estaba dentro de un `PanelContainer` y se veía siempre llena, dijera el porcentaje lo que dijera; ahora es un `Panel` y el ancho se pone directo, sin tween que quede a medias mientras se genera el mundo;
    - el título decía "MEDIEVAL VILLAGE".
- **"Créditos"** (pendiente BAJO de la auditoría) abre un panel con lo que el juego usa de verdad.
- Los buses Ambiente y Efectos ahora los crea `GraphicsConfig.ensure_audio_buses()`, porque el menú los necesita antes de que exista `SoundScape`.

### Música (1 de diciembre)
- **`tools/audio/salmar_musica.py`: un compositor chico y determinista**, con biblioteca estándar y ffmpeg. Cada pieza es data: tonalidad, modo, tempo, compás, progresión y secciones (intro, A, B, A').
  - La melodía va por frases de 4 compases con **curva**: sube a un punto alto y baja a la cadencia.
  - En los tiempos fuertes van notas del acorde (14 de 15 a 16 de 16 según la pieza); en los débiles, pasos de escala que siguen de largo, sin rebotar en trinos.
  - La segunda frase repite el comienzo de la primera y cierra en la tónica.
  - Instrumentos propios: arpa (Karplus-Strong), flauta aditiva con soplo y vibrato, cuerdas (sierras desafinadas), campana y bodhrán.
  - La sala es una convolución (`afir`) con una respuesta al impulso sintetizada.
  - Seis piezas:
    - `tema` (menú, Re dórico, 94 s);
    - `primavera` (Sol mixolidio, 6/8);
    - `verano` (Re mixolidio, giga con bodhrán);
    - `otono` (La eólico, cuerdas);
    - `invierno` (Mi eólico, campanas y bordón);
    - `velas_negras` (Do frigio, bucle de 22 s).
- **Lo que se corrigió escuchando con números** (sin oídos, revisando notas, espectrogramas y muestras):
  - **El VI de Re dórico es disminuido** (Si-Re-Fa): el tema lo tenía donde iba un Si bemol. Se reemplazó por el III (Fa). En velas negras el disminuido queda a propósito.
  - **Las melodías caminaban en una cuarta.** Se arreglaron con la curva por frase y la nota de paso que sigue en su dirección.
  - **`loudnorm` dinámico cambiaba la ganancia en el tiempo.** Ahora va ganancia fija en dos pasadas, a −21 LUFS: las seis piezas quedan iguales y con su dinámica.
  - **El bucle saltaba en la unión** (amplitud 0,1 contra 0,009 de paso normal). Se renderiza tres veces, se queda la vuelta del medio y se funden 30 ms sobre el comienzo. El Vorbis de ffmpeg le agregaba 12 muestras de relleno al final, así que el bucle va en **WAV** y Godot lo repite justo en la muestra (`loop_end`).
- **`MusicDirector`** (lógica pura, 6 pruebas GUT) y **`MusicManager`** (dos reproductores con fundido cruzado, bus `Musica`):
  - una pieza y después un silencio de 50 a 110 s;
  - rotación estación → tema → estación → estación vecina, sin repetir;
  - con velas negras avisadas (4 minutos), barcos enemigos o la alarma de la aldea, la pieza se apaga en 2,5 s y entra el bucle;
  - la tensión se va recién 12 s después de terminada la amenaza (un bandido que aparece y desaparece no la corta) y sigue un silencio de 25 s.
  - Los fundidos ignoran la pausa (`time_scale`).
- **Volumen de Música** guardado como los demás, con deslizador en Ajustes y en la pausa.
- **El menú toca el tema** a los 2 s y lo repite después de 25 s de mar y viento.
- Medido en el juego:
  - a los 9 s entra primavera;
  - 3,5 s después del aviso de velas negras suena el bucle a 0 dB y la pieza anterior ya se apagó.

### Economía: errores abiertos y equilibrio de partidas largas (1 de diciembre)
- **Primero, saber qué estaba abierto de verdad.** De ~45 puntos sin marcar de la auditoría, la mitad ya estaba arreglada en el código: autoguardado, carga, parcelas, oleadas, árboles que revivían, pozos secos. Ahora quedan marcados (✔).
- **Arreglados hoy (GDScript):**
  - El estado restaurado ya no se pisa al cargar: los que dormían quedaban invisibles.
  - La ración reservada se libera siempre; la casa terminaba "toda reservada" y nadie comía de ella.
  - Calabaza y trigo se comen del granero.
  - Los bonos de cada comida por fin se aplican: se leían con `energy` en vez de `energy_bonus`.
  - El cazador ya no se queda mirando a un lobo, y los aldeanos lejanos también huyen de los lobos.
  - La fogata calienta en la escala del frío del C++: 2,2/s contra 0,001/s, y los que no tenían casa morían junto al fuego.
  - La velocidad calculada se aplica: los caminos dan +30 %, y el cansancio y la vejez frenan.
  - Una parcela en obra se guarda con su valla, y el campamento carga con su modelo.
  - Un clic en la barra de arriba no cierra paneles, y el panel de edificio ya no parpadea.
  - Ya no se duplican postes de empalizada sobre una obra.
  - Probado guardando y cargando en el juego.
- **`tools/balance/simular_economia.py`:** simulación día por día con las constantes reales (cada una con su referencia) y una política de jugador razonable. Compara las reglas de antes y las de ahora.
  - **Antes:** la aldea pierde gente en todas las primaveras y termina con 12 personas y 53 muertos. La madera queda en 0 desde el día 36: la carbonera la quema hasta llenar 500 carbones.
  - **Después:** llega a 30–40 personas estables; el hambre vuelve solo si se expande justo antes del invierno.
- **Cambios de equilibrio:**
  - **Tope de producción en los talleres** (`CrafterState.STOCK_TARGET`): con 60 carbones, 80 tablas o 60 de sal en la aldea, el taller deja de traer insumos y el panel dice "⏸ EN PAUSA". La comida no tiene tope.
  - **Bayas:** 6 arbustos en vez de 2, y la primavera rinde 50 % en vez de 25 %.
  - **Topes de edificios:** leñería 2 → 4, mina 2 → 3, recolector 2 → 3, granja 3 → 4. Una aldea de 30 no se sostenía con dos leñerías.
  - **Nacimientos:** solo con lugar en la casa de la madre y con despensa para 3 días por persona. Antes nacían sin techo y en plena hambruna: bocas que tardan 14 años en trabajar.
  - **`WinterForecast`:** desde el primer día del otoño avisa cuántas comidas faltan para los 7 días de invierno (1,3 por persona por día, derivado del hambre del C++). Tiene 5 pruebas GUT.
- **Sigue pendiente**, porque es C++ y `godot-cpp` no está en esta máquina para recompilar:
  - `get_work_efficiency` (la habilidad no acelera el trabajo);
  - los estados que el C++ no conoce (granjero y minero no gastan como "trabajando").

### Leña para el invierno (1 de diciembre)
- **`HeatingSystem`** (como `HygieneSystem`): una vez por día, en otoño e invierno, cada casa ocupada quema leña de su depósito.
  - Cantidades: 1 por día en otoño; en invierno, 2 la choza y 3 la casa o la casa de piedra.
  - La reposición ya existía: los vecinos traen leña del almacén cuando baja de la mitad.
  - Si falta, la casa queda fría y cada habitante puede resfriarse (12 % por día en invierno, 4 % en otoño). Sale un aviso.
  - El frío del C++ no se tocó: adentro siempre se entibia. Una casa sin leña cuesta salud, no la vida.
- **`WinterForecast.firewood_message`:** en otoño avisa cuánta leña va a hacer falta (3 por casa y día, una casa cada 4 personas).
- 3 pruebas GUT nuevas, 304 en total.
- Probado en el juego en pleno invierno: la casa pasó de 10 a 7 de leña, la choza de 1 a 0 y quedó fría, con su aviso.
- En la simulación, la calefacción se lleva un cuarto del excedente de madera. El primer invierno baja la madera a ~94: hay tensión, pero no rompe la partida.

### Ciervos, obras, partidas y limpieza (1 de diciembre)
- **Ciervos:** en los cuadros sin IA se ponía la velocidad en cero, así que andaban a media velocidad. Además, los lejanos se congelaban segundos enteros, porque se les apagaba el proceso físico y se revisaba una vez por segundo.
  - Ahora `far_lod` espacia su IA cada 8 cuadros y entre medio se deslizan sin colisiones.
  - Medido en el juego: el recorrido es el **100 %** de lo que indica la velocidad, cerca y lejos.
- **Cancelar una obra** devuelve todo al 0 % y baja hasta el 50 % con la obra terminada, lo mismo que demoler. Antes, cancelar al 95 % devolvía el 100 %.
- **Borrar una partida** pide confirmación, con el día y la población del slot y el mismo estilo que los paneles.
- **Logs de IA apagados por defecto** (`game/debug/ai_logs`): con `OS.is_debug_build()` el editor imprimía cada decisión de cada aldeano.
- **Menos trabajo por cuadro:**
  - el HUD cambia los colores solo cuando cambia el tramo y busca las mareas una sola vez;
  - el lobo consulta "¿hay un grupo que me haga huir?" cada 0,25 s.
- Salen de git los `.obj` de compilación de Windows.
- **Una sonda mía de guardado borró un `slot_4.json` que ya existía.** Desde entonces las sondas usan el slot 9, que el juego no usa, y nunca borran lo que no crearon.

### Pendiente de calidad visual
- Los cerros de la isla son conos geométricos perfectos: es la forma que da el generador, no el shader.
- Política de reembolso al cancelar o demoler (100 % al cancelar al 95 %, 50 % al demoler): decisión de diseño pendiente.

## Lo que sigue

1. Recompilar la GDExtension (traer godot-cpp) para cerrar lo que es C++: eficiencia por habilidad y estados que no cuentan como trabajo.
3. El nombre del proyecto en `project.godot` sigue siendo "Medieval Village 3D". Cambiarlo mueve la carpeta `user://` (partidas y ajustes), así que va con `config/use_custom_user_dir` y una migración.
