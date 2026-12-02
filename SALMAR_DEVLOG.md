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
| **K** | Consejo de Salmar: estado de faros y Crecida, el decreto de la sal-de-luz y los edictos. |
| **G** | Estandarte de reunión: clic izquierdo lo clava donde tiene que formar la milicia; clic derecho o Esc cancela. |
| **H** | Crónica de Salmar: lo que pasó en la aldea, por año. Desde el panel de un aldeano se abre filtrada por esa persona. |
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

### Eficiencia, pesca, equipo pagado y compras con oro (1 de diciembre)
- **Gráficos en pausa:** el primer intento de pasto denso y suelo al estilo Manor Lords quedó en `_pendiente_graficos/`, con `.gdignore` y un `LEEME.md` que dice dónde quedó. El juego volvió a como estaba.
- **`WorkEfficiency`: eficiencia = estado × oficio × herramientas.**
  - **Estado:** cansado, herido, enfermo o con hambre trabaja más lento, con piso de 0,4.
  - **Oficio:** la experiencia da hasta +20 %.
  - **Herramientas:** +25 % mientras la aldea tenga, en los oficios que las usan.
  - Se aplica a la tala, la minería, la recolección, la granja, la construcción (que ahora también da experiencia de constructor) y los talleres.
  - **Desgaste:** 1 herramienta por día cada 12 trabajadores.
  - Antes la eficiencia era siempre 1,0: el C++ no tiene `get_work_efficiency`.
  - El panel del aldeano muestra "⚙ 140 %", y el detalle al pasar el mouse.
  - El campamento guarda herramientas y lingotes: los de la caja del naufragio quedaban tirados hasta tener almacén.
- **Pesca:**
  - **Cabaña del pescador** (`tools/blender/salmar_kit.py → fisher_hut`): casa de paja, secadero con pescados, red con corchos, un bote dado vuelta sobre caballetes, remo, barriles y canasto.
  - **`FisherState`:** busca una orilla seca junto al mar, un lago o un río, se para mirando al agua con caña y línea, pesca 14 s por intento y saca de 0 a 3 pescados según la estación (verano ×1,25, invierno ×0,5).
  - El pescado fresco dura 6 días guardado. **El ahumadero tiene una segunda receta (3 pescados + 1 carbón → 2 ahumados)** para llevar la pesca del verano al invierno.
  - 3 pruebas GUT.
  - Medido en el juego: 9 pescados en unos 4 minutos de juego.
- **El equipo de la milicia se paga.** Antes salía gratis lo mejor desbloqueado: el costo no se cobraba nunca.
  - Costos: lanza 3 de madera + 1 lingote; espada 2 lingotes + 1 de madera; armadura de cuero 2 de cuero; cota de malla 4 lingotes.
  - El miliciano lleva lo mejor que la aldea **puede pagar** y conserva lo que ya pagó. 4 pruebas.
- **Comprar con oro** (`TradePricing`, 4 pruebas): un mercante lleva oro a una isla que no sea hostil y vuelve con un lote de lo que produce.
  - Precio: el valor base dividido por lo fuerte que es la isla en eso, con −15 % si es aliada y +25 % si recela.
  - Se paga al zarpar.
  - Botones "Comprar" en la ficha de cada isla del muelle.
  - Probado de punta a punta: 200 → 170 de oro y vuelve con 30 de madera.
  - De paso, los avisos y la ficha muestran los nombres de los recursos en castellano ("madera", no "wood").
- Suite: 320 pruebas.

### Venta por valor, silvicultura y cocina (1 de diciembre)
- **Vender a las islas paga lo que vale cada cosa** (`TradePricing.sell_total`): valor base × 0,7 × demanda. Antes era 1 de oro por unidad de cualquier cosa, y una herramienta valía lo que una tabla.
  - Hay valores para lingotes de oro (14), herramientas (9) y lingotes de hierro (6).
  - Si la isla demanda "comida" en general, cuenta para cualquier comida.
  - 3 pruebas.
- **Silvicultura** (`ForestrySystem`, 3 pruebas):
  - Los árboles talados no vuelven: el tocón se pudre y el claro queda muerto, así que el bosque cerca de la aldea se acababa.
  - Ahora cada amanecer cada leñería replanta en los claros muertos de su radio: 2 plantines por trabajador, de la especie de cada claro, usando las semillas que suelta cada árbol al caer y que antes no servían.
  - `TreeManager` tiene el estado `sapling`: arranca al 15 % de su tamaño, crece tres días hasta su escala original y vuelve a ser talable. Se guarda y carga con la partida.
  - Probado en el juego: con un leñador se replantaron un roble y un pino, y los dos volvieron a ser talables.
- **Cocina comunal** (`tools/blender/salmar_kit.py → kitchen`):
  - Cobertizo de paja sobre lajas, fogón de piedra con brasas, caldero en trípode, mesa larga con cuencos, bancos, ristras, barriles y leña.
  - El cocinero hace **guiso**: 2 de verdura + 1 de carne o pescado + 1 de leña dan 3 guisos. Es la comida más nutritiva (85) y la que más ánimo da; antes estaba en las listas pero nadie la producía.
  - Probado: 3 guisos con lo cargado.
- Los avisos de asignación dicen el oficio y el género: "Guiomar asignada como Cocinera", no "como Cocina".
- Suite: 326 pruebas.

### Vender eligiendo la carga (1 de diciembre)
- "Comerciar" abre un **selector de venta** en la pestaña Islas:
  - una fila por recurso que la aldea tiene en el muelle y los almacenes, con lo que pide la isla primero y marcado con ⭐;
  - el precio por 10 en esa isla y la cantidad;
  - la carga contra la capacidad del barco y el oro estimado.
  - Antes zarpaba con lo que hubiera en el muelle, y solo de tablas, madera, piedra y lingotes de hierro.
- La carga sale **del muelle primero y después del almacén, el granero y el campamento**, nunca de las casas (`BoatManager.cargo_stock`, `TradePricing.clamp_cargo` con su prueba). Los presentes también cargan así.
- Probado: 60 tablas, 20 herramientas y 8 lingotes de oro dieron **338 de oro**, exactamente lo estimado.

### Edictos del Consejo (1 de diciembre)
Pilar 5 de la biblia (control indirecto). Se firman en el Consejo (tecla K), sección **Edictos**, y cada uno se puede cambiar una vez por día. La clase es `EdictSystem`, con sus reglas probadas en `test_salmar_edictos.gd`.

| Edicto | Qué cambia | Ánimo |
|---|---|---|
| Raciones escasas | una comida de cada cuatro no gasta (−25 %) | −8 |
| Raciones abundantes | una comida de cada cuatro gasta doble (+25 %) | +6 |
| Jornada larga | una hora más de trabajo (normal: hasta las 19). La hora antes de dormir queda para abastecer la casa. | −4 |
| Toque de queda en la Bruma | todos a casa a las 17; la fiebre de noche baja un 75 % | −3 |
| Fiesta de la cosecha | solo en otoño y una vez por año; cuesta 2 comidas por persona (del granero y el campamento, nunca de las casas) | +12 por dos días |

- **Ánimo.** Va con los buffs del C++, renovados cada minuto. Un edicto levantado deja de pesar enseguida: su buff se saca de la lista (`strip_stale`) y no hay que esperar a que se venza.
- **Panel.** El Consejo pasó a tener scroll con "Cerrar" siempre visible, porque con los edictos ya no entraba en una pantalla de 900 px.
- **Probado en el juego.** Todo esto salió como se esperaba, y el guardado (slot 9) lleva el bloque `edicts`:
  - 8 comidas gastan 6 con raciones escasas y 10 con abundantes;
  - con jornada larga, a las 18:30 se sigue trabajando y a las 19:12 ya no;
  - la fiesta con 8 personas gastó 16 comidas y no se pudo repetir.
- **Suite:** 335 pruebas.

### La cámara ya no se mete en los cerros (1 de diciembre)
- **Antes:** la cámara solo se apoyaba en el suelo en su punto central. De cerca mira con un ángulo bajo (16°) y queda varios metros atrás, así que con un cerro detrás quedaba dentro del terreno.
  - Medido con una sonda en 60 lugares al azar: pasaba en 2, con la cámara hasta 2,9 m bajo el suelo. Una partida llegó a empezar así.
- **Ahora:** `RTSCamera.safe_pitch` mira el suelo en la cámara y a mitad de camino. Si hace falta, sube el ángulo lo justo, de a 4°: sube rápido y baja despacio, sin saltos.
- **Medido otra vez:** 0 de 60 bajo el suelo y 0 tapadas. Lo más cerca del suelo fue 1,9 m y lo más que tuvo que subir, 16°.

### Crónica, familias, funerales y chicos (1 de diciembre)
Pilar 4 de la biblia ("aldeanos con alma").

**Crónica (`Chronicle`, tecla H).** Es la historia de la aldea, con fecha (Año 1 · otoño, día 3), y se guarda con la partida. A diferencia del registro de avisos (L), que se pierde al cargar, acá quedan solo las entradas que importan:
- la llegada del naufragio, con los ocho nombres y la caja salvada;
- cada nacimiento, con su madre;
- cada muerte, con edad, oficio, causa y quién la llora;
- los funerales y los recuerdos;
- los edictos y la fiesta;
- la primera vez que se enciende cada faro (con carbón se reenciende todos los días y no se repite);
- cada Crecida.

**Familias.** Cada aldeano guarda el nombre de su madre (`mother_name`, en el guardado). Los del naufragio no tienen. El panel del aldeano muestra:
- la madre (con † si murió), los hijos y los hermanos;
- si se niega a las armas;
- un botón a su historia en la Crónica.

**Funerales (`Mourning`).** Cada muerte pregunta (el diálogo pausa el juego):
- *Presidir el funeral:* ese día la aldea deja el trabajo a las 16 (al siguiente, si murió después de las 14). La familia lo llora un día (−6) y la aldea queda en paz (+2). Varios funerales el mismo día no cuestan más.
- *Que lo despida su familia:* nadie deja de trabajar. La familia queda de duelo tres días (−10) y la aldea, de luto un día (−3).
- La familia son la madre, los hijos, los hermanos y los que vivían en la misma casa. Antes una muerte no le movía el ánimo a nadie.

**Recuerdos.** Si la muerte fue violenta (lobo o ataque), la familia no acepta las armas durante dos años: la alarma no los recluta y la Crónica lo anota. Las muertes en combate ahora dicen su causa; antes salían "desconocida".

**Los chicos son chicos.** Había dos errores:
- un recién nacido figuraba como adulto hasta el primer cambio de día (el C++ recalcula la categoría recién ahí), así que salía a acarrear piedra;
- un bebé se veía del tamaño de un adulto.

Ahora:
- los menores de 14 (`Villager3D.is_child`, que mira la edad) no acarrean, no abastecen la casa, no construyen, no toman oficio y no van a la milicia;
- el cuerpo crece con la edad (`age_scale`: 55 % al nacer, adulto a los 14);
- el panel dice "Niño · todavía no trabaja".

**Panel del aldeano.** Los efectos de ánimo se leen en castellano: "Raciones escasas", "Duelo por Ana". Antes mostraban la clave interna (`MoodLabels`).

**Probado en el juego.** Todo esto salió como se esperaba, y el guardado (slot 9) lleva `chronicle` y `mourning`:
- la Crónica anotó la llegada;
- un parto dio un hijo con su madre, de tamaño 0,50 contra 0,88 de un adulto, quieto y con las manos vacías;
- la madre murió en un ataque, apareció el diálogo y se presidió el funeral;
- a las 16:30 de ese día ya no se trabajaba;
- el hijo quedó con "Duelo por Dorotea −6" y sin tomar las armas; el resto, con "Despedida +2".

Una corrida de la sonda terminó antes de tiempo sin mensaje de error; las dos siguientes llegaron al final sin problemas.

**Suite:** 346 pruebas.

### Leva: el edicto que no se revoca (1 de diciembre)
Cierra el pilar 5 ("algunos no se pueden revocar").
- **Qué hace la leva:** cada cuartel arma el doble de milicianos (`EdictSystem.militia_slot_mult_now`, que leen la alarma y el reclutamiento).
- **Qué cuesta:** la instrucción le quita una hora al día de trabajo (con la jornada larga se compensa) y el ánimo baja 3.
- **No se revoca:** una vez firmada no se puede levantar durante un año. El Consejo muestra "🔒 no se puede levantar hasta el Año 2 · primavera, día 1".
- **Sin cuartel:** si se firma sin cuartel, avisa que no arma a nadie.
- **Probado en el juego:**
  - sin leva, la alarma armó 6 de 8 aldeanos (6 lugares);
  - con leva, armó 8 (12 lugares) y la jornada terminó a las 17;
  - no se pudo levantar al día siguiente y sí al año, y los lugares volvieron a 6;
  - la Crónica anotó las dos cosas.
- **Suite:** 347 pruebas.

### Incursiones con objetivo y de noche (1 de diciembre)
Pilar 6: "los Saqueadores atacan de noche desde la Bruma, con un objetivo concreto (la salina, el granero, un faro), no contra el edificio más cercano".

**Un objetivo para toda la partida (`RaidPlanner`).** Al desembarcar, la incursión elige un edificio y todos van derecho a él. El aviso y la Crónica lo dicen ("vienen por la salina"). Antes cada bandido buscaba por su cuenta lo más cercano y el ataque se desparramaba.
- Puntaje = botín × preferencia ÷ (1 + distancia / 60 m).
- El botín se valúa como en el comercio. La sal-de-luz vale 20. Un faro encendido vale 60; apagado, nada.
- Los Saqueadores de los cayos van por la luz y la sal (faro ×1,5, salina ×1,3, granero ×1). Los asaltantes de una isla van por el almacén (×1,3). Las casas valen poco.

**Faros.** Si el objetivo es un faro encendido, no lo roban: lo apagan (`LighthouseSystem.sabotage_at`). Queda reparado pero apagado, y volver a encenderlo cuesta otra sal-de-luz o más carbón.

**Botín.** Se llevan primero lo más valioso (`RaidPlanner.by_value`). Antes tomaban lo que estuviera primero en el depósito.

**De noche.** Una oleada que vence de día espera a que oscurezca. Los edificios grandes cuentan como alcanzados a 6 m, y a 10 m si el bandido se traba contra la pared.

**Nombres de los cayos.** Los avisos decían "desde el Cayo agresividad 83%". Ahora cada cayo tiene nombre: Cayo de los Huesos, Cayo Ceniza, Cayo Negro…

**Probado en el juego:**
- con el reloj vencido a mediodía no salió nadie; a las 22 desembarcaron;
- con un granero con 20 panes y una salina con sal y 2 cristales, fueron a la salina;
- se llevaron los 2 cristales de sal-de-luz y 3 de sal (el tope es 5 por bandido), y el granero no se tocó.

**Cerrar durante la carga reventaba el juego.** Si se cerraba mientras se generaba el mundo, el hilo de generación se destruía corriendo y a veces el juego terminaba con señal 11 en vez de cerrarse. Pasó dos veces en las sondas. Ahora `WorldGenerator3D._exit_tree` espera al hilo.
- Sin el arreglo, al cerrar aparece el aviso "Thread object is being destroyed…".
- Con el arreglo, cerré 3 veces en plena carga y salió limpio las 3.

**Suite:** 355 pruebas.

### Estandarte de reunión (1 de diciembre)
Pilar 6: "un estandarte de reunión que se clava donde la milicia tiene que formar".

**Cómo se usa (`RallyBanner`).** Con la tecla G o el botón del panel de Defensa aparece el estandarte siguiendo al mouse, con un círculo de 12 m que marca la zona que patrulla la milicia. Clic izquierdo lo clava; clic derecho o Esc cancela. Mientras se elige el lugar, los clics no seleccionan aldeanos.

**Qué hace.** La milicia que se arma forma en el estandarte; antes formaba en el cuartel o en el campamento. Si se mueve, la que ya estaba armada se reagrupa (`MilitiaState.regroup`); la que está peleando vuelve después. Se guarda con la partida.

**Aspecto.** Asta de madera con un paño azul de Salmar, una franja ámbar y una punta ámbar, que flamea.

**La alarma manual (B) ya no se apaga sola.** Antes se apagaba a los 8 s si todavía no había enemigos a la vista, así que no servía para formar a la milicia cuando los exploradores avisan que vienen. Ahora queda encendida hasta que se toca B otra vez. La que salta sola por una amenaza sigue apagándose cuando la amenaza se va.

**Probado en el juego, con la tecla G y un clic reales:**
- el estandarte se clavó a 38 m del cuartel y el clic no seleccionó a nadie;
- con la alarma, los 6 milicianos formaron a 3–8 m del estandarte;
- al moverlo 20 m se reagruparon a 1–6 m del nuevo lugar;
- el guardado (slot 9) lleva `rally_banner`.

**Suite:** 360 pruebas.

### Expediciones a la Bruma (1 de diciembre)
Pilar 7: "relatos cortos con decisiones: un barco sale, pasan días y vuelve con botín, sobrevivientes, una historia… o no vuelve".

**Cómo se manda (`BrumaExpeditions`).** En el muelle, pestaña Mis Barcos, cada barco anclado tiene dos botones:

| Expedición | Días | Provisiones | Riesgo base | Encuentros |
|---|---|---|---|---|
| Corta | 2 | 8 comidas | 8 % | 1 |
| Larga | 4 | 16 comidas, más botín | 15 % | 2 |

Las provisiones salen del granero y del campamento.

**El viaje.** El barco navega hacia afuera del muelle hasta la niebla y desaparece. La tarjeta del barco dice "En la Bruma · día 2 de 4".

**Seis escenas escritas.** Cada una tiene dos o tres decisiones (con el diálogo de decisión, que pausa el juego) que suben o bajan el riesgo, suman botín o rescatados:
- náufragos (subirlos a bordo: vienen a vivir a Salmar);
- un faro muerto (subir a buscar sal-de-luz);
- la ballena varada (aceite para los faros);
- velas negras (pelear, pagar la mitad del botín o esconderse en la niebla);
- el canto en la niebla;
- un cayo con hierro.

**El final.** Se tira contra el riesgo acumulado, que tiene un tope del 85 % para que siempre quede una chance.
- Si vuelve: reaparece y navega a puerto con el botín, y los rescatados bajan a tierra como aldeanos nuevos.
- Si no vuelve: el barco se pierde.

Las dos cosas quedan en la Crónica con lo que pasó en el viaje ("Lo último que se supo: picó hierro en un cayo").

**Probado en el juego, con dos barcos:**
- zarparon gastando 24 comidas y desaparecieron al llegar a la niebla;
- salieron las escenas con sus decisiones;
- con el riesgo al máximo, El Viento no volvió;
- La Paloma volvió con aceite, hierro, oro y un cristal de sal-de-luz, y con dos rescatados: la población pasó de 8 a 10.

**Suite:** 368 pruebas.

### Saberes de los Fareros (1 de diciembre)
La biblia dice: el progreso es por conocimiento, no por un árbol de puntos. "Cada faro restaurado devuelve uno… se encuentran, no se compran."

**Cómo se consiguen (`Saberes`).** Al encontrar un fragmento se ofrecen tres Saberes que la aldea no tiene, uno de cada rama, y se descifra uno solo (el diálogo lo narra Ilda Corvo). Los otros dos quedan para otro fragmento. Hay fragmentos:
- la primera vez que se enciende cada faro (reencenderlo no da otro);
- subiendo al faro muerto en una expedición a la Bruma, cuando el barco vuelve.

**Los 9 Saberes.** Cada uno tiene un efecto real en lo que ya existe:

| Rama | Saber | Efecto |
|---|---|---|
| 🪨 Piedra y mar | Muros de marea | la Crecida sube un 15 % menos |
| 🪨 Piedra y mar | Cimientos | se construye un 15 % más rápido |
| 🪨 Piedra y mar | Redes | los pescadores rinden un 30 % más |
| 🗼 Luz | Lámpara frugal | un faro a carbón o aceite gasta la mitad |
| 🗼 Luz | Faroles de sal | la fiebre de la Bruma baja a la mitad |
| 🗼 Luz | Haz largo | la luz llega un 25 % más lejos |
| 🧂 Sal | Conservas | la comida se pudre a la mitad de velocidad |
| 🧂 Sal | Temple de sal | las herramientas duran el doble |
| 🧂 Sal | Salmuera | los salineros trabajan un 50 % más rápido |

La biblia pide 21: el catálogo crece agregando filas.

**Dónde se ven.** El Consejo (K) muestra los encontrados. El panel del aldeano los suma a su eficiencia. La Crónica anota cada uno.

**Probado en el juego:**
- al encender el Faro de la Llegada salió el fragmento con "Haz largo", "Cimientos" y "Salmuera", uno de cada rama;
- con Haz largo, el radio de luz pasó de 60 a 75;
- al apagarlo y reencenderlo no hubo otro fragmento.

**Suite:** 375 pruebas.

### Diques y casas sobre pilotes (1 de diciembre)
Pilar 1: "respuestas del jugador: diques, casas sobre pilotes…". Antes no había respuesta. Lo que quedaba bajo la pleamar perdía el 25 % de la comida guardada por hora, y lo único que se podía hacer era no construir en la costa.

**Pilotes.** En el panel de un edificio al que el agua llega (o llegará el próximo invierno) aparece el aviso y el botón "Levantar sobre pilotes" (+1,2 m, 12 de madera).
- El modelo sube y le salen postes en esquinas y lados, con riostras en cruz (`StiltsVisual`).
- Se guarda con la partida (`BuildingInstance.stilts`).
- La Crónica lo anota.

**Dique (`dike`, menú Defensa, 30 de piedra y 6 de madera).** Es un muro de sillares de 10 m. El modelo nuevo del kit (`build_dike`) tiene la cara del mar escalonada, escollera al pie y bolardos.
- Va en la orilla y todo lo que está a menos de 24 m queda 1,5 m más alto para el mar. Dos diques no se suman.
- Detrás de un dique también se puede construir donde antes llegaba la pleamar.

**Un solo cálculo para todo (`FloodDefense`).** Diques y pilotes cuentan en todos los chequeos de agua de `TideSystem`: edificios mojados, pilas que se lleva la marea, riesgo, dónde se puede construir y el aviso de pleamar.

**Lo costero mira al agua.** Al colocar un muelle, una cabaña de pescador o un dique, el edificio se orienta solo hacia el agua (`BuildPlacement.water_direction`), salvo que se gire con R.

**Probado en el juego:**
- con +0,6 m de Crecida, un granero y una casa en tierra baja se mojaron en pleamar (el granero perdió 10 de 40 panes);
- con pilotes, el piso del granero pasó de 0,86 a 2,06 m y ya no perdió nada;
- un dique a 10 m de la casa le dio 1,5 m más;
- el guardado (slot 9) lleva los pilotes.

**Árboles que tapaban la cámara (resuelto en la tanda siguiente):** ver "Parejas y peleas".

**Suite:** 380 pruebas.

### Parejas y peleas (1 de diciembre)
Pilar 4: "forman parejas, tienen hijos… dos que pelearon no rinden juntos".

**Parejas (`Bonds`).** Cada día un soltero adulto (16 años o más) puede juntarse con una soltera que no sea de su familia: ni madre e hijo ni hermanos. Es un 12 % por día, y un 30 % si viven o trabajan juntos.
- Solo una mujer con pareja queda embarazada. Antes cualquiera, sola, tenía hijos.
- La Crónica anota "Nació X, hija de A y B".
- La pareja cuenta como familia en el duelo aunque no vivan juntos.
- Si muere uno, el otro queda viudo: el panel dice "Pareja: X †" y puede volver a juntarse.

**Peleas.** Dos compañeros del mismo trabajo se pueden pelear: 0,8 % por día, y 4 % si alguno anda con el ánimo bajo 40.
- Mientras sigan trabajando juntos rinden un 15 % menos. El panel lo muestra en la eficiencia y como "Peleado con X".
- Se les pasa en dos semanas, o en la fiesta de la cosecha, donde se arreglan todas.

**Probado en el juego:**
- al llegar ninguna mujer tenía pareja; en 10 días se formaron 3 parejas y esas mujeres pasaron a poder tener hijos;
- Benita, peleada con Gaspar en la cabaña del leñador, bajó de 100 % a 85 % de eficiencia;
- la fiesta los reconcilió.

**Los árboles ya no tapan la cámara.** De cerca y en el bosque la cámara quedaba entre las copas: pasaba en casi todas las capturas. Ahora el follaje a menos de 4–11 m de la cámara se vuelve trama y desaparece, como en Manor Lords (`stylized_foliage.gdshader`, `near_fade_start/end`). Las sombras no cambian, porque en esa pasada la "cámara" es la luz.

**Suite:** 387 pruebas.

### Presagios (1 de diciembre)
Rejugabilidad de la biblia: "modificadores de partida que el jugador elige antes de empezar: Invierno eterno, Mareas vivas, Peste de la Bruma, Sin faros".

**Cómo se eligen.** "Nueva partida" abre el panel Presagios: cuatro interruptores con su explicación, y "Zarpar". Ninguno marcado es la partida de siempre.
- Quedan guardados con la partida (`Presagios`, nodo en Main).
- Al cargar una partida sin presagios no se heredan los de la última partida nueva.
- La Crónica los anota ("Malos presagios para Salmar: …") y el Consejo los muestra.

| Presagio | Efecto |
|---|---|
| ❄ Invierno eterno | el otoño se vive como invierno (leña y resfríos) y en invierno se quema el doble de leña |
| 🌊 Mareas vivas | la marea sube y baja el doble, ±1 m |
| 🌫 Peste de la Bruma | la fiebre de noche fuera de la luz es tres veces más común |
| 🕯 Sin faros | los faros alumbran pero no frenan la Crecida |

**Arreglo de paso.** La amplitud de la marea se calculaba en tres lugares. Ahora es una sola (`TideSystem.amplitude`), y el mar, el nivel de pleamar y la bajamar coinciden siempre.

**Probado de punta a punta desde el menú.** Marqué Mareas vivas y Sin faros y zarpé:
- la marea quedó en ±1,00 m;
- con un faro encendido con sal-de-luz, el factor de Crecida siguió en 1,00;
- la Crónica los anotó.

**Falta:** el puntaje ("más riesgo, más puntaje") todavía no existe.

**Suite:** 392 pruebas.

### Campamento → Aldea → Pueblo → Villa portuaria (1 de diciembre)
Progresión de la biblia: "cada salto exige un hito físico (un granero, un templo de las mareas, un astillero) y desbloquea edificios y edictos". Antes todo se podía construir desde el primer día y no había metas entre el naufragio y el final.

**Los niveles (`SettlementTiers`).**

| Nivel | Pide | Desbloquea |
|---|---|---|
| Campamento | — | chozas, recursos, almacén, granero, granja, salinas, cuartel, empalizada; edictos de raciones y toque de queda |
| Aldea | 20 habitantes y un granero | casa, ahumadero, cocina, molino, panadería, aserradero, carbonera, torre, curandera, letrina, muelle y templo; edictos de jornada larga, fiesta y leva |
| Pueblo | 60 habitantes y un templo de las mareas | casa de piedra, fundición, herrería, curtiembre, dique |
| Villa portuaria | 150 habitantes y un astillero | llegan recién venidos el doble de seguido |

**Cómo se ve.**
- **Barra de arriba:** "Salmar · Campamento". Al pasar el mouse dice qué falta ("Para ser Aldea: 20 habitantes (hay 8) y un granero (falta)").
- **Menú de construcción:** lo bloqueado se ve apagado con "🔒 Aldea", y al tocarlo avisa desde cuándo se puede construir.
- **Edictos:** los bloqueados dicen "🔒 desde Aldea".
- **Al subir de nivel:** Ilda lo anuncia en un diálogo con todo lo nuevo, y la Crónica lo anota.

**Reglas.**
- El nivel nunca baja.
- Las mejoras automáticas de las casas también esperan su nivel: la casa de madera, la Aldea; la de piedra, el Pueblo.
- Una casa sobre pilotes que se mejora conserva los pilotes.

**Templo de las mareas** (`tide_temple`, menú Vivienda, 40 de piedra y 20 de madera). Es el modelo nuevo del kit: capilla de piedra con techo de pizarra, espadaña con campana, dos faroles y la pila de marea con su estela. Mientras esté en pie, toda la aldea tiene "Templo de las mareas +3" de ánimo.

**Probado en el juego:**
- se arrancó como Campamento, con la casa y la jornada larga bloqueadas;
- con 20 habitantes y sin granero siguió siendo Campamento; con granero pasó a Aldea, se desbloquearon la casa y la jornada y salió el diálogo;
- con 60 habitantes y el templo pasó a Pueblo, y el ánimo +3 llegó a todos;
- el guardado (slot 9) lleva el nivel.

**Corrección de la trama de los árboles.** La de la tanda anterior se veía como estática con la cámara alta, porque se desvanecía punto por punto con ruido. Ahora el árbol entero se desvanece parejo según la distancia de su tronco a la cámara (3–6,5 m), con una trama Bayer ordenada a resolución completa, que se lee como transparencia.

**Suite:** 400 pruebas.

### Interfaz 1: íconos pintados de los edificios (1 de diciembre)
Pedido del usuario: la interfaz y los íconos al estilo Farthest Frontier / Manor Lords, auténticos, hechos con un proceso propio y privado (nada sale de la máquina).

**El proceso (`tools/blender/salmar_iconos.py`).** Uso: `Blender -b --python salmar_iconos.py -- <salida> [tipo|all|cats]`. Los 36 íconos salen en ~30 s. Por cada edificio:
1. importa el mismo `.glb` del juego (el ícono es exactamente lo que se construye);
2. lo renderiza en vista 3/4 ortográfica con sol cálido, fondo transparente y trazo de tinta (Freestyle);
3. lo compone con numpy en un medallón: disco de pergamino con viñeta y textura de papel, aro de madera oscura con veta, dos filetes de bronce, sombra suave y un toque de sepia para que todos combinen.

Lo que no tiene modelo se arma ahí mismo: empalizada, puerta, un camino de tierra con huellas y los cuatro símbolos de categoría (hacha en un tocón, barriles y cajones, escudo con lanzas, ancla).

**En el juego.**
- El menú de construcción muestra el medallón de cada edificio en vez del emoji (`HUD3D.building_icon`, en `assets/ui/buildings/`).
- La barra de categorías usa medallones distintos: casa, tocón con hacha, barriles, molino, escudo, camino y ancla. Si falta un ícono, vuelve al emoji.

**Lo que sigue de la interfaz:**
1. íconos de recursos (barra de arriba, inventarios) con el mismo proceso;
2. los paneles con madera y pergamino en vez de azul marino con borde naranja;
3. tipografía consistente.

**Suite:** 400 pruebas.

### Interfaz 2: íconos de recursos y barra de arriba (1 de diciembre)
**Antes.** Los íconos de recursos eran de otro estilo, brillantes y saturados como de juego de celular, y disparejos: unos con fondo negro cuadrado, otros sin fondo. Faltaban los de sal, sal-de-luz, aceite, hierbas, oro, cuero, herramientas, harina, trigo y semillas.

**Ahora (modo `recursos` de `salmar_iconos.py`).** Son 31 objetos modelados y renderizados igual que los edificios, pero sueltos, sin medallón:
- troncos, piedras, carbón con brasas, tablas, menas, lingotes, balde de agua, bayas, manzana, carnes, pan, verduras, pescado, guiso;
- saco de semillas, piel, cuero enrollado, martillo y hacha, saco de harina, gavilla de trigo, cuenco de sal, el cristal de sal-de-luz que brilla, ánfora de aceite, atado de hierbas y monedas.

Van con color estándar, más saturado (el AgX los dejaba pálidos a 20 px), y con contorno oscuro y sombra para leerse sobre cualquier fondo. Reemplazan los archivos con los mismos nombres (los originales están en git), así que inventarios y paneles los toman solos.

**Barra de arriba.**
- Madera, piedra y comida usan los íconos nuevos.
- El nivel del asentamiento va en un renglón chico debajo de "Salmar". En la misma línea ensanchaba la barra y empujaba el último botón de velocidad fuera de la pantalla.

**Panel de edificio.** Decía "Tipo: storehouse" (la clave interna). Ahora dice cuántos trabajan ("👷 Trabajadores: 1 de 2") y para qué sirve.

**Suite:** 400 pruebas.

### Interfaz 3: madera, bronce y pergamino (1 de diciembre)
**Antes.** Cada panel armaba su propio `StyleBoxFlat` azul marino con un borde dorado finito, y el tema común (`UITheme`) no lo usaba nadie.

**Texturas (`tools/blender/salmar_ui_texturas.py`, numpy en Blender, local).**

| Textura | Qué es | Dónde va |
|---|---|---|
| `ui_madera` | madera oscura en tablas con marco biselado, filete de bronce y esquineras con remache | paneles |
| `ui_seccion` | hueco de madera más oscura | secciones de la barra de arriba y tarjetas |
| `ui_viga` | viga fina con filete de bronce | barra de arriba |
| `ui_boton*` | placas de madera: normal, encima y apretada | botones |
| `ui_pergamino` | hoja con fibras y bordes quemados irregulares | Crónica y cartas |

**Estilos (`UIStyle`).** Funciones `wood_panel`, `section_box`, `beam`, `wood_button`, `parchment`, `style_button` y `style_toggle` (el elegido, con borde de bronce encendido). Son `StyleBoxTexture` 9-slice: el marco no se estira y el centro de madera se repite. El margen incluye la sombra del marco; si no, se veía una costura en el medio. Si falta una textura, vuelven a un color liso.
- Es una clase propia y no el autoload, porque en los chequeos de compilación los autoloads no existen como identificadores.

**Dónde se aplicó.**
- Barra de arriba (viga y secciones).
- Panel lateral de aldeanos y edificios.
- Barra de construcción, más baja para no salirse de la pantalla.
- Bandeja y tarjetas del menú.
- Panel de Defensa.
- Consejo, con botones de madera para decretos y edictos.
- Diálogos de decisión: carta de pergamino con tinta oscura, título en Cinzel, el que habla en rojo tinta y las opciones en placas de madera.
- Crónica: libro de pergamino con los años en rojo tinta.

**Probado en el juego con capturas de cada uno.**

**Falta:** menú de pausa, panel del muelle, avisos, tooltips, el menú principal y los íconos de la barra izquierda (población, casas, ánimo, que todavía son de otro estilo).

**Suite:** 400 pruebas.

### Interfaz 4: íconos de estado y avisos en pergamino (1 de diciembre)
**Íconos de estado (modo `estado` de `salmar_iconos.py`).** Los de antes tenían fondo negro cuadrado y otro estilo. Los nuevos son pintados, sin fondo:

| Ícono | Dibujo |
|---|---|
| Población | tres aldeanos |
| Casas | la choza del juego |
| Ánimo | una jarra de cerveza con espuma |
| Defensa | escudo azul de Salmar con espada |
| Hora | reloj de arena |
| Sin hogar | tienda con fogata |
| Estación | flores en una rama, sol, hoja de otoño con nervaduras, copo de nieve |

- **La estación cambia sola:** el ícono sigue a la estación.
- **Sin hogar:** tienen su propio ícono con el número. Antes era un emoji pegado a la población ("8 🏚️8").
- **Tamaño:** los íconos pasaron a 24 px (a 20 el dibujo quedaba en 14 y no se leía) y las columnas se juntaron para que la barra no se desborde.

**Avisos.** Ahora son tiras de pergamino (`ui_tira`, bordes quemados finos, `UIStyle.slip`) escritas en tinta, con una cinta del color del tipo: verde éxito, rojo peligro (con el texto en rojo tinta), ámbar aviso y azul información. Antes eran cajas de color con un borde izquierdo.

**Suite:** 400 pruebas.

### Interfaz 5: panel del aldeano, pausa y cartel de construcción (1 de diciembre)
**Íconos de necesidades (modo `necesidades` de `salmar_iconos.py`).** Reemplazan a los viejos de `assets/ui/icons/stats/`, con el mismo estilo pintado y sin fondo:

| Necesidad | Dibujo |
|---|---|
| Salud | corazón |
| Energía | luna creciente con dos estrellas |
| Comida | hogaza de pan |
| Agua | gota |
| Felicidad | jarra con espuma |
| Calor | fogata |
| Hombre, mujer | figuras: él con gorro y cinto, ella con pañuelo y delantal |

La luna es una esfera aplastada a la que se le resta otra (modificador booleano aplicado). Con un polígono cóncavo salía rota.

**Barras de necesidades.**
- **Antes:** rectángulos planos de colores chillones.
- **Ahora:** un canal hundido de madera casi negra con filete de bronce (`UIStyle.meter_track`). El relleno es un único degradé teñido con `self_modulate` (`UIStyle.meter_sheen`): claro arriba, sombra abajo. Lleva marcas de cuarto y colores de tierra.
- **Rótulos:** "Hambre 100" y "Sed 14" decían lo contrario de lo que medían (la barra llena es estar comido). Ahora son "Comida" y "Agua".

**Encabezado del panel.**
- **Aldeano:** su figura pintada al lado del nombre. Antes llevaba el símbolo ♂/♀.
- **Edificio u obra:** su medallón, el mismo de la bandeja de construcción. Antes llevaba un emoji.
- **Campamento:** tiene medallón nuevo (carpa, fogata y la caja del naufragio) y una descripción.
- **Líneas vacías:** se esconden. El campamento no tiene trabajadores y una obra no tiene descripción, así que quedaban dos renglones en blanco.

**Menú de pausa.**
- **Aspecto:** panel de madera con esquineras, título en Cinzel, botones de placa de madera y rayas de bronce entre los grupos (Guardar, Cargar, Sonido).
- **Ranuras:** cada una dice qué tiene ("Ranura 2 · día 14" o "vacía") para no pisar sin querer una partida que importa.
- **Lista de partidas:** se desplaza, así que el menú no se sale de la pantalla. Dice "Automático · día 2, primavera · 3 habitantes".
- **Deslizadores de volumen:** canal hundido, recorrido en bronce y una perilla de bronce dibujada en código (`UIStyle.style_slider`).
- **Textos:** sin emojis.

**Cartel de construcción.**
- **No se veía.** Tenía una posición fija que quedó debajo de la bandeja cuando esta creció a dos filas, y la bandeja dibuja encima (z 5). Ahora va arriba de la bandeja, centrado sobre la tarjeta. El alto se mide un cuadro después, cuando la descripción ya se partió en renglones; medido antes quedaba un hueco abajo.
- **Costos:** llevan los íconos pintados y salen **en rojo cuando no alcanza**. Antes no se sabía hasta intentar colocar el edificio.
- **Aspecto:** panel de madera y botón "Construir" de placa.

**Arreglo: "Modo rendimiento (FPS: 0)" al pausar.** El FPS se medía como `delta / time_scale`. En el cuadro en que se pausa, un cuadro normal dividido por 0,0001 contaba como 160 s, el promedio caía a 0 y salía el aviso cada vez que se abría la pausa. Ahora se mide con el reloj de pared (`Time.get_ticks_usec`).

**Suite:** 406 pruebas (`test_salmar_interfaz`: texturas del tema, íconos de necesidades, barras, título, deslizador y la estación sin emoji).

### Interfaz 6: el muelle, el menú principal y sus partidas (1 de diciembre)
**Panel del muelle.** Era la única pantalla con otro estilo (azul marino y bordes de neón). Ahora es madera y bronce como el resto. Los estilos salen de sus propios ayudantes (`_make_panel_style`, `_make_order_button`…), que ahora llaman a `UIStyle`. Las tarjetas guardan el color de su estado (hostil, aliada, conquistada) como un tinte del borde y de las letras, apagado hacia el bronce.

| Parte | Cambio |
|---|---|
| Barcos | Íconos pintados nuevos (modo `barcos` de `salmar_iconos.py`, desde `assets/boats/*.glb`), en los botones de encargar, en la cola y en las tarjetas. |
| Costo de cada barco | Se lee de `BoatCatalog`, con íconos pintados y en rojo lo que falta *en el muelle*. Antes era un texto escrito a mano al pie, que podía no coincidir con lo que de verdad se cobra. |
| Materiales, carga y compras | Con los íconos de recursos (`UIStyle.resource_icon` / `amount_row`). |
| Textos sin emojis | `UIStyle.plain` saca los sueltos de los textos que vienen de otros sistemas ("😠 Hostil" → "Hostil"). |
| Mayúsculas | "Barco Mercante" → "Barco mercante". |
| Mensajes de programador | "Cola de astillero no inicializada" → "El astillero todavía no está listo para empezar barcos". |
| Barra de defensa | Pasó del verde chillón a un gris acero que se enrojece al bajar. |

**Menú principal.**
- **Paneles** (Cargar, Ajustes, Créditos, Presagios): madera con esquineras de bronce. Antes eran cajas negras planas.
- **Controles:** deslizadores de bronce, calidad con placas de madera, desplegable de sombras de madera.
- **Casillas y llaves** (`UIStyle.style_check`): de bronce dibujadas en código. La llave de "Pantalla completa" no se veía sobre la madera.
- **Barras de desplazamiento** (`UIStyle.style_scroll`): bronce en el menú, el muelle, la pausa, el Consejo y la Crónica.

**Panel de partidas.**
- **Antes:** cada ranura era una línea apretada, "[1] Día 2 🌸 Primavera 06:00 | Pop. 3 | 2026-03-30".
- **Ahora:** una tarjeta con el ícono pintado de la estación, el nombre y el nivel ("Ranura 1 · Campamento"), el día con la hora, la gente y los presagios elegidos, y la fecha en que se guardó ("30/03/2026").
- **Datos nuevos:** `SaveManager.get_slots` devuelve también `season_index`, `tier` y `presages`, leídos del archivo de la partida sin cargarla.
- **Nombres:** las ranuras se llaman igual que en la pausa (Automático, Guardado rápido, Ranura n).
- **Al borrar una partida:** el diálogo es de madera y dice qué se va a borrar con la misma línea de la tarjeta.

**Suite:** 412 pruebas (en `test_salmar_interfaz`: íconos de barcos, texto sin emojis, casillas, ícono de recurso o texto, costos en rojo, y la tarjeta de partida: nombre, detalle y fecha).

### Interfaz 7: panel lateral sin emojis, registro, combate y minimapa (1 de diciembre)
**Panel del aldeano.**
- **Oficio:** lleva el medallón de su lugar de trabajo (el taller real, o el del oficio si todavía no tiene) en vez de un emoji. La eficiencia dice "rinde 92 %"; antes era un ⚙ sin explicación.
- **Rasgo:** "Sociable · 30 años". El rasgo "Normal" ya no se escribe.
- **Estado, enfermedad, embarazo y familia:** en texto limpio ("Enfermo: resfriado", "Embarazada · faltan 4 días").
- **Colores:** el rasgo y la descripción pasaron del celeste a un tono de pergamino. Las rayas del panel son de bronce y la barra de desplazamiento también.

**Panel del edificio.**
- **Estado:** "En uso / Sin usar" en vez de ✅/❌.
- **Campamento:** "LA ALDEA · Población · Ánimo · Lugar en las casas".
- **Trabajadores:** en una línea ("Trabajan: Elvira, Sancha").
- **Abastecimiento:** "a medias" en vez de 🟡 PARCIAL. "Radio de trabajo: 25 u" pasó a "Trabaja hasta 25 m alrededor".
- **Duplicados que se fueron:**
  - el título "Inventario" (salía en el panel y otra vez en el inventario);
  - los recursos que ya están en el inventario con íconos, que también salían en texto;
  - las rayas seguidas cuando faltan las barras: `_tidy_separators` esconde la raya que no separa nada.

**Registro (L).**
- **Aspecto:** panel de madera con una línea por hecho: una cinta de color (el mismo código que los avisos), la fecha ("Día 3, 09:00") y el hecho sin emojis.
- **Arreglo:** solo tenía el ancla derecha, así que el -380 se medía desde el borde izquierdo y el panel ocupaba la pantalla entera, saliéndose por la izquierda.

**Panel de defensa.**
- **Aspecto:** título en Cinzel, placas de madera y textos limpios ("Milicia: 2 de 6", "Saqueadores: 3", "Tocar la alarma · B").
- **Posición:** quedaba debajo de la barra de arriba (a 64 px); ahora está a 88.

**Minimapa: estaba negro.**
- **Causa:** el mapa se pinta en el hilo que genera el mundo, y el minimapa se armaba antes, con la textura en null. Quedaba negro para siempre.
- **Arreglo:** ahora espera a que la textura exista. Se ve el mapa de las islas.
- **Aspecto:** marco de madera con esquineras encima del mapa, como un mapa colgado. Lo no explorado es pergamino de mapa viejo en vez de nubes grises.
- **Posición:** debajo de la barra de arriba (también quedaba tapado). Se esconde mientras hay un panel abierto a la derecha (aldeano o edificio, registro, muelle), que ocupan el mismo lugar.

**Suite:** 414 pruebas (cada oficio tiene el medallón de su taller; fecha y cinta del registro).

### Legado (1 de diciembre)
> «Si la aldea cae, los últimos huyen en un bote. La próxima partida empieza con uno de ellos y un recuerdo (un Saber o un rasgo). Perder también avanza.»

Antes la única derrota era "población 0": el juego se congelaba con un aviso y la partida no dejaba nada. Ahora `Legacy` (`scripts/world/salmar/Legacy.gd`) vigila las **tres caídas del GDD**:

| Caída | Cuándo | Cómo se mide |
|---|---|---|
| Despoblación | queda uno solo (huye en el bote) o nadie | Se cuenta solo si ya murió alguien, para que no salte al arrancar. |
| Ahogo | la Crecida cubre el campamento original y no hay otro hogar en seco | Contra el nivel medio del mar (sin la marea del día), con los diques y pilotes contados. |
| Pérdida de la llama | se apagó el último faro y la Bruma cubre la aldea tres noches seguidas | Las noches oscuras cuentan solo después de que hubo un faro encendido; si no, al empezar la aldea caería en la noche tres. |

**La caída.**
- **Quién sube al bote:** un adulto con la mejor salud; a igual salud, el más joven, que tiene más por delante.
- **El recuerdo:** el primer Saber que aprendió la aldea; si no aprendió ninguno, el rasgo del que huye, con concordancia ("madrugadora").
- **El cartel:** en pergamino, con cómo cayó, quién se fue y qué se lleva, y dos botones: "Volver al menú" y "Mirar la aldea".
- **Crónica:** la caída queda escrita.
- **El archivo:** `user://legado.json`, fuera de las ranuras de partida, con un contador de generaciones.

**La partida siguiente.**
- **El menú:** Nueva partida ofrece "El bote de los últimos", marcado por defecto, junto a los Presagios. Dice quién huyó, cuándo, qué era Salmar entonces y qué trae.
- **Al zarpar:** uno de los ocho del naufragio (del mismo sexo, si hay) pasa a ser el heredero, con su nombre, un año más y su rasgo. El Saber llega ya aprendido.
- **Crónica y panel:** la Crónica lo cuenta. Su panel dice "Viene de la Salmar que cayó: huyó en el bote de los últimos".
- **Una sola vez:** el legado queda marcado como usado y no se repite. Una partida cargada no lo recibe.

**Seguridad de las pruebas.** `Legacy.file_path` se puede cambiar: los tests y las sondas usan `legado_test.json` / `legado_sonda.json` y nunca tocan el legado del jugador. La vigilancia arranca 20 s después de empezar o cargar y no corre mientras hay una carga pendiente, para que una recarga a medio armar no se lea como despoblación.

**Verificado en el juego:**
- La llama se apaga tres noches y la aldea cae. Teresa sube al bote y el cartel lo cuenta.
- En la partida nueva, Teresa llega con el naufragio con 19,6 años (antes 18,6) y madrugadora. La Crónica tiene las dos entradas del legado y el archivo queda usado.
- Si la Crecida sube 30 m, el campamento queda ahogado y la aldea cae por ahogo.
- El menú ofrece el legado con su Saber.

Además, los rasgos del panel del aldeano concuerdan en femenino.

**Suite:** 419 pruebas (`test_salmar_legado`: las tres caídas y sus bordes, quién sube al bote, el recuerdo y su concordancia, el cartel y la oferta, y el archivo que se usa una vez).

### Tres finales (1 de diciembre)
> «La Luz: los siete faros encendidos, el mar retrocede y la aldea es pobre pero vive. La Sal: un imperio armado en islas que se achican. La Marea: la aldea se sube a barcos y se vuelve una ciudad flotante.»

Antes el juego no se podía ganar: no había meta más allá de durar. `Endings` (`scripts/world/salmar/Endings.gd`) mide los tres con lo que ya hay:

| Final | Se alcanza con | Efecto |
|---|---|---|
| La Luz | los siete faros encendidos a la vez | El mar retrocede: la Crecida acumulada baja a la mitad. |
| La Sal | todas las islas de las facciones sometidas | |
| La Marea | cuatro barcos o más (sin contar los hundidos ni los enemigos), con lugar para toda la gente, y la aldea ya grande (veinte o más) | |

**Al llegar.**
- **El cartel:** pergamino con el texto del final y dos botones. "Terminar la partida" la deja guardada en la ranura automática con su final y vuelve al menú; "Seguir jugando" deja abiertos los otros caminos.
- **Crónica:** el final queda escrito.
- **Uno por vez:** se revisa una vez por día y sale un solo cartel por día, para que no se encimen dos. Cada final se ofrece una sola vez y queda guardado con la partida.

**Dónde se ve.**
- **Consejo de Salmar:** tiene una sección "Los tres caminos" con cada final, qué pide y cuánto va ("Van 3 de 7 faros encendidos"), o "Alcanzado".
- **Tarjeta de la partida:** en el menú lleva el final ("Ranura 1 · Villa portuaria · La Luz"). `SaveManager.get_slots` devuelve `endings`; `MainMenu.slot_title` arma el renglón.

**De paso, el Consejo sin emojis.**
- **Textos:** el estado ("Faros encendidos: 0 de 7 · frenan la Crecida un 0 %"), los botones de destino de la sal y los edictos. "🔒 desde Aldea" pasó a "(se firma desde Aldea)".
- **Aspecto:** título en Cinzel, encabezados de sección en Cinzel y rayas de bronce. El celeste del texto pasó a pergamino.

**Verificado en el juego:**
- Al empezar, el estado es 0 de 7 faros, 0 de 4 islas, 0 barcos y ningún final.
- Con los siete faros encendidos sale el cartel de La Luz y la Crecida baja de 2,0 a 1,0 m. La partida guarda `reached: ["luz"]`.
- El Consejo muestra el avance de los tres.

**Suite:** 425 pruebas (`test_salmar_finales`: cada final y sus bordes, que se ofrezcan una sola vez y en orden, y la tarjeta).

### Interfaz 8: el tema global, el naufragio, la granja y los avisos (1 de diciembre)
**El tema global (`UITheme`) ahora es madera, bronce y pergamino, y está en la ventana raíz.**
- **Antes:** era el viejo negro y gris, y solo lo recibía el primer hijo del HUD; lo que no traía estilo propio caía en el gris de Godot.
- **Ahora:** todo control sin estilo propio lo hereda (menú, HUD, diálogos, ventanas):
  - botones y desplegables de madera, paneles y popups de madera;
  - separadores, barras de progreso, casillas, deslizadores y barras de desplazamiento de bronce;
  - ventanas de confirmar en madera.
- **Carteles de ayuda (tooltips):** son tiras de pergamino escritas en tinta, como en Farthest Frontier.

**El naufragio.** La primera pantalla de cada partida era un panel azul marino con botones planos.
- **Aspecto:** una hoja de pergamino (la primera página de la Crónica) con tres placas de madera, una por caja.
- **Cada placa:** título en Cinzel, la descripción y lo que trae con los íconos pintados ("60 madera, 40 piedra, 12 herramientas, 10 lingotes"; "20 de trigo, 38 de huerta").
- **Texto:** en tinta, y el aviso "no se puede deshacer" en rojo tinta.

**Panel de la granja.**
- **Aspecto:** madera, título en Cinzel ("Granja · día 1"), encabezados en Cinzel, botones de madera y barras de agua y abono en tonos de tierra.
- **Cultivos:** cada botón dice "Trigo · 12 semillas" con el ícono pintado, y "fuera de temporada" cuando no se puede sembrar (antes ✅/❌ y 🌰×12). El elegido lleva la placa clara.
- **Textos:** sin emojis ("Hoy no llueve", "Granjeros 0 de 1: nadie todavía").

**Avisos sin emojis.** La cinta de color ya dice qué clase de aviso es; en la tira de pergamino los emojis de colores desentonaban con la tinta.

**Barra de arriba.** El botón de caminar por la aldea era el único azul: ahora es como los de velocidad. El botón "Cerrar" del panel lateral es de madera.

**Suite:** 427 pruebas (el tema global resuelve madera, pergamino y bronce y está en la raíz; lo que trae cada caja del naufragio).

### Los 21 Saberes y el puntaje de la partida (1 de diciembre)
**Saberes de los Fareros: de 9 a 21, siete por rama, como pide el GDD.** Los doce nuevos tocan sistemas que ya existían y se pueden medir:

| Rama | Saber | Efecto | Dónde |
|---|---|---|---|
| Piedra y mar | Diques de cantera | cada dique protege un 30 % más de costa | `FloodDefense` |
| Piedra y mar | Pilotes de roble | levantar una casa cuesta la mitad de madera | `FloodDefense.stilt_cost()` |
| Piedra y mar | Canteros de los Fareros | mineros +30 % | `WorkEfficiency` |
| Piedra y mar | Gradas de los Fareros | barcos un 30 % más rápido | `ShipyardQueue` |
| Luz | Espejos de cobre | cada faro frena la Crecida un 20 % más | `LighthouseSystem.get_protection` |
| Luz | Carbón de faro | un faro a carbón frena ¾ de lo que frena uno a sal (antes la mitad) | ídem |
| Luz | Cartas de la Bruma | riesgo de no volver de la Bruma −30 % | `BrumaExpeditions.new_voyage` |
| Luz | Fanal de taller | panaderos y cocineros +25 % | `WorkEfficiency` (ahora un Saber puede servir a varios oficios) |
| Sal | Braseros largos | un cristal calienta 5 casas en vez de 3 | `SaltCouncil` |
| Sal | Forja de sal | cada cristal da 4 de acero de sal en vez de 3 | `SaltCouncil` |
| Sal | Ahumado con sal | ahumaderos +40 % | `WorkEfficiency` |
| Sal | Curtido en salmuera | curtidores +50 % | `WorkEfficiency` |

- **Los bonos de oficio que sí corren:** solo los oficios que usan `get_efficiency()` (leñador, recolector, pescador, minero, granjero, constructor y los talleres). Por eso no hay Saberes para cazadores ni vigías: no cambiarían nada.
- **Los nombres de las ramas** van sin emojis en la oferta del fragmento.

**Puntaje de la partida (`Score`).**
- **Qué se suma:** días vividos ×2, habitantes ×10, nivel ×250, faros encendidos ×150, islas sometidas ×120, Saberes ×60 y finales ×1.500.
- **Los Presagios lo multiplican:** Invierno eterno +30 %, Mareas vivas +25 %, Peste de la Bruma +25 %, Sin faros +40 %.
- **Dónde se ve:**
  - en el Consejo ("Puntaje: 598 (×1,70 por los Presagios)");
  - en el cartel de cada final y en el de la caída;
  - en la tarjeta de la partida ("1.290 puntos"): `Endings.serialize` lo guarda con la partida y `SaveManager.get_slots` lo lee sin cargarla.
- **El menú de Presagios** dice cuánto suma cada uno ("Suma un 30 % al puntaje").

**Verificado en el juego:**
- Un faro a carbón pasa de frenar la Crecida un 7,1 % a un 12,9 % con Espejos y Carbón de faro.
- Con Invierno eterno y Sin faros el puntaje da 352 × 1,7 = 598, y el Consejo lo muestra.
- La oferta de Saberes se ve sin emojis.

**Suite:** 432 pruebas. `test_salmar_puntaje`: los 21 Saberes, el efecto de cada uno de los nuevos, los bonos de oficio, el puntaje con y sin Presagios, y cómo se escribe ("2.340", "×1,55"). `test_salmar_saberes` pasó de esperar 9 a 21.

### La sal como moneda: el cuarto uso de la sal-de-luz (1 de diciembre)
> «Cuatro usos que compiten entre sí: Faros, Acero de sal, Brasero de sal y Comercio: la moneda más fuerte del archipiélago.»

El Consejo tenía tres decretos; faltaba el cuarto. Ahora hay un decreto de **Comercio**:

| Qué | Cómo |
|---|---|
| Con el decreto | la sal-de-luz aparece en "Vender" del muelle y los mercantes la llevan a las islas |
| Sin el decreto | la sal sigue reservada para los faros, el acero o los braseros (`TradePricing.can_sell`) |
| Precio | 120 de valor base: un cristal se paga como ninguna otra cosa (84 de oro a precio de isla, más que cinco herramientas). Se vende de a uno ("84 de oro c/u"), no por tanda de diez. |
| Con sal se compran alianzas | cada cristal entregado sube la relación con la isla 0,12, además de lo que sube cualquier comercio |
| Crónica | "Salmar pagó con sal-de-luz a Hermanos de la Salina: 2 cristales por 168 de oro." |

Teodric da su voz al decreto: «Un cristal compra lo que cien fanegas de trigo no compran: amigos.»

**Verificado en el juego:**
- Con el decreto de faros la sal no aparece para vender; con el de Comercio sí.
- Dos cristales entregados a Hermanos de la Salina pagan 168 de oro, la relación sube de 0,14 a 0,43 y queda la entrada en la Crónica.

**Suite:** 433 pruebas (cuándo se puede vender la sal, cuánto vale y los cuatro decretos del GDD).

### Adónde fue la sal: reacciones y veredicto del final (1 de diciembre)
> «Los personajes reaccionan a cada uso. El final depende de cuánto pusiste en cada lado.»

**El libro de la sal.**
- El Consejo anota cada cristal según su uso (`SaltCouncil.spent`, se guarda con la partida): faros (también el cristal de Ilda y los faros perdidos que enciende un barco), acero de la herrería, braseros y comercio del muelle.
- Se ve en el Consejo: "La sal-de-luz se fue en: 3 a los faros, 1 al acero."

**Reacciones.**
- **Cuándo:** cuando un uso llega a 1, 3, 6, 10 y 15 cristales, alguien lo comenta en un aviso. No en cada cristal, para no llenar la pantalla.
- **Quién:** Ilda, Nerea y Teodric, cada uno con su mirada.
  - Ilda, por los faros: «Otra luz. Así se empieza a pagar lo que Valdoria debe.»
  - Teodric, por el acero: «Un faro no detiene una flecha. Esto sí.»
- **Primera vez:** la primera vez que la sal se usa para algo, queda en la Crónica.

**El final depende de cuánto pusiste en cada lado.**
- El cartel de cada final (y el de la caída) dice adónde fue la sal y suma un veredicto según el uso que más cristales se llevó. Por ejemplo: «Casi toda la sal se fue en luz. Ilda dice que esta vez se hizo al revés que en Valdoria», o «La mayor parte de la sal se volvió acero. Teodric dice que así se sobrevive; Ilda calla».
- El texto de La Luz ya no afirma por su cuenta que "toda la sal se fue en luz": eso lo dice el veredicto, cuando es cierto.

**Verificado en el juego:**
- Encender el faro de la llegada con el cristal de Ilda anota 1 a los faros, e Ilda y Nerea lo comentan.
- El Consejo muestra el libro.
- El cartel de La Luz trae "3 a los faros, 1 al acero" con el veredicto de la luz.

**Suite:** 436 pruebas (el libro, el uso que manda, que cada uso tenga quién lo comente y que no repita, y que se guarde).

### Un solo sistema de finales, y el secreto de Ilda cambia quién narra (1 de diciembre)
> «Secreto: de joven ayudó a vaciar el primer faro para el rey. Si el jugador lo descubre en el acto II, puede perdonarla o desterrarla, y eso cambia quién narra el final.»

**Había dos sistemas de finales.**
- **El problema:** `StoryDirector` tenía los suyos desde antes (con otro cartel y otras condiciones) y `Endings` los suyos. Al encender los siete faros salían dos carteles de La Luz.
- **El arreglo:** ahora los lleva solo `Endings`, con lo mejor de los dos.
  - **Textos:** Nerea es la primera Farera nueva; Teodric gobierna un imperio que se achica.
  - **La Sal:** se alcanza también como la definía el sistema viejo: dos islas y treinta de acero de sal forjado (un imperio *armado*), además de todas las islas sometidas.
  - **Partidas viejas:** si una ya había llegado a un final con el sistema viejo, al cargarla pasa a `Endings.reached`.

**Quién narra.** El acto II ya tenía la confesión de Ilda (perdonarla o desterrarla), pero no cambiaba nada del final. Ahora:
- **Narrador del final:** Ilda, si se la perdonó o si nunca confesó; Teodric, si se la desterró ("Teodric Vane, en la bitácora de Ilda"). Cada final tiene dos voces. Ejemplo, La Luz con Ilda: «Ya sabés leer los faros. Sos la primera Farera nueva.» La Luz con Teodric: «Lo logramos sin ella.» Esa noche nadie dice su nombre…
- **Sin Ilda, Ilda no habla:**
  - sus reacciones al uso de la sal no se dicen (habla Nerea o Teodric);
  - su voz no acompaña los decretos;
  - los carteles que firmaba (fragmentos de Saberes, nuevo nivel de la aldea) los firma Teodric (`StoryDirector.voice_name`).
- **Sin sal no se nombra la sal:** si no se usó, el cartel del final no muestra la línea de la sal.

**Verificado en el juego:** con Ilda desterrada, la primera reacción a un faro la dice Nerea y La Luz sale una sola vez, narrada por Teodric.

**Suite:** 439 pruebas (La Sal con dos islas y acero, quién narra según la confesión, cada final con dos voces, sin Ilda sus frases no se dicen).

### Nerea: sus dibujos son pistas y puede ser la primera Farera (1 de diciembre)
> «Niña nacida en la cubierta durante la huida. Ve formas en la Bruma y las dibuja. Sus dibujos son pistas reales de exploración: marcan ruinas, naufragios y faros. Crece con la partida. Si llega a adulta, puede ser la primera Farera nueva.»

Antes Nerea era solo un nombre en dos avisos. Ahora (`NereaStory`):
- **En la partida:** es una de los ocho del naufragio, una nena de nueve años que no trabaja y crece con los días como cualquier chico de la aldea. Nunca es la heredera del Legado.
- **Sus dibujos (cada seis días, desde el tercero):** señalan algo real.
  - Primero, una isla que nadie vio: queda descubierta y se despeja la niebla a su alrededor.
  - Si no hay, un faro apagado en una isla conocida.
  - Si ya no queda nada, dibuja la aldea.
  - Cada dibujo sale en un cartel de pergamino ("Un dibujo de Nerea") y queda en la Crónica.
- **Si llega a adulta:** es la primera Farera nueva; los faros gastan un 20 % menos (`NereaStory.fuel_mult`, multiplicado en `LighthouseSystem.fuel_need`).
- **Si muere:** la Crónica lo dice, se pierde lo de la Farera y el final de La Luz con Ilda ya no le da la bitácora: «no queda nadie que sepa leer los faros después de ella».

**Verificado en el juego:**
- Nerea está entre los ocho, con 9 años y sin edad para trabajar.
- Su primer dibujo descubre "Los del Segundo Barco" (de 0 a 1 islas descubiertas), con su cartel.
- Al crecer pasa a ser Farera: un faro que gastaba 10 de carbón pasa a gastar 8.

**Suite:** 444 pruebas (`test_salmar_nerea`: qué dibuja primero, cada cuánto, la Farera, el final sin Nerea y el guardado).

**Sonido.** Desde hoy el juego está silenciado por pedido del usuario: `GraphicsConfig.MUTE_ALL = true` mutea el bus Master sin tocar los volúmenes guardados. Se vuelve a habilitar poniéndolo en `false`. Las sondas corren con `--audio-driver Dummy`.

### Guerra, fase 1: isla más grande, regiones e influencia (1 de diciembre)
Pedido del usuario: ejército y batallas como Manor Lords, señores con IA que manejan su aldea en la misma isla, regiones que se reclaman y por las que se pelea. El diseño completo, con lo que se tomó de Manor Lords y de Farthest Frontier, está en `SALMAR_GUERRA.md`.

**La isla de inicio, al doble.**
- **Tamaño:** medía unos 280 × 330 m y no entraba otra aldea. Ahora `WorldGenerator3D.home_island_scale = 2.0`: una escala por isla que agranda solo la de inicio (forma, picos, río y arrecife con ella). Mide unos 460 × 400 m de tierra.
- **Partidas guardadas:** la escala se guarda con la partida (`home_island_scale`). Las de antes no la tienen y se regeneran con 1.0, así que su relieve no cambia debajo de sus edificios (`SaveManager.get_save_island_scale`).
- **Costo:** el mundo sigue armándose en unos 5 s y el juego anda a unos 85 FPS con la isla entera a la vista.

**Regiones (`IslandRegions`).**
- **Cómo se arman:** la tierra unida al campamento (un relleno desde ahí, para no meter las islas vecinas ni los cayos) se parte en hasta 7 regiones. Las semillas se eligen "la más lejana primero", con 105 m de separación mínima, y las fronteras son de Voronoi.
- **Cada región:** tiene nombre y lo que la distingue según sus muestras: costa, piedra (lo más alto), bosque o tierra fértil.
- **Vecinas:** dos regiones son vecinas si comparten tierra pegada.
- **Costo de armado:** 35 ms, una vez, con el mundo listo y antes de cargar una partida.

**Influencia (como en Manor Lords).**
- **Cada día:** 1, más 1 por nivel de la aldea, más 1 por faro encendido, más 0,5 por región propia extra.
- **Hitos:** subir de nivel +40, encender un faro por primera vez +20, destruir un campamento de Saqueadores +30.
- **Reclamar:** una región libre vecina cuesta 60; la de un señor, el doble (y trae guerra: fase 4).

**Solo se construye en regiones de Salmar.** Los caminos van en cualquiera (`BuildPlacement._validate_position`).

**Pantalla.**
- **Panel de regiones (tecla M):** madera, con la influencia y lo que suma por día. Cada región muestra lo que la distingue, sus hectáreas, de quién es y "Reclamar · 60" con el motivo si no se puede.
- **Minimapa:** dibuja las fronteras y tiñe lo de Salmar.

**Verificado en el juego:**
- 7 regiones en la isla de inicio (la propia de 8,4 ha, las otras de 2 a 4,6 ha).
- Se puede construir en el campamento, no en tierra ajena, y los caminos van en cualquiera.
- Con 100 de influencia, reclamar La Caleta deja 40 y la región pasa a Salmar, en el panel y en el minimapa.
- Guardar en la ranura 9 y cargar devuelve la escala 2, las 7 regiones, el dueño y la influencia.

**Suite:** 451 pruebas (`test_salmar_regiones`: semillas separadas, región de un punto, solo la tierra unida al campamento, qué distingue a cada región, influencia y reclamos, construcción y guardado).

### Guerra, fase 2: el ejército en compañías (1 de diciembre)
Lo que ya existía siguió funcionando y se le sumó encima: la alarma, el reclutamiento automático del cuartel, las armas de `CombatData`, las flechas (`ArrowShooter`) y el estandarte de reunión (G).

**Compañías (`Army`).**
- **Tres clases:**
  - **lanceros:** lanza o garrote, cuero; hasta 10;
  - **arqueros:** arco; hasta 8;
  - **séquito de espadachines:** espada de sal o espada, cota o cuero; hasta 6. Pide una herrería o acero de sal y cobra 2 de oro por día cada uno: sin oro, se va uno por día.
- **Topes:**
  - **milicia:** dos compañías por cuartel (12 con uno; la leva lo duplica);
  - **séquito:** 4 más 4 por nivel de la aldea.
- **Cuántos entran:** una compañía nueva se lleva hasta la mitad de los adultos libres, nunca menos de 3. Con los 7 del arranque entran 4 lanceros y 3 arqueros; antes la primera se llevaba a los siete y no quedaba gente para la segunda.
- **Mientras no se las convoca, trabajan en la aldea.** Convocar les da el equipo del almacén (lo que alcance: sin hierro, garrote) y los forma detrás de su estandarte. Licenciar los devuelve a su trabajo.

**Órdenes (panel J).**
- **Panel de madera:**
  - formar cada clase;
  - por compañía, convocar o licenciar, mover, cerrada o abierta, mantener o atacar;
  - "Convocar a todas".
- **Mover:** clic en el terreno; el estandarte va ahí y la compañía mira hacia donde marchó.
- **Formación:** dos filas, a 1,5 m en cerrada y a 3,2 m en abierta.
- **Mantener:** cada soldado pelea desde su lugar y no se aleja más de 8 m (el arquero, lo que alcanza su arco).
- **Atacar:** busca enemigos hasta 26 m del estandarte.

**Combate.**
- **Flanco y espalda:** un golpe de costado hace ×1,25 y uno por la espalda ×1,5, según hacia dónde mira el que lo recibe. Vale para los soldados y para los Saqueadores (`Army.flank_mult`).
- **Moral:**
  - **baja:** −18 por cada soldado caído, −2 por un golpe de costado y −4 por uno de espalda;
  - **sube:** +6 por cada enemigo que cae cerca y +3 cada 2 s sin enemigos a 30 m.
- **Desbande:** por debajo de 25, la compañía se desbanda: vuelve al campamento y no se la puede convocar hasta recuperar la moral. Queda en la Crónica.
- **Alarma:** si hay compañías, la alarma las convoca a todas y, al terminar, licencia solo las que convocó ella.

**Panel de Defensa:** con compañías dice "En armas: N de M · J" en vez del cupo viejo del cuartel ("7 de 6" era el error que lo delató).

**Verificado en el juego:**
- Con un cuartel y una herrería se forman Lanceros I (4, lanza) y Arqueros I (3, arco). El séquito dice "No hay aldeanos libres", que es lo correcto con 7 aldeanos.
- Convocadas, forman en dos filas detrás de su estandarte (rojo y verde). Movida en postura de atacar, Lanceros I marcha al nuevo lugar.
- Llegan 3 Saqueadores: en 25 s no queda ninguno, y las dos compañías siguen con moral 100 y sin bajas.
- El panel J se ve entero, con la barra de moral en verde. El juego anda a 96 a 100 FPS.

**Lo que falta del plan de la fase 2:**
- **Rendimiento con muchos soldados** (flechas livianas, LOD): se mide cuando haya un ejército rival de verdad, en la fase 3.
- **Descargas de arqueros:** los arqueros disparan cada uno a su ritmo, todavía sin descarga sincronizada.

**Suite:** 459 pruebas. `test_salmar_ejercito` cubre:
- la formación cerrada y abierta, y el lugar según hacia dónde mira;
- el flanco y la espalda;
- la moral y el desbande;
- los topes, el tamaño de una compañía nueva y el equipo de cada clase;
- el guardado (al cargar, todos vuelven a sus casas).

### Guerra, fase 3 (primera pieza): Los del Segundo Barco fundan su aldea (1 de diciembre)
"Tres barcos huyeron hacia Salmar… Solo uno llegó", dice el GDD. El segundo también llegó, a la otra punta de la isla. Esta pieza les da una aldea de verdad que crece sola. Reclutar y reclamar regiones vienen después.

**El nombre ya existía.** "Los del Segundo Barco" era la facción de la isla 1 (`IslandGenerator`), y eso contradecía al GDD, que nombra cuatro facciones en otras islas: la Liga del Manglar, los Hermanos de la Salina, el Clan de Ceniza y los Saqueadores. La isla 1 pasa a ser de **Los Saqueadores** (agresiva y con flota, como sus incursiones). Las partidas guardadas conservan el nombre viejo: ahí no hay aldea rival, porque su isla es la chica.

**Dónde se asientan (`RivalLord.found`).**
- **Región:** una libre a 170 m o más del campamento. Prefieren una que no toque a Salmar y, entre ellas, la más lejana.
- **Asiento:** la tierra más pareja cerca de la semilla de la región, por encima de la playa y lejos del agua. Si la isla no tiene un lugar así, la exigencia se afloja en tres niveles: con una semilla no se fundaba en ninguna de 6 regiones.
- **La región:** pasa a ser suya (`owner = "rival"`). Salmar no puede construir ahí, y el minimapa y el panel M la tiñen del azul de brea de su estandarte.
- **Islas chicas:** en las partidas guardadas a escala 1 no se funda nada.

**Cómo crece (reglas puras, `RivalLord.day`).**
- **Arranque:** campamento y una choza, 9 personas y 25 de riqueza.
- **Ingreso por día:** 3, más 2 por leñador, 3 por campo, 1 por depósito y 0,3 por persona.
- **Población:** sube 1 cada dos días si hay techo y comida. Cada campo alimenta a 7.
- **Qué construye:** con la gente al tope, primero techo. Si no, sigue el orden de una aldea sensata: choza, leñador, campo, choza, pozo, depósito, campo, casa, cuartel, …, torre, granero, herrería. Tope de 24 edificios.
- **Si un tipo no encuentra lugar parejo,** se le devuelve la riqueza y se saltea 6 días. Antes la aldea se trababa esperando ese lugar y crecía a la mitad.
- **Ritmo:** cuartel hacia el día 19 y 26 personas al día 40.

**Edificios de verdad.**
- **Dibujo:** los mismos modelos que Salmar (`BuildingVisuals`), en cinco anillos alrededor del asiento y mirando al centro.
- **Espacio:** cada edificio respeta la huella del de al lado. Con distancia fija, el depósito y las casas se pisaban.
- **Suelo:** despejan los árboles y las matas debajo.
- **Estandarte:** azul de brea, junto al fogón.

**Aviso.** Al segundo día: "Humo en (la región): el segundo barco del Éxodo también llegó". Queda en la Crónica. El panel M muestra su aldea: "Su aldea: 21 habitantes, 17 edificios, con cuartel."

**De paso: nombres de región sin repetir.** Dos regiones se llamaban "La Caleta" (había más regiones de costa que nombres de costa). Ahora, si se acaban los de su clase, se toma uno libre de otra (`IslandRegions.region_name`).

**Verificado en el juego con tres semillas:**
- **Fundación:** a 270–440 m del campamento, en pasto (la primera vez cayó en la playa, de ahí la regla de altura).
- **Crecimiento:** a los 30 días, de 14 a 17 edificios y unas 21 personas.
- **Guardado:** guardar en la ranura 9 y cargar devuelve el asiento, la economía, los edificios redibujados y el dueño de la región.

**Suite:** 472 pruebas. `test_salmar_rival` cubre el arranque, techo primero, el orden, el tope, la comida, un mes de economía, el nivel, los anillos, dónde se asienta, los tipos sin lugar y lo que muestra el panel. Más los nombres sin repetir en `test_salmar_regiones`.

### Guerra, fase 3 (segunda pieza): la gente y los soldados de Los del Segundo Barco (1 de diciembre)
Su aldea ya no está vacía: hay gente que va y viene entre sus edificios, y soldados que forman frente a su aldea.

**`RivalUnit`: una sola clase para aldeanos y soldados.**
- **Modelo:** el mismo de los aldeanos de Salmar, con sus animaciones (caminar, correr, trabajar, quieto) y su ropa (`VillagerOutfit`).
- **Aldeanos:** van a la puerta de algún edificio, trabajan o esperan unos segundos y siguen. Si un enemigo se acerca a menos de 12 m, corren al fogón.
- **Soldados:** túnica **granate** (nuevo color en `VillagerOutfit.CLOTH`, que acepta una túnica forzada), capacete y el arma de su clase en la mano.
- **Rendimiento:** a más de 170 m de la cámara se esconde el modelo y se pausa la animación.

**El color del rival pasó de azul a granate.** La milicia de Salmar ya va de glasto (azul): con el azul de brea, en una batalla no se distinguían los dos bandos. Granate en el estandarte, en el minimapa, en el panel M y en las túnicas de sus soldados.

**Compañías (reglas puras en `RivalLord`).**
- **Clases:** lanceros 6 (lanza y cuero), arqueros 5 (arco) y espadachines 4 (espada y cota, solo con herrería). Son más chicas que las de Salmar, porque su aldea es de 10 a 30 personas.
- **Tope:** 12 en armas por cuartel, y nunca más de un tercio largo de su gente (35 %).
- **Qué recluta:** primero completa una compañía con bajas; si no, la siguiente del orden (lanceros, arqueros, lanceros, espadachines…). Cada soldado cuesta 5 de riqueza.
- **Ritmo:** a mes y medio tienen una compañía de lanceros.
- **Bajas:** un soldado que cae deja su compañía un lugar más corta y la aldea con una persona menos.

**Dónde forman: la explanada.**
- **Ubicación:** afuera del último anillo de casas, del lado de Salmar, en tierra firme, sin edificios cerca y despejada de árboles y matas (20 m).
- **Formación:** cada compañía, en cerrada (`Army.formation_slots`), con su estandarte granate detrás.
- **Defensa:** si un bandido o un lobo entra a 22 m, salen a pelear (no se alejan más de 30 m) y vuelven a su lugar.

**En paz no son enemigos.** Recién en guerra entran al grupo `enemy_soldiers` (`RivalLord.set_war`). Si estuvieran ya, la milicia de Salmar en postura de atacar se les tiraría encima. En guerra también pelean contra la milicia de Salmar que se acerque a su explanada.

**Arreglo de paso: hacia dónde mira cada uno.** Los modelos miran a +Z (lo confirman los huesos: la punta del pie en +Z, la mano derecha en −X).
- **Milicia de espaldas:** la milicia giraba con `look_at`, que apunta −Z, así que peleaba de espaldas a su enemigo (venía de antes, del commit 3a93769).
- **Flanco al revés:** el flanco de la fase 2 tomaba −Z como frente, así que a un aldeano que camina le invertía los golpes.
- **Ahora:** todos giran con `atan2(dir.x, dir.z)`, y `Army.facing_of` dice hacia dónde mira cada uno. Los aldeanos y los soldados del rival, por su +Z. Los bandidos y los lobos (que no giran el nodo), hacia donde corren o, quietos, hacia su blanco.

**Verificado en el juego:**
- A los 45 días: "Su villa: 28 habitantes, 24 edificios, 6 en armas". Siete aldeanos caminando y seis lanceros formados en la explanada, a 79 m del fogón.
- **Saqueadores:** 3 desembarcan delante de su explanada. Caen 2 o 3 según la semilla, sin una baja del rival.
- **Guerra:** `enemy_soldiers` pasa de 0 a 6 al declarar la guerra y vuelve a 0 con la paz.
- **Guardado:** guardar en la ranura 9 y cargar devuelve las compañías, y cada soldado reaparece en su lugar.
- **FPS:** de 100 a 145 con la aldea a la vista.

**Suite:** 477 pruebas: tope de soldados, qué recluta, lo que cuesta, un mes y medio con ejército y hacia dónde mira cada uno.

### Guerra, fase 3 (cierre): Los del Segundo Barco compiten por las regiones (1 de diciembre)
Ahora compiten con Salmar por la isla. Juntan influencia como Salmar, reclaman las regiones libres que tocan las suyas y crecen en ellas.

**Influencia (reglas puras en `RivalLord.day`).**
- **Por día:** la misma fórmula que Salmar (`IslandRegions.daily_influence`, sin faros), un cuarto más alta porque su señor es de los que se expanden.
- **Subir de nivel:** +40, una sola vez por nivel.
- **Al empezar:** 20.

**Qué reclama (`pick_claim`).** Una región libre que toque alguna de las suyas: la más cercana a su fogón, para crecer pegados. Cuesta 60, como a Salmar.

**Freno: hace falta gente para poblar cada región (`region_allowance`).**
- **Cuántas puede tener:** 1, más 1 por cada 12 personas por encima de 10.
- **Por qué:** sin esto, en una semilla se quedó con las 6 regiones libres antes del día 56, cuando Salmar recién llega a su primer reclamo hacia el día 60 con influencia de nivel 0.
- **Excepción:** si la aldea se queda sin lugar para techo (`cramped`), puede reclamar una más para seguir creciendo.

**Al reclamar:**
- **El puesto:** planta una torre con su estandarte granate en la tierra más pareja de la región. Si no hay tierra pareja, la descarta y no vuelve a intentar cada día.
- **El aviso:** "Los del Segundo Barco reclamaron (región)". Si la región toca a Salmar, el aviso agrega "ya tocan las tierras de Salmar". Queda en la Crónica.
- **El tope de edificios:** cada región extra suma 6 edificios al tope (`max_buildings`).

**Crece en sus tierras nuevas.**
- **Dónde construye:** los edificios van en cualquier región suya (`_site_ok` por dueño) y alrededor de cada puesto, hasta 32 m.
- **Qué va primero a los puestos:** campos, leñadores y torres. Así la aldea se estira hacia sus regiones.

**De paso, dos arreglos del lugar para edificar:**
- **Anillos más tupidos:** ahora van cada 9 m, de 13 a 85 m, con un lugar cada ~10 m de arco. Con los cinco anillos ralos de antes, en tierra ondulada se quedaba sin lugar a los 21 edificios.
- **Fundar donde entra una aldea:** busca una región con al menos 18 lugares parejos (`capacity`). En una semilla se había asentado en una franja de costa y no pasó de 4 edificios en 70 días. Ahora se asienta con 50 a 56 lugares.

**Panel M:** muestra la influencia del rival ("Los del Segundo Barco tienen 207 de influencia y también reclaman las libres que tocan las suyas") y, en su región, "Su villa: 39 habitantes, 36 edificios, 11 en armas, 3 regiones".

**Verificado en el juego con tres semillas (70 días simulados):**
- **Reclamos:** la primera región hacia el día 32 (al llegar a 22 personas) y la segunda hacia el día 56.
- **Crecimiento:** de 30 a 36 edificios (el tope de sus regiones), 39 personas y 11 en armas.
- **Guardado:** guardar en la ranura 9 y cargar devuelve los puestos, sus estandartes, la influencia y los dueños.
- **Arranque:** el mundo sigue armándose en 5,1 s.

**Suite:** 483 pruebas: influencia, bono por nivel, qué región reclama, la gente que pide cada región, el tope por regiones y las vecinas de cualquier dueño (`IslandRegions.adjacent_to` y `owned_by`).

### Revisión del 1 de diciembre: los aldeanos y el inicio de partida
El usuario pidió revisar antes de seguir: los aldeanos no parecían de la época, "con gorro" y sin variedad, y quería saber cómo arranca la partida.

**Lo que se encontró, sin vueltas:**
- **No había modelos nuevos de personas.** Eran los suyos (`medieval_villager.glb` y la aldeana), optimizados, montados sobre el rig y teñidos por oficio.
- **El gorro:** el gorro de lana es una superficie de esa malla (`Material.001`) y quedaba visible en casi todos los oficios.
- **El aspecto:** proporciones retaconas; de cerca parecían gnomos.

**Parche sobre los mismos modelos (mientras llega el arte nuevo):**
- **Tocados de época** (`tools/blender/aldeano_tocados.py`): pelo con corte de tazón, cofia de lino, capucha con esclavina y liripipe, y sombrero de fieltro.
  - **Cómo se colocan:** se midieron en el hueso de la cabeza, pose `Idle_3`: la cara mira a +Z, el gorro va de 0,09 a 0,345 de alto, y debajo no hay cráneo, así que todo tocado lo tapa.
  - **Por oficio:** `JOB_LOOK[job].head`. Siempre hay alguno; ningún hombre lleva el gorro.
  - **Pelo y barba:** pelo de seis colores, la barba del mismo, y canas solo de los 40 para arriba.
- **Contextura propia y fija por nombre** (`VillagerOutfit.build_for`): alto ×0,94–1,06 y ancho ×0,92–1,10. Antes todos medían lo mismo.
- **Pendiente:** el LOD lejano (`aldeano_estatico.glb`) todavía tiene el gorro horneado.

**Inicio de partida:**
- **El claro:** pasó de 6 a 14 m. Un pino quedaba en medio del campamento y la cámara del naufragio arrancaba mirando ramas.
- **El texto del naufragio:** decía "llegan a la playa" y el campamento está tierra adentro. Ahora dice que suben al primer claro.
- **Lo que falta para un inicio como Manor Lords** (elegir dónde fundar, llegar con algo, primeros objetivos): en `.claude/memoria/inicio-de-partida.md`.

**Verificado en el juego:** los 8 del arranque en fila, en un claro, desde tres ángulos. Se ven pelos, cofias, capuchas y fieltro distintos, con alturas distintas.

**Suite:** 488 pruebas. `test_salmar_vestuario` cubre:
- que nadie lleve el gorro;
- la variedad de tocados;
- la contextura;
- las canas solo de grandes;
- que los tocados existan;
- que en el campo predomine la paja.

**Después de la revisión, el usuario pidió rehacer TODO el arte** en el estilo de sus referencias (`docs/referencias/`, low-poly facetado "de bloques") y conservar solo las casas, con un pulido. El plan está en `.claude/memoria/arte-nuevo.md`. Para seguir en otra sesión hay `CLAUDE.md` y `.claude/memoria/` en el repo, el GDD copiado en `docs/SALMAR_GDD.txt` y las sondas en `tools/sondas/`.

### Arte nuevo, primera pieza: aldeano y aldeana "de bloques" (1 de diciembre)
El usuario mostró tres imágenes de referencia (`docs/referencias/`): low-poly facetado de bloques, cabezas cúbicas grandes, caras marcadas, barbas y pelo en bloques, ropa por piezas. Pidió rehacer todo el arte en ese estilo y conservar solo las casas.

**Cómo se hizo (`tools/blender/salmar_personaje_bloques.py`):**
- **Piezas rígidas sobre el rig:** cada bloque facetado (cubo con bisel de un segmento, sombreado plano) se arma alineado a su hueso del rig Mixamo de `villager_salmar.glb`, con 100 % de peso a ese hueso.
  - Heredan las siete animaciones sin animar nada a mano.
  - No hace falta "des-deformar": cada pieza se arma en el marco de su hueso en reposo.
- **Cabeza:** ×1,18, con ojos, cejas, nariz y orejas.
  - **Él:** bigote, barba, pelo en capas y flequillo en dos escalones.
  - **Ella:** cofia de lino, mechas a los lados, pelo largo atrás y boca.
- **Cuerpo:**
  - túnica en dos bloques, cinturón con hebilla, mangas, manos, calzas y botas chatas;
  - él, con faldón;
  - ella, con vestido hasta la pantorrilla (con vuelo, para que las piernas queden adentro al caminar) y delantal.
- **Juntas:** las articulaciones se solapan (`ext`): sin eso, entre muslo y pierna se veían huecos.
- **Tamaño:** unos 1.700 triángulos por modelo, contra 9.000 del anterior.

**En el juego:**
- `Villager3D.VILLAGER_MODEL_MALE/FEMALE` y `RivalUnit` usan los modelos de bloques.
- `VillagerOutfit` los reconoce (traen la superficie "pelo"): tiñe la piel lisa, el pelo y las botas, sigue tiñendo la ropa por oficio, y no les cuelga los tocados viejos (no le calzan a esta cabeza).

**Verificado:** fotos de estudio en Blender (quieto y caminando) y los 8 del arranque en el juego, de cerca. El usuario vio cada paso.

**Niños y ancianos (el mismo día).**
- **Variantes del script:** `nino` y `anciano`, combinables con `mujer`.
  - **Niño:** cabeza ×1,45 y sin barba. El juego lo achica por edad, así que queda con proporción de chico.
  - **Niña:** pelo suelto con trenzas.
  - **Anciano:** calvo, con barba larga y bastón.
  - **Anciana:** cofia, chal y bastón.
- **Elección por edad:** `Villager3D.model_for` (menos de 14, de 14 a 54, 55 o más). Al cumplir esas edades `apply_body_scale` rearma el modelo, y desde los 55 todos son canosos.
- **Verificado en el juego:** Nerea (9) de niña y un aldeano llevado a 66 años, de anciano.

**Pendiente:**
- encorvar a los ancianos;
- el señor;
- soldados con casco de bloques;
- el LOD lejano, que todavía es el modelo viejo;
- más formas de pelo y barba;
- y todo lo demás del arte nuevo (`.claude/memoria/arte-nuevo.md`).

### Arte nuevo: animales, armaduras, armas y animaciones (1 de diciembre)
Pedido del usuario: "crea de un solo los animales como te los mandé, las armaduras con los aldeanos… como Farthest Frontier… termina todo con todas las animaciones posibles".

**Animales (`tools/blender/salmar_animales.py`).**
- **Especies:** gallina, perro, gato, oveja, cabra, cerdo, vaca, caballo, buey con yugo y el carro.
- **Construcción:** cada animal tiene un esqueleto propio y bloques facetados rígidos. Las rotaciones se dan sobre ejes del mundo y se pasan al espacio de cada hueso, así no importa el "roll".
- **Animaciones por keyframes:**
  - quieto, caminar (pares en diagonal), correr (galope), comer (pastar o picotear) y morir (de costado);
  - el perro y el gato también se sientan;
  - el carro hace girar las ruedas.
- **Peso:** de 800 a 2.500 triángulos por animal.
- **Correcciones vistas en las fotos:**
  - la vaca tenía los ojos metidos en la cabeza y las manchas parecían ventanas;
  - la lana de la oveja parecía un radiador;
  - el gato parecía un burrito;
  - el carro tenía rayos sueltos.

**Animales en la aldea (`FarmAnimals`, `FarmAnimal`).**
- **Cuántos hay (`FarmAnimals.wanted`, pura, con tests), según lo construido:**
  - **campamento:** perro, gato y tres gallinas;
  - **cada granja:** dos ovejas, una vaca y una cabra;
  - **cada casa:** una gallina, y un cerdo cada tres casas;
  - **depósito o granero:** un gato;
  - **cuartel:** un caballo;
  - **leñador o aserradero:** un buey y su carro.
  - Todo con topes.
- **Conducta:** pasean cerca de su edificio, comen o se sientan, y huyen corriendo de lobos y bandidos. No se meten al agua, y a más de 150 m se esconden.
- **Guardado:** no se guardan; se rearman de los edificios.

**Armaduras por nivel, como en Farthest Frontier.**
- **Tercer escalón:** nueva "Armadura de placas" (`CombatData`: defensa 12, 8 lingotes, herrería). El séquito la prefiere.
- **Piezas de bloques** en el mismo script de los personajes (`cuero`, `cota`, `placas`, para hombre y mujer):
  - **cuero:** coleto, gorro y orejeras, hombreras y brazales;
  - **cota:** cota de malla, almófar, yelmo nasal y tabardo;
  - **placas:** peto, hombreras, guanteletes, quijotes, grebas, yelmo cerrado con visera y respiraderos, y tabardo.
- **El tabardo** es "tunica", así que se tiñe del bando: Salmar de glasto, el rival de granate.
- **Cuándo se ve:** al convocar la milicia el aldeano pasa al modelo de su armadura (`Villager3D.model_for(gender, age, armor)`, `refresh_outfit` lo rearma), y al licenciarla vuelve a su ropa. Los soldados del rival usan el de la suya.

**Armas de bloques (`tools/blender/salmar_armas.py`).**
- **Cuáles:** lanza, espada, espada de sal (la hoja brilla) y garrote. Espada y garrote llevan escudo de tablas con el blasón del color del bando.
- **Dónde:** cuelgan del hueso de la mano (`WeaponMeshes.attach_blocky`). Antes el arma colgaba del cuerpo, en una posición fija, con un modelo primitivo.
- **El arco:** es el del vigía, en la espalda hasta disparar.

**Animaciones de la gente: 13 en cada uno de los 12 modelos.**
- **Las 7 de siempre:** quieto, caminar, correr, levantar, construir, morir y disparar.
- **Seis nuevas por keyframes** sobre la pose de reposo (rotaciones en ejes del mundo; las poses se calculan antes de insertar las claves):
  - **talar:** leñador y minero;
  - **cavar:** campesino;
  - **comer:** comer y beber;
  - **sentado:** descansar;
  - **tajo:** espada y garrote;
  - **estocada:** lanza.
- **`VillagerVisual`:** las elige por estado y arma (`melee_anim`). Antes el leñador, el minero, el campesino y el artesano usaban la misma, y la milicia peleaba corriendo.
- **Los aldeanos del rival:** trabajan, comen y se sientan en las puertas.

**Verificado:**
- **Fotos de estudio:** todas, y se le fueron mostrando al usuario.
- **En el juego:**
  - animales en la aldea;
  - el séquito en placas con espada y escudo, y lanceros de cuero con lanza, que ganan a tres Saqueadores sin bajas;
  - los ocho del arranque, cada uno en una animación nueva.

**Suite:** 496 pruebas:
- `test_salmar_animales`: cuántos animales hay, modelos y animaciones;
- en `test_salmar_vestuario`: modelo por armadura, las 13 animaciones en cada modelo y la pelea según el arma.

### Arte nuevo: el señor de Salmar (2 de diciembre)
- **El modelo:** variante `senor` de `salmar_personaje_bloques.py`, como el rey de las referencias.
  - **Cabeza:** corona de oro con ocho puntas y una gema roja.
  - **Ropa:** túnica púrpura hasta la rodilla con ribetes de oro (ruedo, franja del pecho y de la falda, cuello y puños), manto y capa granate.
  - **Colores:** van fijos en el modelo, porque `LordMode` no pasa por `VillagerOutfit`.
- **`LordMode`:** carga `senor_bloques.glb` y usa sus animaciones (quieto, caminar, correr, sin el avance del hueso raíz). Antes cargaba el modelo viejo y lo hacía "caminar" balanceándolo a mano.
- **Verificado en el juego:** el modo señor en tercera persona, junto al campamento.
- **Suite:** 497 pruebas.

### Arte nuevo: sombreros de oficio de bloques (2 de diciembre)
- **El problema:** la cabeza de bloques no llevaba ningún sombrero, porque los viejos no le calzaban.
- **Las piezas** (`tools/blender/salmar_sombreros_bloques.py`): paja de ala ancha, capucha con esclavina y pico, fieltro, cofia de lino y capacete de acero.
  - **Cómo se modelan:** en el espacio del hueso de la cabeza, a la medida de la cabeza ×1,18. Las piezas se definen en (lateral, arriba, frente) y se pasan a Blender con `G()`.
- **`VillagerOutfit.BLOCK_HATS`:** los cuelga según el tocado del oficio (`JOB_LOOK`).
  - **Colores:** la capucha y el fieltro con la tela de cada uno, la cofia de lino.
  - **Con armadura:** no le pone nada, porque el casco ya viene en el modelo.
- **Verificado en el juego:** con oficios distintos a los ocho del arranque, el vigía con capacete y el leñador con capucha.
- **Suite:** 498 pruebas.

### Arte nuevo: ciervos y lobos de bloques (2 de diciembre)
- **Las especies** (`salmar_animales.py`): ciervo con astas ramificadas, cierva y lobo gris (lomo oscuro, gorguera y cola tupida). Mismas animaciones que los de granja: quieto, caminar, correr, comer y morir.
- **`Deer3D`:** carga el ciervo para los machos y la cierva para hembras y crías, con el tamaño de cada tipo. El modelo nuevo está en metros, a escala 1; el viejo iba a 0,5.
- **`Wolf3D`:** usa el lobo nuevo. El viejo queda de respaldo.
- **Nombres de animación:** los dos traducen Idle, Walk, Run, Eat y Death a los nombres en castellano.
- **Verificado en el juego:** 2 ciervos y 7 a 9 lobos usan los modelos nuevos con sus animaciones. Para la foto se los lleva al claro del campamento, porque en el bosque los árboles decorativos los tapan.
- **De paso:** `tools/sondas/hoja.py` junta fotos en una hoja con Blender (estaba en `/tmp` y se había perdido).
- **Suite:** 499 pruebas.

### Arte nuevo: árboles facetados (2 de diciembre)
- **El cambio:** `salmar_arboles.py` arma el estilo de las referencias en lugar de las copas "pintadas" con ruido.
  - **Roble:** tronco que se abre en dos ramas y una copa de tres a cinco esferas facetadas de 80 caras. Con 20 caras parecían dados.
  - **Pino:** tres o cuatro pisos de conos de 7 lados.
  - **Abedul:** tronco blanco con marcas y una copa redonda en dos esferas.
  - **Color:** salvia más claro, con caras planas (`FACETED`).
- **Lo que no cambia (el contrato con el juego):**
  - los mismos nueve archivos (`assets/trees/salmar/{pine,oak,birch}_{small,medium,large}.glb`);
  - el origen en la base;
  - los mismos materiales `Hojas_*` y `Corteza_*`, así que las estaciones siguen tiñendo y haciendo caer las hojas.
- **Peso:** de 92 a 460 triángulos, menos que antes.
- **Verificado en el juego:** el bosque nuevo alrededor de la aldea, a unos 105 FPS. El mundo sigue armándose en 5,1 s.
- **Suite:** 499 pruebas.

### Arte nuevo: matas, flores y rocas facetadas (2 de diciembre)
- **El cambio:** `salmar_suelo.py` arma las piezas del suelo en el estilo de las referencias, todas con caras planas.
  - **Rocas y piedras** (`rock2`): una icoesfera de 80 caras con los vértices corridos al azar, la base plana y algo enterrada. Gris piedra claro, más oscuro abajo y pocas manchas de musgo arriba.
  - **Matas** (`bush2`): una esfera facetada grande al centro y tres o cuatro menores alrededor, muy solapadas, en los verdes salvia de los árboles. La de bayas lleva frutos rojos facetados.
  - **Flores** (`flowers2`): un cojín de hojas bajo con corolas chatas que apenas asoman. Con tallos altos y corolas de cinco pétalos, de lejos parecían hongos.
  - **Helecho y tronco de deriva:** la misma forma de antes, ahora con caras planas.
- **Lo que no cambia (el contrato con `ground_detail.gd`):** los mismos 14 archivos en `assets/ground/salmar/`, una malla por archivo, el origen en la base y el tamaño en metros.
- **Peso:** rocas de 80 triángulos, matas de 400, la de bayas 920 y las flores 412.
- **Hoja de estudio:** `render` arma ahora una grilla de 5 columnas.
- **Verificado en el juego** con `tools/sondas/sonda_suelo.gd`: una fila de muestra junto al campamento con la luz del juego, de cerca, y el borde del bosque tal como lo reparte `GroundDetail`. La sonda usa una cámara propia, así el encuadre se repite. Unos 144 FPS.
- **Suite:** 499 pruebas.

### Arte nuevo: caminos empedrados y pasto oliva (2 de diciembre)
- **Caminos** (`assets/shaders/camino.gdshader`): de tierra con surcos a empedrado, como la plaza de las referencias.
  - **Adoquines:** Voronoi en coordenadas del mundo, con la distancia exacta al borde de cada celda (método de Íñigo Quílez). Mide unos 0,37 m.
  - **Tono:** cada adoquín tiene el suyo (gris claro, gris oscuro o algo cálido).
  - **Bisel:** una normal falsa inclina la piedra hacia la junta más cercana, así se lee el relieve sin geometría.
  - **Juntas:** de tierra, finas.
  - **Bordes:** faltan piedras de a una (el umbral depende de la celda) y el camino se vuelve transparente, así se ve el pasto del terreno.
    - Antes el camino pintaba su propio pasto. Como el terreno se ilumina con otro modelo de luz, quedaba un halo más claro alrededor.
  - **Lluvia:** `wetness` sigue oscureciendo la piedra, igual que antes.
- **Pasto:** el terreno (`terrain.gdshader`) y las hojas de pasto (`grass_blade.gdshader`) pasan del verde lima a un oliva suave, el de las referencias y las matas.
- **Verificado en el juego** con `tools/sondas/sonda_caminos.gd`:
  - dos caminos que se cruzan junto al campamento;
  - de cerca, a media distancia y desde arriba, y mojados;
  - con el cielo despejado a la fuerza (`_sin_lluvia`), porque el clima sale al azar y las fotos no se podían comparar;
  - unos 100 FPS.

### Arte nuevo: casas pulidas y objetos (2 de diciembre)
- **El pedido:** las casas son lo único del arte viejo que le gusta al usuario ("les falta pulirlas"). Se tocaron las piezas compartidas de `salmar_kit.py`, así que mejoran todos los edificios a la vez sin cambiar sus formas ni sus medidas.
- **Muros:** el revoque del entramado (`Adobe`) pasa a un crema cálido, como en las referencias. El de antes era un ocre apagado.
- **Ventanas:** marco en los cuatro lados (dintel, jambas y alféizar), con parteluz y travesaño (cuatro vidrios). Los postigos se corren para no pisar las jambas.
- **Puertas:** juntas de tablas y jambas.
- **Objetos:**
  - **Barril:** panzón en tres tramos, con aros en los cambios de tramo y tapa.
  - **Cajón** (`props_crate`): tablas claras con el canto y una diagonal en madera oscura. Se arma en el origen y se gira entero. El almacén tiene cuatro, uno encima de otro.
  - **Yunque:** pie, cintura, mesa, talón y cuerno, con un martillo encima. Antes eran dos cajas.
  - **Pozo:**
    - brocal de dos hiladas trabadas con un remate de lajas;
    - tejadillo de tablillas con cumbrera;
    - el tejadillo de antes estaba girado al revés y quedaba abierto en V.
- **Contrato con el juego sin cambios:** el juego no lee los nombres de material del kit, solo los nombres de nodo que anima (las aspas del molino).
- **Verificado en el juego** con `tools/sondas/sonda_casas.gd`:
  - una calle de muestra con ocho edificios y un camino empedrado, de cerca y desde arriba;
  - la toma alta va desde el lado del campamento, porque los árboles decorativos no los saca `clear_area`;
  - unos 120 a 144 FPS.
- **Suite:** 499 pruebas.

### Arte nuevo: el campamento del naufragio y la capucha (2 de diciembre)
- **Campamento:** era la carpa y la fogata de Kenney. Ahora son dos piezas del kit que cuentan el naufragio ("con lo poco que el mar devolvió", `OpeningScenario`):
  - **`camp_tent`:**
    - la vela del barco tendida sobre un remo, que hace de cumbrera, con su pala asomando;
    - dos horquillas, remiendos de otra tela y el fondo cerrado;
    - vientos con estacas y dos petates;
    - alrededor, lo rescatado: dos cajones, un barril, tablas del casco y un rollo de cabo.
  - **`camp_fire`:**
    - anillo de piedras, ceniza y brasas;
    - leña en pirámide;
    - trípode con caldero y guiso;
    - dos troncos para sentarse.
    - El fuego queda en el origen, donde `BuildingVisuals` pone las partículas y la luz.
  - **En el juego:** `_make_camp_visual` usa las piezas del kit si existen (`MODEL_SALMAR_CAMP_*`). Si faltan, vuelve a las de Kenney.
  - **De paso, una regla para los palos inclinados hacia el centro:** `rot = (k·sen a, −k·cos a, 0)`. Con el signo al revés, el trípode y la leña se abrían hacia arriba.
- **Capucha de bloques:** de espaldas parecía una caja de cartón.
  - Ahora queda justa sobre el pelo, con la silueta escalonada (la nuca en dos tramos, la coronilla más angosta que los lados y un escalón final).
  - La esclavina baja en dos escalones y el pico cuelga por la espalda.
  - Se sacó el ribete del costado de la cara, que la enmarcaba como un televisor.
- **Verificado en el juego:**
  - con `tools/sondas/sonda_campamento.gd`, de cerca y con la cámara de juego;
  - con `sonda_sombreros.gd`, de frente y de espaldas.
- **Suite:** 499 pruebas.

### Arte nuevo: el LOD lejano de la gente (2 de diciembre)
- **Lo que se creía:** de lejos, la gente cambiaba al modelo viejo con gorro (`aldeano_estatico.glb`).
- **Lo que pasa de verdad:** los impostores del LOD 2 están apagados a propósito en `VillagerManager3D` ("sin animación se ven como figuras estáticas teleportándose"). Por eso la gente a más de 60 m de la cámara (`LOD1_DIST_DEFAULT`) desaparece y el modelo viejo nunca se ve.
- **Lo que se hizo:**
  - las mallas estáticas (`aldeano_estatico.glb`, `aldeana_estatica.glb`) se regeneraron desde los modelos de bloques, con `aldeano_estatico.py` y un tope de 4.000 triángulos para que no decime los bloques. Salen de 1.672 y 1.760 triángulos;
  - si algún día se encienden los impostores, ya hacen juego.
- **Verificado** con `tools/sondas/sonda_lod.gd`, que fuerza el LOD 2 a corta distancia y dibuja el MultiMesh a mano.
- **Pendiente de decidir:** con la cámara a más de 60 m (el zoom llega a 100), ¿la gente debe verse? Encender los impostores muestra figuras quietas que se deslizan; dejarlos apagados deja la aldea vacía de lejos.

### La gente lejana camina (2 de diciembre)
- **El problema:** los impostores del LOD 2 estaban apagados ("estatuas que se teletransportan"). Con la cámara alta, a más de 60 m (el zoom llega a 100), la aldea quedaba vacía.
- **Ahora** (pedido del usuario):
  - `tools/blender/aldeano_lod.py` hornea, de los modelos de bloques, la pose quieta y 6 cuadros de la caminata (`assets/characters/aldeano_lod.glb`, `aldeana_lod.glb`).
  - `VillagerMultiMesh` tiene un MultiMesh por pose y por género. Elige el cuadro por la hora con un desfase propio de cada aldeano, para que no pisen todos a la vez.
  - La posición se suaviza entre los saltos de la simulación de LOD 2, que avanza 1 de cada 8 cuadros.
  - No se dibuja a nadie mientras duerme o se esconde.
  - `VillagerManager3D` lo vuelve a encender.
- **Pruebas:** `test_salmar_gente_lejana.gd` (3).
- **Verificado:** `tools/sondas/sonda_lod.gd`, con la cámara de juego al máximo (102 m): los 8 se ven.
- **Sobre Manor Lords:** no se encontró una explicación del desarrollador sobre cómo dibuja a la gente lejana. Sus notas de parche hablan de LOD por GPU para lo instanciado y de bajar la frecuencia de las actualizaciones lejos de la cámara: la misma idea.

### El ganado se compra, llega en barco, se cría y produce (2 de diciembre)
- **El pedido del usuario:** "los animales domésticos se compran como Manor Lords o Farthest Frontier".
  - **Cómo lo hacen ellos:**
    - en Manor Lords, con riqueza regional, en el puesto de ganado o el establo; las ovejas necesitan pastura y se crían con una mejora; los bueyes acarrean troncos;
    - en Farthest Frontier, primero el granero o el gallinero, después se le compran al comerciante con oro, y hay que alimentarlos.
  - **En Salmar, que es una isla, se juntan:** `Livestock.gd` (puro) y `FarmAnimals`.
- **La compra:**
  - **Dónde:** en la pestaña **Ganado** del muelle (`HUDDockPanel`), con oro (gallina 3, cerdo 10, cabra 14, oveja 16, vaca 28, buey 32, caballo 45).
  - **Cuándo llegan:** en barco, a los 3 días.
  - **El lugar:** sale de lo construido, como antes (`wanted`). Lo que viene en camino ya lo ocupa. Si no hay lugar, el muelle dice qué construir.
- **Las crías:** en primavera, cada 7 días, con dos y lugar libre. Las gallinas, cada 5 días en primavera y verano.
- **La producción:**
  - **Huevos y leche:** dos comidas nuevas (`egg`, `milk`), en los ocho registros de comida (base de datos, tipos, prioridades, pila de la marea, comercio). La leche dura poco.
  - **Vellón:** cuero crudo para la curtiduría, cada 4 días.
  - **Carne de cerdo:** cada 5 días.
  - **El buey:** +20 % a leñadores y aserradores (`WorkEfficiency`).
- **Lo que no se compra:** el perro y el gato. Al empezar hay 3 gallinas, las que sobrevivieron al naufragio.
- **Guardado:** lo comprado y lo pedido (`SaveManager`, clave "ganado").
  - Una partida vieja sin esa clave arranca con las 3 gallinas: los animales que tenía eran gratis.
- **Pruebas:** `test_salmar_ganado.gd` (8).
- **Verificado:** `tools/sondas/sonda_ganado.gd`.
  - Se compraron vaca, ovejas, buey, gallinas y cabra, y el caballo se rechazó (sin cuartel).
  - El barco llegó al tercer día y los animales pasearon en la granja.
  - En un día salieron huevos, leche y vellón.
- **Falta:** alimentarlos en invierno (Farthest Frontier) y que el mercader de paso a veces traiga animales.

### Partida emulada 1: la aldea se murió de hambre el día 24 (2 de diciembre)
- **El pedido:** "¿ya jugaste una partida entera probando todo?". No: hasta ahora se probaba pieza por pieza.
- **El jugador emulado** (`tools/sondas/partida_emulada.gd`) juega con las reglas del jugador:
  - planos que hay que construir, en lugares válidos (`BuildPlacement._validate_position`), y parcelas de casa;
  - un orden de obra razonable, sin más de dos obras abiertas;
  - las decisiones, respondidas con la primera opción;
  - velocidad ×8;
  - cada día anota en `/tmp/salmar_sondas/partida/registro.md` gente, vivienda, muertes, comida, recursos, desocupados, obras trabadas, FPS y avisos, y saca fotos de los días hito.
- **Resultado 1:** Game Over el día 24 (invierno), con un pico de 12 personas y 13 muertes. Sin errores de script y a unos 100 FPS.
  - Madera en 0 desde el día 5 y comida en 0 desde el día 10; el día 15 murieron 8.
  - **Tres trampas en las que cae también alguien que juega por primera vez:**
    1. **El leñador y el recolector, pegados al campamento:** en el claro no hay árboles ni bayas. El juego solo decía "reubica el área de trabajo" (108 y 119 veces).
    2. **La granja nunca sembró:** nadie eligió cultivo ("Selecciona un cultivo", 50 veces).
    3. **10 de 12 desocupados:** cada oficio arranca con un trabajador y el cupo se sube a mano.
  - Los avisos de "No hay aldeanos disponibles" empezaron recién después de las muertes: la asignación anda (`tools/sondas/sonda_oficios.gd`).
- **Arreglos en el juego:**
  - **Área de trabajo que se muda sola** (`WorkerState._try_move_work_zone`, `_nearest_resource_far` en leñador y recolector):
    - si no queda nada en el área, una vez por día y por edificio, se mueve al recurso más cercano (hasta 60 m) y avisa a cuántos metros.
  - **Cultivo por defecto** (`CropDatabase.default_crop`, en `FarmerState`):
    - si nadie eligió, se siembra lo que se come directo (zanahoria, repollo, calabaza; el trigo, último) según la estación y las semillas;
    - avisa que se puede cambiar.
  - **Los desocupados se suman solos** (`JobFill`, cada 20 s de juego en `VillagerManager3D`):
    - con más de 2 adultos desocupados, se abre un lugar más en los oficios que lo admiten, primero los de comida;
    - quedan siempre 2 libres para construir y acarrear;
    - `set_max_workers(by_player)` marca el cupo que fija el jugador y ese no se toca.
  - **El jugador emulado:** pone el leñador junto a árboles y el recolector junto a arbustos, como haría una persona.
- **Pruebas:** `test_salmar_oficios.gd` (3).

### Partida emulada 2: Game Over el día 22, ahora por la prioridad de las obras (2 de diciembre)
- **Lo que mejoró:**
  - el leñador y el recolector rindieron: 111 de madera el día 4 contra 0 en la partida 1;
  - los cupos se abrieron solos.
- **Lo que salió:**
  - una choza con los materiales entregados quedó 10 días en "building" con gente desocupada;
  - la piedra bajó de 111 a 0 sin que se terminara nada.
- **La causa** (`tools/sondas/sonda_obras.gd`):
  - la historia pone el día 1 la obra de restauración del faro (`LighthouseSystem._place_restoration_site`: 60 de madera y 120 de piedra);
  - en `VillagerDecision` (prioridad 5) se buscaba primero una obra que necesitara materiales y recién después una que necesitara constructores;
  - con hasta 3 acarreadores por obra, el faro se llevaba a todos los desocupados.
  - No era la energía: quien duerme afuera también la recupera.
- **El arreglo:** primero se levanta lo que ya tiene los materiales; después se acarrea.
- **El jugador emulado:** no cuenta el faro de la historia entre sus dos obras abiertas.

### Partida emulada 3: 30 habitantes y el invierno los vació (2 de diciembre)
- **Lo que mejoró:**
  - la aldea llegó a 30 personas el día 21, a nivel Aldea;
  - tenía granja, pesca, cocina, granero, letrina y 5 casas;
  - lo de las obras quedó resuelto.
- **Lo que salió:** Game Over el día 27. En el invierno murieron 13 de hambre, 3 de hipotermia y 2 por causa desconocida.
  - El aviso de invierno llegó a tiempo ("faltan ~205 comidas, hay 50"), pero el jugador emulado no reaccionó.
  - **Del juego:**
    - siguieron llegando náufragos aunque la aldea no tenía reservas;
    - el minero no tenía depósitos en su zona (207 avisos) y no mudaba el área;
    - la granja se quedó en zanahoria sin semillas.
- **Arreglos:**
  - **Llegadas según la comida** (`SettlementSystem.arrivals_fed`, con tests):
    - llegan solo si hay comida guardada para 4, 5, 8 o 10 días por persona, según la estación;
    - si no, el bote sigue de largo y el juego lo avisa una vez por estación.
  - **El minero muda su área** al depósito de piedra más cercano (`MinerState._nearest_resource_far`).
  - **La granja cambia de cultivo** (`FarmInstance.crop_auto`, que se guarda):
    - si el cultivo lo eligió el granjero y se acabaron las semillas o no es su estación, pasa a otro;
    - lo que elige el jugador no se toca (`set_farm_crop(by_player)`).
  - **El jugador emulado:** en verano y otoño, si la comida no alcanza para una semana, suma otro oficio de comida.

### Partida emulada 4: la obra del faro se lleva a los acarreadores (2 de diciembre)
- **Lo que salió:**
  - la aldea quedó en 8 personas: los náufragos ya no llegan sin comida, como corresponde;
  - el almacén estuvo 18 días en "delivering" con 116 de madera y 80 de piedra en la aldea;
  - el invierno se llevó a 5 por hipotermia.
- **La causa** (`tools/sondas/sonda_acarreo.gd`, que sigue a los acarreadores hora por hora):
  - **El faro:**
    - la obra de restauración está a 85–100 m y algo más arriba;
    - pide 180 de materiales a 5 por viaje: decenas de viajes de varias horas;
    - como cualquier obra, admitía 3 acarreadores: con pocos desocupados eran todos, y lo demás no recibía nada.
  - **El acarreador que no llega:** una que iba y venía cerca de la cámara (LOD 0, con física) no se acercaba nunca. El control de atasco solo detectaba al que estaba quieto.
- **Arreglos:**
  - la obra del faro de la historia arranca con 1 acarreador (`site.max_builders = 1`), y el aviso dice que se pueden sumar más;
  - `ConstructionState._not_getting_closer`: el que no se acerca un metro a su meta en tres controles seguidos (30 s) deja el viaje (`_abandon_delivery`) y queda libre.
- **Pendiente:** el movimiento va en línea recta y esquiva el agua girando. Con lagos entre el aldeano y la meta puede ir y venir por la orilla. Usar el `NavigationAgent` que ya tiene cada aldeano es el arreglo de fondo, más grande.

### Partida emulada 5: sin granero no hay reservas (2 de diciembre)
- **Lo que salió:**
  - 8 personas hasta el invierno; Game Over el día 24 (4 de hambre, 3 de hipotermia);
  - la comida nunca pasó de 64;
  - dos pescadores a 110 m, en la costa, quedaron 16 días sin recibir nada;
  - los FPS cayeron a 12 el día 18 y a 18–24 desde el día 21. En la partida 3, el mismo invierno con 30 personas corría a 105.
- **Las causas:**
  - **Sin granero, el campamento guarda solo 60 de comida.**
    - El jugador emulado lo tenía 12.º en el orden y los pescadores trabados le ocupaban las obras.
    - En los primeros pasos, "juntá 150 de comida" iba antes que "construí un granero", y sin granero es imposible.
  - **Una obra a la que nadie llega** se seguía eligiendo: los acarreadores iban, no llegaban, volvían y la elegían otra vez.
- **Arreglos:**
  - **Primeros pasos:** el granero va antes que las reservas, y su texto explica lo de los 60 (con test).
  - **Obras sin camino:**
    - cuando tres acarreadores dejan una obra por no poder acercarse (`ConstructionState._mark_unreachable`), se saltea hasta el día siguiente (`get_site_needing_resources`);
    - se avisa una vez: "Nadie llega a la obra de…: movela o cancelala".
  - **El jugador emulado:**
    - el granero va después del almacén;
    - cancela la obra que en 4 días no recibió nada, como haría una persona;
    - el registro anota nodos, llamadas de dibujo, objetos en cuadro, lobos y pilas, para encontrar la caída de FPS.

### Partida emulada 6: el invierno mataba por frío aunque hubiera leña y casas (2 de diciembre)
- **Lo que salió:** entre el día 22 y el 24 murieron 6 de hipotermia, con 225 de madera, 74 de comida y lugar en casa para 20 (eran 8).
- **La causa** (`gdextension/src/villager_needs.cpp`):
  - en invierno, afuera y de día, el calor baja 0,8 por segundo de juego, y trabajar devuelve apenas 0,3;
  - a las ~6 horas de jornada llega a 0 y la salud cae 1,5 por segundo;
  - adentro (sentado o durmiendo en casa) se recupera ~4,5 por segundo con leña;
  - pero nadie volvía a calentarse: en todo el GDScript, el calor solo se miraba para el que no tiene casa.
- **El arreglo:** `WarmingState` (`should_seek`, con test).
  - En otoño e invierno, con menos de 40 de calor y casa, deja lo que hace y vuelve a casa.
  - Adentro cuenta como sentado bajo techo para el C++. Sale con 75, o a los 90 s de juego como mucho.
  - Lo dispara `Villager3D._check_schedule` (sección 2.5), después de la sed y el hambre críticas. Eso cubre también al que está lejos (LOD 2).
- **Sobre los FPS de las partidas emuladas:**
  - el mismo número de llamadas de dibujo (~790) daba 143 FPS un día y 22 otro;
  - la caída viene de correr a ×8 (480 pasos de física por segundo), no del dibujo;
  - para medir el juego a ×1 hace falta otra sonda.

### Para jugar sin manual: primeros pasos y controles (2 de diciembre)
- **Primeros pasos** (`FirstSteps.gd`, puro, y `FirstStepsPanel.gd`):
  - un pergamino arriba a la izquierda con las próximas 3 metas, con su porqué: leñador, comida, techo para todos, pozo, almacén, 150 de comida antes del invierno, granero, 20 habitantes y faro;
  - las tacha y avisa al cumplirlas, y cuando están todas muestra la meta del nivel siguiente;
  - se pliega y se guarda.
  - **Por qué:** antes la única meta visible era el nivel siguiente, escondida en el cartel del nombre.
  - **Pruebas:** `test_salmar_primeros_pasos.gd` (4).
- **Controles** (`ControlsPanel.gd`, F1):
  - los atajos estaban repartidos en seis scripts y no había dónde verlos;
  - al empezar, un aviso dice que existe.

## REINICIO DESDE CERO (rama `reinicio`, 2 de diciembre)

El usuario pidió rehacer el juego desde cero con calidad de producción, inspirado en Manor Lords y Farthest Frontier, y con buenos gráficos desde el inicio.
- **El juego viejo:** quedó en `main` (`0f9ae7e`) y en `legacy_reference/`, solo para consultar.
- **Lo que se conserva:** assets, el pipeline de Blender y las referencias.
- **Reglas y orden de los módulos:** `docs/ARQUITECTURA.md`.

### Módulo 1: base y mundo (2 de diciembre)
- **Núcleo (`src/core/`):**
  - `Clock` (clase `GameClock`): hora, día, estaciones de 7 días y velocidad con `Engine.time_scale`. Las horas de luz duran 20 s y las de noche 9 s; un día a ×1 son 370 s;
  - `Events`: bus de señales;
  - `Game`: el registro de lo vivo, en lugar de rutas de escena.
- **Isla** (`IslandGenerator` → `TerrainData`, pura y determinista por semilla): 1024 m con celdas de 2 m.
  - costa irregular con bahías, playas suaves y tramos de acantilado;
  - llanuras onduladas y colinas con crestas;
  - la colina del faro cerca de la costa, con la cima aplanada a 21 m;
  - el claro del campamento del lado opuesto, llano;
  - una plataforma submarina que baja a −9 m.
- **Terreno** (`TerrainView` + `shaders/terrain.gdshader`):
  - **Mallas:** trozos de 64 m sin costuras y colisión `HeightMapShape3D`. Esta forma solo escala parejo: paso `cell` y alturas divididas por `cell`.
  - **Colores:** pasto oliva con manchones a tres escalas y grano, tierra en manchas y pendientes medias, roca con estratos en las pendientes y arena seca y mojada.
  - **Relieve fino:** una normal perturbada con ruido, para que la luz rasante marque el pasto y la roca.
- **Mar** (`Water` + `shaders/water.gdshader`):
  - el color sale del espesor real del agua (profundidad de la escena detrás), celeste en la orilla y azul profundo lejos;
  - espuma de orilla con bandas que avanzan;
  - dos mapas de normales cruzados.
- **Cielo y luz** (`Atmosphere`):
  - el sol sale al este a las 6 y se pone a las 20, dorado al amanecer y al atardecer;
  - luna azul de noche, oscura pero legible;
  - niebla de distancia liviana;
  - SSAO, brillo, AgX y algo más de saturación;
  - la nieve del terreno sigue a la estación.
- **Cámara** (`RtsCamera`):
  - se mueve con WASD, gira con Q/E o el botón del medio y hace zoom con la rueda;
  - el ángulo va de 24° de cerca (a ras, como Manor Lords) a 64° de lejos;
  - sigue el relieve sin meterse bajo tierra, usa tiempo real y tiene tilt-shift según el zoom.
- **Vegetación** (`VegetationPlanner`, puro, → `VegetationView` y `GrassView`):
  - **Reparto:** bosques en manchones con claros, pinos en las alturas, robles en el llano y abedules en los bordes. Matas en el borde del bosque, helechos adentro, flores en manchones, rocas en las laderas y piedras y troncos de deriva en la playa.
  - **Lo que queda libre:** el claro del campamento, la cima del faro y las pendientes.
  - **Escala:** los modelos de árbol miden 2,5–4,7 m y se escalan ×2,1–3,0, a 8–12 m, como en el juego viejo.
  - **Pasto:** unas 170.000 matas de 5 hojas, con viento, que toman el color del terreno en la raíz. Ese color se calcula por vértice (por píxel bajaba a 37 FPS). Se ven hasta 80 m.
  - **Corrección de iluminación:** la normal del pasto apunta hacia arriba también en la cara de atrás. Con caras dobles, Godot la daba vuelta y las hojas se veían negras.
- **Navegación** (`NavBuilder`, `src/nav/`):
  - **Horneado:** teselas de 128 m en hilos aparte (0,6 s). Solo la tierra arriba del mar es caminable, y se recortan los troncos y las rocas.
  - **El error que salió con la sonda:** horneando solo la tesela, `border_size` se comía el borde hacia adentro y quedaban franjas de 6 m sin piso entre teselas. Los caminos se cortaban a los 100 m. Ahora se hornea la tesela más el borde.
  - **El orden de los vértices** es el mismo que el de la malla visible (con test). Al revés, el piso queda boca abajo.
  - **Resultado:** 11 de 11 caminos desde el campamento llegan, sin pisar agua, con un largo de 1,01–1,09 veces la recta.
- **Verificado:**
  - `tools/sondas/sonda_mundo.gd`: campamento a la mañana y a la tarde, colina del faro, costa, isla desde arriba y noche;
  - `sonda_navegacion.gd`: caminos dibujados; con `--debug-navigation`, el navmesh.
  - **Rendimiento:** de 72 a 96 FPS a 1600×900, y el mundo se arma en ~1,5 s.
- **Pruebas:** 19 (isla, reloj, vegetación, navegación).
- **Regla nueva de las sondas:**
  - con `-s`, el script se compila antes de que existan los autoloads;
  - si nombra un tipo del juego que los usa, esa clase queda rota toda la ejecución;
  - por eso las sondas usan variables sin tipo y `root.get_node("/root/Game")`.

## Lo que sigue

1. **Reinicio, módulo 7:** un aldeano que camina bien, con el navmesh y 100 a la vez (`docs/ARQUITECTURA.md`).
2. **Arte nuevo, todo en el estilo de `docs/referencias/`** (pedido del 1 de diciembre): personas, niños, ancianos, animales de granja y salvajes, vegetación, terreno y props. Las casas se conservan y se pulen. Ver `.claude/memoria/arte-nuevo.md`. El primer intento de gráficos sigue en `_pendiente_graficos/`.
2. Recompilar la GDExtension (traer godot-cpp) para cerrar lo que es C++: eficiencia por habilidad y estados que no cuentan como trabajo.
3. El nombre del proyecto en `project.godot` sigue siendo "Medieval Village 3D". Cambiarlo mueve la carpeta `user://` (partidas y ajustes), así que va con `config/use_custom_user_dir` y una migración.
