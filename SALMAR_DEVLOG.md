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

### Módulo 1, pulido: más que árboles y rocas (2 de diciembre, noche)
- **Piezas nuevas** (`tools/blender/salmar_suelo.py`, con `solo=a,b` para no rehacer las demás):
  - del bosque: tocón, tronco caído con musgo y hongos pardos y rojos;
  - de la costa y el prado: pasto de duna, pasto alto con espigas y alga varada;
  - de las cimas: brezo lila (dos tamaños);
  - el menhir.
- **Reparto** (`VegetationPlanner`):
  - **Bosque:** tocones, troncos caídos y hongos.
  - **Costa:** alga en la línea del agua y duna donde la arena sube al prado.
  - **Cimas ventosas** (capa de acantilado y altura): brezo y pasto alto, con un cuarto de los árboles. El suelo de bosque también se ralea ahí, en la colina del faro y sobre la arena.
  - **Pared del acantilado:** bloques grandes incrustados que rompen los triángulos de la grilla.
- **Hitos** (`LandmarkPlanner`, puro, → `LandmarksView`):
  - **La ruina del faro** en su colina.
  - **Un barco naufragado:** escorado en una playa (no al pie de un acantilado), sin vela ni mástil y con tablas alrededor.
  - **Dos círculos de nueve menhires:** uno caído y una piedra chata al centro, en llano, en lo alto y lejos del campamento.
  - **Zonas libres:** cada hito deja una zona sin vegetación y sin suelo de bosque. Los obstáculos de los hitos entran al navmesh.
- **Mar y acantilados:**
  - **El fondo:** lejos de la costa baja a −22 m y el agua toma ese espesor como tope. Antes se veía el borde cuadrado de los trozos del fondo que no se dibujan.
  - **Los acantilados son más a pique:** la caída va de d 0,92 a 0,942.
  - **La pared:** el ruido y el relieve fino se toman a lo largo de ella (antes se estiraban en vetas) y los estratos son bandas suaves.
- **Rendimiento:**
  - la vegetación va en trozos de 512/256 m, con 2 cortes de sombra y alcance de sombras según el zoom;
  - el terreno va en trozos de 128 m;
  - las llamadas de dibujo bajaron de 1.142 a 382 y el campamento sigue en ~90 FPS a 1600×900, porque lo caro es la GPU, no las llamadas.
- **Pruebas:** 29 (`test_hitos.gd` nuevo; vegetación con suelo de bosque, alga, duna y zonas libres). `sonda_mundo` suma las fotos 10 a 13: círculo, naufragio, ruina y borde del bosque.
- **El usuario mandó las referencias de cómo tiene que verse la fase 0**, low-poly facetado:
  - suelo y agua en triángulos grandes de color plano;
  - manchas oliva, verde claro y ocre;
  - cinta de espuma blanca dentada en la orilla;
  - acantilados de columnas de roca prismáticas;
  - arena cálida con una franja mojada marrón;
  - luz dorada baja, bruma y tilt-shift;
  - ruina clara con almenas rotas y galeón naufragado con vela rota y restos.
  - **Lo que sigue** es llevar el mundo a eso.

### Módulo 1: el estilo de las referencias (2 de diciembre, noche)
El usuario pidió que la fase 0 quede igual a sus referencias antes de avanzar.
- **Terreno facetado** (`TerrainView` + `TerrainPalette`, pura, con 3 tests):
  - **La malla:** triángulos de 6,4 m con los vértices corridos (sin grilla a la vista) y 0,35 m de relieve fino en la tierra, cada uno con su normal de cara y su color plano.
  - **El color de cada triángulo:** parejo por zona (oliva a verde claro según manchas grandes) y ocre neto donde el ruido seco es alto. Además, arena, franja mojada marrón, suelo oscuro de bosque, roca gris lila en las caras de acantilado (más de 30°) o en las paredes (más de 50°), y fondo arenoso bajo el agua.
  - **Colisión y navegación** siguen en la grilla fina de 2 m.
  - **El shader** quedó en nieve y sombras de nubes.
- **Mar facetado** (`Water`):
  - **La malla:** triángulos de 6,4 m cerca de la isla y cada vez más grandes afuera, con el color por la profundidad del fondo bajo cada uno (turquesa, teal, azul, azul hondo) en mosaico.
  - **El sombreado:** normal de cara con ondas en los vértices.
  - **La espuma:** sale de la **distancia a la costa** (transformada de distancia en dos pasadas sobre una grilla de 4 m, por vértice). Son dos cintas blancas: la pegada a la orilla, de 5 m, que sube y baja, y otra a 8,5 m que respira. Dentro de cada triángulo la distancia es lineal, así que el borde sale en zigzag por las facetas.
- **Acantilados:** columnas de roca prismáticas (`columna_roca_a/b/c`, 10 m, en `salmar_suelo.py`), estiradas desde 3 m bajo el agua hasta el borde de arriba y anchas para tapar la cara facetada de atrás.
- **Luz** (`Atmosphere`):
  - **Sol:** bajo todo el día (40° al mediodía) y cálido.
  - **Tonos:** ACES en vez de AgX (que dejaba todo lavado), con ambiente bajo, más color y contraste y brillo para los destellos.
  - **Bruma:** crema en el horizonte.
  - **Noche:** azul, con la luna más fuerte y el color apagado.
  - **Desenfoque:** más marcado, de diorama.
- **Color de las hojas y la roca:** se pisa al cargar los modelos (`VegetationView.FOLIAGE`), en oliva profundo, verde pino y gris lila. Con el sol nuevo, los tonos salvia de los `.glb` se quemaban.
- **Sin matitas de pasto:** el suelo limpio de las referencias. Quedan flores, pasto alto, duna y brezo.
- **Hitos nuevos** (`tools/blender/salmar_hitos.py`):
  - **`ruina_faro`:** torre de 16 lados por hiladas, punta escalonada con almenas y un mordisco, puerta, ventanas y bloques caídos. Las caras sueltas van con su orden de vértices, porque `recalc_face_normals` daba vuelta algunas.
  - **`naufragio`:** galeón con casco tablado, castillo de popa, mástil roto, vela rota y trinquete caído.
  - **Restos:** `barril`, `caja` y `tabla` alrededor del casco.
- **Verificado:**
  - `sonda_mundo` suma los encuadres 20 y 21, como las referencias;
  - `sonda_noche` hace las fotos 30 y 31;
  - hay una hoja en `docs/referencias/fase0_juego/`.
  - **Rendimiento:** 95–106 FPS a 1600×900. Sin las 176 mil matitas, el campamento subió.
- **Pruebas:** 32.
- **Falta para que quede igual:**
  - la noche, más azul y con estrellas;
  - brillos del sol en el agua;
  - la franja de bruma en el horizonte;
  - el galeón más entero y más arriba de la arena.

### Módulo 1: la noche, el mar lejano y el galeón (2 de diciembre, mañana)

Los cuatro faltantes de la pasada anterior, cada uno verificado con fotos (semilla 1234: las sondas toman la semilla con `-- semilla=N`; sin ella cada corrida es otra isla y las fotos no se comparan).

- **La cámara no mostraba nunca el cielo.** Con FOV 45 e inclinación mínima de 24°, el borde de arriba quedaba 1,5° bajo el horizonte: no había dónde ver estrellas ni bruma.
  - `PITCH_NEAR` pasó a 13°: acercándose aparece el horizonte, como en Manor Lords.
  - Con el zoom de juego (60 o más) se sigue viendo solo la isla.
  - `RtsCamera.sky_above_horizon(zoom)` lo fija con un test.
- **Noche azul** (`NightGrade`, pura, con tests):
  - **Por qué no alcanzaba con más luz:** la noche salía verde porque el pasto casi no refleja azul (0,20 sRGB ≈ 0,03 lineal), y ninguna luna lo vuelve azul.
  - **Cómo se resolvió:** como la "noche americana" del cine, con un LUT 3D en `adjustment_color_correction`, que actúa después del tonemap:
    - la luminancia se reparte en azul sobre un piso azul marino;
    - se conserva un poco del color propio, para que bosque, pasto y arena se distingan;
    - las luces fuertes y saturadas, como ventanas y fuego, siguen cálidas.
  - **El umbral de "luz":** con un umbral bajo, la arena ocre a la luz de la luna quedaba parda. Hay un test para eso.
  - **Los LUT:** se arman 16 de antemano, de 17³ cada uno, y la hora elige cuál usar. El Environment no tiene "fuerza" de LUT.
  - **La luna:** más neutra y más fuerte (1,5). El azul lo pone el LUT; con la luna azul y débil, la isla de noche se veía negra.
- **Estrellas:**
  - Son un panorama equirectangular (`NightGrade.star_image`) en `sky_cover`: unas 2.600 repartidas parejo por la esfera, un tercio en la franja de la galaxia, con tinte azul o cálido.
  - Se apagan solo en los últimos grados, donde está la bruma.
  - Aparecen pasado el crepúsculo (`light_at().stars`).
- **El mar lejano ya no es leche ni gris** (`water.gdshader`):
  - **`SPECULAR` de 0,55 a 0,18.** Godot escala el reflejo rasante con `50·f0` y `f0 = 0,16·SPECULAR²`. Con 0,55, el mar reflejaba el cielo crema casi entero.
  - **`fog_disabled` en el agua.** La niebla crema sobre el azul profundo daba gris violeta, porque son casi complementarios.
  - **La bruma va en dos pasos, por el ángulo del rayo bajo el horizonte** (no por la distancia), así tiene el mismo grosor en pantalla. Primero el mar se aclara a celeste (`haze_deg` 9°) y después, pegado al horizonte, se vuelve el color del horizonte del cielo con su misma energía (`mist_deg` 2,2°). Se funde sin costura.
  - **El cielo debajo del horizonte** es la misma bruma (antes era 35 % más oscura y hacía una franja gris).
  - **`fog_sky_affect` de 0,5 a 0,2:** el cielo de arriba queda azul.
- **Destellos** del sol, y de la luna de noche:
  - Cada cara inclina su normal un poco al azar (UV.y) y se prende como emisión cuando refleja la luz hacia la cámara. El brillo es gradual y titila.
  - `Atmosphere` pasa la dirección, el color y la fuerza de la luz que manda a esa hora.
  - **El primer intento:** con corte seco y fuerza 3, desde arriba el mar se llenaba de triángulos blancos, como papelitos.
- **Galeón nuevo** (`salmar_hitos.py`):
  - **El barco:** 21 m de eslora, con:
    - un boquete en el costado de arriba que deja ver las costillas;
    - castillo de popa de dos pisos con ventanas y espejo inclinado (antes, desde atrás, era un cajón);
    - castillo de proa y portas;
    - el mayor roto con astillas, la verga y la vela rota;
    - la mesana tronchada y el trinquete caído.
  - **Dónde va** (`LandmarkPlanner`):
    - casi paralelo a la orilla, solo donde el casco entero cae sobre la arena (`hull_ground`);
    - tumbado 20–26°;
    - la quilla enterrada 0,8 m en el punto más bajo (antes iba 0,35 m bajo el suelo del centro y casi todo el casco quedaba enterrado).
  - **Alrededor:** tres obstáculos de navegación a lo largo de la quilla, y los restos desparramados fuera del casco.
- **Ajustes de color:**
  - arena mojada solo hasta 0,28 m (las playas planas se llenaban de manchas marrones);
  - columnas un tono más oscuras;
  - el ocre menos naranja.
- **Verificado:**
  - **`sonda_noche`:** fotos 30 a 34 (noche y atardecer desde el faro, el mar de noche y de día desde la orilla, destellos hacia el sol).
  - **Hoja:** `docs/referencias/fase0_juego/hoja_2dic_noche_mar.png`.
  - **Rendimiento:** 96–99 FPS a 1600×900, con todo.
  - **Pruebas:** 43; 31 scripts compilan.

### Módulo 1: el atardecer dorado y los pozos de mar encerrados (2 de diciembre, mañana)

- **Atardecer dorado** (`Atmosphere.light_at`, con tests):
  - **Cuándo es dorado:** la hora dorada empieza hacia las 18 (antes, a las 19). Con el corte en 0,38 duraba unos 20 s reales por día, y a las 18:36 se veía una tarde cualquiera.
  - **Colores:** el sol, naranja (1,0 / 0,56 / 0,28); el cielo, lila arriba y durazno en el horizonte; el sol, un 30 % más fuerte, porque la luz rasante dejaba el atardecer barroso.
  - **La noche azul (`NightGrade`)** entra recién con el sol abajo (`night` por elevación, de −0,12 a 0,02). Atada a `day`, empezaba con el sol a 15° y le pasaba azul encima al dorado. La luna y las estrellas siguen a la misma noche.
  - **Sombras frías:** el ambiente es mitad cielo y mitad un color frío por hora (`ambient_light_sky_contribution` 0,55), lila al atardecer. Con solo el cielo durazno, las sombras salían pardas.
- **Pozos de mar encerrados** (`IslandGenerator.fill_enclosed_sea`, con tests):
  - **El problema:** donde el tramo de acantilado y el de playa se cruzan, el ruido de la costa dejaba a veces un pozo cavado hasta `CLIFF_BASE` sin salida al mar. El agua lo llenaba y quedaba un charco con espuma rodeado de un anillo de columnas: con la semilla 1234, 540 m² a −5,5 m; con la 42, un charco de playa.
  - **Cómo se encuentran:** se recorre el mar desde el borde del mundo (`open_sea`). Lo que queda bajo el agua sin conectar es un pozo, y un *priority-flood* local (de la celda más baja a la más alta hasta tocar el mar) da su extensión.
  - **Cómo se arreglan:** se **deshace lo que la costa hundió**. Cada celda vuelve a la altura que tendría si no fuera costa (`inland`, que se guarda en el bucle principal), y también las paredes hundidas alrededor (hasta 6 celdas, sin tocar el mar abierto).
  - **Lo que no funcionó:**
    - **Rellenar hasta el nivel de desborde:** dejaba un cráter con paredes de 10 m y una arboleda adentro. En la semilla 42, además, aplanaba toda una hondonada de 60 × 30 m.
    - **Limitar el ruido `d` a la franja conectada al mar:** no sirve, porque el pozo sí está conectado por `d`; lo cierra un tramo de playa más alto.
  - **El test del foso:** fija que, al subir el fondo, las paredes no queden más bajas.
- **Alga en matas** de 2–3 sobre la línea de marea: de a una, en la isla chica de prueba quedaban pocas.
- **Luna:** se dejó como está. Está fija a 38°, la cámara muestra hasta ~9° de cielo y las referencias no la piden.
- **Verificado:**
  - fotos 31 y 35 (atardecer) en `sonda_noche`;
  - la costa (`04`) ya no cae en el anillo;
  - hoja `docs/referencias/fase0_juego/hoja_2dic_atardecer_costa.png`.
  - **Pruebas:** 48; 31 scripts compilan.
  - **Rendimiento:** 85–117 FPS.
  - **Costo del arreglo:** la isla tarda ~480 ms en generarse (antes ~330); la diferencia es el arreglo de los pozos.

### Módulo 1: pradera con pasto, viento y líneas de viento (2 de diciembre, tarde)

El usuario mandó tres referencias nuevas, que quedaron guardadas en `docs/referencias/fase0/`: `pradera_viento.jpg`, `lago_arroyo.jpg` y `lluvia.jpg`. Esta pasada es la primera; la comparación está en `docs/referencias/fase0_juego/comparacion_pradera.png`, hecha con `sonda_referencias.gd`, que elige el lugar sin azar.

- **Matas de pasto** (`GrassView` + `grass.gdshader`, `VegetationPlanner.grass_plan`):
  - **La mata:** un manojo de 26 hojas anchas y curvas que se abren hacia afuera, de 3 triángulos cada una; las de afuera, más bajas.
  - **El reparto:** en manchones (una mata cada ~1,2 m² dentro, casi nada fuera), sin arena, roca, bosque ni zonas libres; ~94 mil en la isla.
  - **El color:** cada mata lleva el de la faceta donde nace (`TerrainPalette.ground_color` con el mismo ruido que el terreno, `TerrainPalette.noises`) por `INSTANCE_CUSTOM`: oliva en el pasto, dorado en las manchas secas.
  - **Las hojas se iluminan como el suelo plano**, con un facetado leve según miren o no al sol. Con su propia normal salían más oscuras y azuladas que el suelo, al revés que en la referencia.
  - **Contraluz dorado en las puntas** (`sun_glow`, lo pone `Atmosphere`; de noche, 0).
  - **Sombras de nubes y nieve**, como el terreno.
- **Viento** (`Atmosphere.wind_at`, puro, con tests):
  - **Cómo sopla:** brisa de 0,12 con ráfagas de 0,04 a 0,34, y la dirección gira ±25° alrededor del oeste.
  - **Cómo llega a los shaders:** por los uniformes globales `global_wind_strength` y `global_wind_dir`.
  - **En el pasto:** se inclina (peinado) y las ráfagas lo cruzan como una onda.
  - **En árboles y plantas:** `foliage.gdshader`; `VegetationView` pasa sus materiales a ese shader con un viento por especie (`WIND`): el pie queda quieto y la copa se balancea.
  - **Verificado** con `tools/sondas/diferencia.py`: dos fotos con 3 s de diferencia, y se mueve el 16,5 % de la imagen.
- **Líneas de viento** (`WindStreaks` + `wind_streak.gdshader`):
  - **Por qué:** el usuario prefirió trazos blancos ondulados "tenues y de vez en cuando" a las hojas en partículas, que se veían como polvo dorado sobre el mar. Las partículas se borraron.
  - **Cómo son:** una cinta que el shader ondula y gira hacia la cámara; una franja corre por ella (aparece la punta, se dibuja, se borra la cola).
  - **Cuántas y cuándo:** hay 6 en total; sale una cada 0,7–3,2 s según el viento; de noche casi no se ven y con el zoom de lejos no salen.
- **Flores:** grupitos de margaritas (`daisies` en `salmar_suelo.py`: pétalos sueltos y centro amarillo, cabezas de 13 cm), blancas, amarillas y rosadas mezcladas. Antes las corolas medían 3 cm y de lejos solo se veía el cojín de hojas.
- **Menos de lo que sobraba:** la mitad de brezo (de lejos eran bultos rosados) y pocas espigas de `pasto_alto` (se veían como palitos amarillos).
- **Pinos oliva**, como la referencia.
- **Rendimiento:**
  - **El fundido por distancia (`FADE_SELF`) era el costo escondido:** dibuja cada trozo de la franja de transición como transparente. Con el pasto en dos niveles de detalle (26 hojas hasta 45 m, 9 hasta 100 m) bajaba de 103 a 61 FPS. Sin fundido el pasto cuesta ~6 FPS: 100 contra 107.
  - **El viento en el espacio de la malla** va con la transpuesta y no con `inverse()` por vértice.
- **Herramientas:**
  - `hoja.py` escala las fotos al tamaño de la primera (para poner las referencias al lado);
  - `sonda_referencias.gd` hace las fotos 40–43.
- **Pruebas:** 53; 34 scripts compilan.
- **Pendiente:** el lago (`lago_arroyo.jpg`) y la lluvia (`lluvia.jpg`).

### Módulo 1: la tormenta (2 de diciembre, tarde)

Referencia `docs/referencias/fase0/lluvia.jpg`, con la vista del jugador. La comparación está en `docs/referencias/fase0_juego/comparacion_lluvia.png` (`sonda_referencias`, fotos 44 a 46).

- **El clima en `Atmosphere`:**
  - **Las dos variables:** `rain` (0 … 1) sigue a `rain_target` en 18 s; `wetness` sigue a la lluvia, se moja en 20 s y se seca en 90.
  - **Cómo llegan a los shaders:** por los uniformes globales nuevos `global_rain` y `global_wetness` (`project.godot`).
  - **Cómo se prende:** `set_rain(r, instant)` y `toggle_storm()`. **F7 prende y apaga la tormenta en el juego** (`main.gd`), mientras no haya clima propio.
  - **El viento** sopla hasta 2,6 veces más fuerte (tope 0,7): el pasto se acuesta y los árboles se doblan.
- **La luz** (`Atmosphere.storm_mix`, puro, con tests):
  - sin sol directo (×0,18): sombras apenas;
  - cielo gris medio que conserva el brillo de la hora (de noche sigue oscuro);
  - ambiente frío y parejo;
  - color −22 %, contraste 1,03;
  - niebla más espesa (+0,0016), que pesa a lo lejos;
  - sin destellos ni estrellas.
  - **El primer intento:** con +0,0045 de niebla, más ambiente y el gris claro del horizonte, todo quedaba lavado en blanco. En la referencia el suelo cercano sigue oscuro.
- **La lluvia** (`RainView`, GPUParticles3D):
  - 7.000 trazos de 1,5 m, dos cintas cruzadas, claros y semitransparentes;
  - alineados con la caída (inclinados por el viento);
  - en una caja sobre el pivote de la cámara que crece con el zoom;
  - la cantidad sigue a `rain` (`amount_ratio`).
- **Lo mojado:**
  - **El terreno:** más oscuro y con brillo, y charcos en las caras planas donde el ruido es alto (casi negros, espejados).
  - **El pasto y las hojas:** más oscuros.
  - **Las rocas:** `VegetationView.set_wetness` (materiales estándar, que no leen uniformes globales), con la señal `wetness_changed`.
- **Mar de tormenta** (`water.gdshader`):
  - gris verdoso;
  - olas 2,8 veces más altas;
  - anillos de gotas cerca de la cámara;
  - su propia niebla de lluvia (el agua no usa la del motor).
  - **La espuma es un encaje que sale del ruido `foam_noise`**, ancho junto a la costa y más ralo hacia afuera. Hecha por caras daba triángulos blancos gigantes, porque mar adentro las caras miden hasta 90 m.
- **Rendimiento:** 106 → 99 FPS con la tormenta.
- **Pruebas:** 54; 35 scripts compilan.
- **Falta:**
  - un clima propio (frentes de lluvia que llegan del oeste, según el GDD);
  - relámpagos;
  - el sonido.

### Módulo 1: lagos de agua dulce y la tormenta pulida (2 de diciembre, noche)

El usuario pidió lagos "que no sean los mismos círculos feos, con formas y bonitos", con la referencia `lago_arroyo.jpg`, y pulir más la tormenta. Comparaciones: `docs/referencias/fase0_juego/comparacion_lago.png` y `comparacion_lluvia.png` (`sonda_referencias`, fotos 47 a 50).

- **Lagos** (`LakePlanner`, puro, con 6 tests):
  - **Dónde:** de uno a tres por isla, en hondonadas parejas de tierra adentro (la diferencia de altura del borde, como mucho 7 m), lejos del campamento, del faro y del mar.
  - **La forma**, cada lago con su semilla:
    - un borde que ondula con ruido periódico en el ángulo (bahías y puntas);
    - estiramiento con giro;
    - curvatura (medialuna o riñón);
    - a veces un islote, que se levanta como montículo.
  - **El nivel del agua** es el punto más bajo del borde exterior de la orilla, y la orilla baja en rampa suave hasta el agua (nunca por debajo). Al nivel se llegó en tres intentos:
    1. con el cuarto más bajo del borde había que levantar bordos de varios metros, pintados de roca lila;
    2. sin rampa, el lado alto caía a pique;
    3. con el nivel tan bajo, el fondo quedaba bajo el mar y el plano del mar asomaba en el medio con su espuma. Ahora un lago queda a 1,5 m o más sobre el mar y su fondo nunca baja del mar.
  - **Las capas de `TerrainData`:**
    - `water_level`: el nivel del agua sobre cada vértice, del mar o del lago;
    - `lake`: el lago y su orilla.
    - `is_water`, `is_lake` y `water_level_at` las usan, y **la navegación no pisa los lagos**.
- **El agua de los lagos** (`LakeView` + `lake.gdshader`):
  - facetada, quieta, verde azulada, más oscura en lo hondo;
  - un reflejo del cielo que crece con la mirada rasante;
  - con lluvia, anillos de gotas y un gris que no llega a pálido.
  - **El orden de los vértices** tiene que ser horario visto desde arriba, como el terreno: al revés, Godot descartaba el agua y el lago parecía suelo. Hay un test para eso.
- **Orilla:**
  - fondo verde pardo y anillo de barro oscuro (`TerrainPalette`, `LAKE_BED` y `MUD`);
  - juncos con totoras, que el viento mece;
  - nenúfares con flor, flotando solo sobre agua de lago;
  - un muelle de tablas por lago, en la orilla de afuera que mira al campamento (`jetty_xf`). Los tres modelos salen de `salmar_suelo.py`.
  - Ni árboles ni pasto en el agua ni en el barro.
- **Más tormenta:**
  - **Relámpagos** (`Atmosphere.lightning_flash`, puro): golpe y segundo parpadeo, cada 7–22 s con tormenta fuerte. Aclaran la luz ambiente y el cielo.
  - **Nubes** que corren 3,5 veces más rápido y sombras más oscuras.
  - **Charcos con anillos de gotas.**
  - **Suelo mojado pardo oliva**, como la referencia, en vez de verde oscuro.
  - **Neblina baja (`fog_height`) solo sobre el mar:** a 6 m de altura cubría los lagos y la costa como leche.
- **Otros:**
  - **El detector de pozos de mar encerrados** ya no cuenta como mar el fondo de un lago.
  - **El alga** queda siempre en la línea del agua.
- **Rendimiento:** 107 FPS sin lluvia y 101 con lluvia.
- **Pruebas:** 62; 38 scripts compilan.

### Módulo 1: pasada de pulido con todas las fotos (2 de diciembre, noche)

El usuario pidió no sumar nada y pulir lo que hay. Se miraron todas las fotos de `sonda_mundo`, `sonda_noche` y `sonda_referencias`, y se corrigió lo que peor se veía. La hoja final está en `docs/referencias/fase0_juego/hoja_2dic_pulido.png`.

- **El prado del campamento era un verde lima parejo.**
  - Pasto más oliva y amarillento: `GRASS_LIGHT` 0,53/0,58/0,27 y `GRASS_OLIVE` 0,41/0,47/0,21.
  - Saturación de día 1,07 (antes 1,12).
- **El ocre** de frente al sol se veía naranja (0,71/0,57/0,35) y **la arena** tiraba a damasco (crema 0,90/0,83/0,66).
- **Las columnas del acantilado** salían violeta de cerca: ahora son gris con un toque lila.
- **El brezo** ya no es violeta saturado (de lejos eran bultos): es lila suave.
- **El lago:**
  - refleja el azul de arriba del cielo y menos (de costado salía celeste pálido);
  - el barro va solo en la orilla tendida (menos de 26°): en una cara empinada quedaba una pared marrón.
- **El pasto de noche:** las puntas ya no se aclaran (con la corrección azul parecían nieve).
- **Los destellos del agua** solo aparecen a más de ~45–110 m de la cámara: de cerca una cara mide metros y salía un triángulo blanco enorme.
- **El atardecer:** la exposición sube con la hora dorada (+0,12); desde arriba quedaba barroso.
- **Pruebas:** 62; 38 scripts compilan.

### Módulo 1: pulido de situaciones (2 de diciembre, noche)

Se revisaron las situaciones que las sondas de siempre no cubrían: tormenta de noche, invierno, amanecer, la isla entera y atardecer con lluvia. La hoja está en `docs/referencias/fase0_juego/hoja_2dic_pulido2.png`.

- **La lluvia de noche** ya no es celeste brillante, que saturaba la imagen: los trazos se apagan con la noche (`RainView`, color de día → de noche).
- **Invierno** (uniforme global nuevo `global_snow`, lo pone `Atmosphere`):
  - nieve blanca azulada (#E7EEF2 del GDD) y un poco menos que blanca: quemaba a blanco parejo y se perdían las facetas;
  - las caras empinadas en pizarra mojada (#5D7C8C);
  - nieve sobre las copas y los pisos de los pinos, y el verde de las hojas apagado (`foliage.gdshader`);
  - el pasto tapado en la base, con las puntas asomando;
  - el mar más oscuro, hacia el mar de invierno (#173A4D);
  - un poco menos de exposición con nieve.
- **Amanecer y atardecer:**
  - para iluminar, el sol no baja de 8° (`SUN_MIN_LIGHT_ALT`): a 5° todo quedaba en la sombra de las lomas, pardo oscuro;
  - más luz de relleno y exposición en la hora dorada;
  - el sol dorado es amarillo y no naranja (1,0/0,67/0,38): naranja sobre el verde daba marrón. Con eso, la pradera a las 18:36 queda como la referencia.
- **Rendimiento:** 107 FPS sin lluvia, 101 con lluvia.
- **Pruebas:** 62; 38 scripts compilan.

### Módulo 1: menos charcos y nieve en manchones (2 de diciembre, noche)

El usuario: "¿por qué tantos charcos? se ve feo" y "mucha nieve en el suelo, todo se ve blanco y no es así". La hoja está en `docs/referencias/fase0_juego/hoja_2dic_charcos_nieve.png`.

- **Charcos:**
  - **Qué pasaba:** en un prado llano cubrían medio prado.
  - **Dónde van ahora:** solo en lo muy llano (normal.y > 0,985), donde coinciden un manchón chico (ruido a 36 m) y una zona baja del ruido grande (210 m).
  - **Cuándo:** recién con el suelo empapado (`wetness` > 0,55).
  - **Cuántos:** pocos y chicos.
- **Nieve:**
  - **En manchones** que crecen con el invierno, un poco más en lo alto, con pasto a la vista entre ellos.
  - **Por cara:** se decide en el centro de cada triángulo, que `TerrainView` pasa en UV2. Así los bordes siguen las facetas; una mancha redonda cortaba los triángulos.
  - **El pasto** usa la misma regla, evaluada en la raíz de cada mata.
  - **El pasto sin nieve se ve dormido** (entre oliva y pajizo): verde de primavera junto a la nieve no pegaba.
  - **Las copas**, apenas nevadas.
- **Pruebas:** 62.

### Módulo 1: las estaciones de a poco y el clima propio (2 de diciembre, noche)

El usuario: "la transición entre estaciones: que no aparezca el mapa lleno de nieve, que se note con la tormenta de nieve". La hoja del año está en `docs/referencias/fase0_juego/estaciones_ano.png`. Arriba, la pradera en primavera, verano y otoño. En el medio, la primera nevada empezando, a la mitad y el invierno ya asentado. Abajo, el bosque en flor, el bosque en otoño y el lago helado.

- **El calendario** (`Seasons.look`, puro):
  - cada rasgo sube y baja en rampas de días: la flor (mitad de la primavera), el pasto fresco, lo seco (fin de verano y otoño), el otoño de las hojas y el invierno;
  - el último día del invierno se deshiela: el día 1 de primavera ya está verde;
  - llega a los shaders por dos uniformes globales nuevos, `global_season` (vec4) y `global_bloom`.
- **El clima de cada día** (`WeatherPlanner`, puro y determinista por semilla):
  - probabilidad de que llegue un frente: 35 % en primavera, 22 % en verano, 45 % en otoño y 50 % en invierno;
  - cada frente tiene hora, duración (2,5 a 6,5 h) y fuerza, y entra y sale en una hora;
  - en invierno lo que cae es nieve;
  - el primer día del juego está despejado;
  - **el primer día del invierno nieva siempre**, de día y durante 5,5 a 7 h: el invierno entra con su tormenta.
  - `Atmosphere` sigue al frente del día. F7 fuerza una tormenta, o la corta, y otro F7 vuelve al clima automático.
- **La nieve se junta mientras cae** (`WeatherPlanner.snow_step`):
  - 4 horas de nevada fuerte cubren el suelo; se derrite en 7 h cuando el invierno se va, y más rápido con lluvia;
  - `Atmosphere` la sigue cuadro a cuadro con las horas de juego que pasaron;
  - si el reloj salta (cargar una partida, las sondas), `snow_at` repasa el invierno en pasos de 15 minutos;
  - en tiempo real (×5) la primera nevada cubre en unos 20 s, que a ×1 son unos 100 s.
- **En el suelo** (`season.gdshaderinc`, compartido por el terreno y el pasto):
  - mientras nieva, primero todo se blanquea apenas (`snow_dust`); sin eso aparecían triángulos blancos sueltos sobre el verde;
  - después la nieve se junta en manchones por cara, con dos tamaños de ruido: con uno solo grande quedaba media isla blanca y media pelada, partidas por una raya;
  - con nieve plena cubre alrededor de la mitad.
- **La nevada** (`SnowView`):
  - 6000 copos hexagonales de 15 cm, con el borde que se desvanece; el rombo de 22 cm parecía papel picado;
  - bajan despacio, con turbulencia y de costado con el viento;
  - la nevada tapa el sol algo menos que la lluvia (0,8) y blanquea la distancia.
- **El pasto según la estación:**
  - verde fresco en primavera (#7FBF6A), trigo a fin de verano (#C9B458), paja en otoño y dormido en invierno;
  - cada color es un tinte multiplicado por el brillo propio, así no se pierden las facetas;
  - el cambio llega primero a unos manchones y nunca entero a todos lados: con el campo parejo el otoño parecía un desierto;
  - la hojarasca naranja va en el suelo del bosque: el terreno pasa cuánto es bosque en el alfa del color, porque por el color solo las caras de pasto en sombra salían naranjas.
- **Los árboles** (`foliage.gdshader`, con `leaf`/`deciduous`/`herb`/`annual` por material desde `VegetationView`):
  - en primavera, hojas verde claro y uno de cada cuatro robles o abedules en flor rosada;
  - en otoño, cada árbol con su color (dorado, naranja #C8662E o rojizo) y a su tiempo;
  - en invierno, las hojas secas y grises y la nieve sobre las copas solo después de nevar;
  - el pino siempre verde, apagado en invierno;
  - las hierbas se secan a paja;
  - las flores y los nenúfares se achican en otoño, no están en invierno y vuelven en primavera.
- **El lago helado:**
  - se congela de a poco, desde la orilla baja hacia lo hondo;
  - hielo celeste, más oscuro sobre lo hondo, con grietas finas (Voronoi) y nieve junta contra la orilla;
  - sin olas ni anillos de gotas.
- **Rendimiento:** 92–95 FPS nevando, 100–105 sin nevar.
- **Pruebas:** 72 (10 nuevas en `test_estaciones.gd`); 42 scripts compilan. Sonda: `tools/sondas/sonda_estaciones.gd`.
- **Pendiente visto en las fotos:** al sol de la mañana, mirando hacia el este, los destellos del mar lejano salen como triángulos blancos grandes. No es de las estaciones.

### Módulo 1: pulido de las estaciones (2 de diciembre, noche)

Situaciones nuevas en fotos: lluvia de otoño y de primavera, noche nevada, invierno de cerca, amanecer de invierno, el lago helado de cerca y el atardecer de otoño. La hoja está en `docs/referencias/fase0_juego/hoja_2dic_estaciones_pulido.png`.

- **Hojas y pétalos que caen** (`LeafView`):
  - en otoño, hojas doradas, naranjas y rojizas; en primavera, pétalos rosados, y solo de los árboles en flor;
  - salen del borde de abajo de las copas cercanas a la cámara, cinco puntos por copa (de uno solo salían en racimo), y el viento las lleva;
  - con lluvia o nieve no se vuelan;
  - el azar de cada planta lo calcula la CPU (`VegetationView.plant_hash`) y viaja en el dato por instancia del MultiMesh. Así un árbol rosado suelta pétalos y uno verde no. Antes el shader lo sacaba con sin() de números grandes, que da distinto en cada GPU;
  - **son `CPUParticles3D`:** un `GPUParticles3D` costaba ~0,5 ms fijos por sí solo, aun oculto o con 100 partículas (88 → 84 FPS frente al bosque). Con 400 hojas en la CPU no se nota (88 → 89);
  - el color de la partícula llega lineal al shader: en sRGB salían casi blancas.
- **Nieve sobre lo quieto:**
  - rocas, columnas del acantilado, troncos caídos y el muelle pasan al shader de la vegetación, quietos, y juntan nieve arriba (`snow_hold` 0,9);
  - el pino la junta también en sus pisos inclinados, pero en algunas caras sí y en otras no: cada cara tiene su azar por la normal. Entero blanco parecía de yeso;
  - las rocas se mojan con el mismo shader: se fue el camino viejo de `set_wetness` con materiales estándar.
- **De noche la nieve se apaga un 30 %** (uniforme global nuevo `global_night`): con la luna era lo más brillante de la imagen, celeste eléctrico.
- **Los destellos del mar:** la cara encendida brilla en chispas chicas (un rombo por celda de 2,4 m) y ya no entera. Con el sol bajo se ve un camino de chispas y no triángulos blancos grandes. Muy lejos vuelve a brillar la cara entera, porque la celda ya mide menos que un píxel.
- **Rendimiento:** 94–101 FPS en las tres vistas fijas; frente al bosque en otoño, 88–89 con hojas.
- **Pruebas:** 74 (2 nuevas, de las hojas y los pétalos); 44 scripts compilan.

### Módulo 1: los climas del GDD, el sol de cada estación y la luna (2 de diciembre, noche)

El GDD nombra los climas: niebla matinal, lluvia, tormenta eléctrica, sequía, helada, nevada, vendaval y marea viva (luna llena). También dice que "la posición del sol depende de la estación". La hoja está en `docs/referencias/fase0_juego/hoja_2dic_clima.png`: niebla en la pradera y en el lago, helada, rayo, y el sol de verano contra el de invierno.

- **Tipos de frente** (`WeatherPlanner.front` ahora trae `kind`; `weather_at` devuelve `precip`, `gale` y `electric`):
  - **lluvia** (en invierno, nevada);
  - **tormenta** eléctrica: lluvia con rayos. Es la mitad de los frentes de verano; en invierno no hay;
  - **vendaval**: viento fuerte sin lluvia. Es el 35 % de los frentes de otoño. El viento sube hasta 0,75, las nubes corren y las líneas de viento salen más seguido.
  - Solo la tormenta eléctrica trae relámpagos (antes los traía toda lluvia fuerte). F7 sigue forzando una tormenta, con rayos.
- **Niebla matinal** (`mist_at`):
  - de madrugada, en lo bajo (niebla de altura hasta 5 m) y bruma de lejos, blanca y apenas teñida por la hora;
  - se levanta con el sol y se va a las 9:30;
  - más seguido en otoño (55 %), nunca los días que amanecen lloviendo;
  - **el primer día del juego siempre**: la isla aparece entre la neblina y se despeja en el primer medio minuto;
  - con 0,12 de densidad hasta 7 m el lago quedaba tapado, opaco como barro.
- **Helada** (`frost_at`):
  - las mañanas despejadas de la segunda mitad del otoño y del invierno;
  - escarcha blanca azulada en las puntas del pasto y apenas en el suelo plano (el bosque abriga);
  - se deshiela a las 10 y no aparece si llovió de noche;
  - uniforme global nuevo `global_frost`.
- **Rayos visibles** (`LightningView`):
  - una línea quebrada con dos a cuatro ramas, de la nube al suelo, delante de la cámara a 50–130 m;
  - dura lo que el destello (un golpe y un segundo parpadeo);
  - cada tramo es una cinta de frente a la cámara, aditiva y sin niebla;
  - el zigzag combina un desvío que se suma y un quiebre propio de cada tramo: con solo el desvío, de lejos se veía una barra recta, como un láser;
  - `Atmosphere` avisa con la señal `bolt_struck`.
- **El sol según la estación** (`Atmosphere.sun_max_alt`): sube a 48° a mitad del verano y a 32° a mitad del invierno. El invierno tiene sombras largas y azules.
- **La luna con fases** (`moon_phase`, `moon_light`):
  - un ciclo de 8 días y el juego empieza con luna llena;
  - con luna nueva la noche ilumina el 60 %, para que se siga leyendo;
  - el camino de chispas de la luna en el mar también sigue la fase;
  - el GDD ata la marea viva a la luna llena (fase 1).
- **Rendimiento:** 95–104 FPS en las tres vistas fijas.
- **Pruebas:** 81 (7 nuevas); 45 scripts compilan.
- **No hecho de la lista del GDD:** la sequía y el cielo físico con nubes visibles. La cámara mira casi siempre hacia abajo y el cielo apenas se ve.

### Módulo 1: el código ordenado, el panel de pruebas y la sequía (2 de diciembre, noche)

El usuario pidió dejar el módulo 1 bien hecho antes de pasar a los aldeanos: revisar que el código sea entendible y escalable, hacer las mejoras propuestas y borrar el código muerto.

- **El clima, separado del cielo:**
  - `WeatherState` (RefCounted, puro, con tests) tiene todo el estado del clima: lluvia, lo mojado, la nieve que cae y la del suelo, la niebla, la helada, el vendaval, la sequía, los rayos y el viento;
  - se puede forzar un clima (`force`, `settle`) y avisa por señales;
  - el nodo `Weather` lo avanza cada cuadro, lo registra en **`Game.weather`** (de ahí lo va a leer el juego: necesidades, tareas), pasa sus avisos a **`Events.weather_changed`** y **`Events.lightning_struck`** y publica los uniformes globales;
  - `Atmosphere` quedó solo con la luz, el cielo y la niebla: bajó de 437 a 298 líneas;
  - `WeatherFx` junta la lluvia, la nevada, las hojas, los rayos y las líneas de viento: `main.gd` arma un solo nodo.
  - Al separarlo apareció un error: la nevada pisaba la bruma lejana de la niebla matinal.
- **Código muerto borrado:** la señal `wetness_changed` y `set_wetness` con los materiales de roca (ahora las rocas usan el shader de la vegetación), `_snow_target`, `VegetationPlanner.SIZES` y `TerrainData.point`.
- **Documentado:** en `docs/ARQUITECTURA.md`, "El clima": las tres capas y la tabla de los 10 uniformes globales (qué es cada uno, quién lo escribe y quién lo lee).
- **Panel de pruebas (F8, `DebugPanel`):**
  - día con atajos a cada estación, hora y velocidad;
  - los 9 climas forzables más el automático, y "Rayo ahora";
  - los números del clima en vivo y los últimos cambios.
  - Pasa por las mismas vías que el juego (Clock, `Weather.force_now`, Events).
- **Sequía** (`WeatherPlanner.drought_at`, uniforme `global_drought`): en verano, después de 2 días sin lluvia, el pasto se agosta y a los 6 días queda paja ocre; la primera lluvia la corta. El GDD la nombra, y en los veranos secos un rayo podrá encender un incendio.
- **Fotos de referencia que avisan solas:**
  - `tools/sondas/regresion.sh` corre la sonda de estaciones y compara sus 14 fotos con la base de `tools/sondas/base/` (400 × 225) con `regresion.py` (Blender);
  - avisa REVISAR si cambió más del 6 % y deja la imagen de la diferencia;
  - `regresion.sh guardar` rehace la base después de un cambio buscado;
  - la primera corrida dio 0 para revisar (las nevadas cambian ~1 % por los copos).
- **Rendimiento:** 99–105 FPS en las tres vistas fijas.
- **Pruebas:** nuevas en `test_clima_estado.gd`, de la sequía y del panel.

### Módulo 1: la navegación sin avisos (2 de diciembre, noche)

Antes de los aldeanos, la malla de navegación tiene que estar limpia. Cada horneado dejaba 42 avisos de precisión y 4 de aristas, y uno de los 11 caminos de la sonda no llegaba.

- **Agente en la grilla:** radio 0,5 m y alto 1,75 m, múltiplos exactos de la celda (0,5 × 0,25). Con 0,4 y 1,7 Godot igual los redondeaba hacia arriba y avisaba 42 veces ("agent_radius is ceiled to cell_size").
- **Las aristas que chocaban** ("More than 2 edges tried to occupy the same map rasterization space"). El servidor junta las aristas de polígonos vecinos por su lugar; donde caen más de dos, las deja sin conectar. Se midieron con una sonda que rasteriza las aristas igual que el servidor. Había tres causas:
  - **la celda de juntar era de 0,5 m:** dos aristas distintas caían en la misma (151 lugares). Ahora `navigation/3d/merge_rasterizer_cell_scale = 0.01` da 5 mm;
  - **`edge_max_error` 1,3:** al simplificar, los contornos de regiones vecinas se cruzaban y quedaban triángulos encimados. Ahora es 1,0, lo que pide Godot para teselas;
  - **el detalle de alturas cada 3 m** dejaba triángulos torcidos en las laderas. Ahora va cada 6 m (`detail_sample_distance` 12 celdas): un 12 % menos de polígonos (33.003 → 29.190 en la semilla 1234).
- **Lo que no se probó del todo:** igual quedaban 0 a 2 lugares según la semilla, en la costa. Particionar por capas (`SAMPLE_PARTITION_LAYERS`) lo empeoró: de 5 a 11 lugares, y se descartó.
- **La limpieza (`NavBuilder.drop_overlaps`):** al terminar cada tesela se buscan las aristas con más de dos polígonos. De cada lado se queda el de más área; los demás (astillas de centímetros) se van. Es pura y con tests: `overlapping_polygons`, con el caso real de la semilla 99.
  - El log del mundo dice cuántos sacó. En la semilla 99 fueron 2; en la 1234 y la 7, ninguno.
- **El faro de la sonda:** el camino terminaba a 5,4 m porque el faro es la ruina, un obstáculo de 6 m. La sonda ahora camina hasta el borde (`map_get_closest_point`) y además cuenta lo que queda encimado.
- **Resultado:** semillas 1234, 7 y 99 sin un solo aviso de navegación. **11 de 11 caminos buenos** en las tres (proporción 1,03–1,14, ningún punto mojado). Horneado: 1,34 s en hilos (antes 1,2 s; la limpieza suma ~0,1 s en el hilo principal, repartidos en las 42 teselas).
- **Para el módulo 7:** quien camine toma la altura del terreno, no la de la malla (con el detalle cada 6 m puede apartarse unos centímetros).
- **Pruebas:** 3 nuevas en `test_navegacion.gd` (95 en total). La regresión de fotos dio 0 de 14 para revisar.

### Módulo 1: el suelo, la fertilidad y el agua de pozo (2 de diciembre, noche)

Comparado con Manor Lords y Farthest Frontier, lo que le faltaba a esta fase era el suelo. Los dos tienen la fertilidad como un mapa del terreno: Farthest Frontier la muestra con la tecla F, para cultivos, frutales y pastoreo. Y los dos marcan dónde cavar un pozo (en Farthest Frontier, con la tecla I). Lo demás que tienen (yacimientos, fauna, sonido) es de otras fases.

- **`SoilPlanner`** (puro, con tests) arma tres capas al final de la isla:
  - **sal:** plena junto al mar y nada a 65 m. Es la de la historia: la sal que hundió el reino quema la costa. Un pozo con sal da agua salobre;
  - **agua de abajo:** alta en lo bajo, en las hondonadas y alrededor de los lagos; poca en lomas, cumbres y roca;
  - **fertilidad:** lo llano, bajo y húmedo es lo mejor (las vegas que bajan de las lomas); ladera, cumbre, roca y sal la bajan. Tiene manchones, para que no sea una regla que se lee de un vistazo.
  - Se calcula cada 4 m y se agranda a la grilla del terreno. Cuesta 0,23 s al armar la isla.
- **Cómo queda en la semilla 1234:**
  - el campamento cae en "Tierra buena (63 %) · agua cerca (56 %) · dulce";
  - el cerro del faro, en "Tierra pobre (17 %) · sin agua de pozo";
  - cerca de un tercio de la tierra es buena (31 %) y otro tercio pobre (34 %: la costa salada, que es un cuarto de la isla, las lomas y el faro); hay agua de pozo en buena parte del centro. En las semillas 7 y 99 sale parecido (buena 38 % y 29 %).
  - En las semillas 1234, 7 y 99 hay tierra buena y un pozo de agua dulce a menos de 200 m del campamento; una prueba lo exige.
- **Verlas (`SoilView`):** el panel F8 tiene una fila "Suelo" con Nada, Fertilidad y Agua de pozo. La capa pinta el terreno, por cara (facetada como el resto) y también el pasto. El agua salobre sale violeta. El panel dice además cómo es el suelo en el centro de la pantalla. Va por tres uniformes globales nuevos (ver `docs/ARQUITECTURA.md`, "El suelo").
- **Sin costo:** 120 FPS con la capa y sin ella. Con la capa apagada el juego se ve igual que antes: la regresión dio 0 de 14 para revisar, y las diferencias de 1–3 % son copos y sombras de nubes, porque la isla tarda 0,3 s más en armarse.
- **Lo que no es de esta fase:** que el cultivo gaste la tierra, la rotación y los pozos que se contaminan son del juego (economía, higiene). Las teclas de las capas, de la interfaz. La tecla F queda para el mapa de inundación del GDD.
- **Pruebas:** `test_suelo.gd` (11; 106 en total). Sonda `sonda_suelo.gd`: la isla desde arriba con cada capa, el campamento con cada capa y sin ninguna, y los FPS.

### Módulo 1: guardar y cargar, desde la base (2 de diciembre, noche)

Lo prometido el día del reinicio ("Base: reloj, eventos, guardado mínimo y pruebas") se había caído de la lista de `ARQUITECTURA.md`. Ahora está hecho entero, pensando en cada error que la auditoría encontró en el juego viejo.

- **El formato (`SaveGame`, puro):**
  - JSON legible con versión, un resumen para la lista de partidas ("Día 23 · Invierno (año 1) · 15:15 · semilla 1234") y una sección por sistema;
  - migraciones de a una versión por vez; una partida de un juego más nuevo no se carga;
  - cada lectura con tipo y valor por defecto: una sección vieja, incompleta o tocada a mano no rompe nada;
  - el estado del azar (64 bits) va como texto, porque JSON perdería los últimos dígitos.
- **El mundo no se guarda:** se guardan la semilla, la versión del generador (`IslandGenerator.VERSION`) y dos huellas, de la isla y de la vegetación. Si al cargar la isla sale distinta, avisa.
- **Los archivos (`SaveStore`):**
  - escribe a un temporal, lo relee, deja la partida anterior como `.bak` y recién ahí la reemplaza;
  - si la principal está dañada, carga el respaldo y avisa;
  - nombres de ranura seguros;
  - **carpetas separadas solas:** lo que corre con `-s` (sondas y pruebas) guarda en `user://salmar/sondas/`. Una sonda no puede pisar una partida tuya aunque se olvide, como pasó con el `slot_4` el 1 de diciembre. Las partidas del juego viejo (`user://saves/`) no se tocan.
- **Un solo camino de carga (`SaveFlow` + `main.gd`):** cargar recarga la escena, que se arma con la semilla guardada; ya armado todo, cada sistema toma lo suyo. Nada se carga en caliente ni con temporizadores: eso era lo que en el juego viejo cargaba antes de que el mundo existiera.
- **Lo que se guarda hoy:**
  - el reloj: día, hora y velocidad;
  - el clima: lo forzado, la lluvia, lo mojado, la nieve del suelo y la que cae, la niebla, la helada, el vendaval, la sequía, las ráfagas, la espera del próximo rayo y su azar;
  - la cámara.
  - El clima guarda además la hora de juego, para que el primer paso después de cargar no recalcule la nieve desde cero: es el mismo tipo de error que dejaba a los dormidos invisibles.
- **Teclas y autoguardado:** F5 guarda, F9 carga; el panel F8 tiene "Guardar" y "Cargar", y muestra el último aviso. El autoguardado va a su propia ranura, al empezar cada día, solo con el mundo listo y el reloj andando.
- **La regla para lo que viene** (`docs/ARQUITECTURA.md`, regla 10 y "Guardar y cargar"): cada sistema con estado nace con `save_state` / `load_state`, su prueba de ida y vuelta y su línea en la sonda. El aldeano va a nacer sabiendo guardarse.
- **Pruebas:** `test_guardado.gd`, 16 pruebas (122 en total):
  - el formato de ida y vuelta, partidas rotas, de otro juego o más nuevas, y migraciones en orden;
  - lecturas con valor por defecto, las huellas;
  - archivos, respaldo con la principal cortada a la mitad, nombres peligrosos y la lista de partidas;
  - las carpetas separadas, el reloj, el autoguardado;
  - y el clima: vuelve igual, el paso siguiente no lo recalcula y los rayos siguen el mismo azar.
- **Sonda `sonda_guardado.gd`, en el juego de verdad (17 comprobaciones, todas bien):**
  - guarda un día de invierno con nevada forzada, nieve en el suelo y la cámara en el faro; prueba F5;
  - carga recargando la escena y compara valor por valor: semilla, día, hora, pausa, clima, nieve, cámara;
  - la foto de antes y la de después difieren 0,07 de 255;
  - daña la partida a propósito y comprueba que carga el respaldo y avisa;
  - comprueba que la carpeta de partidas del jugador no se tocó.

### Módulo 1: la regla del tiempo y el agente de prueba (2 de diciembre, noche)

Lo que dejaron las partidas emuladas y la auditoría sobre la velocidad del juego, convertido en regla, con código que la cumple y una prueba en el juego. De paso quedó hecho el "agente de prueba" que pedía el módulo 6 y nunca se había hecho.

- **Primero, medir. El juego viejo se equivocaba:** creía que a ×8 corrían 480 pasos de física por segundo. En Godot 4.7.2 son 60 a cualquier velocidad; lo que crece es cada paso (0,083 s de juego a ×5). Lo que cuesta acelerar es que pasan más cosas por segundo real. Y la física con pasos grandes pierde precisión.
- **La regla** (`docs/ARQUITECTURA.md`, regla 11 y "El tiempo"):
  - un solo tiempo de juego (el `delta` de `_process`);
  - la gente y los animales sin física;
  - mover gastando distancia;
  - partir los cuadros largos;
  - lo lejano piensa menos, pero con todo el tiempo juntado;
  - lo que pasa más seguido a ×5 va con presupuesto de tiempo por cuadro;
  - un bucle por tipo de entidad y MultiMesh.
- **Las piezas, puras y con tests:**
  - `SimStep.split` (pasos de hasta 0,25 s que suman exacto) y `SimStep.Lod` (piensa cada N cuadros, repartidos, sin perder tiempo);
  - `PathWalk` (caminar gastando distancia);
  - `PathQueue` (caminos con presupuesto de 2 ms por cuadro, en orden, sin duplicar pedidos).
- **Un error que encontró la sonda:** caminando a 600 m del origen, sumar un pedacito por cuadro acumulaba redondeo (los Vector3 son de 32 bits). 2.400 cuadros a ×1 terminaban 3 cm lejos de 460 cuadros a ×5. Ahora la posición se calcula desde la esquina del tramo y los metros andados en él: 0,0000 m de diferencia.
- **Otro que encontró la sonda:** cada camino cuesta 1,7–3,3 ms en la malla de la isla. Con un presupuesto de doce caminos por cuadro, el arranque de 100 hacía cuadros de 21 ms. Ahora el presupuesto es de tiempo.
- **El agente de prueba (`NavWalkers`):** 100 caminantes sin física, en un bucle, dibujados con un MultiMesh. Es la base del aldeano.
- **Sonda `sonda_tiempo.gd`, con 100 caminantes:**
  - **mismo resultado:** 20 s de juego a ×1 (2.816 cuadros), a ×5 (559) y a ×5 pensando cada 4 terminan en el mismo lugar (0,0000 m);
  - **costo:** 144 FPS con ellos y 154 sin ellos; el bucle, 0,9 ms por cuadro; el peor cuadro, 4,8 ms; a ×5, 57 llegadas y 7 caminos por segundo sin trabar nada;
  - nadie pisó el agua en 230.000 muestras, y siguen 60 pasos de física por segundo real a ×1 y a ×5.
- **Para el módulo 7:** el costo grande son los caminos (hasta 3,3 ms cada uno). Con 300 aldeanos a ×5 conviene acortarlos o reusarlos; el presupuesto ya evita los tirones.
- **Pruebas:** `test_tiempo.gd`, 8 (130 en total).

### Módulo 7, paso 7.1: los ocho náufragos (2 de diciembre, noche)

Primer paso de la hoja de ruta de la gente (`docs/ALDEANOS.md`, aprobada hoy con las decisiones A, B y C: trabajo por persona, un año de juego son 5 años de vida, los cupos se llenan solos).
- **La persona es datos (`Person`), no un nodo:** identidad, edad, rasgos, contextura, posición, el plan con el paso en que va y el porqué de su última decisión. Ya tiene su lugar lo que llega después (necesidades, puesto, recuerdos, vínculos), así la forma de los datos no cambia.
- **El registro (`People`):** ids estables que nunca se reusan; se guarda en la sección `gente`.
- **Los ocho del naufragio:** Ilda Corvo (61, cartógrafa), Teodric Vane (46, contramaestre) y Nerea (9), más cinco que salen de la semilla con los nombres valdoreses del juego viejo y dos rasgos cada uno. Los rasgos son diez, con su forma masculina y femenina; lo que hacen entra en el paso 8.
- **Decide y hace (`Decider` y `Plan`, puros):** puntúa sus opciones y guarda el porqué. Hoy hay dos opciones (pasear de día, el campamento de noche; los sociables también un rato de día), hasta que lleguen las necesidades. El plan es una lista de pasos que se guarda a mitad de camino.
- **Un bucle (`PeopleSim`), con la regla del tiempo:** caminos con presupuesto, caminar gastando distancia, y lo lejano piensa cada 8 cuadros con todo el tiempo juntado. Cambiar el plan de alguien desde afuera pasa por `interrupt`, que limpia lo que estaba haciendo.
- **El dibujo (`PeopleView`), mínimo hasta el paso 7.2:** el modelo de bloques de su edad y sexo (chico, adulto o anciano), caminando o quieto con el paso acompasado a la velocidad, y su nombre con oficio y rasgos arriba cuando la cámara está cerca.
- **Tres errores que encontraron las sondas, arreglados:**
  - **Un camino viejo pegado a un plan nuevo:** al cambiar el plan, seguía andando el camino anterior, y un camino que llegaba tarde de la fila podía quedar pegado al plan nuevo. Ahora cada camino queda atado al plan y al paso que lo pidió (`_key`), y lo viejo se descarta.
  - **El mundo "listo" sin malla en el mapa:** Godot arma el mapa y las regiones en hilos aparte, y su primera iteración trae las regiones vacías. Los primeros 8 caminos volvían vacíos y nadie se movía. Ahora `world_ready` sale cuando el campamento tiene malla en el mapa (cuadro ~55 contra ~3). Las sondas viejas lo tapaban esperando 1,5 s.
  - **La sonda de guardado buscaba un texto que ya no existía** en el aviso del respaldo.
- **El jugador emulado (`tools/sondas/partida_emulada.gd`), mínimo:**
  - juega sin ventana a ×30 y anota cada día en `/tmp/salmar_sondas/reinicio/partida/registro.md`;
  - vigila: nadie en el agua, nadie más de 5 s sin nada que hacer, nadie fuera de la isla, todos los caminos llegan, autoguardado cada día;
  - 3 días en 34 s reales, sin fallas.
  - Cada paso le va a sumar lo que haría una persona.
- **Comprobado:**
  - `sonda_gente.gd`: los 8 con nombres sin repetir; todos se mueven y tienen algo que hacer; de noche, los 8 en el campamento; nadie en el agua en 23.000 muestras; 21 de 21 caminos llegan; 102 FPS; el bucle, 0,15 ms por cuadro.
  - `sonda_guardado.gd`: las 8 personas vuelven a 0,000 m de donde estaban y en el mismo paso de su plan.
  - Las sondas del tiempo y de las estaciones siguen bien.
- **Pruebas:** `test_gente.gd`, 12, entre ellas que lejos de la cámara terminan en el mismo lugar (1 cm) y que un camino viejo no se usa. Son 142 en total.

### Módulo 7, paso 7.2: la gente por distancia, y "caminan y retroceden" (2 de diciembre, noche)

- **Cómo se dibujan:**
  - **Cerca:** los 24 más cercanos a la cámara (a menos de 38 m) con esqueleto de verdad. Es lo que después lleva los pies sobre el terreno y las capas de cansancio y frío.
  - **Lejos:** un MultiMesh por modelo (chico, adulto o anciano, por sexo).
  - **Mismo tiempo de animación por persona en las dos capas:** al pasar de una a otra no salta la pose.
- **La textura de huesos (`BoneBake`), en vez de VAT:**
  - Los modelos de bloques tienen cada vértice pegado al 100 % a UN hueso, así que no hace falta guardar cada vértice en cada cuadro: alcanza con la matriz de cada hueso. Se hornea al cargar (0,9 ms por modelo).
  - Las 8 superficies van fundidas en una, con el color de su material en el vértice.
  - El shader (`people_far.gdshader`) mueve cada vértice con su hueso y tiñe pelo, piel y ropa por persona.
  - **Medido** con el juego en pausa, todos de cerca y todos de lejos: la misma foto (0,2 a 0,4 de 255 de diferencia; solo cambian los nombres, que van cerca).
- **Cada uno con su aspecto:** pelo (seis colores y canoso de grande), tono de piel y color de ropa de época. Es fijo desde que llega, se guarda y es igual de cerca que de lejos.
- **300 personas, medido una corrida detrás de otra:**
  - con capas, 101/103/107 FPS (cerca, media, lejos);
  - con esqueleto para todos, 90/82/71;
  - llamadas de dibujo, ~800 contra 2.200–4.900; CPU del dibujo, 0,4 ms contra 1,3–2,5.
  - Los números cambian entre corridas según lo que haga la máquina: una vez los esqueletos dieron 145. Esta Mac (Metal) no informa el tiempo de GPU.
  - Pendiente para Steam Deck: el MultiMesh no se recorta por persona, así que dibuja el doble de triángulos (sombras incluidas). Si hace falta, se parte por zonas.
- **Lo que vio el usuario: "caminan todo laggeados, caminan y se regresan".** Tres causas:
  1. **La animación de caminar traía el avance de la cadera** (Mixamo, *root motion*): 1,52 m por ciclo de 0,79 s. El cuerpo dibujado se adelantaba hasta 1,37 m de la persona y en cada paso volvía de golpe. `BoneBake.in_place` lo saca de la animación y deja el balanceo; ese avance da además la velocidad real del modelo (1,69 m/s a su escala, no los 1,56 estimados), así que el paso acompaña sin patinar. **Mis mediciones no lo vieron porque miraban la posición de la persona y no la del cuerpo dibujado:** lo encontraron las capturas cuadro por cuadro que sugirió el usuario (`sonda_cuadros.gd`). Ahora la cadera queda a 0,02 m.
  2. **Lejos de la cámara caminaban a tirones:** pensaban Y caminaban cada 8 cuadros (3,2 % de cuadros quietos y un salto). Ahora caminar avanza en todos los cuadros y solo pensar va cada 8; sigue terminando igual que de cerca.
  3. **El paseo iba y volvía:** cada paseo elegía un punto al azar alrededor del campamento, y entre el 21 % y el 83 % volvían por donde habían venido. Ahora sigue para adelante (±70°, nunca más de 115°) y cerca del borde dobla de a poco hacia el campamento (`Decider.stroll_target`). Medido: 0 de 40 vuelven.
- **Sondas nuevas:**
  - `sonda_multitud.gd`: 300 personas, FPS y tiempos de cada forma de dibujar;
  - `sonda_capas.gd`: cerca contra lejos, la misma foto;
  - `sonda_paso.gd`: tirones, saltos, cuerpo de espaldas y vueltas, más el dibujo de los recorridos desde arriba;
  - `sonda_cuadros.gd`: cuadro por cuadro, siguiendo a uno de costado.
- **Pruebas:** `test_dibujo_gente.gd` (7) y 2 nuevas en `test_gente.gd`; 151 en total.

### Módulo 7, pulido de la base (2 de diciembre, noche)

El usuario preguntó si los aldeanos estaban terminados. Revisado midiendo, no lo estaban. Pidió arreglarlo todo, una IA sólida, la barrita de vida al recibir daño como en Farthest Frontier y sacar los nombres de arriba.
- **Los pies, en el suelo que se ve:**
  - El terreno se dibuja facetado (triángulos de 6,4 m, vértices corridos y relieve fino), pero todo se apoyaba en la grilla lisa de 2 m. Medido contra las facetas: 15 cm de media, un tercio flotando y un tercio hundidos, hasta 5,5 m en los acantilados. Y no solo la gente: árboles, rocas, pasto, el muelle, la ruina del faro y el naufragio.
  - **Una primera medición dio "perfecto" y estaba mal:** el rayo chocaba contra la colisión, que era la grilla lisa.
  - Ahora `TerrainFacets` (puro, con tests) es la única verdad del suelo: de ella salen el dibujo, la colisión (los mismos triángulos) y `ground_height` / `ground_normal`, que usa todo lo que se apoya. Es la regla 12 de `ARQUITECTURA.md`.
  - Medido con un rayo contra la colisión nueva: 0,000 m. La regresión cambió 9 de 14 fotos porque la cámara también apoya en el suelo que se ve (todo el encuadre se corrió unos centímetros); revisadas y guardadas como base nueva.
- **Caminos 18 veces más baratos:**
  - Godot recorre la malla entera (29.000 polígonos) para ubicar inicio y destino; yo encima pedía antes el punto más cercano (otra vuelta entera).
  - `NavBuilder.find_path` consulta solo las teselas entre los dos (el mismo camino, 25 veces más rápido) y, si no llega, la malla entera.
  - Con 300 a ×5: 0,10 ms por camino (antes 1,77), la fila espera como mucho 7 cuadros (antes 140, unos 6 s de juego parados) y la simulación bajó de 2,7 a 1,2 ms por cuadro.
- **Cada uno a su paso:** adulto 1,5 m/s, chico 1,3, anciano con bastón 1,1. El paso de la animación acompaña la velocidad de cada uno.
- **La vida, como en Farthest Frontier:**
  - `Person.health` (0–100), que se guarda.
  - `PeopleSim.hurt` / `die`: quien muere sale del registro, del bucle y del dibujo, avisa por `Events.person_died` (para la Crónica y el funeral, paso 11.5) y su id no se reusa.
  - La vida vuelve sola, despacio (4 por hora de juego), hasta que el paso 8 la ate a comer, abrigarse y la curandera.
  - **Barritas** (`HealthBars`, un MultiMesh mirando a la cámara): verde, amarilla y roja; por defecto solo sobre los heridos (el "normal" de Farthest Frontier, que cambia con F3), y F3 pasa a todos y a ninguna.
  - El panel F8 tiene "Herir a uno" y "Herir a todos" para probarlas.
- **Sin nombres arriba:** el nombre, los rasgos y el porqué van en la carta del aldeano (paso 8.1).
- **Una IA que no hace cosas raras:**
  - si el camino a un destino no llega (agua, un lugar encerrado), elige otro; después de 3 intentos va lo más cerca que puede y queda anotado;
  - al pasear o al quedarse en el campamento, nadie elige pararse a menos de 1,3 m de donde está o adonde va otro (`Decider.free_spot`). De noche, la menor distancia entre dos pasó de 1,41 a 1,57 m;
  - la regla del tiempo quedó escrita con su límite: para una persona sola lejos de la cámara el resultado es exacto; entre varias, quien piensa unos cuadros después ve a los demás en otro lugar y puede decidir distinto.
- **Comprobado:**
  - pasan las 163 pruebas, 13 nuevas en `test_base_aldeano.gd`;
  - las sondas de capas (0,04 de 255), paso, gente, vida (13 comprobaciones), guardado, tiempo y navegación (11 de 11) dan bien;
  - 300 a ~100 FPS, la partida emulada sin fallas, la regresión 0 de 14.
- **Lo que queda abierto y va en su paso:**
  - el esquive entre personas al cruzarse (hoy se atraviesan caminando, como bastante en Farthest Frontier y Manor Lords);
  - la animación de cargar (9.1);
  - medir el dibujo en Steam Deck.

## Módulo 8, paso 8.1: el campamento como Manor Lords y las necesidades (2–3 de diciembre)
El usuario no quiso la fogata ni la despensa: pidió que el inicio sea como Manor Lords, que el agua salga de un pozo, que haya muchas comidas y que la barrita de vida aparezca solo cuando ataca un enemigo. Se revisaron los dos juegos (`docs/ALDEANOS.md`, 5.1).
- **El campamento (`CampPlanner`, `CampView`; arte en `tools/blender/salmar_campamento.py`):**
  - tres carpas a dos aguas, de lona de vela con un remiendo, mirando al centro;
  - una pila por cada comida salvada del barco, sobre su lona: sacos de galleta, pescado salado tendido y colgado, hormas de queso, manzanas con un canasto. Se achican al comerlas y vacías desaparecen;
  - el pozo viejo de los Fareros (piedras sueltas, una caída, techito roto, balde), en el lugar del claro con más agua subterránea DULCE (la capa del módulo 1). El `well.glb` del juego viejo es un pozo construido: queda para cuando el jugador haga pozos (9.3);
  - todo es zona libre (sin árboles ni pasto) y obstáculo de la navegación.
- **150 raciones (`Stocks`):** galleta 50, pescado 40, queso 30, manzanas 30. Cada comida sacia distinto; el pescado salado da sed y las manzanas tienen agua. La ración se reserva al decidir, se saca al llegar y queda en la mano hasta comerla; si se interrumpe, vuelve a la pila. Cada uno elige la que menos comió (y si empatan, la de la pila más llena): la variedad suma ánimo.
- **Las necesidades (`Needs`):** comida, agua y descanso. Bajan con las horas (más caminando, menos durmiendo); sin comer o sin tomar se pierde vida, sin barrita; la vida vuelve solo comido y tomado, el doble durmiendo; cansado camina más lento.
- **Lo que deciden (`Decider`):** comer, tomar agua, dormir, pasear o quedarse en el campamento, cada uno con su curva. Comer da más ganas a la hora de comer; antes de acostarse toman agua; lo urgente corta lo que no importa.
- **Pasos nuevos:** agarrar de la pila (la animación entera, se agacha y se levanta), comer, tomar del pozo (sube el balde y toma) y dormir adentro de la carpa (no se ve). Mira la pila o el pozo mientras lo hace.
- **La carta del aldeano (`VillagerCard`):** clic sobre alguien: nombre, edad, lo que era, rasgos, cinco barras (comida, agua, descanso, vida, ánimo), qué hace y POR QUÉ (las tres opciones con su puntaje) y lo último que comió. Un anillo marca al elegido; "Seguir" lleva la cámara con él y el teclado lo corta; Esc o un clic en el vacío la cierran. Los íconos del juego viejo no se usaron: cada uno tiene otro estilo.
- **Lo que encontraron las sondas, una cosa por vez:**
  1. **El pozo a 68 m** (en el bosque): con una hora de día de 20 s, ir y volver costaba 4 horas de juego y casi nadie llegaba a dormir. Ahora va a 12–32 m, en el claro.
  2. **De noche todo dura el doble de horas** (la hora de noche es de 9 s): Teodric decidió cenar a las 19:58 y se acostó a las 02:45. Ahora se cena antes de que oscurezca, se acuestan a las 19:30, de noche solo comen o toman si los despertaría, y la hora de dormir corta los paseos. Quedó escrito en `ARQUITECTURA.md` ("El tiempo").
  3. **El madrugador se acostaba y se levantaba en el acto** entre las 5 y las 6 (91 vueltas en una noche): dormir y despertar usaban reglas distintas. Ahora es una sola (`Decider.rested`), con un test que recorre todas las horas, rasgos y cansancios.
  4. **Nerea fue por galleta y se paró en la lona del pescado:** el lugar de al lado la corría 1,8 m y las pilas están a 2,3. Ahora nunca más de 0,8 m de costado.
  5. **Las necesidades en cada cuadro costaban ~1 ms con 300 personas.** Se aplican cada 0,5 s de juego con el tiempo juntado (el total es el mismo): el bucle bajó de 2,19 a 1,40 ms.
  6. **La regresión movió árboles lejos del campamento:** los árboles salían de una sola secuencia de azar y cada zona libre corría todos los de después. Ahora cada celda tiene su azar (`VegetationPlanner.cell_seed`; regla 13). Esto re-sorteó el bosque una vez (misma densidad y especies; el azar medido parejo y sin parecido entre celdas vecinas) y la base de la regresión se guardó de nuevo.
- **Medido:**
  - un día a ×5: 2,1 comidas y 2,1 tragos por persona; en la carpa entre las 20 y las 21 (la noctámbula a las 23); a las 2, los 8 adentro; a las 8:30, los 8 afuera y descansados; 0 caminos sin llegar, nadie en el agua, ~91 FPS;
  - la partida emulada de 12 días: las raciones cuadran todos los días; lo salvado se acaba el día 10 y el hambre mata el día 12 (como estaba previsto: conseguir comida es el paso 9); nadie muere de sed;
  - avisos: al cambiar el día, si queda comida para menos de tres días y cuando se acaba;
  - el campamento cuesta 0,4 FPS. Con 300 personas, 77–80 FPS en esta corrida; medido en la misma corrida con y sin cada parte, la diferencia con los ~100 de antes es la máquina (el editor del usuario abierto), no el 8.1.
- **Comprobado:** 190 pruebas (27 nuevas en `test_campamento.gd` y una de vegetación); sondas `sonda_campamento.gd` (un día entero, fotos y cuadros de agarrar) y `sonda_carta.gd` (clic de verdad, seguir, cerrar); las de guardado (ahora con pilas, necesidades y lo que lleva en la mano), gente, vida y navegación dan bien; la regresión, 0 de 14 con la base nueva.
- **Queda para después, en su paso:** conseguir más comida (recolectar, cazar, pescar: 9.x), que se pudra con la lluvia (10), el calor con el clima (8.2) y comer sentado (hace falta algo donde sentarse).

## El jugador manda, y el paso 9.1: Cosechar (3 de diciembre, de madrugada)
El usuario marcó que me estaba yendo "muy allá": en Manor Lords y Farthest Frontier **el jugador le indica a la gente qué hacer**, y pidió investigar bien en internet cómo lo hacen. Lo investigado quedó en `docs/ALDEANOS.md` (sección 1, con fuentes):
- **En ninguno de los dos se le da una orden directa a un aldeano.** Se manda con cuatro herramientas: marcar recursos (la herramienta Cosechar de Farthest Frontier, tecla H, o la zona de trabajo de Manor Lords), poner obras, cupos con "+" y "−" en cada edificio, y prioridades.
- **La gente sola solo cuida lo suyo:** el que tiene hambre va a la comida más cercana, toma agua del pozo y vuelve a casa por leña. Eso del 8.1 estaba bien.
- **El que no tiene puesto no pasea:** es el peón disponible (acarrea, construye, junta lo marcado); sin nada que hacer, espera. **Yo los había hecho pasear solos: se sacó.** Ahora esperan en el claro del campamento.
- **La hoja de ruta cambió de orden:** primero lo que manda el jugador (9.1 cosechar, 9.2 obras, 9.3 puestos) y después la rutina y el clima (8.2).
- A su pregunta de los obstáculos: los caminos rodean todo lo fijo (troncos, rocas, carpas, pilas, el pozo, la ruina y el naufragio están recortados de la malla), no pisan el agua, y si un destino no se alcanza eligen otro (11 de 11 caminos de prueba llegan, 0 en el agua en 12 días emulados). Entre ellos todavía se atraviesan.

**El paso 9.1, la primera orden del jugador (como la herramienta Cosechar de Farthest Frontier):**
- **La herramienta (`HarvestTool`):** el botón "Cosechar (H)" o la tecla H; se arrastra un recuadro sobre árboles, rocas o matas de bayas y quedan marcados, con un ícono redondo encima (verde con un pino, gris con un bloque, rojo con bayas) que se ve aunque lo tape la copa. Mayús desmarca, un clic solo marca lo de abajo, clic derecho o Esc la apagan.
- **Lo cosechable (`Harvest`):** sale del reparto de la vegetación, con un id estable por semilla. Árboles y rocas desaparecen al cosecharlos (`VegetationView.hide_instance`); la mata de bayas queda y vuelve a dar a los 7 días, salvo en invierno. Se guarda en la sección "cosecha" (lo marcado, lo cosechado y cuándo vuelve cada mata).
- **Los peones** (adultos y ancianos; los chicos no trabajan) toman lo marcado más cercano, lo reservan al decidir (nadie va a lo de otro), van, trabajan **con el hacha o el pico en la mano** (talar, picar) o juntan bayas, y lo llevan a su pila: **el tronco y la piedra al hombro, la canasta en la mano.** Interrumpidos, lo que traen vuelve a la pila y la reserva se suelta.
- **Pilas nuevas** (`salmar_campamento.py`): troncos sobre travesaños con un hacha apoyada, piedras con un pico, canastas de bayas. Las de comida en un arco; troncos y piedras del otro lado del claro. Las bayas son comida: suman a la variedad.
- **Conservación:** lo que hay en las pilas + lo que está en las manos + lo comido = lo salvado + lo cosechado. Lo cosechado se cuenta al cosecharlo (no al dejarlo), así cierra aunque interrumpan al que lo trae.
- **Medido:**
  - con input de verdad (H y un recuadro arrastrado con el mouse sobre el borde del bosque, a 54 m del campamento): 11 marcados, los 11 talados, desaparecidos y en la pila al atardecer; 86 FPS;
  - 12 días emulados con el "jugador" marcando matas y árboles: nadie muere y la comida sube de 150 a 223 raciones (272 bayas juntadas). Sin marcar nada, como antes, se acaba el día 10;
  - el viaje bosque–pila (54 m, casi 2 horas de juego) es lo que más tarda: lo resuelve un almacén cerca del bosque (las obras, 9.2).
- **Comprobado:** 197 pruebas (10 nuevas en `test_cosecha.gd`); sonda `sonda_cosecha.gd`; las de campamento, carta, gente, vida y guardado (ahora con lo marcado y lo talado) dan bien; la regresión, 0 de 14.
- **Queda para después:** el tocón y el árbol que cae, Despejar (sacar también las matas), las bayas por estación con el balance del paso 11, y volver a hornear la malla donde se taló (hoy queda el hueco del tronco).

## El paso 9.2: las obras, empezando por el depósito (3 de diciembre, de madrugada)
- **Construir (`BuildTool`, tecla B o el botón "Depósito (B)"):** un fantasma del depósito sigue al mouse, verde donde se puede y rojo donde no (agua, pendiente, árboles o rocas encima, el campamento u otra obra); R lo gira; clic pone la obra.
- **La obra (`Sites`, sección "obras", guardada antes que las provisiones):** pide 4 troncos. Los peones los llevan de la pila más cercana, de a uno y reservados (nadie lleva de más), y con todo entregado la levantan entre tres como mucho, con un mazo en la mano. Interrumpido el que lleva un tronco, vuelve a la pila y la obra lo pide de nuevo.
- **Se ve (`SitesView`, arte en `salmar_campamento.py`):** estacas con una soga y tablas en el suelo; el material que llega, apilado al lado; el corral subiendo a medida que avanza; terminado, el depósito: un corral de troncos abierto adelante con un alero atrás y un tocón con un hacha.
- **El depósito terminado** trae sus pilas de troncos y piedras adentro (`Stocks.add_pile`, que al cargar vuelven a su depósito aunque se hayan terminado en otro orden) y su cerca se recorta de la malla (la de atrás y los costados; el frente queda abierto). **Lo cosechado va a la pila de su tipo más cercana:** un depósito junto al bosque ahorra el viaje de 54 m.
- **La malla se vuelve a hornear sola** donde algo cambia (`NavBuilder.remove_obstacles_at` / `add_obstacle`), solo en la tesela tocada y en otro hilo: donde se taló ahora se camina (0,08 m del centro del tronco) y la cerca se rodea.
- **Medido:** la sonda `sonda_obra.gd` con mouse de verdad (B, el fantasma, el clic): la obra se termina a media tarde, los 6 troncos cuadran (2 en la pila, 4 en la obra), el depósito trae sus pilas, la cerca se rodea y 3 árboles talados cerca van a la pila del depósito. 12 días emulados con el "jugador" poniendo el depósito: terminado, con troncos, nadie muere. Guardar y cargar devuelve las obras y las pilas de cada depósito. 207 pruebas (10 en `test_obras.gd`), la regresión 0 de 14.
- **Los FPS de las últimas sondas (17–21) no son del juego:** la Mac estaba con la batería al 1 %; una escena vacía daba 123 FPS. Hay que volver a medir enchufada.
- **Queda:** el pasto que crece adentro de la obra, ajustar el arte con la imagen de referencias (`docs/referencias/prompt_9.2_obras.md`), el panel del edificio con sus "+" y "−" (9.3) y más edificios (choza).

## El paso 9.2, segunda parte: la choza, el panel de la obra y lo inalcanzable (3 de diciembre)
- **La choza (tecla V o el botón "Choza (V)"):** la primera casa, con el modelo del juego viejo (`hut.glb`). Pide 6 troncos; terminada, se mudan los que todavía duermen en carpa (hasta 4) y de noche duermen en ella. La carta dice "duerme en su choza".
- **El panel de la obra (`SiteCard`):** con un clic sobre una obra se ve el material que llegó y el que viene en camino ("Troncos 2 de 6 · 1 en camino"), el avance, cuántos construyen, la **prioridad** (alta: los peones van primero ahí, como en Farthest Frontier) y **cancelar** (lo que ya le llevaron vuelve a la pila más cerca; quien venía en camino lo devuelve él). Un anillo dorado marca la obra. Si el clic no cae sobre una persona, la carta del aldeano lo deja pasar al panel; abrir uno cierra el otro.
- **Lo inalcanzable se avisa:** si el camino a una obra o a algo marcado no llega (del otro lado del agua, encerrado), queda de lado 6 horas de juego, se avisa una sola vez con qué es y dónde, y la persona decide otra cosa. Antes reintentaba tres veces y después dejaba el tronco donde había llegado.
- **El pasto de adentro de una obra desaparece** al ponerla (`GrassView.clear_circle`), también al cargar una partida.
- **Medido:**
  - con input de verdad (`sonda_choza.gd`): V y clic ponen la choza, adentro no queda pasto, el clic abre su panel y la prioridad sube, se termina a las 14:20, se mudan cuatro y a medianoche están los cuatro en la choza y los otros cuatro en las carpas; cancelar devuelve el tronco;
  - **los FPS, enchufada:** 87 con todo en la vista del campamento (92 sin la gente ni el campamento); con 300 personas, 76–80, con el bucle en 1,39 ms y los caminos en 0,27 ms (los 17–21 de antes eran la batería al 1 %; una escena vacía da 125);
  - 212 pruebas (5 más en `test_obras.gd`); las sondas de obra, cosecha, guardado, campamento, carta, gente y vida dan bien; 12 días emulados sin fallas (la comida sube a 233, el depósito terminado); la regresión, 0 de 14.
- **Queda:** el arte con la imagen de referencias del usuario (el depósito, una choza de náufragos más simple, el panel con iconos), y el 9.3: los puestos con "+" y "−" en cada edificio.

## El paso 9.2: el arte con la referencia del usuario (3 de diciembre)
El usuario generó la imagen con el prompt (`docs/referencias/prompt_9.2_obras.md`; la imagen, en `docs/referencias/fase9/obras_9.2.jpg`). Lo que cambió para parecerse:
- **Modelos nuevos (`tools/blender/salmar_obras.py`):**
  - la choza de troncos: paredes macizas con las esquinas cruzadas (en cada hilada un tronco por pared, los de los costados medio tronco más arriba), hastial de troncos, techo de paja en hileras escalonadas, puerta de tablas, ventanita y chimenea de piedra con humo (`SitesView._smoke`);
  - el armazón con la escalera (la etapa b de la referencia), que se ve mientras la levantan;
  - el depósito: un corral de troncos apilados sin techo, abierto en el medio del frente (la cerca de la malla también cubre el frente, salvo la entrada);
  - la obra marcada: estacas con la soga colgando.
- **Íconos del pipeline propio (`salmar_iconos.py`, el del juego viejo):** los medallones de la choza y del depósito salen de sus modelos; se sumaron el hacha, el mazo y el pino.
- **La interfaz, con el estilo de madera, bronce y pergamino del juego viejo (`UIStyle`, traído a `src/ui/ui_style.gd`):**
  - la barra de herramientas (`Toolbar`): botones redondos con ícono abajo a la derecha (el hacha verde para cosechar, el mazo para construir); el mazo abre un menú de pergamino con cada edificio, su medallón, lo que pide y su tecla;
  - el panel de la obra: el nombre en una viga de madera, el cuerpo de pergamino con el medallón, los materiales con su ícono y "4/6" (en rojo lo que falta), la barra verde, quiénes construyen, la prioridad y el botón redondo rojo para cancelar;
  - la carta del aldeano, en el mismo pergamino;
  - los medallones sobre lo marcado: disco de color con borde, el ícono (pino, piedra, bayas) y una línea de puntos hasta lo marcado;
  - el fantasma con un contorno que brilla y la huella del edificio en el suelo.
- **Comprobado:** las sondas de choza (ahora con clics de verdad en el mazo y en el menú), obra y cosecha, con fotos de cada etapa; guardado, campamento, carta, gente y vida dan bien; 212 pruebas; 6 días emulados; la regresión, 0 de 14.

## El pulido de los aldeanos: lo que se ve al trabajar (3 de diciembre)
El usuario pidió pulir lo hecho con los aldeanos antes de seguir. Se miró a un peón de cerca, cuadro por cuadro, en el ciclo entero: caminar, talar o picar, levantar, traer, dejar y construir (sonda nueva `sonda_aldeano_cerca.gd`, que sigue a uno y recorta la foto alrededor de él; `tipo=arbol|roca|obra`, `completo` para el cuadro entero). Lo que se vio y cómo quedó:
- **El árbol desaparecía de golpe.** Ahora **cae** hacia el lado contrario del que lo talaba (acelerando, pega, rebota apenas), queda un momento en el suelo y se hunde; en su lugar queda un **tocón** del tamaño de su tronco (el abedul fino, el roble grueso). En cada hachazo saltan **astillas** y el árbol se sacude (`FellingView`, nuevo; el golpe sale de `PeopleView.hit`, en el 52 % de la animación de talar, medido sobre la mano: baja de 1,7 a 0,8 m entre los 0,35 y los 0,55 s).
- **La roca se picaba desde casi 2 m, golpeando el aire**, porque se la trataba como un círculo de 1,1 × escala (una roca de 1,7 × 1,2 m a escala 2 quedaba a 1,3–2 m del borde). Ahora cada roca tiene **su forma** (la huella del modelo, medida por `VegetationView.footprint`, en elipse girada): el que pica se para al borde de la piedra y la malla la rodea con la misma forma más 0,3 m (antes, un círculo que dejaba hasta 2 m de pasto libre alrededor de las rocas grandes). Mientras la pican **se va achicando**, al final se parte en una nube de polvo y quedan **piedritas**.
- **La piedra al hombro no se veía:** era una caja del color de la piel metida adentro de la cabeza (el hueso del hombro queda debajo de la cabezota del modelo). Ahora es una piedra de verdad (la del suelo), gris, afuera del hombro derecho.
- **La obra crecía aplastada:** el armazón subía estirándose en alto, y el techo aparecía chato en el suelo. Ahora **se levanta de abajo hacia arriba** (`rise.gdshader`): con el primer golpe las soleras, después los postes y el techo del armazón; en la segunda mitad la choza se va llenando adentro del armazón, primero las paredes de troncos y después la paja. El filo de lo recién puesto es más claro, como madera recién cortada. El depósito sube igual.
- **La choza terminada se atravesaba por las esquinas:** se recortaba de la malla con un círculo de 2,4 m y mide 5,6 × 4,5. Ahora se recorta con su planta (un rectángulo girado, `NavBuilder.shape_of` "caja") más 0,5 m: medido, la malla redondea el contorno a celdas de 0,5 m y simplifica las esquinas hasta 0,5 m para adentro. La sonda de la choza ahora pide un camino de un costado al otro: la rodea sin entrar.
- **Los que llevan material a una obra se paraban todos en el mismo punto.** Ahora eligen un lugar libre al borde, como los que construyen.
- **La mata de bayas juntada seguía con las bayas.** Ahora se queda verde hasta el día en que vuelve a dar (`FellingView.fruit_on`; el sombreado de la vegetación esconde la superficie "Baya" de esa planta, y la de todas en invierno, como `Harvest.ready`).
- **A la mañana iban los ocho al pozo y se encimaban del mismo lado** (había cinco lugares, todos de un costado). Ahora se ponen en ronda alrededor del pozo (`Decider.around`: ocho lugares a 1,9 m, a 1,45 m uno de otro, empezando por el de adelante); en las pilas y en la orilla del lago hay dos filas (nueve lugares).
- **Lo que no cambia, a propósito:** la gente se cruza al caminar sin esquivarse (también en Farthest Frontier); quedarse parados en el mismo lugar ya lo evitan (`free_spot`).
- **Tocones y piedritas no se guardan aparte:** salen de lo talado (`FellingView.leftovers`, de los datos y no del azar), así al cargar quedan igual. Lo que queda debajo de una obra no se dibuja.
- **Comprobado:** 219 pruebas (7 nuevas: la forma de la roca y dónde se para, tocones y piedritas, la caída, la obra que sube, la planta de la choza, las bayas que vuelven, la ronda del pozo); la sonda de cosecha ahora también mira los tocones y las matas sin bayas; las sondas de choza (con el camino que rodea la casa), obra, cosecha, guardado, campamento, carta, gente y vida dan bien; 6 días emulados sin fallas; 92 FPS con todo en el campamento (antes 87); la regresión, 0 de 14. Hoja: `docs/capturas/pulido_aldeanos/hoja_pulido.png`.

## El paso 9.3: los puestos y los primeros oficios (3 de diciembre)
Lo investigado antes de empezar: en Farthest Frontier cada edificio que junta tiene una zona de trabajo, centrada en el edificio y movible ("Retarget Building Work Radius"), y el trabajador no sale de ella; lo más criticado es que la zona se agota rápido sin que el juego lo diga. En Manor Lords el campamento tala dentro de su zona y guarda los troncos ahí; la queja es la gente quieta cuando la zona se vació. Con el prompt de referencias (`docs/referencias/prompt_9.3_puestos.md`) el usuario generó la imagen (`docs/referencias/fase9/puestos_9.3.jpg`).
- **Dos edificios nuevos (`Sites.BUILDINGS`):** la **cabaña del leñador** (L; pide 5 troncos, 2 puestos, zona de 24 m, tala árboles) y la **choza de la recolectora** (G; 3 troncos, 2 puestos, zona de 30 m, junta bayas). Cada uno con su pila al costado, donde se deja lo que se junta; los peones y las obras sacan de ahí como de cualquier pila.
- **Los puestos (`Jobs`, puro):** cada edificio tiene un **cupo**. En **automático** (lo de entrada, decisión C) el juego lo llena solo con los adultos sin puesto, primero la comida y dejando siempre **dos peones libres** (los guías de Manor Lords aconsejan eso). Con "+" o "−" el jugador lo fija y el juego no lo vuelve a tocar; "Automático" lo devuelve. Va el adulto libre más cerca; los chicos y los ancianos no tienen puesto. Se revisa cada 6 s de juego y en el acto cuando algo cambia, y se avisa ("Nuevo puesto en la cabaña del leñador: Ciriaco (leñador), Zoila (leñadora)").
- **Qué hace el que tiene puesto (`Decider`, opción "oficio"):** junta lo más cerca de **su zona** (marcado o no, como en Farthest Frontier: el leñador tala sin que nadie marque) y lo lleva a la pila de su edificio. No hace trabajos de peón. Si en su zona **no queda nada**, espera en su puesto y lo dice, en la carta ("esperar en su puesto: no queda nada en su zona") y en el panel ("No queda nada en su zona: ponela en otro lado o mové la zona").
- **El panel del edificio terminado (`SiteCard`), como el de la referencia:** los **retratos** de los que trabajan (dibujados desde su propio modelo con su pelo, piel y ropa: `Portraits`, un SubViewport aparte), la silueta oscura en el puesto vacío, "−" y "+", "Automático", cuánto queda en su zona, lo que hay en su pila y **"Mover la zona de trabajo"** (la zona sigue al mouse y el clic la deja ahí, hasta 60 m del edificio; clic sobre el edificio la devuelve). Ya no muestra los materiales ni la barra de la obra.
- **La zona en el suelo (`ZoneRing`):** un disco dorado que sigue el relieve, con el borde claro y una hachita (o una canasta) sobre cada cosa que va a juntar. Se ve al ubicar el edificio (con el fantasma), al elegirlo y al moverla.
- **La ventana de oficios (P, o el botón de la bolsa; `ProfessionsWindow`):** los peones libres arriba, y una fila por oficio con su ícono, "2/2" y "+" y "−" (sube o baja el cupo del edificio de ese oficio que tenga lugar); abajo, cuántos construyen y acarrean.
- **La carta del aldeano** tiene su retrato y su oficio ("Oficio: leñadora, en la cabaña del leñador" o "Peón: acarrea, construye y junta lo que marcás").
- **El arte (`salmar_obras.py`, con la referencia):** la cabaña del leñador de troncos con techo de paja en hileras, un alero de paja al costado con leña partida, el tocón de partir con el hacha clavada y un caballete; la choza de la recolectora redonda, de varas tejidas, con techo cónico de paja, canastas de bayas, hongos y hierbas y un secadero con hierbas y flores. Los medallones salen de sus modelos (`salmar_iconos.py`); íconos nuevos: la canasta y la bolsa del peón. **Cada edificio está sobre su parche de tierra pisada** (un decal que pinta solo el suelo: `TerrainView.GROUND_LAYER`).
- **Los textos dicen el artículo de cada edificio** (`Sites.named`: "construye la cabaña", "lleva troncos al depósito").
- **Se guarda:** el cupo, el automático y la zona movida de cada edificio (sección "obras"), y el puesto de cada persona (sección "gente").
- **Comprobado:**
  - con input de verdad (`sonda_puestos.gd`): el menú pone las dos con la zona a la vista; se levantan; el automático pone 2 recolectores y 2 leñadores y deja 2 peones; el panel abre con los retratos y la zona; "−" deja uno y lo fija; "Automático" lo vuelve a llenar; "Mover la zona" la lleva 30 m al bosque y vuelve; la bolsa abre la ventana de oficios ("2/2", "Peones libres: 3") y P la cierra; el leñador tala en su zona (18 → 14 árboles, 3 troncos en su pila) y la recolectora junta bayas en su choza, sin que nadie marque nada;
  - 8 días emulados con el jugador que pone la recolectora el día 2 y la cabaña el día 3: las dos terminadas, con sus trabajadores, 69 bayas y 16 troncos en sus pilas, la comida cuadra y nadie muere;
  - 230 pruebas (12 en `test_puestos.gd`); las sondas de cosecha, obra, choza, guardado, campamento, carta, gente y vida dan bien; 92 FPS; la regresión, 0 de 14. Hoja: `docs/capturas/puestos_9.3/hoja_9.3.png`.
- **Queda:** que los peones lleven lo de las pilas de los oficios al depósito (con capacidad en las pilas: 10), elegir a mano quién ocupa un puesto (desde la carta), demoler, y más oficios (cantero, cazador, pescador).

## El paso 8.2, primera parte: el frío de verdad, la barra de arriba, los avisos y los ajustes gráficos (3 de diciembre)
Investigado: en Farthest Frontier el primer invierno llega rápido y la gente necesita techo y calor (la leña es lo más importante; sin ella se muere aun adentro); en Manor Lords cada casa gasta combustible, el doble en invierno, y sin casa las familias pueden morir de frío. Acá entra el frío; la leña queda para el paso 11, como dice la hoja de ruta. El prompt de referencias del 8.2 está en `docs/referencias/prompt_8.2_clima.md`.
- **La temperatura (`Climate`, puro):** la media de la estación (primavera 11 °C, verano 19, otoño 9, invierno −2), que pasa de una a otra sin saltos; más tibia a las 15 y más fría de madrugada; y el clima de verdad la baja (lluvia −3, nevada −4, helada −5, vendaval −2, niebla −1).
- **Lo que siente cada uno:** afuera, el viento y la lluvia enfrían más; la carpa abriga 8 °C y la choza con su fuego 20; durmiendo, las mantas, 4 más; moverse abriga 2; el friolento siente 3 menos y el robusto 3 más.
- **El calor, una necesidad más (`Needs.WARMTH`):** baja por debajo de 12 °C sentidos y sube por encima de 16. Con poco calor tirita (un temblor chico), camina más lento, no se cura y baja el ánimo; en cero pierde vida, como con el hambre.
- **Calentarse (`Decider`, opción "abrigarse"; paso nuevo `abrigarse`):** con frío va a su choza o a su carpa y se queda adentro, sin que se lo vea, hasta entrar en calor. Con 30 de calor le gana a su puesto; si está esperando y se hiela, deja de esperar. Medido en un día de invierno con nevada (−2 °C): los ocho fueron a calentarse; a las 5 horas los de la choza tenían 38 de calor y los de las carpas 4 (en invierno, sin casa, se muere: como en los dos juegos).
- **El aliento (`ColdFx`):** con menos de 5 °C, a los que se ven de cerca les sale una bocanada blanca cada tanto.
- **La barra de arriba (`TopBar`):** la estación con su medallón, el día y la hora; el clima con su ícono y la temperatura en grados y en palabras (azul con frío); troncos, piedras y raciones con los días que alcanzan; la gente; la velocidad (pausa, ×1, ×2, ×3, ×5) y "Ajustes". Íconos del clima nuevos en el pipeline (`salmar_iconos.py`, `clima`): sol, lluvia, tormenta, nevada, niebla, helada, vendaval y sequía.
- **Los avisos a la vista (`Notices`):** hasta ahora `Events.say` solo se leía en el panel de pruebas F8, así que "Nuevo puesto…", "No llegan a…" o "Se terminó la choza" no se veían jugando. Ahora son papelitos de pergamino a la izquierda, el más nuevo arriba, que se desvanecen solos (en tiempo real: a ×5 duran lo mismo) y se cierran con un clic.
- **La carta del aldeano** tiene la barra del calor ("abrigado", "fresco", "con frío", "helado, tirita", "congelándose").
- **Ajustes gráficos (`GraphicsSettings`), por la PC con Windows del usuario que se apagó jugando:** no había tope de cuadros por segundo (con un monitor de 144 Hz o la sincronización apagada en el driver, la placa dibuja al 100 % todo el tiempo) y la calidad estaba al máximo (sombras de 8192, SSAO completo, MSAA ×4). Ahora arranca con **tope de 60** y se elige la calidad (baja, media, alta) y el tope (30, 60, 120, sin límite) desde "Ajustes" en la barra de arriba; se guarda en `user://salmar/ajustes.cfg`. La alta es la de siempre. Medido en esta Mac: alta 92–97 FPS, media y baja llegan al tope de la pantalla (120). Las sondas miden sin tope (`GraphicsSettings.under_probe`).
- **La regresión de fotos mira solo el mundo:** la sonda de estaciones esconde la interfaz antes de cada foto (0 de 14).
- **Comprobado:** 236 pruebas (`test_clima_gente.gd`, 7); la sonda nueva `sonda_frio.gd` (la barra, el aviso a la vista, pausa y ×1 con clics, el invierno con nevada: aliento, tiritar, calentarse en la choza o la carpa, la carta con el calor); las sondas de cosecha, obra, choza, puestos, guardado, campamento, carta, gente y vida dan bien; 8 días emulados (ahora con la temperatura y el calor promedio de cada día en el registro); la regresión, 0 de 14.
- **Queda (segunda parte del 8.2):** el arte con la imagen de referencias del usuario, la rutina del día con los rasgos (el madrugador y el noctámbulo ya están desde el 8.1; falta el resto del día típico del GDD) y la leña de las casas (paso 11).

## El paso 8.2, segunda parte: el atardecer en la plaza (3 de diciembre)
Del día típico del GDD (alba: agua y desayuno; mañana: trabajo; mediodía: comida; tarde: trabajo; **atardecer: plaza**; noche: sueño) ya estaban las comidas a su hora, el madrugador, el noctámbulo, el glotón y el trabajador; faltaba la plaza.
- **De 17:30 a 19:30 el trabajo pesa menos** (×0,7), salvo al trabajador, que sigue hasta tarde.
- **Los que terminaron se juntan en ronda en el medio del campamento**, mirando al medio, a charlar (`Decider`, opción "plaza"; `Plan.wait` ahora puede mirar a un punto). También los chicos: no trabajan, pero se juntan. El sociable la busca antes y se queda más rato.
- **Medido (`sonda_plaza.gd`):** a la tarde se juntaron los 8, en la ronda, a 1,4 m uno de otro como mínimo, 7 de 8 mirando al medio, y con la última luz 7 de 8 ya estaban durmiendo. 237 pruebas; las sondas de campamento, gente, puestos, choza, cosecha y obra dan bien; 8 días emulados sin fallas (los oficios rinden igual: 67 bayas y 16 troncos). Foto: `docs/capturas/clima_8.2/plaza_al_atardecer.png`.

## El paso 11a: la leña (3 de diciembre)
Lo investigado en el 8.2 vale acá: en Farthest Frontier la leña es lo más importante del invierno (sin ella se muere aun adentro) y en Manor Lords cada casa gasta combustible, el doble en invierno. El prompt de referencias del 11a está en `docs/referencias/prompt_11a_lena.md`; el arte de esta pasada es el mío y se rehace con la imagen del usuario.
- **La leñera** (obra nueva, tecla F, 3 troncos, 2 puestos de hachero o hachera): toma un tronco de la pila más cerca, lo lleva al tajo y lo parte (12 s, con astillas en cada golpe); deja 3 atados en la pila de la leñera (`Plan.split`, paso `partir`; `Stocks.converted` anota el tronco gastado y la leña que salió). Sin troncos en las pilas espera en su puesto, y su panel dice "No hay troncos para partir: que talen".
- **Cada casa guarda hasta 8 atados y los quema según el aire de afuera** (`Climate.burn_rate`, `Sites.burn`): a 15 °C o más no quema; a 0 °C, 2,5 atados por día; con helada fuerte, hasta 4. Ocho atados alcanzan unos 3 días de invierno: una choza de cuatro necesita un tronco partido por día.
- **Sin leña, la choza abriga como paredes solas:** +9 °C en vez de +20 (`casa_fria`), la chimenea no humea, arriba aparece "Se terminó la leña en la choza de Ilda, Teodric…: adentro hace frío" y, con el aire por debajo de 8 °C, flota sobre el techo el medallón azul con el copo, con su línea de puntos (el estado de una casa se lee sin abrir nada).
- **Los que viven ahí la van a buscar** cuando les quedan 4 atados o menos ("llevar leña a su casa", `Decider.firewood_score`): de a 2 atados (`Stocks.take_n`), de la pila de leña más cerca; lo que no entra vuelve a la pila. Vacía y con frío le gana a su puesto, como en Farthest Frontier ("deja el trabajo para ir a buscarla").
- **La barra de arriba** cuenta la leña de las pilas; **el panel de la choza** dice cuánta tiene y para cuánto le alcanza ("Leña: 2 de 8 · alcanza menos de un día"), en rojo cuando no tiene y hace frío.
- **El campamento arranca sin leña**, como sin troncos ni piedras: hay que prepararla antes del invierno.
- **Nada se pierde:** lo partido va a `Stocks.used`; la leña guardada en las casas y la quemada (`Sites.burned`) se cuentan y se guardan con la partida. La partida emulada ahora vigila cada día que troncos y leña cierren (pilas + manos + lo partido + lo entregado a las obras = lo talado; pilas + manos + casas + lo quemado = lo partido) y levanta una leñera el cuarto día.
- **El arte (`salmar_obras.py`, `salmar_campamento.py`, `salmar_iconos.py`):** la leñera (techo de paja a un agua sobre el tajo, el caballete con su tronco y la leña apilada), la pila de leña con piezas partidas cruzadas e irregulares, el atado al hombro con su soga, el ícono de la leña acostado y el medallón de la obra.
- **El automático no le da gente a la leñera con pocos adultos**, y está bien: con 6 adultos, primero la comida (2), después por antigüedad (el leñador, 2) y siempre 2 peones libres. El jugador la sube con "+" (en la partida emulada, a 1: entonces el leñador queda con 1). Sin leñador no hay troncos que partir, así que darle prioridad sola a la leñera dejaría a los hacheros esperando.
- **Arreglado en el camino:**
  - El panel de la leñera leía una zona de cosecha que no tiene (ahora dice cuántos troncos hay para partir y esconde "Mover la zona").
  - El menú de construir cortaba "Cabaña del leñador (L)" y "Choza de la recolectora": ahora es más ancho, los nombres van en minúscula como se escriben ("Choza de la recolectora", no "Choza De La Recolectora") y la tecla va chica al lado del costo.
  - La sonda de puestos rebobinaba la hora de las 21:30 a las 8 del mismo día cuando las obras terminaban de noche: la gente había dormido dos horas y los leñadores siguieron durmiendo hasta las 15 (no talaron nada). Ahora espera la mañana siguiente.
  - La sonda del campamento cuenta ocho pilas (la de leña).
  - Los retratos (9.3) tiraban el modelo y los materiales teñidos de la persona anterior y a veces el servidor de dibujo todavía los tenía anotados ("Parameter material is null", 12 veces al abrir el panel de la cabaña, no siempre). Ahora se guardan: un modelo por cuerpo y un material por color (`Portraits._models`, `_mats`).
  - Una sonda con ventana falló una vez sin explicación ("el menú prende la leñera"): la obra apareció antes del clic. El ratón real queda dentro de la ventana de la sonda, así que fue un clic de verdad sobre ella; repetida, da bien.
- **Comprobado:** 243 pruebas (`test_lena.gd`, 6; la del 8.2 que entra en calor en la choza ahora tiene leña adentro); la sonda nueva `sonda_lena.gd`, con clics de verdad, da bien sus 21 comprobaciones (el menú, ubicarla, el aviso, el copo, el panel en rojo, partir con astillas, la pila, el humo que vuelve, que no se pierda un tronco ni un atado). Fotos en `docs/capturas/lena_11a/`.
- **Queda:** el arte con la imagen de referencias del usuario (la leñera, la choza con y sin leña, el panel). Las pilas de la leñera se ven más cajas que leña de cerca.

## El paso 11a: el arte con la referencia del usuario (3 de diciembre)
La imagen que generó el usuario con el prompt del 11a quedó en `docs/referencias/fase11/lena_11a.jpg` (seis paneles: la leñera, la pila en tres tamaños, llevar la leña, la choza abrigada contra la fría, el panel de la choza y los íconos). Lo que cambió, panel por panel:
- **La leña partida (`tools/blender/salmar_lena.py`, nuevo, lo comparten las obras y el campamento):** cada leño es una CUÑA, un cuarto de tronco partido a lo largo, con la corteza en la parte curva, la cara partida en madera clara y las puntas más claras todavía. Antes eran cajas con tapas cuadradas: estibadas se leían como cajones con cuadrícula.
- **La leñera (panel 1):** un alero de paja en hileras con su fleco más oscuro, alto adelante y bajo atrás (la lluvia cae detrás y desde la cámara se ve lo de adentro), dos huecos llenos de leña estibada con las puntas a la vista contra una pared de troncos, el tajo con un leño a medio partir abierto en V y astillas, el caballete y un tocón atrás. El techo de antes eran placas planas que parecían tablas.
- **La pila de leña (panel 2):** siete capas cruzadas de cuñas gruesas, juntas, con la corteza para arriba. Cada capa es un nodo del modelo (`Capa_00` … `Capa_06`) y el juego muestra tantas como corresponda a lo que tiene (`CampView.layers_shown`): chica, a medias, llena, como la referencia. Antes la pila se aplastaba a lo alto y los leños quedaban chatos. Vacía, quedan los travesaños.
- **La choza abrigada contra la fría (panel 4):**
  - La ventana de la choza tiene su vidrio encendido (nodo `Luz` del modelo, que se prende con leña, más fuerte de noche) y de noche sale una luz cálida que alumbra la nieve (`SitesView`, sin sombras).
  - **Todo lo construido junta nieve encima en invierno** (`SnowCover`, `snow_overlay.gdshader`, un `material_overlay` compartido): las caras que miran al cielo se blanquean según la nieve y la helada de verdad. Va también en las carpas, el pozo y las pilas. Antes los techos quedaban dorados con el suelo nevado.
  - La casa sin leña con frío se **escarcha** entera (un parámetro por instancia, `cold`, que sube y baja en un segundo).
  - El medallón de la casa fría pasó a fondo celeste pálido con **aro de bronce** y el copo grueso nuevo.
- **El panel de la choza (panel 5):** "VIVEN" con las caras de los que viven ahí (y siluetas en las camas libres, con los retratos de los puestos); la casilla "Leña [atado] 2 / 8"; "[reloj] alcanza 2 días" (en rojo y "sin leña" cuando hace falta); "Calor" con la llama, gris sin fuego (`SiteCard.home_firewood`, puro). Las casillas sobre el pergamino son `UIStyle.field()`.
- **Los íconos (panel 6, `salmar_iconos.py`):** el fuego (`fire`, una llama de tres capas, roja, naranja y amarilla, con tres lenguas; el ícono del calor de las necesidades usa el mismo: antes era un cono emisivo amarillo pálido), el copo (`cold`, grueso, celeste, con ramitas), el atado de leña rehecho con las mismas cuñas del juego, y el medallón de la leñera sacado del modelo nuevo.
- **Comprobado:** 246 pruebas (3 nuevas: las capas de la pila, lo que dice el panel de la casa, la escarcha); `sonda_lena.gd` con 31 comprobaciones (suma las caras de la casa, "0 / 8", la llama apagada y prendida, la ventana, la escarcha, las capas de la pila y la luz de noche) y sin errores; la hoja de la referencia contra el juego en `docs/capturas/lena_11a/hoja_11a_lena.png`.
- **Lo que no se hizo de la referencia:** la puerta abierta con luz (la de la choza es de tablas cerradas; la luz sale por la ventana) y el que lleva la leña en brazos (va al hombro, como los troncos).

## El paso 11a: la revisión antes de seguir (3 de diciembre)
El usuario pidió revisar que lo hecho estuviera pulido antes de seguir. Se miró cada cosa de cerca, en el juego, y aparecieron cinco cosas a medias:
- **El atado de leña al hombro no se veía nunca.** Estos aldeanos tienen la cabeza muy grande (un cubo), y el punto del hombro queda adentro de ella: el tronco se ve porque mide 1,1 m y asoma, pero el atado, corto y centrado ahí, quedaba entero adentro. Ahora va afuera de la cabeza, apoyado en el hombro: seis leños partidos en pirámide con las puntas claras y dos vueltas de soga (panel 3). Sonda nueva `sonda_carga.gd`: dos aldeanos quietos, uno con leña y otro con un tronco, de costado, de frente y de espaldas.
- **La ventana de oficios (P) no tenía a los hacheros**: la leñera no salía ni se le podía subir el cupo desde ahí. Ahora sale, y un test exige que todo edificio con puestos tenga su fila.
- **La luz del fuego de noche no se veía:** el vidrio se quemaba a blanco y la noche azul (`NightGrade`, que solo deja cálido lo que es brillante Y saturado) lo pasaba a celeste, y la luz pegada a la pared no llegaba a la nieve. Ahora el fuego es un naranja saturado (`SitesView.FIRE_COLOR`), el vidrio brilla sin quemarse y la luz, afuera y suave, deja una mancha anaranjada pareja sobre la nieve (con más fuerza el centro se quemaba y quedaba un anillo). Sonda nueva `sonda_noche_choza.gd`: una choza con leña y otra sin leña de noche, en unos segundos.
- **Textos:** "En su pila: 0 leña" y "Lleva troncos" con un solo tronco. El catálogo dice ahora "atados de leña" y tiene la forma de uno ("un tronco", "una piedra", "un atado de leña": `VillagerCard.carry_words`).
- **La casilla apagada del panel** ("Automático", "Prioridad alta") era un cuadrado negro sobre el pergamino: la de bronce es para la madera oscura. El pergamino tiene ahora la suya, con borde de tinta y una tilde (`UIStyle.style_check_paper`).
- **La sonda de la leña** mudaba a cuatro vecinos encima de los cuatro que el juego ya muda al terminarse la choza (por eso el aviso nombraba a seis). Ahora comprueba que se mudan exactamente cuatro, uno por cama; suma la foto de cerca del que lleva leña y el panel de la leñera.

## El revisor independiente (3 de diciembre)
El usuario pidió un segundo criterio: que un agente revise todo lo que hago, para que no se escapen bugs. Desde ahora cada paso, antes de darse por terminado, lo lee un revisor aparte (un agente con solo lectura, sin mis conclusiones: el código, el alcance y las reglas del proyecto) que devuelve bugs verificados con su escenario; cada hallazgo lo compruebo yo (primero con un test que lo reproduce) antes de arreglarlo. Su primera pasada, sobre la plaza y todo el 11a, encontró:
- **Grave: se podía morir de frío con la pila de leña llena.** Las ganas de calentarse solo miraban el calor de la persona, no si su casa tenía fuego; con menos de 18 de calor le ganaban a buscar leña, así que se encerraba en la casa fría (que abriga como paredes solas) una y otra vez. Ahora, con la casa sin leña y frío, buscar leña va primero mientras haya en alguna pila. Reproducido con un test antes de arreglarlo.
- **Una casa vacía hacía dejar el puesto aunque hiciera calor** (0,65 contra 0,6). Ahora templada queda debajo del puesto y solo vacía Y con frío le gana.
- **Sumar la pila de leña al campamento lo cambiaba en todas las semillas** (corría las pilas de troncos y piedras y los índices de las de los edificios), y con eso las partidas guardadas con la versión ya subida. La leña ya no tiene pila en el campamento (`"campamento": false`, `PeopleBalance.camp_kinds`): su pila es la de la leñera; vuelven las siete de siempre.
- **Salían todos los vecinos a buscar leña a la vez** y lo que no entraba saltaba a la primera pila de leña. Ahora la leña en camino se anota (`Sites.expect_firewood`) y los demás la cuentan; lo que sobra vuelve a la pila más cerca (`Stocks.put_back(kind, n, near)`, también al interrumpir).
- **Las casas sin gente quemaban leña y avisaban sin nombres.** Ahora solo queman las que tienen gente (`Sites.occupied`, lo pone la simulación), y las vacías no avisan ni muestran el copo.
- **Pasos nuevos que faltaban en listas viejas:** partir no abrigaba como moverse; si no se llegaba al tajo el hachero se trababa sin aviso (ahora avisa y espera "no llegan al tajo"); guardar no ajustaba el ritmo de la animación.
- **Dos umbrales de frío** (8 °C el copo, 10 °C el aviso y el panel): ahora uno, `HOME_COLD_C`.
- **La ventana se veía encendida mientras se levantaba la choza.**
- **El hachero no tenía tope** (sospecha, confirmada leyendo): partía todo tronco libre, también los que esperaban las obras. Ahora para con leña de sobra (12 por casa más 6) y no toca lo que les falta a las obras (`Decider.split_wait`); el panel lo dice.
- **Se podía construir encima de la plaza** y la ronda tenía 10 lugares. Ahora la plaza no se pisa ("pisa la plaza") y tiene una segunda ronda de 16.
- **La sonda de guardado no comparaba la leña**: ahora compara la de cada casa, lo quemado y lo partido.
- **Comprobado:** cada arreglo con su test (`test_lena.gd`, 8 nuevos).
- **La segunda mirada del revisor** sobre los arreglos: nueve cerraban su caso; el del hachero no del todo. Contaba los troncos de obras a las que nadie llega (quedaban retenidos para siempre) y, en invierno, las obras le ganaban siempre a la leña: las casas se podían vaciar y volvía el caso grave del frío. Ahora no cuenta las obras inalcanzables y, con frío y una casa con gente y poca leña, la leña va primero. También: una casa vacía con leña se veía encendida y humeando (ahora no hay fuego sin gente, y su panel dice "nadie vive acá"), y el aviso decía "No llegan a la obra de la leñera" ya terminada (ahora "al tajo", y el panel dice que esperan). Dos tests más. Para la pesca dejó dos notas: medir cuánto tarda en recorrer la isla y que los lugares de pesca se agreguen al FINAL de `Harvest.nodes` (se guardan por índice).

## El paso 11b: la pesca (3 de diciembre)
En invierno no hay bayas: la pesca es la comida que sigue entrando sin sembrar (en Farthest Frontier se pesca todo el año). El diseño quedó escrito antes de programar (docs/ALDEANOS.md 5.5) y el prompt de referencias en `docs/referencias/prompt_11b_pesca.md`; el arte de esta pasada es el mío y se rehace con la imagen del usuario.
- **Los lugares de pesca (`ShorePlanner`, puro):** tierra firme con agua al lado, mar o lago, desde donde se ve agua honda (35 cm o más) a un lance de 2 a 6 m (un charco no da peces); uno cada 5 m, corridos un poco tierra adentro. En la semilla 1234 hay 301. Recorrer la isla entera tardaba 1,5 s al armar el mundo: con un filtro barato sobre las alturas de la grilla primero, 151 ms y los mismos lugares.
- **Son una cosa más de `Harvest`** (tipo "pesca"), agregados AL FINAL (se guardan por índice: intercalarlos corría lo talado de las partidas guardadas). No se marcan con la herramienta de cosechar: son del pescador. Después de sacar un pez el lugar descansa 4 horas (se espantan) y eso se guarda.
- **La choza del pescador** (K, 4 troncos, 2 puestos): va en la costa (su zona de 22 m tiene que tener al menos 2 lugares de pesca; si no, "lejos del agua: va en la costa"). Es comida: el automático la llena con la recolectora, antes que lo demás. Su pila de pescado al costado. Está en la ventana de oficios.
- **Pescar:** el pescador va a un lugar de su zona, se para mirando al agua y pesca con la caña (animaciones nuevas "pescar" y "sacar", hechas en `salmar_personaje_bloques.py` sobre el mismo esqueleto: los seis modelos regenerados salen idénticos a los de antes más esas dos). Cuánto tarda en picar cambia cada vez (20–34 s) y en invierno es un 35 % más. Con todos los lugares descansando espera y lo dice: "los peces se espantaron". Lleva el pescado en la canasta a la pila de la choza.
- **La caña y la línea:** la caña va en el mundo, en el puño, apuntando hacia el agua que mira y levantada 35° (puesta en el hueso de la mano quedaba para atrás: la mano gira mucho al levantar los brazos); la línea baja con una curva desde la punta hasta la boya roja, que flota. Comprobado de costado, de frente y de espaldas (`sonda_carga.gd`) y en la orilla de verdad (`sonda_pesca.gd`).
- **El pescado fresco:** una comida nueva (sacia 40, sin sed), sin pila en el campamento (la suya es la de la choza: el campamento de las partidas guardadas no cambia). Suma a la variedad. Que se pudra va con la sal, más adelante.
- **Lo que se ve:** la zona dorada y su anillo siguen la superficie del agua (siguiendo el fondo quedaban hundidos) con medallones de pez sobre el agua; el panel dice "En su zona: N lugares de pesca"; la choza (troncos, paja en hileras con su fleco, el secadero con pescados colgados, la red entre dos palos, barril, canasta y un bote dado vuelta), el cajón de pescado y el ícono del pez (lomo azulado, panza clara, aletas y cola en V) en el pipeline propio.
- **Comprobado:** 263 pruebas (`test_pesca.gd`: la orilla, al final y sin marcar, el descanso y su guardado, el pescador que mira al agua y su espera, el pescado sin pila en el campamento); `sonda_pesca.gd` con clics de verdad (la costa sí y tierra adentro no, la zona con los peces, la caña y la línea, el tirón, el pescado en la pila, el lugar que descansa, el panel, la comida que cierra: 151 = 150 + 1); la partida emulada pone un pescador el día 5 (antes no, porque los troncos del primer día no alcanzaban para todo). Foto: `docs/capturas/pesca_11b/pescando.png`.
- **Lo que encontró el revisor (tres pasadas):**
  - Al cargar una partida, el que estaba pescando seguía "talando" el agua con el hacha: la lectura del plan solo conocía "talar" y "juntar". Ahora conoce toda animación de lo que se cosecha.
  - Una pesca empezada al atardecer seguía hasta medianoche: ahora de noche se recoge la caña (el pez no picó; no se pierde nada), y si ya lo sacó lo lleva igual.
  - En invierno se pescaba sobre los lagos congelados: ahora el lago helado no da (el mar sí) y el panel lo dice.
  - Lo que dice cuando no pesca depende de por qué: los peces se espantaron, no llegan a la orilla, el lago está helado u otro ya está pescando ahí (`Harvest.why_none`). El aviso de inalcanzable nombra el lugar de pesca.
  - Los lugares de pesca que tapa una obra no sirven (y vuelven si se cancela), con el círculo que contiene su planta (el primero, del radio, dejaba lugares adentro de las paredes en las esquinas); la regla de la costa no cuenta los que la choza nueva va a tapar; la pila no puede caer en el agua ("su pila cae en el agua").
  - La sonda de guardado compara el descanso de los lugares de pesca. 12 pruebas nuevas.
  - El muelle (tercera pasada): al cargar una partida no aparecía (se armaba cuando la obra cambiaba, y al cargar todavía no estaban los lugares de pesca); una obra nueva encima lo dejaba metido entre sus paredes, y dos chozas vecinas podían compartirlo. Ahora los muelles se rearman todos juntos cada vez que cambia lo que tapan las obras (`SitesView.place_piers`, con `assign_piers` pura): el que está se queda mientras su lugar sirva, el tapado se corre al siguiente libre, y ninguno se monta sobre otro. La sonda de la pesca pone una leñera encima del muelle, guarda y carga.
- **El arte con la referencia del usuario** (la imagen llegó en el chat; su descripción quedó en `docs/referencias/fase11/pesca_11b_descripcion.md`):
  - El muelle, lo que más se repite en la referencia: tablas sobre pilotes que entran al agua (`muelle.glb`). La choza no sabe dónde está el agua, así que es una pieza aparte que el juego pone en el lugar de pesca más cerca de la choza, saliendo hacia el agua.
  - La choza: el bote derecho en la arena con sus remos y bancos (antes dado vuelta), tres barriles juntos, la red colgada en diagonal desde un palo, el secadero.
  - La pila: el cajón y la canasta de mimbre, en capas que se suman (como la leña).
  - Se lleva el pescado en una canasta llena, a la cadera; la línea tiene un anillo en el agua donde cae.
  - El ícono de la caña (curvada, con carrete, línea y anzuelo) para los pescadores de la ventana de oficios. Para armarlo se arregló `facing_camera` del pipeline de íconos: al juntar las piezas pisaba el giro de la primera.
  - Pendiente de la referencia: la orilla del mar con placas de hielo en invierno y el abrigo del pescador.

## El paso 11c: la comida que se pudre (3 de diciembre)

El GDD: "comida que se pudre según el edificio y la estación; la sal común conserva" (de Farthest Frontier). Juntar ya no alcanza: lo que se junta se pierde si no se come o se conserva. La sal y los edificios que guardan mejor vienen después. Diseño en `docs/ALDEANOS.md` 5.6.
- **Cuánto dura cada comida** (`vida`: en cuántos días se pudre la mitad de una pila al aire, a 15 °C): pescado fresco 2, bayas 6, manzanas 24, queso 60, pescado salado 160, galleta 240.
- **El tiempo** (`PeopleBalance.rot_factor`): el doble cada 10 °C más, entre ×0,25 y ×3; helado casi nada (×0,08, con un deshielo parejo hasta 3 °C); la lluvia, hasta un 60 % más.
- **De a una ración** (`Stocks.rot`, cada paso del bucle): cada pila junta en fracciones lo que le toca y pierde de a una, siempre de las libres (lo reservado para comer no se pudre en el camino). Lo podrido se cuenta aparte y entra en la conservación: pilas + manos + comido + podrido = lo salvado + lo cosechado. Se guarda.
- **Comen primero lo que antes se pudre** a igual variedad (el pescado fresco antes que la galleta).
- **Se dice:** el aviso de la mañana ("Se pudrieron 5 pescados frescos y 2 bayas."), el panel de la obra ("se pudren unos 6 por día", en rojo desde 3) y el globo de las raciones arriba. Las cantidades, contadas: "un pescado", "5 pescados frescos", "una galleta" (`Stocks.count_words`; antes decía "5 pescado fresco").
- **El arte, con la referencia del usuario** (`docs/referencias/fase11/pudre_11c.jpg`):
  - las manchas de lo podrido en la comida de cada pila, de su color (oliva el pescado, marrón la manzana, verde azulado el queso), que crecen con cuánto se pudre: van en el mismo overlay de la nieve (una malla tiene uno solo), como un parámetro por instancia. Para pintar solo la comida, el pipeline del campamento la separa en su malla "Comida";
  - las moscas: unas pocas o la nube (panel 1) sobre las pilas que se pudren rápido; de noche y con helada no hay;
  - el ícono del pescado podrido con dos moscas (panel 6), junto a la pila en el panel y junto a las raciones arriba cuando se pierden 3 o más por día.
  - Quedan para el paso de la sal: el pescado salado en el secadero y el barril, la bolsa de sal (paneles 4 y 6) y tapar las pilas con la lluvia (panel 3).
  - En las fotos, el primer tinte salía pálido: el color llegaba al shader en sRGB y se usaba como lineal. Se convierte en el shader y las manchas van más tapadas; ahora el pescado se ve oliva oscuro como el cajón de la derecha del panel 1. Las moscas, primero cuadraditos en una mancha pegada a la pared, son puntitos redondos que rondan la pila.
- **El revisor** no encontró nada que rompa la conservación, las reservas ni el guardado. Arreglado lo que marcó: lo que se pudrió desde la mañana se guarda (si no, el aviso de esa noche contaba de menos después de cargar), las bayas se cuentan siempre en puñados, y la curva del calor ya no arma una función en cada llamada.
- **Verificado:** `sonda_pudre.gd` (un día de verano con 24 pescados en la pila de la choza: el panel dice "se pudren unos 13 por día" y la barra de arriba también, las moscas y el color, la gente se come primero el pescado, a la mañana avisa "Se pudrieron 4 pescados frescos.", y la cuenta cierra; en invierno con helada, 0 en seis horas y sin moscas); pesca, campamento, guardado y la regresión de fotos (0 de 14); 279 pruebas (7 nuevas en `test_pudre.gd`). Foto: `docs/capturas/pudre_11c/pudre.png`.
- **La partida emulada** fallaba (la choza del pescador sin terminar el día 9), y no por el 11c: sin el desempate nuevo fallaba igual. Las obras piden 19 troncos y se cosechaban 19 o 20, porque el jugador emulado marcaba 12 árboles el primer día y nunca más. Ahora hace lo que haría cualquiera: si una obra espera troncos y en las pilas no hay, marca árboles cerca del campamento. Con eso, dos veces seguidas 8 días sin fallas (el pescador, a 100 m, se termina y pesca; en 8 días de primavera se pudrieron 1 manzana y 5 puñados de bayas). El registro dice a cuántos metros pone cada edificio y lo que se pudrió.
- **Dos sondas que miraban otra cosa:** la de la pesca buscaba el texto "pescado fresco" (con uno solo, ahora dice "un pescado") y la del campamento pedía "de mañana, todos afuera" cuando quiere decir "nadie sigue durmiendo": una friolenta que se calienta en la carpa una mañana fría está despierta (es el frío del 8.2).

## El paso 11d: las salinas (3 de diciembre)

El GDD pone la sal común en las salinas de la franja de marea, para conservar la comida: lo que hace falta después del 11c. Diseño en `docs/ALDEANOS.md` 5.7; la referencia del usuario llegó en el chat (descrita en `docs/referencias/fase11/sal_11d_descripcion.md`, prompt en `prompt_11d_sal.md`).
- **La salina** (N; 3 troncos y 2 piedras, el primer uso de la piedra): en la orilla del mar, casi a su nivel (`ShorePlanner.salt_site`: "lejos del mar", "es un lago: la sal sale del agua de mar", "muy alto"); se gira sola con la compuerta hacia el agua (`BuildTool._face_sea`).
- **Los estanques** (`Sites.evaporate`, `PeopleBalance.salt_rate`): el sol y el calor los secan de día (unos 7 sacos por día de verano despejado, nada con frío, lluvia, nieve o helada; menos con niebla; la sal del suelo de la costa cuenta); la lluvia disuelve lo que había; hasta 8 sacos sin rastrillar. Se guarda.
- **El salinero** (paso "rastrillar"): reserva un saco al decidir, va al borde frente a la costra, la tira con el rastrillo y lleva el saco a la pila de la salina; si la lluvia lo disolvió en el camino vuelve a decidir. Sin sal espera y dice por qué.
- **El arte, con la referencia:** seis estanques con bordes de ladrillo en dos tonos, el canal de tablas con su compuerta hacia el mar y la casilla de troncos con paja, con el rastrillo, la pala y una bolsa (`salmar_obras.py`); cada estanque con sus tres caras (agua, a medio secar, costra) que el juego prende según la sal (`SitesView.pond_state`), con escarcha en invierno; la pila de sal en capas, montones sobre tablas y bolsas de arpillera (`salmar_campamento.py`); la animación "rastrillar" (`salmar_personaje_bloques.py`, los seis modelos regenerados) con el rastrillo puesto en el mundo desde la mano hasta el fondo del estanque, como la caña (en la mano apuntaba al cielo); los íconos del montón de sal, la bolsa de sal (el de la sal arriba y en las obras) y el rastrillo (los salineros en la ventana de oficios), y el medallón de la salina. De paso: la caña de pescar llevaba pegada la punta de hierro del pico desde el 11b.
- **Lo que se midió y queda para el paso 10:** en las semillas 1234, 7, 99 y 42 la primera orilla de mar plana está a 230–270 m del campamento (que va tierra adentro, junto al agua dulce del pozo). Caminar eso es medio día de juego, y la gente vuelve al campamento a comer, tomar agua y dormir: la salinera de la sonda, puesta en la salina, se fue seis horas de juego a tomar agua a un lago. La salina funciona, pero no rinde hasta que se pueda vivir y comer cerca del trabajo: las casas que se abastecen del paso 10. La sonda deja a la salinera en la salina, comida y tomada, para ver la mecánica, y lo dice.
- **El revisor** no encontró reservas colgadas ni errores en la cuenta de la sal o el guardado. Arreglado lo que marcó: los dos salineros se paraban en el mismo lugar (ahora se les ofrecen las tres columnas y cada uno mira la suya); R no giraba la salina y la ayuda decía que sí (ahora dice "se gira sola hacia el mar"), y con el mar de los dos lados quedaba con el giro de la obra anterior (ahora no se puede: "con el mar de los dos lados: va en una orilla"); y en invierno los estanques se nevaban blancos como techos, que se confundía con la costra de sal: ahora se congelan gris azulados, como el panel 4 (`ice` por instancia en el overlay de la nieve).
- **Verificado:** `sonda_sal.gd` (con el mazo y el menú de verdad: tierra adentro no se puede, en la orilla sí y girada hacia el mar; un día de verano: los estanques con costra, rastrilla con el rastrillo, dos sacos en la pila, la sal cuadra, el panel; con lluvia la sal se disuelve de 6 a ~2 sacos y el panel dice "Ahora no da sal"; en invierno los 18 lados de los estanques, congelados); todas las sondas, la partida emulada de 8 días sin fallas, la regresión de fotos 0 de 14 y 93–145 FPS; 288 pruebas (`test_sal.gd`, 9 nuevas). La sonda de los puestos ahora cuenta las bayas que llegaron a la pila de la recolectora también si ya se las comieron (desde el 11c se comen primero). Fotos: `docs/capturas/sal_11d/sal.png`.

## El paso 10a: la despensa de la casa (3 de diciembre)

Lo pidió el 11d: la salina a ~250 m no rinde porque la gente vuelve al campamento a cada comida. Como en Farthest Frontier, la casa guarda comida y se come ahí. Diseño en `docs/ALDEANOS.md` 5.8.
- **La despensa** (`Sites`): cada choza guarda hasta 12 raciones, por tipo; se guarda con la partida.
- **Llenarla** (opción "despensa"): con 5 o menos (contando lo que viene en camino), uno de la casa va a la pila con comida más cercana y trae 4 raciones de lo que menos tiene la casa, contando lo que ya trae otro (así hay variedad: en la sonda, 4 galletas y 4 quesos). Vacía le gana a su puesto: si no, nadie llenaba la del que trabaja lejos. Con la casa fría y sin leña, la leña va primero.
- **Comer:** primero DÓNDE y después QUÉ: si la casa tiene comida y no queda más de 25 m más lejos que la pila, come en casa lo que menos comió de lo que hay ahí. Al revés (como estaba al principio) iba a la pila por queso con la casa llena de galleta y nadie comía en casa.
- **Bajo techo se pudre a la mitad**; lo podrido de la despensa cuenta como el de las pilas.
- **La cuenta:** pilas + despensas + manos + comido + podrido = lo salvado + lo cosechado, en todas las pruebas y sondas; la barra de arriba y el aviso de "queda comida para…" cuentan las despensas.
- **El panel de la casa:** "Despensa [ícono] 8 / 12" y qué hay ("4 galletas de barco y 4 quesos." o "Vacía: que traigan de las pilas.").
- **El revisor** no encontró fallas en la cuenta ni en las reservas. Arreglado lo que marcó:
  - la despensa mandaba a buscar lo que menos tenía aunque estuviera lejísimos (pescado fresco a 200 m, en la choza del pescador, que encima se pudre rápido): ahora elige por variedad solo entre las pilas que no quedan más de 25 m más lejos que la más cerca de la casa;
  - el aviso de "queda comida para…" contaba las despensas como si fueran de todos: ahora, con las pilas por acabarse, avisa que los de las carpas no comen de las despensas de las casas;
  - lo que se pudre en las despensas se cuenta cada cuarto de hora de juego y no en cada cuadro, contando las reservas una sola vez; los cambios de la despensa van por una señal propia (`pantry_changed`) en vez de `changed`, que rehacía los puestos y el dibujo de la casa en cada comida;
  - el acumulador de lo que se pudre en casa se guarda, y la animación de sacar de la despensa dura lo que dura el paso.
- **Verificado:** `sonda_despensa.gd` (se pone una choza, se mudan cuatro, en un día llegaron 12 raciones a la despensa, los cuatro comieron en casa, la comida cuadra, el panel); la sonda de guardado compara la despensa; 296 pruebas (`test_despensa.gd`, 8 nuevas).

## El paso 10b: el agua de la casa, y los paneles en pausa (3 de diciembre)

La otra mitad de lo que hacía volver a la gente al campamento: la sed aprieta antes que el hambre. Diseño en `docs/ALDEANOS.md` 5.9.
- **El agua de la casa** (`Sites`): hasta 6 tragos; se guarda con la partida.
- **Traerla** (opción "agua"): con 2 o menos (contando la que viene en camino), uno de la casa va al agua más cercana a la casa (el pozo o un lago dulce), llena el balde (paso "llenar", la animación de sacar agua) y trae 4 tragos; lo que no entra se tira. Interrumpido con el balde, el agua se tira: antes, devolver a una pila algo que no tiene pila lo sumaba a la pila 0, la de galleta (el agua se volvía comida).
- **Tomar:** primero DÓNDE, como la comida: si la casa tiene agua y no queda más de 25 m más lejos que el agua más cercana, toma en casa (el paso "beber" con la casa: solo el trago, reservado).
- **El balde** (arte nuevo, procedural como la canasta): duelas de madera con dos aros de hierro y el agua arriba, colgando de la mano (`PeopleView.carried_as` decide cómo se lleva cada cosa).
- **El panel de la casa:** "Agua [balde] 5 / 6", debajo de la despensa.
- **Los paneles en pausa (lo encontró la sonda):** con el juego en pausa el panel de la casa mostraba las caras de los que viven en negro. Dos causas: los paneles se refrescaban con el `delta` del cuadro, que va escalado por la velocidad del juego y en pausa vale 0 (el panel nunca pedía los retratos), y un retrato que no llegaba a dibujarse se guardaba vacío para siempre. Ahora la interfaz (el panel de la obra, la carta del aldeano, la ventana de oficios y la barra de arriba) se refresca con tiempo de verdad (`RealTime`), y un retrato que no salió se vuelve a pedir en vez de guardarse vacío.
- **El revisor** no encontró fallas en el agua de la casa. Arreglado lo que marcó: un retrato que nunca sale se pedía otra vez cada 0,25 s mientras el panel estuviera abierto (ahora se intenta un número fijo de veces: `Portraits._ask`), y la boya, la onda de la pesca y el tiritar se movían en pausa con el reloj de verdad (ahora van con el tiempo del juego: `PeopleView._game_t`).
- **Verificado:** `sonda_despensa.gd` ahora también mira el agua (en un día llegaron 8 tragos, tres tomaron en casa, se vio el balde en la mano, el panel) y las caras con el juego en pausa (espera hasta 4 s a que se dibujen: la primera carga de los modelos a veces tarda más que 900 ms); todas las sondas, la partida emulada de 8 días sin fallas, la regresión de fotos 0 de 14 y 91–97 FPS; 301 pruebas (`test_agua_casa.gd`, 5 nuevas).

## El paso 10c: vivir cerca del trabajo (3 de diciembre, en la PC; sin cerrar)

El que trabaja lejos vive en la casa más cerca de su puesto. Diseño en `docs/ALDEANOS.md` 5.10. Es lo primero hecho en la PC con Windows.
- **Mudarse** (`src/work/homes.gd`, `Homes`, puro): el lugar de cada uno es su edificio si tiene puesto y el campamento si no. Los de las carpas van a la cama libre más cerca de su lugar, si no les suma más de 60 m de camino (`HOME_REACH`: el peón no se va a vivir a 250 m). Entre casas se cambian solo si ahorran 40 m o más (`MOVE_GAIN`), a una cama libre o cambiando con otro. Nunca de una casa a la carpa. El que está adentro se muda al salir.
- **`PeopleSim.rehouse()`:** se revisa al terminarse una casa, cuando cambian los puestos o la gente, y cada 30 s. Al que se muda y estaba yendo a esperar se le corta el plan. Reemplaza el "los primeros N sin casa se mudan" de `main.gd`.
- **El puesto lo toma el que vive más cerca** (`Jobs.base_of`: la puerta de su casa; el de la carpa, desde donde está).
- **El que vive aparte** (más de 60 m del campamento) no va a la plaza y espera en su casa (opción "casa").
- **Los mandados de la casa no se empiezan si no llegan antes de la hora de dormir** (`Decider.too_late`), salvo que la casa esté vacía de eso. Lo encontró la sonda: la salinera salía de noche a buscar comida a 270 m.
- **Lo que se ve:** el aviso ("Se mudan a la choza: Leonor y Zoila, cerca de su puesto en la salina.") y la carta del aldeano ("Vive en la choza, a 12 m de su puesto." o "Duerme en una carpa del campamento.").
- **Las sondas en Windows:** las fotos iban a `/tmp`, que Godot en Windows no puede usar. Ahora todas usan `_fotos()`: `/tmp` en la Mac y la carpeta TEMP en Windows, que en Git Bash también es `/tmp`.
- **Verificado:** 311 pruebas (`test_mudanza.gd`, 10 nuevas), 141 scripts compilan.
- **Lo que mostró `sonda_mudanza.gd` (semilla 1234), y por qué no está cerrado.** La salina queda a 283 m del campamento y la choza a 12 m de la salina. La mudanza anda bien:
  - se mudan los dos salineros y ningún peón;
  - el aviso, la carta y las caras en el panel están;
  - no van a la plaza ni a esperar al campamento.

  Pero desde la choza el agua dulce más cerca queda a 163 m y la comida a 276 m.

  | | Sacos por día | Caminando |
  |---|---|---|
  | Viviendo en el campamento | 3 | 86 % del día |
  | Al lado, día 1 | 0 | se va en llenar la despensa y el agua |
  | Al lado, día 2 | 8 | 39 % |
  | Al lado, días 3 y 4 | 1 y 0 | más del 80 %, otra vez a buscar comida y agua |

  En promedio rinde lo mismo que antes. Algunas noches los agarra lejos y no duermen en la choza (la sonda marca 2 fallas: "rinde más" y "duermen en la choza"). Falta que la casa lejos se abastezca cerca: un pozo que el jugador pone y un granero que llenan los peones (ALDEANOS 5.10).
- **Falta además para cerrar:** el resto de las sondas, la partida emulada, la regresión de fotos, los FPS a ×1 y el revisor independiente.

## El paso 8.2: el arte con la referencia del usuario (3 de diciembre, noche)

El prompt del 8.2 era del 3-dic a la mañana y la imagen no había llegado: la barra, los avisos y las cartas estaban hechos sin referencia. El usuario la generó con el prompt actualizado (con lo nuevo de la barra: la leña, la sal, las moscas, ×5 y Ajustes, y un panel 7 con el panel de la casa) y eligió entre dos versiones: la de los marcos de hierro y bronce (`docs/referencias/fase8/clima_8.2.jpg`), con los íconos del clima en color como la otra (`clima_8.2_alternativa.jpg`: se distinguen de un vistazo y combinan con los de los recursos). Fotos antes y después con `tools/sondas/sonda_interfaz.gd` (nueva: la barra con lluvia y avisos, el panel de una casa y la carta de un aldeano con frío, siempre en el mismo estado).
- **La barra de arriba (panel 1):** más alta (74), madera con marco de hierro, filete de bronce y remaches (`ui_barra`), en tres grupos separados por divisores de bronce con volutas (`ui_divisor`): las medallas grandes de la estación (aro de bronce con puntas de estrella) y del clima (aro de acero con remaches), "Día 4 de primavera" con "07:30 · año 1" debajo y los grados grandes con la palabra abajo; lo que hay con el ícono grande arriba y el número abajo, separados por rayas finas, las raciones con "8 días" al lado y las moscas arriba a la derecha de la comida; la velocidad en botones redondos de bronce con el elegido prendido en naranja (`ui_boton_redondo*`, "1x" como la referencia); y Ajustes con su engranaje (`ui_engranaje`). Todo en `salmar_ui_texturas.py` (numpy, local).
- **Los avisos (panel 3):** cada tira con una medalla y su ícono en vez del rombo de color: la casa, la leña, el martillo de las obras, el hacha de los puestos, la comida, lo podrido, la sal, el pescado, o la advertencia (triángulo amarillo, nuevo) o la campanita (nueva) según el tipo. Lo elige `Notices.icon_for` por el texto, así ninguno de los 23 lugares que avisan tiene que acordarse (con prueba: "leñador" no es "leña", y "Obra puesta: choza… los peones" es una obra).
- **La carta del aldeano (panel 6):** el retrato en una medalla redonda (la cara recortada con `clip_children` y un aro de bronce liso encima) y un ícono en cada necesidad: la comida, el agua, la cama y el corazón (nuevos), la llama y el ánimo. Conserva lo que ya decía (qué hace, por qué, dónde vive).
- **El panel de la casa (panel 7):** las filas de leña, despensa y agua con marco de bronce y sombra y el ícono grande a la izquierda.
- **El revisor** encontró tres cosas, arregladas: la barra tapaba las ayudas de Construir y de Cosechar (ya pasaba con la barra vieja; ahora van debajo de la barra); el globo de la comida decía lo que se pudre solo sobre el número (ahora en toda la celda, también sobre el ícono y las moscas); y `icon_for` elegía mal las mudanzas cerca del puesto ("…cerca de su puesto en la salina" salía con la sal), lo terminado ("Se terminó la choza de la recolectora" salía con la casa) y "ya no queda nada para comer" (ahora: primero las mudanzas, lo terminado es casa o martillo según sea para vivir, y "comer" es comida; con pruebas).
- **Los avisos tapaban la carta abierta** (se vio en la hoja del antes y el después, no en las sondas): con la barra más alta los avisos bajaron, y cinco llegaban al título y a la cruz de cerrar de la carta de la casa y de la del aldeano, las dos abajo a la izquierda. Ahora las cartas se anotan en el grupo `Notices.BELOW` y, con una abierta, los avisos llegan solo hasta su borde (`Notices.fit`, pura y con prueba). Los más nuevos siguen a la vista; los más viejos, abajo, esperan escondidos y vuelven al cerrar la carta. `sonda_interfaz` lo comprueba con las dos cartas y al cerrarlas. El revisor vio dos cosas más, arregladas con prueba (`test_los_avisos_que_esperan`): el que espera escondido no gasta su tiempo (en una ventana baja, la carta de una choza llena deja sin lugar a todos, y una muerte podía vencer sin verse), y un aviso repetido sube arriba (si esperaba escondido, seguía sin verse).
- Arreglos de paso: el globo de la comida perdió la nota de lo que se pudre por un comentario que se tragó el resto de la línea (lo atrapó `sonda_pudre`), y el umbral de verano de esa sonda bajó de 3 a 2 podridos, porque cuántos se comen antes varía con el día.
- Fotos: `docs/capturas/clima_8.2/arte_8.2.png` (antes a la izquierda, después a la derecha: la barra con los avisos, la casa y la carta del aldeano).

## Con puesto nuevo, a trabajar y no a esperar (3 de diciembre, noche)

`sonda_puestos` falló dos de cuatro veces ("la recolectora juntó bayas": 0 en la pila) y la traza por hora (que ahora dice el porqué y, si en la zona no hay qué juntar, el motivo) mostró la causa: el recolector eligió ir a esperar al campamento un momento ANTES de que le dieran el puesto (su porqué: campamento 0.4, sin oficio), y al dárselo nadie lo interrumpió: caminó más de una hora hasta el campamento y esperó ahí de 9 a 15. La mudanza ya hacía decidir de nuevo al que solo iba a esperar a algún lado; el reparto de puestos no. Ahora las dos usan `PeopleSim._rethink_idle`: el que tenía un plan de solo "ir" y "esperar" (el campamento, la plaza, la puerta de su puesto) y cambió de puesto o de casa decide otra vez. Con prueba (`test_con_puesto_nuevo_deja_de_ir_a_esperar`, que sin el arreglo falla igual que la sonda: "va al campamento, espera en el campamento"). El revisor no encontró casos en que cortar sea un error (los únicos planes de solo ir y esperar son los de ocio: campamento, puesto, casa y plaza, sin nada en la mano ni reservas), y dejó un aviso para el paso 12: igual que `_urgent`, `_rethink_idle` reconoce el ocio por la FORMA del plan, no por su intención; una huida armada con ir y esperar (por `assign`) se cortaría al cambiar el reparto. Cuando llegue la huida, marcar el ocio desde el Decider (un campo en el plan) y que los dos miren eso.

`sonda_mudanza` falla dos chequeos en tres corridas seguidas ("viviendo al lado rinde más": 3 contra 3; "duermen en la choza nueva": 88 %): no es casualidad, es el 10c abierto. Viviendo al lado de la salina caminan 270 m por la comida y 160 m por el agua, y un día rinden 8 sacos y otro 0 o 1. Es lo que espera la decisión del pozo y el granero (punto 1 de abajo).

## El 10c cerrado: el pozo y el granero del barrio (3 de diciembre, noche)

El usuario eligió cerrar el 10c como Manor Lords y Farthest Frontier: un **pozo** que pone el jugador y un **granero** que llenan los peones (docs/ALDEANOS.md 5.10).
- **El pozo** (Z): `Sites.BUILDINGS.pozo`, solo donde hay agua dulce debajo (`Sites.well_why_not` con la capa "groundwater" de SoilPlanner y la sal: cerca del mar sale salobre). Terminado entra en las fuentes de agua del Decider (`Sites.water_points`, junto al pozo viejo y los lagos). Modelo: el del pozo viejo (`pozo.glb`), ya en el estilo del juego, hasta la referencia.
- **El granero** (O): `Sites.BUILDINGS.granero`, cuatro pilas adelante (galleta, pescado salado, queso, manzanas; de a dos con la escalerita en el medio), bajo techo (`techo` en `yard_piles`, `Stocks.add_pile(..., roof)`: se pudre a HOME_ROT y sin lluvia). Lo llenan los peones libres: `Granary.next_haul` (nuevo, puro) elige lo que más le falta y la pila de donde traerlo (a GRANARY_MIN_M m o más, nunca de otro granero), opción "granero" del Decider (0,53: después de construir, acarrear y cosechar lo marcado), lo en camino se cuenta en `Sites.expect_granary`/`granary_coming` y se suelta en "dejar". Modelo nuevo en `salmar_obras.py` (`granary`): troncos como la choza, pilotes de piedra con sombrero, piso de tablas, techo de paja, puerta con escalerita y sacos; íconos del menú con `salmar_iconos.py`. El panel dice qué guarda, qué viene y, si nadie le trae nada, por qué (`SiteCard.granary_words`).
- **Un bug viejo que destapó el granero:** comer de una pila mandaba siempre a sentarse en el campamento; la salinera sacaba queso del granero a 8 m de su casa y caminaba 276 m para comerlo, y la noche la agarraba lejos. Ahora lo de una pila a más de NEIGHBOR_M m del campamento se come al lado (`Decider.eats_at_camp`).
- **Otro bug, mío y repetido:** un comentario en el medio de una línea se tragó `"bed"`, `"harvest"` y `"sites"` del contexto del Decider (lo atrapó la prueba del bucle del granero: el peón no veía el granero). Es la tercera vez en el día que un comentario al final de una expresión se come código: van siempre en su propia línea.
- **Medido** (sonda_mudanza): sal por día 3 en el campamento y 7,3 viviendo al lado (0, 7, 11, 4); caminando 31–36 % del día (antes 84–92 %); duermen en la choza todas las noches desde el día 2 (el día de la mudanza el granero y la despensa arrancan vacíos: la sonda cuenta el sueño y la sal desde el día 2); el granero llegó a 38 raciones. La sonda ahora pone el granero y el pozo y fotografía su panel.
- Pruebas: `test_granero.gd` (13: dónde cavar, el pozo da agua, el vecino toma del pozo nuevo, qué le falta al granero, lejos del campamento, de un granero a otro no, bajo techo, el Decider, el bucle sin perder una ración, el vecino llena la despensa ahí, se come al lado, el panel); 327 en total.
- **El revisor** no encontró bugs en la conservación, el `release` nuevo de "dejar", los graneros entre sí, el guardado del techo (las pilas de obra se rearman al cargar) ni el pozo; marcó tres detalles, arreglados con prueba (`test_lo_del_revisor`): `Sites.load_state` no vaciaba `_granary_carriers`; la sed que despierta y la urgencia no veían los pozos nuevos (`PeopleSim.has_water`: en un mapa sin pozo viejo ni lagos la gente podía pasar la noche sin tomar); y `Granary.next_haul` buscaba la obra de cada pila por cada pila (ahora `Granary.ids_of` una vez por decisión, y sin granero no cuesta nada).
- **El arte del granero que está en el juego es provisorio:** lo armé sin esperar la referencia, con un prompt que no seguía la plantilla de siempre; el usuario lo marcó ("¿por qué ya no me pides referencias?"). El prompt bueno está en `docs/referencias/prompt_10c_pozo_granero.md`; con su imagen se rehacen el granero, el pozo nuevo y, si se entiende, el mapa del agua al poner un pozo.

## El arte del 10c con la referencia del usuario (3 de diciembre, noche)

El usuario generó la referencia con el prompt de la plantilla de siempre (`docs/referencias/prompt_10c_pozo_granero.md` → `docs/referencias/fase10/pozo_granero_10c.jpg`, ocho paneles). Lo que salió de cada panel:
- **1, el pozo del barrio** (`salmar_obras.py`, `village_well` → `pozo_aldea.glb`; `Sites.BUILDINGS.pozo.modelo`): aro de piedras de campo en hiladas trabadas (`stone_ring`), empedrado redondo de lajas, dos postes con tornapuntas, el torno con la soga enrollada y la manivela, el balde colgando y otro lleno en el suelo (`bucket`), el abrevadero de piedra con agua adelante a la izquierda y el techo de paja empinado a lo largo del torno. El pozo viejo del campamento (`pozo.glb`) queda como es.
- **2 y 5, a medio hacer** (`well_frame` → `armazon_pozo`, `granary_frame` → `armazon_granero`; `armazon` en `Sites`): una hilada y media del aro con las piedras que faltan apiladas y la soga en rollo; el granero con los pilotes, el piso y cuatro hiladas sin techo, la escalera apoyada y troncos al costado. Suben primero (FRAME_UNTIL) y después el edificio adentro, como la choza.
- **3, poner un pozo** (`SoilView.WELL`, `soil_alpha` en `soil.gdshaderinc`): mientras se pone un pozo el suelo se tiñe solo donde hay agua, más azul cuanta más (se ven las hondonadas), violeta lo salobre, lo seco como está; el fantasma verde o rojo con el motivo ("el agua sale salobre: más lejos del mar"); al salir vuelve la capa que había (`BuildTool._soil_before`). El panel F8 suma la capa nueva.
- **4, el granero**: ya se parecía (pilotes, escalera, pilas adelante); se le cambiaron los pilotes por bloques redondos con tapa, la escalerita por una escalera de mano (`ladder`) y los sacos al costado que se ve.
- **6, llevar comida**: la comida que va al granero (GRANARY_CARRY o más) va al hombro en un saco de arpillera (`PeopleView.shoulder_kind`, `_sack_mesh`); las manzanas, en canasta en la mano, como en la referencia.
- **7, el panel**: una fila por comida con su ícono y "8 / 10" (`SiteCard._granary_rows`) y abajo quién se lo llena o por qué nadie (`granary_note`).
- **8, los íconos**: el granero y el pozo del menú y del panel salen de sus modelos (`salmar_iconos.py`; el del pozo de `pozo_aldea`); íconos nuevos de comida: la galleta de barco con sus agujeritos, el queso con la cuña y el pescado salado abierto con sal (`biscuit`, `cheese`, `salted_fish`).
- Sonda nueva `sonda_granero.gd` (12 chequeos y 8 fotos: el granero de frente, el pozo, los dos a medio hacer, poner un pozo tierra adentro y en la costa, el saco al hombro de cerca y el panel). 330 pruebas.
- **El revisor** marcó cuatro cosas, arregladas: cargar una partida con el pozo en la mano dejaba el suelo pintado (`SoilView.view` es estática; ahora `BuildTool._exit_tree` la devuelve y `main` nunca arranca con la capa del pozo); cambiar de capa en F8 mientras se pone un pozo se perdía al salir (ahora queda la elegida); la clave del caché de lo que se lleva usaba `mini(n, 2)` y un cuerpo reusado podía quedar con la canasta en vez del saco (ahora la clave es lo que se dibuja); y el violeta de lo salobre empezaba en sal 0,28 cuando el pozo da agua dulce hasta 0,35 (ahora cruza en 0,35). La capa del pozo quedó en `BuildTool._sync_soil`, con prueba (`test_la_capa_del_pozo_vuelve`).

## El paso 11e: el saladero (3 de diciembre, noche)

El pescado fresco dura 2 días y el salado 160: el saladero (U) convierte uno en otro con la sal de las salinas (docs/ALDEANOS.md 5.11; arte con el panel 5 de la referencia de la sal).
- **Lógica:** `Sites.BUILDINGS.saladero` (un puesto, `sala` = de pescado fresco a pescado salado con sal, `mesa`), `Sites.table_of`/`salt_for_fish`/`store_salt`/`use_salt` (la sal guardada en `s["sal"]`, que ya se guardaba con la partida), la rama "sala" del Decider (`job_salt` primero una bolsa, `job_fish` después el pescado, `salt_wait` por qué espera), los pasos `guardar_sal` y `salar` (Plan + PeopleSim), `Stocks.consumed` y `produced_food` neto (lo que se vuelve otra comida no es comida nueva: si no, todas las sondas de conservación habrían fallado al salar).
- **Lo que se ve:** galpón abierto de tablas con techo de paja, barriles y bolsas de sal abiertas, la mesa con pescados abiertos bajo sal gruesa, el secadero en A con pescados colgados (`salmar_obras.py`, `salting_house`, `split_fish`, `barrel`); ícono del menú; la bolsa de sal ahora va al hombro en un saco (también la de los salineros, que antes era una cajita en la mano que no se veía); el panel dice la sal y el pescado; la fila de los saladeros en la ventana de oficios (la vigila `test_lena`, que la encontró faltando).
- **Medido:** `sonda_saladero.gd`: con 20 frescos y 3 bolsas cerca, 2 bolsas guardadas y 10 pescados salados; la gente se comió 9 frescos; ni pescado ni sal perdidos. Pruebas: `test_saladero.gd` (7). 337 en total.
- **El revisor** confirmó la conservación, las reservas y que nada de la salina toca la sal del saladero; marcó tres cosas, arregladas: si no se llegaba a la mesa el saladero nunca quedaba de lado (faltaban "salar" y "guardar_sal" en `_unreachable_work`, con su aviso "No llegan a la mesa del saladero"); salar no contaba como moverse para el frío (`felt_of`); y salar usaba la animación de agarrar, que se queda agachada quieta: ahora el golpe de trabajo que se repite, con las manos vacías (el pescado ya está en la mesa). Con prueba (`test_lo_del_revisor`).

## La siembra y la cosecha: el análisis, la decisión y la lógica pura (3 y 4 de diciembre, noche)

El usuario pidió investigar cómo lo hacen Manor Lords y Farthest Frontier antes de hacerlo y, al irse a dormir, que decidiera solo. Un agente investigó con fuentes (ML 0.8.117, que rehízo la agricultura en oct-2026; FF 1.1.0); el análisis completo, la comparación y las 16 decisiones con su porqué están en `docs/SIEMBRA.md`. En corto: **el juego de ML** (la granja con su gente y su área, campos a mano, el calendario por estación, la línea de tiempo) **con el suelo de FF** (fertilidad por celda que se gasta y se repone y persiste, tolerancias al clima por cultivo, el rinde "previsto / base" con su porqué), evitando lo que más critican de los dos: campos grandes que no se terminan, cosechas que se borraban sin aviso, enfermedades que no se ven venir y, en los dos, mover a mano a los granjeros cada estación (acá el cupo de la granja sigue a la estación solo). El GDD ya pedía semillas (la caja del naufragio), campos trazados a mano, rotación y la cadena trigo → molino → panadería.
- **La lógica pura, hecha y probada:** `PeopleBalance.CROPS` (trigo de invierno, nabo, habas, lino; nuevos `nabo`, `habas`, `grano`, `gavilla`, `lino`), `Farming` (el calendario: arar en la estación de la siembra o la anterior, nunca en invierno; sembrar en su estación; crecer sin contar el invierno, donde el trigo duerme; la helada y la sequía por cultivo, con el agua de abajo que amortigua la sequía; lo sembrado a medias crece en lo sembrado; el invierno se lleva lo de primavera sin cosechar, con aviso; la gracia de lo maduro; el cansancio; el rinde previsto con su porqué; la cosecha de a franjas que suma justo el total y aparta la semilla; un cultivo por campo por año: cerrado el año, el campo descansa hasta la primavera), `FieldSoil` (la fertilidad viva por celda del mundo, con el mapa de SoilPlanner como techo, que persiste aunque se borre el campo) y `Fields` (la lista con su guardado, el reparto de a franjas entre los labradores de una granja, el paso de los días y las estaciones). Pruebas: `test_siembra.gd` (10) y `test_campos.gd` (4).
- Al escribir la prueba de tres años apareció un error de diseño: con el nabo de 6 días, un campo sembraba nabo y habas en la misma primavera (dos cultivos por año). Ahora, cerrado su año de la rotación, el campo descansa hasta la primavera.
- El prompt de referencias con la plantilla de siempre quedó en `docs/referencias/prompt_siembra.md`: el arte (la granja, el campo en cada etapa, los cultivos, la trilla, el panel con la línea de tiempo) espera la imagen del usuario.

## La siembra, parte 2: la granja y los campos en la simulación (4 de diciembre, madrugada)

Sin nada visible todavía (el arte espera la imagen del usuario, `docs/referencias/prompt_siembra.md`), pero entero en la simulación y probado en el bucle:
- **La granja** (`Sites.BUILDINGS.granja`, sin entrar al menú hasta tener su modelo): 4 labradores, un área de 45 m, la era de trillar y cinco pilas (nabos, habas, gavillas, grano, lino). Es comida: el automático la llena primero (`Jobs.FIRST`), y **en invierno la topa en WINTER_FARMERS** (`Jobs.cupos(…, season)`): el resto vuelve a otros puestos solo (decisión 3); lo que fija el jugador no se toca.
- **Las semillas** (`Stocks.seeds`, guardadas en "semillas"): las del naufragio (`SEEDS_START`); sembrar las gasta, la cosecha aparta SEED_KEEP; sin semilla, la granja espera y dice cuál falta (`Decider.farm_wait`).
- **Los labradores** (rama "granja" del Decider): toman una franja del campo de su área con más prioridad y más cerca (`Fields.next_job`, `reserve_field`), van a su lugar (`Fields.strip_spot`, que avanza de un borde al otro) y la trabajan (paso `campo`: arar, sembrar o cosechar, FIELD_S por celda; al terminar se revalida que el campo siga pidiendo eso). Cosechando, lo de la franja va a la mano y a la pila de la granja (el trigo en gavillas); al terminar el campo, el suelo baja (o sube, las habas). Sin trabajo de campo y con gavillas, **trillan** en la era (paso `trillar`: una gavilla da THRESH_GIVES de grano).
- **Los días** (`Fields.tick` en `PeopleSim.step`): crecen, la helada y la sequía del clima (con el agua de abajo del lugar), el cambio de estación (lo sembrado a medias, lo que hiela el invierno con su aviso, el barbecho que repone el suelo). El techo de cada celda es la fertilidad del mapa (`PeopleSim.soil_ceiling`).
- **Los avisos:** el día antes del invierno, qué se va a helar sin cosechar (`Farming.winter_warning`); al llegar, lo que se heló.
- Pruebas: `test_granja.gd` (5: el cupo por estación, el Decider, **una primavera entera en el bucle** —aran, siembran gastando la semilla justa, crece, cosechan de a franjas, lo llevan a la granja y apartan semilla, sin perder un nabo—, la trilla y la semilla guardada) y el aviso en `test_siembra.gd`. 357 en total.
- **El revisor** confirmó la conservación, las franjas (se sueltan al terminar, al fallar, al interrumpir y al cargar), `Fields.tick` y el tope de invierno; marcó dos cosas, arregladas con prueba: un campo (o la era) al que no se llega se trabajaba desde la orilla sin aviso (ahora `Fields.mark_unreachable`/`blocked` y el paso `campo` y `trillar` en `_unreachable_work`, con su aviso: `test_un_campo_al_que_no_se_llega`); y la semilla no se reservaba por campo, así que con semilla para uno se sembraban dos a medias (ahora un campo se empieza solo si alcanza para él entero, contando lo que piden los ya empezados). Y dejó anotado para la parte 3: cuando la granja entre al menú, `SitesView` y el fantasma de `BuildTool` cargan su modelo sin chequear que exista.
- **Las gavillas se pudren** al aire (decisión 13): `ITEMS.gavilla.vida` (10 días a 15 °C; con lluvia, el doble de rápido; bajo techo, la mitad y sin lluvia), con su propia cuenta (`Stocks.spoiled_items`, guardada en "podrido_cosas") para no tocar la de la comida; trillarlas a tiempo las conserva. Con prueba (`test_las_gavillas_se_pudren`).

## La siembra: el primer año emulado y la calibración (4 de diciembre, madrugada)

`partida_emulada.gd` ganó `siembra=1`: el jugador emulado pone una granja el día 2 y, terminada, traza tres campos (nabos, habas y uno de trigo para el otoño) y le pasa la gente de la recolectora (la corrida de siempre, sin la opción, no cambia). Un año entero (`dias=28 siembra=1`, semilla 1234):
- **Con los números del primer diseño, todos murieron de hambre entre el día 20 y el 22.** Lo salvado del naufragio se acabó el día 15; los dos campos de 5 × 5 dieron 57 raciones en todo el año (23 nabos y 22 habas más la semilla); la gente come unas 14 raciones por día (390 por año). La fertilidad del mapa cerca del campamento no es el problema (0,6 a 0,75 en las semillas 1234, 7 y 99, medido con una sonda de un solo uso).
- **Dos errores míos, corregidos:** (1) la tolerancia al clima se aplicaba entera **cada día** (tres días de sequía se llevaban el 80 % del nabo, cuando su tolerancia, como en Farthest Frontier, es lo que pierde en todo el evento): ahora cada día de clima pleno saca CLIMATE_HIT (0,15) de su tolerancia; (2) los rindes eran bajos contra lo que come la gente: nabo 6 por celda (antes 4), habas 4,5 (3), trigo 4 gavillas = 8 de grano (2,5), lino 3 (2); la semilla baja a 0,15 por celda (0,2 el trigo) para que un campo más grande se pueda sembrar con lo del naufragio. El jugador emulado traza campos de 7 × 7.
- El registro de la siembra ahora dice el suelo, su techo y la salud de cada campo.
- **Segunda corrida (rindes nuevos):** el campo de nabos dio 151 y la comida duró hasta el día 21 (antes, 15), pero las habas nunca se sembraron (los campos se trazaron el día 4 y con 2 labradores no llegaron a arar antes de que terminara la primavera: es la regla, la ventana se pierde) y el invierno los mató de frío: el jugador emulado nunca levantaba chozas.
- **Tercera corrida** (el jugador emulado juega el año como quien piensa en el invierno: granja el día 1, 3 labradores, los campos apenas está la granja, dos chozas en verano): **la siembra alimenta**: los tres campos dieron 319 (142 nabos, 129 habas y la semilla), nadie murió de hambre y sobraron 38 raciones. **Pero todos murieron de frío entre el día 23 y el 25 con las dos chozas hechas**: en el año se talaron 39 troncos, 37 se fueron en obras y solo se partieron 2 en leña. Con 6 adultos y 3 en la granja no quedó ningún peón (el pescador nunca se terminó), y el cupo de la granja, fijo, no bajó en invierno.
- **Cuarta corrida** (en otoño el jugador emulado baja la granja a un labrador, pone 2 en el leñador y 2 en la leñera y marca árboles): igual, nadie de hambre (sobran 44) y todos de frío. **En todo el año no se partió ni un tronco**: los árboles marcados los talan los peones y no quedaba ninguno (6 adultos, todos con puesto), la zona del leñador se agotó, y la leñera no parte mientras una obra espera troncos (el pescador, sin peones para levantarlo, los esperó todo el año).
- **Lo que queda claro:** la siembra hace su parte (con una estrategia razonable alimenta a los 8 y sobra); lo que no deja pasar el primer invierno es la madera y la leña: cómo reparte a la gente una aldea chica (6 adultos para granja, leñador, leñera, pescador y peones), la zona del leñador que se agota sin que nadie la mueva, y la leñera que cede ante una obra trabada. Es el paso 11 (pasar el primer invierno), y lo dejo para decidirlo con el usuario en vez de seguir afinando años emulados de noche.

## La siembra, parte 3: el arte y la interfaz con las siete referencias del usuario (4 de diciembre, mañana)

El usuario mandó las siete imágenes (`docs/referencias/fase11/siembra_1_granja.jpg` … `siembra_7_iconos.jpg`, con el prompt de `docs/referencias/prompt_siembra.md`) y pidió seguir en bucle hasta terminar. Cinco piezas, cada una verificada en el juego con su sonda y su commit:
- **Los íconos** (`salmar_iconos.py`, `build_farming`, grupo "siembra"): la gavilla, el grano, el nabo, las habas, el lino, la bolsa de semillas, la hoz, el arado, el mayal, el barbecho, el campo arado, la helada, la sequía, la gavilla podrida y la rueda del año, con la misma cámara, tinta y sombra que los demás. Se arregló de paso un giro de escena que dejaba un cubo suelto (Blender no había actualizado la matriz del último objeto).
- **La granja** (`salmar_obras.py`, `farmhouse`/`farmhouse_frame`; tecla J): la casa de troncos con la cumbrera a lo largo del frente y el techo de paja en manojos desparejos, el alero abierto al hastial izquierdo con la era y las herramientas colgadas, el pajar y el barril de lluvia; el armazón; y las cinco pilas del patio en capas (`salmar_campamento.py`): nabos en cajón, habas en bolsas sobre tarima, parvas de gavillas, el grano bajo el alero y el lino contra el caballete. `Sites` sigue al modelo (la era bajo el alero, las pilas afuera de la casa). El panel de la granja leía `info.cosecha` y reventaba (lo encontró `sonda_granja.gd`).
- **Los campos** (`FieldsView`, `crop.gdshader`, `salmar_cultivos.py`): surcos de verdad, facetados, en las celdas que no son pasto y en el orden del trabajo (a medio arar, a medio sembrar, a medio cosechar se ve tal cual), con el color de cada estado y el borde del terrón; las matas de los cuatro cultivos en sus tres etapas en un MultiMesh por campo; por instancia lo que creció, la salud (lo seco amarillea), lo tardío (se vence) y lo que mató el invierno (tirado y pardo); la helada y la nieve de los globales: el trigo de invierno asoma verde. El pasto del terreno se saca de las celdas trabajadas y vuelve si se quita el campo. Las gavillas que se pudren en la pila de la granja se ven mohosas.
- **La interfaz:** trazar un campo (`FieldTool`, C o el botón de la granja: arrastrar de esquina a esquina, la fertilidad pintada por celda, el borde verde o rojo con el porqué, el tamaño en el medio; tiene que caer en el área de una granja); el panel del campo (`FieldCard`: la rotación en tres medallones, la línea del año con cuándo se ara, se siembra y se cosecha y la marca de hoy, la fertilidad con su techo y hacia dónde va, el rinde previsto con su porqué, qué está pasando, quiénes lo trabajan, la prioridad, «Cosechar ya» y quitar el campo); la granja con sus semillas y las gavillas que esperan la era; avisos con ícono y uno nuevo cuando falta semilla para lo que toca sembrar. «Cosechar ya» rinde la parte que alcanzó a crecer (`Farming.harvest_now`, razón "temprano", se guarda).
- **El trabajo:** tres acciones nuevas en `salmar_personaje_bloques.py` (sembrar al voleo, la hoz agachado, arrancar en cuclillas; los seis modelos regenerados) más cavar con la azada para arar y el golpe de talar con el mayal para trillar; la gavilla y el lino al hombro como un atado de tallos con las espigas atrás, el grano en su bolsa, la bolsa de semillas al sembrar. El paso del campo lleva su cultivo (para elegir la hoz o arrancar).
- **Dos errores que no se veían en las pruebas:** el suelo del campo sin normales quedaba pardo bajo la nieve; y en la línea del año el arado y la bolsa salían como cuadrados blancos: un `load()` dentro de `_draw` se libera al salir y el lienzo dibuja una textura borrada (la hoz andaba porque la ventana de oficios ya la tenía cargada).
- **El revisor** confirmó el orden de la entrada entre herramientas y paneles, «Cosechar ya», el calendario, las animaciones y que las gavillas podridas van aparte de la comida. Marcó cuatro bugs, arreglados con prueba o con chequeo en la sonda: se podía construir encima de un campo (`BuildTool.on_field`); con la herramienta de trazar (y la de construir) la rueda no hacía zoom; quitar un campo dejaba un pelado sin pasto (ahora vuelve); y el año en marcha de la rotación no se veía resaltado (el estilo deshabilitado). Y dos sospechas, medidas y resueltas: un campo podía tapar matas de bayas o lugares de pesca (ahora no se traza encima), y rehacer un campo grande en cada franja costaba: medido en un campo de 10 × 10, 44 ms por franja cosechada; ahora el suelo usa las alturas guardadas por campo y arreglos armados a mano, y las matas se arman una vez por etapa (cosechar solo achica cuántas se muestran): 10,8 ms por franja, 4,7 ms por franja arada. También: quitar un campo suelta sus franjas, y un arrastre soltado sobre un panel ya no sigue pegado.
- Sondas nuevas: `sonda_granja.gd`, `sonda_campos.gd` (doce campos en doce estados, 118 FPS, la nieve, lo que cuesta rehacer), `sonda_campo_ui.gd`, `sonda_trabajo_campo.gd`. Pruebas: `test_campos_vista.gd`, `test_campo_interfaz.gd`; 396 en total.
- **El lote completo** (las 25 sondas, la partida de 8 días, la de la siembra, la regresión y el rendimiento) encontró una más: con la granja el menú de construir tenía 11 entradas y en una pantalla de 900 px se salía por arriba (la de la choza quedaba afuera y `sonda_choza` no la podía clicar): ahora va en dos columnas. Todo lo demás en verde: la regresión, 0 de 14 fotos para revisar; el rendimiento, 120 FPS.
- **El año emulado con todo a la vista** (`partida_emulada.gd semilla=1234 dias=28 siembra=1 fotos=1`, una foto de la granja a mediodía día por medio): se ven los campos trazados, arados por franjas, sembrados a medias, las hileras de habas creciendo con los labradores adentro, lo cosechado y la nieve sobre el trigo de invierno. La siembra alimenta: 347 cosechados (171 nabos, 121 habas y la semilla), nadie de hambre, sobran 28 a 57 raciones. Y otra vez el frío: murieron 5 de los 8 entre el día 23 y el 26 (se partieron 7 troncos, 21 atados de leña; una de las dos chozas no se terminó). Es el paso 11, a decidir con el usuario.

## El primer invierno (paso 11): la leñera tala sola, la leña arriba y el aviso de otoño (4 de diciembre, tarde)

El año emulado de la siembra alimentaba a los 8 pero el frío mataba a 5. Con el usuario (`docs/ALDEANOS.md`, sección 5.12) se decidió hacerlo como Manor Lords y Farthest Frontier, sin mover gente solo:
- **La leñera tala sola**: tiene su zona (24 m), como el leñador; el hachero tala un árbol, lo parte ahí mismo (1 tronco → 3 atados) y lleva los atados a la pila de la leñera. Los troncos de las pilas quedan para las obras. Se fue el tajo.
- **Una casa quema la mitad**: (15 − aire) ÷ 12 atados por día, con tope de 2; a −2 °C, 1,4 por día.
- **La meta de la leñera** (los límites de Farthest Frontier): la sugerida es 13 atados por casa más 6 de reserva; el panel la cambia con − y + (de a 5) y vuelve a la sugerida; los hacheros esperan en su puesto al llegar ("hay leña para el invierno (32 de 32)") y vuelven a talar cuando baja. Se guarda.
- **La leña arriba** (el barril de Manor Lords): lo que hay en las pilas y en las casas, y para cuántos días de invierno alcanza, en rojo si son menos de 7.
- **El aviso de otoño**, día por medio, si lo guardado no alcanza: dice cuántos días alcanza y qué hacer.
- Quien se calienta en su casa fría sin leña sale a buscarla apenas aparece en una pila (a los 3 s y no a los 50: la leñera tala lejos y la leña llega a media tarde).

**Lo que encontró el año emulado, con una columna nueva de leña por día y lo último que se vio de cada muerto:**
- La meta contaba solo las casas terminadas: mientras se levantaban las chozas era la reserva sola (6) y la leñera se paraba. Ahora cuenta las casas con gente y, mientras haya quien duerma sin casa, las vacías y las que están en obra para ellos.
- El leñador agotaba su zona hacia el día 12 y nadie se enteraba: las chozas no se terminaban y morían los 8 de frío en carpas. Ahora hay un **aviso de zona agotada** (como el "no hay árboles en el área" de Farthest Frontier), de hora en hora y una vez por edificio, con el ícono del hacha, la canasta o el pez; solo cuenta lo que no vuelve (un árbol talado, no una mata recogida). La leñera que llegó a su meta no avisa: espera.
- El jugador emulado jugaba el otoño de antes (subía el leñador y marcaba árboles para partir): no quedaba ningún peón que llevara troncos a las obras y la choza del pescador quedaba en el 20 % con 24 troncos en la pila. Ahora solo sube la leñera, y lee el aviso de la zona y la mueve.

**El revisor** confirmó la conservación de la madera y la leña, la meta y la barra. Marcó cuatro cosas, arregladas con prueba: el corte de "abrigarse" sacaba también a los niños y a todos de noche, que no pueden ir a buscar leña (entraban y salían cada 3 s); el aviso de otoño decía "la leñera tala" aunque no hubiera leñera, no tuviera hacheros, árboles ni meta suficiente (ahora dice lo que de verdad la frena); las casas vacías contaban para la meta y para los días; y partir convertía siempre un tronco aunque trajera más.

**El año emulado al cerrar el paso** (`partida_emulada.gd semilla=1234 dias=28 siembra=1 fotos=1`): **nadie muere de frío**. La leñera llega a 30 de 32 el día 15; en el invierno hay 23 a 30 atados en la pila y 8 a 10 en las casas, se queman 23,5 y la barra dice "alcanza 12 días"; se terminan las dos chozas y la del pescador. Lo que falta ahora es **comida**: se acaba el día 26 y 4 mueren de hambre los dos últimos días del invierno (los tres campos de 7 × 7 dan 293 nabos y habas; al empezar el invierno quedan 67 raciones y se comen unas 23 por día). Es una decisión de equilibrio, a ver con el usuario.

**El lote completo**: las 25 sondas, la partida de 8 días, la de la siembra, la regresión (0 de 14 fotos para revisar) y el rendimiento (120 FPS), en verde. `sonda_despensa` falló una vez en el lote (en pausa, las caras de la casa todavía sin retrato) y pasó entera las dos veces que se la corrió sola: el retrato tarda más con la máquina cargada.

## Los campos de cuatro puntos, como Manor Lords (4 de diciembre, noche)

El usuario marcó que en Manor Lords los campos no son cuadrados: el jugador les da la forma con cuatro puntos. Investigado (`docs/SIEMBRA.md`, sección 4): cuatro puntos, cualquier figura de cuatro lados, los dos primeros son el frente, se pegan a lo que hay al lado, sin cuadrícula. Lo hecho:
- **La figura** (`FieldShape`, puro y con pruebas): las esquinas en el orden del campo (el frente primero), qué figura sirve (convexa, sin esquinas de menos de 30°, de 8 m de ancho y lados de hasta 64 m; de 9 a 100 celdas), la grilla de celdas de 4 m alineada al frente (una celda es del campo si su centro cae adentro), las puntas del borde con su celda dueña, el recorte, lo que se pisa y la distancia.
- **El modelo**: el campo guarda sus cuatro esquinas; de ahí salen las celdas, el orden del trabajo, la fertilidad, la semilla y el rinde. Se guarda con sus esquinas; los campos de antes cargan como sus cuatro esquinas y dan las mismas celdas en el mismo orden.
- **El dibujo**: cada celda se recorta al borde (el terrón baja también por el lado recortado) y las puntas se dibujan con su dueña: el borde se ve liso. Los surcos ahora corren **a lo largo del frente** (antes iban de frente a fondo) y las matas, el rastrojo y las flores van solo adentro.
- **Trazar**: clic, clic (el frente), el paralelogramo hacia el mouse, tercer y cuarto clic; las esquinas se arrastran; Enter o un clic adentro lo traza; el clic derecho borra la última. Arrastrar de entrada traza un rectángulo para ajustar. Las esquinas se pegan a las de los otros campos y a sus bordes. La ayuda dice celdas y m² o por qué no.
- **El revisor** confirmó la orientación de las caras (la nieve), el terrón, el recorte, los índices de alturas, que un rectángulo viejo da lo mismo que antes y que la forma calculada no se guarda ni queda vieja. Marcó siete cosas, todas arregladas: el clic derecho mientras se arrastraba una esquina rompía (ahora la suelta); la vista previa de una figura que no sirve dibujaba todas sus celdas aunque fuera enorme (con el mouse en el horizonte, cientos de miles: ahora solo el borde rojo); el suelo se muestreaba poco a lo largo de un lado torcido (ahora cada 4 m y en el centro de cada celda); buscar la celda de una mata de pasto recorría la lista entera; el suelo de las celdas cortadas se recortaba entero en cada franja (ahora solo los cuadritos que cruzan el borde); un campo guardado justo en un tope podía perderse al cargar (al cargar se pide menos que al trazar); y una esquina se pegaba dos veces.
- **Medido y el lote:** un campo torcido de 87 celdas (27 cortadas por el borde) cuesta 6 ms por franja arada y 18 ms en el peor caso al cosechar; el lote completo en verde (25 sondas, las dos partidas, la regresión 0 de 14, el rendimiento).
- **Para trabajar en paralelo:** con `SALMAR_SONDAS=nombre` las partidas de las sondas van a `user://salmar/sondas_nombre`, así dos sesiones con sondas a la vez no se pisan.

## La logística y la vida: las decisiones, las referencias y las metas por edificio (paso 10·1) (4 de diciembre, tarde)

El usuario eligió hacer nosotros la logística (paso 10) y la vida (11.5), y que otra sesión pula la cosecha en su rama (`pulido-cosecha`). Se investigó cómo lo hacen Manor Lords y Farthest Frontier (y el cementerio de Farthest Frontier a fondo), el usuario decidió (`docs/ALDEANOS.md` 5.13 y 5.14), mandó las ocho referencias (`docs/referencias/fase10/logistica_*.jpg`, `fase11/vida_*.jpg`) y pidió ir de lo fácil a lo difícil, con el mercado y la muerte partidos en piezas y trabajados con calma (5.15). La llegada por mar, simple: un aviso, el bote, caminan a la aldea.

**10·1 Las metas por edificio** (como los límites de producción de Farthest Frontier; panel 1, 5 y 6 de la referencia de la interfaz):
- La recolectora, el pescador, la salina, el saladero y el leñador tienen en su panel "Parar y volver solo", "Parar en" y "Volver bajo" (− y +, con el aro tachado y las flechas de la referencia) y una barra con lo que hay y las dos marcas. Al llegar al tope el edificio para y su gente espera en su puesto con el porqué ("hay 12 puñados de bayas: para hasta que baje de 5"); cuando baja, vuelve sola y dejan la espera enseguida. El aviso: "La choza de la recolectora paró: hay 12 puñados de bayas guardados", con el producto y el aro tachado encima (las medallas de los avisos ahora aceptan algo encima).
- Cuenta lo que hay en la aldea: las pilas, las despensas de las casas con gente y lo que va en la mano. Entre las dos marcas hay por lo menos 5 de margen (con 1, cada vecino que sacaba para su despensa lo hacía arrancar y parar) y "volver bajo" es de 1 para arriba (con 0 no volvía nunca: lo encontró la sonda). Se revisa cada 0,25 s, sumando cada producto una vez. Se guarda.
- Dos íconos nuevos en `salmar_iconos.py` (grupo "logistica"): parar y volver.
- **El revisor** confirmó la histéresis, qué cuenta, la obra y la carga, que con la meta apagada nada cambia, y el panel. Marcó y se arregló: subir el tope de uno parado no lo hacía volver; lo que va en la mano no contaba; el chequeo de cada cuadro; el aviso de un edificio sin gente; las despensas de las casas vacías; la gente que tardaba en volver; los números de la barra que se pisaban, la letra y los botones en el límite; los valores sugeridos de cada edificio al cargar.
- Sonda nueva `sonda_metas.gd` (con los botones del panel); `test_metas.gd`; 416 pruebas.

**Las sondas, en gráficos bajos** (pedido del usuario el 4 de diciembre, para que las sesiones no calienten la PC): bajo sonda la calidad es "baja" y el tope 30 FPS, salvo con `SALMAR_GRAFICOS=alta`, que usan solo la regresión y el rendimiento.

## Las edades, como Farthest Frontier (paso 11.5·1) (4 de diciembre, tarde)

Lo decidió el usuario el 4 de diciembre (`docs/ALDEANOS.md` 5.14; referencia `docs/referencias/fase11/vida_5_edades.jpg`). Una vida avanza 5 años por año de juego.
- **Los chicos no trabajan hasta los 16** y van creciendo de a poco: del 42 % del alto al nacer al tamaño de adulto a los 16. El modelo de chico es más alto que el de adulto (la cabeza grande), así que cada modelo se lleva a la altura del adulto de su sexo y a los 16 no hay salto (2,044 → 2,051 m en la sonda).
- **Los ancianos siguen trabajando**, encorvados y con el bastón. El encorvado es un modificador del esqueleto (`Stoop`) que se suma después de cualquier animación, en la espalda, y el cuello devuelve una parte para que miren adelante. Los de lejos lo llevan horneado. El brazo del bastón conserva su giro en el mundo: si no, el bastón se inclinaba con la espalda.
- **Se lastiman más**: en lo pesado (talar, picar, construir), un 4 % de las veces pierden 25 de vida (la mitad de chance si son robustos). El aviso "le duele, pero sigue" sale solo si sigue vivo.
- **Mueren de viejos**: desde los 65, la chance crece un 15 % por año de vida (3 % a los 65, ~12 % a los 75, ~49 % a los 85). Se tira una vez por día. El aviso es tranquilo, con la cruz de madera de las tumbas: "Anselmo murió de viejo, a los 95 años." El ícono de la cruz es el primero del grupo "vida" de `salmar_iconos.py`.
- **El revisor** confirmó las curvas, las etapas y el horneado. Marcó y se arregló:
  - el que moría en medio de un paso seguía el plan;
  - la vida no quedaba en cero al morir;
  - el aviso de "se lastimó" salía aunque muriera;
  - la tirada se gastaba con los que no podían morir;
  - el día de la vejez compartía contador con otro cálculo;
  - el salto de altura a los 16;
  - los ancianos quedaban sin puesto;
  - el robusto no contaba;
  - se lastimaban construyendo sin haber trabajado;
  - un chequeo de la sonda;
  - el bastón inclinado.
- Sonda nueva `sonda_edades.gd`, con fotos:
  - una fila de 6 a 70 años;
  - los ancianos de costado y el bastón de cerca;
  - Nerea a los 9, 13, 16 y 20;
  - todos de lejos;
  - un anciano de 95 que muere al cambiar el día.

  También revisa con números que el pecho se encorve y la mano del bastón no gire. `test_edades.gd`.

## Llegan por mar (paso 11.5·2) (4 de diciembre, tarde)

Como lo pidió el usuario: simple, sin escándalo, sin aceptar ni rechazar (panel 4 de `docs/referencias/fase11/vida_6_familias.jpg`).
- **Cuándo**: cada mañana a las 9 se mira si hay al menos dos camas libres en casas terminadas y comida guardada para cinco días contando a los que llegarían. Desde el verano del primer año, con un 35 % de chance por día y a lo sumo una vez por estación, sale el aviso con el ícono del bote: "Se ve un bote a lo lejos: mañana llega una familia de 3." La tirada sale de la semilla de la isla y del día: guardar y cargar la mañana no la repite.
- **La llegada**: al día siguiente un bote de remos sale de 45 m mar adentro y llega a las 10 a la playa más cerca del campamento. La playa tiene que ser baja (no un acantilado), con mar abierto hasta donde sale el bote, adentro del mapa y adonde se llega caminando. Baja una familia (una pareja de 20 a 40 años y hasta dos hijos de 2 a 12, lo que entra en las camas), con nombres que no se repiten y el mismo número de familia. Vienen de viaje, no como los náufragos: comidos y descansados. Caminan hasta la aldea: esa caminata no la corta el puesto ni la casa que les toca al bajar. El bote queda varado en la arena. El aviso: "Llegó un bote con Elio, Teresa y Marina. Caminan hasta la aldea."
- **Se guarda** (sección "llegadas"): la estación que ya trajo a alguien, lo que viene en camino y los botes en la arena. Si se guarda con el bote navegando, al cargar vuelve a salir; la familia llega una sola vez.
- El bote de remos es nuevo en `salmar_barcos.py` (casco, tablas del piso, bancos, remos y un atado). El ícono del bote, en el grupo "vida" de `salmar_iconos.py`.
- **El revisor** confirmó el guardado, que no llega dos veces y el tiempo con la velocidad del juego. Marcó y se arregló:
  - el puesto o la casa que les tocaba al bajar cortaba la caminata;
  - la tirada del día se repetía al cargar;
  - la playa podía caer en un acantilado, en el borde del mapa, del otro lado de una península o donde no se llega caminando;
  - la comida se medía para dos y no para la familia entera;
  - código muerto;
  - huecos de la sonda.
- Sonda nueva `sonda_llegadas.gd`, con fotos del bote navegando, la familia bajando junto al bote varado y la caminata. También revisa el aviso por la señal de las 9, una sola llegada por estación, la playa y el guardado con el bote navegando y ya varado. `test_llegadas.gd`; 427 pruebas.

## La carretilla, como Manor Lords (paso 10·2) (4 de diciembre, tarde)

Lo decidió el usuario el 4 de diciembre (`docs/ALDEANOS.md` 5.13). Referencias: `docs/referencias/fase10/logistica_2_carretilla.jpg` y el panel 3 de `logistica_4_interfaz.jpg`.
- **Cuántas y quién**: el depósito y el granero terminados tienen dos carretillas cada uno. El aviso lo dice: "Se terminó el depósito, con dos carretillas." Quien sale con una lleva lo de cuatro viajes a mano: 4 troncos o piedras a una obra, o lo que falta en el granero (guarda 10 de cada comida: un viaje en vez de dos). Después la devuelve a su lugar.
- **Cuándo se va a buscar una**: si a mano serían dos viajes o más. La del depósito, si el depósito queda a 40 m o menos de la pila de donde se carga. La del granero, si el que decide está a 40 m o menos de ella. Las del granero están en el granero, que es adonde se lleva: desde el campamento, ir a buscarla y volver costaba más que dos viajes a mano; de vuelta de un viaje, en el granero, sí conviene. Con las dos en uso, o con un solo tronco que falta, se va a mano como siempre. La pila le reserva lo que va a cargar, no una sola.
- **El plan**: va a buscarla, la saca, carga en la pila, la empuja hasta la obra (o el granero), descarga todo de una vez, vuelve y la deja. Si se corta en el medio (una urgencia, la muerte), la carretilla vuelve sola a su lugar y la carga a su pila. Si la obra ya tenía casi todo, lo que sobra vuelve a la pila. La que está en la mano se guarda con la persona; al cargar se vuelve a anotar.
- **Se ve**: el modelo es nuevo (`tools/blender/salmar_carretilla.py`): caja, bastidor con manijas, patas, la rueda con aro de hierro que gira al andar y cuatro cargas (troncos, piedras, sacos, leña). Empujándola, los brazos van estirados a las manijas (`BarrowPush`, un modificador del esqueleto como el encorvado). Quieta, mientras se carga o descarga, queda apoyada en sus patas adelante. Las estacionadas van apoyadas contra la cerca del depósito o la pared del granero (`BarrowsView`). De lejos, los que se dibujan con MultiMesh no la llevan.
- **El panel** del depósito y del granero tiene una medalla por carretilla: cargada y "En uso", o vacía y "Estacionada". Los dos íconos salen del modelo (grupo "logistica" de `salmar_iconos.py`).
- **El revisor** no encontró nada que pierda o duplique troncos o carretillas. Marcó y se arregló:
  - las manijas quedaban en la cadera y las manos más adelante: el eje va a 1,5 m de los pies;
  - el viaje al granero con carretilla no contaba el desvío para la hora de acostarse;
  - la pila reservaba una sola unidad y el segundo volvía con uno;
  - los dos que iban a buscar las dos se paraban en el mismo lugar;
  - textos;
  - rehacer las mallas de la mano en cada cuadro;
  - la prueba del granero, que era frágil;
  - faltaban pruebas en el bucle: seis troncos en dos viajes sin perder uno, morir empujándola, volver a anotarla al cargar;
  - faltaba la línea en `sonda_guardado`. Se sumó también la de lo que viene por mar, que faltaba desde la pieza 3.
- Sonda nueva `sonda_carretilla.gd`: el aviso, las dos estacionadas, el panel, la carga de cuatro troncos y los brazos, que los seis troncos de una choza llegan en dos viajes y no en seis sin perder ninguno, el guardado y la devolución. `test_carretilla.gd`. La prueba del granero ahora espera la carretilla solo de vuelta en el granero.

## El invierno: nadie muere de frío al lado del fuego (4 de diciembre, tarde)

El año emulado (semilla 1234, 28 días con la siembra), corrido en esta sesión y en la que pule la cosecha, mostraba muertes que no tenían que pasar:
- Con −9° a −11° afuera, al final del invierno, se morían de frío **adentro de su choza con leña**. El fuego sumaba 20° al aire y adentro se sentían 9° a 11°, debajo del confort.
- Con hambre, sed y frío a la vez, **la helada iba al pozo**, porque tomar le ganaba a abrigarse, y moría en el camino con 51 raciones en las pilas.
- El que **llevaba troncos** no paraba aunque se congelara: la urgencia solo cortaba la espera.

El arreglo:
- Con leña, adentro de la casa nunca se siente menos de 20° (el friolento, 17), haga el frío que haga. La leña se sigue quemando más cuanto más frío hace, así que calentar no quedó gratis.
- **Helado** (calor por debajo de 15) y con un refugio que de verdad calienta, abrigarse le gana a comer y a tomar, y corta lo que esté haciendo, salvo dormir, calentarse o llevar leña a su casa fría. En la carpa con helada, o en su casa sin leña, no hay emergencia: abrigarse ahí no sube el calor y, si ganara, se quedaba abrigándose hasta morir de hambre.
- La partida emulada vigila dos reglas nuevas: nadie muere de frío adentro de su choza con leña, y nadie pasa más de 15 s helado sin ir a calentarse teniendo dónde.

Con el arreglo, el año dio **0 muertes de frío** (antes 2 o 3) y 351 cosechas. Siguen 2 muertes de hambre el día 28, porque la comida se acaba el día 26: eso es el equilibrio del primer invierno, que decide el usuario.
- **El revisor** encontró que la primera versión daba la emergencia también en la carpa y en la casa sin leña: la gente quedaba atrapada abrigándose sin poder calentarse. También que el friolento casi no entraba en calor con 18°. Se arregló: la emergencia solo con un refugio que calienta, y el fuego sube a 20°.
- `sonda_choza` contaba quién dormía en la choza justo después de saltar el reloj de las 14 a las 20:30. El que se estaba calentando en su carpa desde antes de mudarse todavía no había llegado, y pasaba una vez sí y otra no. Ahora espera hasta las 4.

## Parejas y bebés, como Banished (paso 11.5·3) (4 de diciembre, tarde)

Lo decidió el usuario el 4 de diciembre (`docs/ALDEANOS.md` 5.14, punto 2; cómo se arma, en 5.16). Referencia: `docs/referencias/fase11/vida_6_familias.jpg`, paneles 1 a 3.
- **Las parejas**: cada mañana a las 8 se juntan un hombre y una mujer adultos sin pareja, de 18 a 50 años, con no más de 15 de diferencia y que no sean parientes, si hay una casa donde quepan los dos y quede una cama libre para un hijo. A lo sumo una pareja por día. Con 12 años de tope, de los ocho náufragos de la semilla 1234 no se juntaba nadie.
  - Viven en esa casa: la de uno de ellos si alcanza; si no, se mudan a otra.
  - Aviso con el corazón: "Leonor y Ciriaco se juntaron: viven en la choza."
- **La familia vive junta**: la pareja y sus hijos comparten un número de familia.
  - El reparto de camas los muda enteros a una casa donde quepan todos, y no los separa para ahorrar camino.
  - A la casa de una familia no entran solteros nuevos, como en Banished: si no, las camas de los hijos se llenaban con vecinos.
  - Los náufragos solteros se reparten como siempre.
  - La familia que llega por mar ahora es pareja con hijos, y llega solo si hay una casa donde entre junta.
- **Los hijos**: una pareja que vive junta, con una cama libre, la madre de 18 a 42 años, comida para cinco días contando al que nace y el ánimo de los dos de 50 para arriba, tiene un 12 % de chance cada mañana. Como mucho uno por estación y hasta cuatro en la casa. La tirada sale de la semilla y del día. Aviso con el bebé: "Nació Nuño, hijo de Leonor y Ciriaco."
- **El bebé**: hasta los 2 años (unos 11 días de juego) está en su cuna. La cuna aparece al costado de la puerta, con él adentro, meciéndose (`tools/blender/salmar_cuna.py`, `CradlesView`). No camina, no se elige y no tiene necesidades propias. A los 2 sale de la cuna y camina.
- **La carta** dice la familia: "Pareja de Ciriaco · hijos: Nuño (en la cuna)"; en el chico, "Hijo de Leonor y Ciriaco".
- Dos íconos nuevos en el grupo "vida": la pareja (`couple`) y el bebé. El corazón de la vida en la carta (`heart`) es otro y no se tocó.
- **El revisor** confirmó el reparto de camas: los solteros quedan igual, no hay casas llenas de más ni mudanzas repetidas. Marcó y se arregló:
  - el bebé se dibujaba parado junto a su cuna (la vista no miraba la cuna), y la sonda daba un falso OK porque miraba el dato y no el dibujo;
  - quien enviudaba quedaba con la pareja muerta y nunca volvía a juntarse;
  - cada nacimiento rearmaba a todo el pueblo: los caminos, la carta abierta y los cuerpos;
  - el bebé no estaba en la cuna hasta su primer paso, ni al cargar;
  - el bebé no se mudaba con la familia;
  - el costo de buscar casa para la pareja;
  - el que dormía adentro cambiaba de casa sin salir;
  - un cambio entre solteros podía meter a uno en la casa de una familia;
  - el aviso de mudanza salía una vez por cada miembro de la familia.

  Quedan como opinión y anotados:
  - la casa de una familia queda cerrada a los solteros aunque ya no vaya a tener más hijos;
  - los solteros no se reacomodan para juntar camas libres para una pareja;
  - los bebés cuentan como comensales en los días de comida, lo que es conservador.
- Sonda nueva `sonda_familias.gd`, con fotos de la pareja, la cuna a la puerta y la carta. También revisa el dibujo, el guardado y que a los 2 años camina. `test_familias.gd`. Una línea nueva en `sonda_guardado`.

## Los bueyes, parte a: el buey y su corral (paso 10·3a) (4 de diciembre, tarde)

Lo decidió el usuario el 4 de diciembre (`docs/ALDEANOS.md` 5.13: "como Manor Lords, con guía; uno o dos salvados del naufragio"; cómo se arma, en 5.17). Referencia: `docs/referencias/fase10/logistica_1_bueyes.jpg`, paneles 1 y 2.
- **El buey nuevo** (`tools/blender/salmar_buey.py`) es facetado como la referencia: el cuerpo por secciones con la giba en la cruz, la cara y el lomo crema, los cuernos que se curvan para arriba, el yugo de madera, las patas gruesas y las pezuñas oscuras. El de `salmar_animales.py` era un ladrillo. Tiene cuatro animaciones: quieto, caminar, pastar y echado.
- **Del naufragio se salvan dos**, Lucero y Barroso, atados a una estaca al lado del campamento (a 9 m, afuera de las pilas y las carpas), con la soga al yugo. Pastan y miran, cada uno a su tiempo. No comen de las pilas: el campo les alcanza.
- **El corral** es un edificio nuevo (tecla Y; `salmar_obras.py`): la cerca de travesaños con la tranquera al frente, el cobertizo de paja atrás, el montón de pasto, el bebedero y la tierra pisada. En obra se ven los postes con la soga. Tiene dos lugares. Al terminarlo, los de la estaca caminan solos hasta él por la malla de caminos y viven adentro. Aviso con el buey: "Los bueyes Lucero y Barroso se van a vivir al corral." De noche se echan bajo el cobertizo.
- Se guarda (sección "bueyes"): quién es cada uno, dónde vive, dónde está y la estaca. Si se guarda a mitad de camino, al cargar sigue hasta su lugar.
- Íconos nuevos: el buey (grupo "logistica") y el corral para el menú.
- Sonda nueva `sonda_bueyes.gd`, con fotos de la estaca, el corral de día y de noche. `test_bueyes.gd` y una línea nueva en `sonda_guardado`.
- **Lo que encontró el revisor, arreglado:**
  - La soga salía corta: `Basis.scaled` estira en los ejes del mundo, no en los del cilindro.
  - Los bueyes caminaban al corral antes de que la malla tuviera la cerca y la cruzaban. Ahora esperan a que se vuelva a hornear (`NavBuilder.idle()`), y también a que el MAPA tome la malla nueva, que entra recién en su siguiente iteración: la sonda lo agarró pidiendo el camino un cuadro antes. Al cargar, esperan a que el mundo esté listo.
  - **La cerca dejaba pasar.** Eran postes de 0,45 m cada 0,9 m, y la malla los recorta sin el radio del agente: entre dos quedaba una celda caminable, y los bueyes entraban por la cerca al lado de la tranquera. Ahora cada tramo es un rectángulo de 1 m de ancho (dos celdas: con una sola, el contorno simplificado casi la dejaba pasar). El frente se arma desde el hueco hacia las esquinas, así la tranquera queda centrada, y vale igual para la cerca del depósito.
  - Para entrar al corral y salir, el buey pasa por el medio de la tranquera y no rozando el poste.
  - La estaca busca suelo seco, parejo y en el claro (como el pozo del campamento). Los bueyes se apoyan en el suelo al cargar. Un corral terminado los recibe también al cargar.
  - La sonda ahora mira por dónde entra cada buey, y `sonda_guardado` mira dónde quedó el que se corrió.

## Los bueyes, parte b: arrastrar con su guía (paso 10·3b) (4 de diciembre, noche)

Como Manor Lords: los troncos de una obra los lleva el buey con su guía (`docs/ALDEANOS.md` 5.17; referencia `logistica_1_bueyes.jpg`, panel 3).
- **El boyero.** El corral tiene dos puestos, uno por buey. Cuando a una obra le faltan 6 o más troncos o piedras y una pila tiene 6 o más libres, el boyero:
  - va a la tranquera y le pone el yugo;
  - lo lleva a la pila y carga la rastra (hasta 8);
  - la arrastra hasta la obra y descarga;
  - lo devuelve al corral y le saca el yugo.
  Con el buey camina a su paso (0,85 m/s). Un viaje que no vuelve antes de acostarse no se empieza. Sin nada que arrastrar, ayuda como peón: no se queda parado en el corral.
- **Los peones le dejan lo pesado.** Los peones deciden mucho más seguido que el boyero, y se llevaban la madera de una choza de a uno antes de que él saliera. Ahora, mientras haya un equipo libre (un buey sin guía y un boyero que puede trabajar), lo que le tocaría al buey no se lleva a mano (`Oxen.hold`). Lo que sobra (por ejemplo, 2 de 10) sí se lleva a mano o con la carretilla.
- **El buey va detrás de su guía** por donde pasó él (un rastro de sus pasos, 2,4 m atrás): dobla donde dobló el boyero y no corta camino por una cerca. Sale y entra por el medio de la tranquera. Al soltarlo, o si interrumpen al boyero, vuelve solo a su lugar.
- **La rastra** (`tools/blender/salmar_rastra.py`, facetada como la referencia):
  - patines con la punta levantada, tablas y estacas;
  - los troncos atados con dos sogas, o las piedras.
  - Es una cosa del mundo: cada buey del corral tiene la suya, echada delante de la cerca.
  - Al engancharla se tensa de a poco, y recién cuando el buey salió del corral (si no, se la tiraba por la cerca). Después la arrastra como un acoplado.
  - Queda donde la sueltan.
  - Se ven la soga del boyero al buey y los dos tiros por los costados.
  - Lo que lleva el boyero va en la rastra, no en la mano.
- La ventana de oficios tiene la fila de los boyeros (el buey). El panel del corral dice qué hacen (la parte c le pone a cada buey su guía).
- Se guarda: el boyero con el yugo puesto conserva su buey (`Person.ox`, "buey") y al cargar se vuelve a anotar, como la carretilla.
- **Pruebas:**
  - `test_bueyes` suma qué se arrastra, quién lleva a cuál, lo que esperan los peones, el plan del boyero (y que no salga tarde), el rastro y la rastra, y el guardado.
  - En el bucle de PeopleSim, un boyero y un peón con una choza: llegan los seis troncos en un solo viaje con el buey, ninguno a mano, sin perder ni crear un tronco.
- **Sonda:** `sonda_bueyes` suma la parte b, con fotos del yugo en la tranquera, del arrastre (el panel 3) y de la descarga en la choza. `sonda_guardado` suma el boyero con su buey.
- **Lo que encontró el revisor, arreglado:**
  - **A la tarde una obra se quedaba sin troncos.** Lo que esperan los bueyes contaba al boyero aunque él no fuera a salir (el viaje no volvía antes de acostarse), y entonces nadie los llevaba, ni él como peón. Ahora la espera usa la misma regla que el boyero (`Decider.drag_fits`), y al atardecer no espera nada.
  - Al buey que volvía solo de lejos se le podía poner el yugo a 40 m de la tranquera. Ahora está libre recién cuando entra al corral.
  - Lo que esperan los bueyes se calculaba en cada decisión. Ahora se calcula una vez por cuadro, otra vez solo si alguien reservó un acarreo o un buey, y nunca para el que no trabaja.
  - **La rastra ya no salta.** Si interrumpen al boyero lejos, el buey vuelve solo arrastrándola hasta la tranquera. En una partida cargada a mitad de un arrastre, aparece detrás del buey.
  - **Las pruebas:**
    - El peón decide primero. Con el boyero primero, la prueba pasaba aunque no existiera la espera: se probó apagándola.
    - Nuevas: interrumpirlo con la rastra cargada y volver a anotar al boyero al cargar.
    - `sonda_guardado` mira que Oxen lo sepa.
    - `sonda_bueyes` suma la interrupción (foto: las dos rastras junto al corral) y espera a que el buey esté suelto del todo antes del último chequeo.

## Los bueyes, parte c: el panel del corral y el aviso (paso 10·3c) (4 de diciembre, noche)

Referencia: `logistica_4_interfaz.jpg`, paneles 2 y 5.
- **La carta del corral** tiene una fila por buey:
  - su medalla y la cara de su guía;
  - qué hace: "Arrastrando troncos" en verde, "Va a cargar la rastra", "Vuelve al corral", "Su guía lo va a buscar", "Listo para arrastrar", o "Sin guía" en rojo con el signo;
  - el botón "Asignar guía" o "Liberar guía", que sube o baja el cupo del corral.
  Los boyeros no tienen un buey fijo: el guía de cada uno es el que lo lleva o lo va a buscar, y si no, un boyero libre del corral (`Oxen.guides_in`). La línea "En su pila" no sale en el corral.
- **El aviso** (panel 5) dice, por ejemplo: "El buey Lucero no tiene guía y la choza espera troncos: asigná un boyero en el corral." Va con el buey y, en la esquina de la medalla, el signo de advertencia (`Notices.badge_for`). Se revisa de hora en hora y avisa una vez por corral, hasta que se resuelve.
- **El ícono del buey** salía chico y corrido. El importador de glTF de Blender crea una esfera para dibujar los huesos, y el encuadre la contaba. Ahora se borra antes de encuadrar (en el juego no existe: no viene en el .glb).
- Pruebas: quién guía a cada uno, lo que dice cada fila y el aviso con su ícono y su signo.
- La sonda suma:
  - sin boyeros y con una choza esperando, el aviso (una sola vez) y los dos "Sin guía" en el panel;
  - "Asignar guía" sube el cupo y el primero pasa a tener guía, con su cara.
  Fotos: `bueyes_08_sin_guia`, `bueyes_09_con_guia`.
- **Lo que encontró el revisor, arreglado:**
  - "Liberar guía" bajaba el cupo, y entonces se iba el boyero que vive más lejos, no el de esa fila. A veces era el que estaba arrastrando: soltaba el buey y los troncos volvían a la pila. Ahora libera al de la fila; si está arrastrando, termina el viaje.
  - "Asignar guía" se habilita solo si sirve, es decir, mientras haya menos boyeros pedidos que bueyes. Si no, dice por qué.
  - **El aviso:**
    - Se olvida recién cuando todos los bueyes tienen guía. Antes también se olvidaba si la pila bajaba un rato de seis, y volvía a avisar por lo mismo.
    - Se limpia al cargar una partida, porque los ids de corral se repiten.
    - Espera a que se anote quién lleva a cada buey.
  - Un corral sin bueyes lo dice.
  - **La sonda:**
    - Ahora cuenta los avisos de verdad. Los avisos iguales se juntan en pantalla, y "una sola vez" pasaba aunque avisara diez.
    - Prueba que con uno todavía sin guía no repite, que con los dos guiados se olvida, que "Liberar" suelta al de su fila y que, con otra obra esperando, vuelve a avisar.

## Los bueyes, parte d: el buey pulido (el modelo, las animaciones y el paso) (4 de diciembre, noche)

El usuario lo vio en el juego: el buey "va como lagueado", y pidió pulirlo entero, "hasta acostarse o comer". Después, con la primera prueba del modelo: "sigue estando feo ese buey, fijate bien la referencia". Referencia: `logistica_1_bueyes.jpg`, panel 1 (y el 3, el arrastre).
- **Por qué iba a los tirones (medido cuadro por cuadro).** `sonda_bueyes` ahora guarda cada cuadro del buey (posición, rumbo, animación, el boyero) en `paso_<tramo>.csv`. Detrás del boyero, a ×3:
  - caminaba dos cuadros y se paraba uno, todo el viaje: el rastro crecía de a 0,25 m y el buey lo alcanzaba a 1,4 m/s, se frenaba y esperaba el punto siguiente;
  - en cada freno la vista le ponía la animación de quieto, y como vive en el corral a veces la de **echado**. Fueron 574 cambios de animación en 1479 cuadros, con 282 tirones;
  - en cada esquina del camino daba un latigazo de hasta 858°/s y caminaba de costado hasta 143°.
- **El paso nuevo** (`OxenRun`), como un animal pesado:
  - tiene velocidad, que sube y baja de a poco (0,9 m/s² al arrancar, 1,4 al frenar), y rumbo propio;
  - mira 0,9 m adelante por su camino y dobla en curva hacia ahí, con un giro que también arranca y frena de a poco (hasta 86°/s); siempre camina para donde mira, y si tiene que darse vuelta gira casi en el lugar, dando pasos;
  - detrás del boyero, la punta del rastro sigue al boyero cuadro a cuadro (`track`), y el buey va a su paso (suavizado) más lo que le falta; nunca va más rápido de lo que puede frenar antes de llegar a `LEAD_M` (`follow_speed`);
  - solo, hacia el corral, llega frenando.
  Medido en la misma sonda: **0 tirones**, 10 cambios de animación en todo el arrastre (antes 574), a lo sumo 1,4 m/s², 86°/s, 0° de costado. Entra por el medio de la tranquera, a 0,1 m del centro.
- **La animación va al paso.** `OxenView` elige con histéresis: arranca a caminar a 0,2 m/s y deja de caminar por debajo de 0,08, así que no parpadea. La caminata se reproduce a la velocidad a la que se mueve: medido, los cascos patinan 0,01 m/s. Girando en el lugar, da pasos cortos. Entre animaciones mezcla (0,35 s para caminar, 0,8 s entre las de quieto). La vista avanza el AnimationPlayer a mano, así las sogas leen el hueso ya movido.
- **Se echa y se levanta de verdad** (la postura, en `OxenRun`: de pie, echándose, echado, levantándose):
  - en su corral, de noche y un rato de día, se echa si está quieto y nadie lo necesita;
  - se levanta para caminar, a la mañana, o cuando su boyero viene a buscarlo y está a 12 m;
  - mientras se echa o se levanta no camina: el boyero lo espera un momento y después lo alcanza.
- **El modelo nuevo** (`tools/blender/salmar_buey.py`), medido contra la referencia en píxeles. Después el usuario pidió "hacelo idéntico", y se comparó lado a lado con la referencia, de costado y de tres cuartos, en el render de Blender y en el juego (`comparar_*.png`, `sonda_buey_anim`). Quedó así:
  - un cajón hondo: la panza a 0,47 m, las patas el 36 % del alto como en la referencia, el anca plana sobre las patas;
  - las patas cortas y gruesas, con la pezuña oscura;
  - casi sin cuello, y la cabeza grande, en bloque y alta;
  - los cuernos gruesos, que se abren y suben con la punta hacia adelante;
  - la giba crema en la cruz, la cara blanca con los cachetes colorados, el pecho crema por delante y la panza crema, que se angosta hacia el anca;
  - la cola con su borla y el yugo con dos clavijas redondas y el arco ancho de madera;
  - la paleta y la cadera se abren arriba y se meten abajo, así la luz arma los planos en diagonal del dibujo.
  Son 1596 triángulos de planos grandes y 26 huesos (cuatro por pata, dos del cuello, la quijada, las orejas, tres de la cola). Las juntas se doblan con el peso repartido, sin grietas.
- **El color.** El pelo terracota de la referencia (`#a35a37`) puesto tal cual salía en el juego **naranja zanahoria** (`#e86a34`): la luz dorada y el AgX suben el rojo. Uno más oscuro salía bordó. Se calibró con cinco bueyes iguales de pelo distinto, bajo la misma luz, comparados con la referencia. Ahora es terracota al sol y la crema sale amarillenta (`#f1d493`). Sin tonos distintos por cara: se veía a cuadros, y la referencia no los tiene.
- **Las animaciones** (las patas con IK: en cada cuadro se dice dónde está el casco y cuánto se dobla el carpo o el corvejón, y se calcula el resto):
  - *caminar:* las cuatro patas de a una (atrás-izq, adelante-izq, atrás-der, adelante-der); apoyado, el casco va para atrás justo a la velocidad del cuerpo (0,85 m/s, el paso del boyero); en el aire se dobla y sube; el lomo sube y baja, se mece y cabecea con cada mano;
  - *quieto* (8 s): respira, mueve las orejas, espanta moscas con la cola, mira a un lado y al otro;
  - *pastar:* el hocico en el pasto (el cuello se resuelve con IK para llegar), arranca un bocado de un tirón, mastica y corre la cabeza;
  - *rumiar:* de pie, la quijada muele de costado;
  - *echarse:* huele el suelo, dobla las manos y se arrodilla, después baja el anca con las patas dobladas a un costado y se acomoda;
  - *echado* (8 s): respira, rumia, mira, las orejas y la cola;
  - *levantarse*, como el vacuno: cabecea para tomar impulso, levanta el anca primero y después las manos, una y otra.
  El script informa lo que le falta a una pata para llegar (≤ 2 cm) y cuánto se hunde algo en el suelo (≤ 5 cm, el borde de un casco, un instante).
- **Las sogas siguen al buey:** la de la estaca y los tiros salen del yugo y la del boyero sale de entre los cuernos, todos llevados por los huesos (cabecean, pastan, se echan). Se sacó el bozal, que la referencia no tiene.
- **Pruebas** (`test_bueyes`):
  - detrás del boyero no se frena a tirones, y cuando el boyero se para frena sin pasarse;
  - la punta del rastro; el giro sin latigazos, que no se pasa y va por el lado corto;
  - arrancar y frenar de a poco; dónde va por el camino;
  - las posturas; que la animación no parpadee;
  - que el modelo tenga las siete animaciones, con la duración que espera `OxenRun`, y los huesos de las sogas.
- **Sondas:**
  - `sonda_bueyes` mide el paso por tramo (al corral, con el guía, la vuelta) y lo exige: sin tirones, sin patinar, sin caminar de costado, sin parpadear. Suma la foto de los bueyes echándose y una tira de 8 cuadros del arrastre (`arrastre_*.png`).
  - `sonda_buey_anim.gd` es nueva: pone un buey por animación en el pasto del juego y saca 8 cuadros de cada una (`tira_<animación>_*.png`), más fotos de cerca.
  - `sonda_bueyes` ahora deja troncos en la pila antes del aviso del buey sin guía: los peones llevaban algunos a mano mientras el buey volvía, y que quedaran 6 dependía de cuánto tardaba.
- **El revisor** no encontró bugs verificados. De sus dudas se arreglaron dos:
  - si al modelo le faltara una animación, la vista podía pedir reproducir "nada";
  - la reserva de un boyero que ya no existe dejaba al buey de pie para siempre.
  También, la animación de una vez que terminó ya no se vuelve a empezar por un cuadro: se compara la animación asignada, no la que suena.
- **Medido:** las 485 pruebas pasan, `sonda_bueyes` y `sonda_guardado` pasan, y da 116 a 120 FPS a ×1 (gráficos altos, sin tope), como antes.

## El mercado, parte a: el puesto y su mercader (paso 10·4a) (4 de diciembre, noche)

Como Farthest Frontier, decidido con el usuario el 4 de diciembre (`docs/ALDEANOS.md` 5.13 punto 3; cómo se arma, en 5.18, escrito antes de empezar porque el usuario pidió el mercado "bien trabajado"). Referencia: `logistica_3_mercado.jpg`, paneles 1 a 3.
- **El puesto de mercado** (tecla M, 5 de madera; `salmar_obras.py`):
  - Cuatro postes, el mostrador de tablas y el toldo a rayas rojas y crema.
  - Se levanta como los demás: los postes, el armazón y el puesto (panel 2).
  - Lo que guarda se ve en tres niveles, cada cosa aparte (panel 1):
    - canastos de nabos, bayas y manzanas, pan, quesos y pescados colgados;
    - la leña en atados, uno, tres o seis;
    - baldes y el barril del agua.
  - En obra no se ve nada de eso.
- **Lo que guarda:** hasta 24 raciones, 12 atados de leña y 12 tragos de agua. Se guarda igual que en una casa ("despensa", "lena" y "agua"), así:
  - la comida cuenta en las raciones de la barra y se pudre como en una despensa;
  - la leña no se quema, porque solo las casas la queman, y cuenta para la meta de la leñera porque va para las casas.
  `store_food`, `store_firewood` y `store_water` ahora aceptan el puesto, con sus topes.
- **El mercader** (un puesto, "mercader/mercadera") lo llena desde las pilas, empezando por lo que más le falta:
  - comida en un canasto de 6, de la que más hay (con algo menos de la que ya tiene el puesto, así sale variada);
  - leña en un atado de 4;
  - agua en un balde, del pozo o del lago más cerca.
  Lo que ya viene en camino cuenta. Un viaje que no vuelve antes de acostarse no se empieza. Con el puesto lleno, atiende detrás del mostrador (panel 3) y dice por qué espera: "el puesto está lleno" o "no hay leña para traer".
- El panel del puesto dice lo que guarda. La ventana de oficios tiene la fila de los mercaderes. Ícono nuevo del puesto para el menú.
- **Pruebas** (`test_mercado`):
  - los topes del puesto, y que la leña no se quema y la casa sigue con lo suyo;
  - los tres niveles;
  - lo que trae primero, la comida variada, el agua y por qué espera;
  - el plan del mercader y el guardado;
  - en el bucle de PeopleSim lo llena sin perder ni crear comida.
- **Sonda** `sonda_mercado`, con fotos:
  - la obra en tres pasos;
  - vacío;
  - el mercader con el canasto y con la leña;
  - a medias;
  - lleno y atendiendo.
- **Lo que encontró el revisor, arreglado:**
  - **El puesto vaciaba el campamento.** Hasta el reparto (parte b) lo que guarda no lo saca nadie, pero se contaba en la barra. Ahora el mercader deja por lo menos 6 de cada cosa en cada pila.
  - No lleva lo que se pudre rápido (bayas, pescado fresco: lo mismo que el granero) ni saca de las pilas de un granero, que son del barrio.
  - **La meta por edificio** cuenta lo que está en el puesto. Si no, el que había parado por su meta arrancaba de nuevo.
  - **Por qué espera, dicho bien:** "no hay comida para traer" (antes decía "casi lleno") y "ya es tarde para ir a buscar". Si lo que más falta queda lejos para la hora, trae lo que sigue.
  - Con helada, el viaje al puesto se corta como cualquier trabajo. Solo el de leña a su propia casa sigue.
  - Pruebas nuevas:
    - lo perecedero, el granero y el mínimo en las pilas;
    - lo que queda lejos y las reservas de leña y agua;
    - los topes al cargar (la casa con los suyos, el puesto con los suyos);
    - interrumpido con el canasto, todo vuelve.
  - La sonda cuenta solo lo que lleva al puesto (no lo que come ni la leña de su casa).

## El mercado, parte a: el pulido (paso 10·4a) (4 de diciembre, noche)

Lo pidió el usuario en una sesión aparte (rama `claude/pulido-mercado`): revisar a fondo la parte a, mejorar los gráficos y dejar el puesto como la referencia (`logistica_3_mercado.jpg`, paneles 1 a 3). Las partes b, c y d siguen en la sesión principal; lo que les toca quedó anotado en `docs/ALDEANOS.md` 5.18 ("Notas del pulido").
- **Bugs que encontró la revisión, arreglados con su prueba:**
  - **Hambre con el puesto lleno.** Hasta el reparto (parte b) lo del puesto no lo comía nadie. Con las pilas vacías, la gente pasaba hambre al lado de 24 raciones. Ahora, sin comida libre en ninguna pila, se come del puesto más cerca (`Market.stall_to_eat`): se para adelante del mostrador (`Market.FRONT`), saca la ración como de una despensa y come ahí.
  - **La comida variada no era variada.** La regla era "lo que más sobra menos 3 por cada una del puesto"; con 200 galletas y 20 quesos nunca traía queso. Ahora trae lo que menos tiene el puesto, como la despensa de la casa, y si empatan, lo que más sobra. No se mueve lo que sobra por debajo de un viaje (3).
  - **La pila:** se elige la que da más por metro caminado. Antes era la más cerca a secas, y mandaba a buscar una sola ración con otra pila llena a cinco metros.
  - **El puesto al que no se llega:** el paso "guardar" en un puesto ahora queda en `_unreachable_work`, y la rama del mercader mira `blocked` ("no llegan al puesto"). Antes el mercader iba y volvía con el canasto para siempre: el camino fallaba, el canasto volvía a la pila y decidía lo mismo.
  - **El canasto se dibujaba como saco al hombro.** El mercader lleva 6, y `shoulder_kind` pasaba la comida de 6 o más al saco, el de la comida que va al granero.
- **Falsos OK, arreglados:**
  - La sonda daba "a medias se ve" con una sola parte de cada cosa; ahora compara cada cosa con `Market.level`.
  - Las fotos del canasto salían con la cámara metida en el toldo o con un poste adelante.
  - No había foto del balde ni se miraba que no se perdiera comida.
  - La prueba de que el puesto no quema leña ponía la choza después de quemar: no probaba que la casa sí quemara.
  - El último control de la comida variada pasaba siempre.
  Dos de las pruebas nuevas se corrieron contra el código viejo, y fallan.
- **El puesto nuevo** (`salmar_obras.py`, panel 1):
  - **El toldo:** lona en ocho franjas rojo ladrillo y crema, con la panza entre las varas, la costura y la caída de adelante en ondas, una lengüeta redonda por franja. Antes eran cajas planas.
  - **La estructura:** postes sobre piedras, jabalcones y varas, y las vigas un poco más abajo para que la lona no las deje asomar.
  - **El mostrador va adelante**, entre los postes, como en la referencia. En el medio lo tapaba el toldo desde la cámara. Se recorta de la malla corrido (`Sites` "solido_c") y el mercader atiende en z −0,5.
  - **Lo de siempre:** la balanza de bronce, la mesa del fondo, el banquito y un canasto vacío.
  - **La mercadería**, en los mismos tres niveles y más rica:
    - casi vacío: un canasto con tres nabos y dos sueltos;
    - a medias: manzanas, un queso, dos pescados colgados, nabos al pie del mostrador, un cajón en el fondo y habas;
    - lleno: quesos apilados, pan, galletas, más pescado, canastos al pie, bolsas de arpillera con manzanas y habas, y el fondo cargado;
    - la leña en atados, uno, tres o seis;
    - el agua en baldes, uno, dos, o el barril con otro balde.
  - **Los materiales:** madera en tres tonos, la tapa gastada más clara, la lona más mate, la manzana con brillo y el bronce.
- **La obra en tres pasos** (panel 2):
  - el armazón con el mostrador a medio entablar, la lona enrollada a rayas y la madera en el suelo;
  - el puesto que sube con la escalera apoyada adelante;
  - las tablas que sobran: van en el modelo como "Andamio" y `SitesView` las muestra solo mientras se levanta. El ícono no las dibuja.
- **El mercader** (panel 3):
  - el canasto grande de mimbre en la mano, con lo que lleva a la vista (nabos con la hoja, quesos, manzanas, galletas, pescado, habas o grano);
  - el atado grande de leña a la espalda, con sus correas;
  - el balde;
  - el delantal pardo, en el varón: la aldeana ya lo tiene en su modelo;
  - detrás del mostrador, cada tanto se agacha a acomodar la mercadería.
  Va en `PeopleView`, sin tocar los modelos de la gente.
- **El ícono** del menú, rehecho desde el modelo nuevo.
- **El rendimiento:** `fill_job` tarda 0,5 ms con 600 pilas y 61 obras, y unos 0,1 ms con 150. Lo llama solo el mercader al decidir, cada 10 a 40 s de juego: no pesa. `wait_why` con el puesto lleno tarda 4 µs.
- **Lo que encontró el revisor, arreglado:**
  - **Se comía de un puesto al que no se llega,** desde la otra orilla: la ración se saca sin mirar la distancia. Ahora `stall_to_eat` saltea los puestos que quedaron de lado, y el paso "despensa" sobre un puesto entra en `_unreachable_work`.
  - **Un tipo escaso y lejos frenaba toda la comida a la tarde,** con otra al lado: si la pila de ese tipo quedaba lejos para la hora, no se traía nada. Ahora el viaje prueba el tipo que sigue (`food_choices` da la lista en orden). Como en la despensa de la casa, no cuentan los tipos que quedan más de HOME_EAT_SLACK m más lejos que el más cerca.
  - **Seguían saliendo viajes de una ración:** el mínimo de un viaje se pedía a la suma de las pilas. Ahora se pide a una sola (`source_pile` con `least`).
  - **El hambre no cortaba la espera ni despertaba** si la comida estaba solo en el puesto. Ahora `PeopleSim._food_left` mira también el puesto.
  - **Con el puesto de lado,** el mercader espera donde está; antes iba al mostrador al que no llegaba y hacía el gesto de acomodar lejos de él.
  - **El delantal:** la mercadera también lleva el pardo, que tapa el crema de su modelo (antes no se la distinguía). La sonda mira las dos partes dibujadas, no la marca.
  - El pescado fresco que el mercader lleva a su casa va en la canasta del pescador; las bayas, en el canasto con bayas. Antes salían granos pardos.
  - **Queda así:** la malla recorta solo el mostrador. La mesa del fondo, las bolsas, la leña y los baldes se atraviesan, como las pilas del campamento.
- **Pruebas:** `test_mercado` pasa de 13 a 25 pruebas. Las nuevas cubren:
  - la comida variada aunque sobre mucho de una, y la pila que da más;
  - el hambre con las pilas vacías, en el bucle;
  - el puesto al que no se llega: puro, en el bucle y para comer;
  - el tipo lejos a la tarde y el viaje de una ración;
  - cómo lleva las cosas el mercader y cuándo acomoda.
  La suite completa da 496 de 496.
- **Sonda** `sonda_mercado`, ahora con 19 controles:
  - la escalera en la obra, y sin escalera terminado;
  - lo que se dibuja en la mano y la espalda;
  - el delantal del mercader varón;
  - los niveles iguales a `Market.level`;
  - que la comida cuadre.
  Fotos: la obra en tres pasos, vacío, con el canasto, el atado y el balde, a medias, lleno, atendiendo de cerca y el delantal.

## La muerte, parte a: el cuerpo y el registro (paso 11.5·4a) (4 de diciembre, noche)

El usuario decidió la pieza 7 esta noche (`docs/ALDEANOS.md` 5.14): llevan el cuerpo los peones (sin cortejo), las tumbas quedan para siempre, la lápida lleva el nombre y los años, y el luto dura 3 días con tumba y 6 sin ella. Cómo se arma, en 5.19. Referencia: `vida_7_cementerio.jpg`.
- **El cuerpo queda donde murió**, envuelto en su mortaja (`tools/blender/salmar_mortaja.py`: el lino crema, facetado, con la cabeza, los hombros y los pies, y tres ataduras de soga). Es del tamaño de su edad: el de un chico, más chico.
- Si cae encima de una pila (el que muere de hambre se cae junto a la comida), queda en el lugar más cerca que esté afuera de todas. Las del campamento están pegadas: corrido de una, quedaba encima de la de al lado.
- **El registro de los muertos** (`Deaths`, sección "muertos"): el nombre, el sexo, cuándo nació, cuándo murió y de qué, la edad, dónde está el cuerpo y su tumba. Es lo que va a decir la lápida ("Ilda Corvo · 71 años · de vejez") y lo que va a leer la Crónica.
- Pruebas en `test_muerte`. Sonda nueva `sonda_muerte`, con fotos del cuerpo de un adulto y el de un chico. `sonda_guardado` mira que el muerto y su cuerpo vuelvan al cargar.
- **Lo que encontró el revisor, arreglado:**
  - El cuerpo tampoco queda en el agua (el pescador que muere vadeando quedaba bajo el agua), adentro de una obra, en la puerta de una casa (el bebé de la cuna la tapaba) ni encima de otro cuerpo.
  - `Deaths.bury` entierra y avisa al dibujo, para la parte c.
  - Al cargar, los registros sin id se descartan.
  - Las sondas ya no tienen falsos OK.

## La muerte, parte b: el cementerio y la fosa común (paso 11.5·4b) (4 de diciembre, noche)

El usuario pidió el cementerio "bien hecho y pulido" y, aparte, la fosa común para los cadáveres de los enemigos (`docs/ALDEANOS.md` 5.19). Referencia: `vida_7_cementerio.jpg`, paneles 1 a 3.
- **El cementerio se traza** (tecla X): se aprieta en una esquina, se arrastra y se suelta.
  - R lo gira de a 15°. Un clic sin arrastrar pone uno de 6 × 2.
  - Se ajusta a la grilla de tumbas, de 3 a 11 columnas y de 1 a 5 filas (de unos 6 × 6 a 16 × 16 m), y se ven los lugares de tumba en el suelo.
  - El cartel dice el tamaño, las tumbas y lo que pide: la piedra por metro de muro y dos de madera para la tranquera. El trabajo también sale del muro.
  - Se revisa todo el rectángulo: agua, pendiente, el campamento, otras obras, los campos, árboles y rocas.
- **Cada obra puede tener su tamaño.** El radio, lo que pide y el trabajo pueden ser de la obra y no de su tipo (`Sites.radius_of`, `pide_of`, `work_of`): se cambiaron todos los lugares que los leían. Al cargar, lo del cementerio se rehace con su tamaño.
- **El arte** (`tools/blender/salmar_cementerio.py`):
  - el muro de piedra seca en tramos de 1 m;
  - la esquina, y la tranquera de tablas entre dos pilares, abierta hacia adentro;
  - la estaca con la soga;
  - la tumba en tres estados: la fosa abierta con la tierra y la pala; fresca, con el montículo, la cruz y flores; asentada, con pasto y la lápida de piedra con el nombre.
  - **La fosa común:** un pozo con el borde alto de tierra, la cerca por tres lados, el montón y la pala, que se va llenando y se tapa.
  - Íconos nuevos para el menú.
- **Cómo se ve** (`CemeteryView`): el cementerio se arma por tramos.
  - En obra, primero las estacas con la soga, y después el muro tramo a tramo con el avance (panel 2).
  - Terminado, el muro entero, las cuatro esquinas y la tranquera.
  - Las tumbas, frescas los primeros 4 días y después asentadas.
  - Adentro queda el pasto.
- **La fosa común** (tecla T, 3 de madera): para los que no son de la aldea, sin nombre ni luto. Entran 24 cuerpos; la tierra sube y, llena, se tapa. En Farthest Frontier no hay un edificio así (según sus jugadores, los asaltantes muertos desaparecen al terminar el ataque): acá va como idea propia. Hoy no hay enemigos en el juego; cuando lleguen los ataques, sus muertos ya tienen adónde ir.
- El panel dice cuántas tumbas quedan ("3 de 12 tumbas ocupadas"; lleno, "trazá otro") y cuántos cuerpos tiene la fosa.
- Pruebas en `test_cementerio`:
  - la grilla, lo que pide y que las tumbas queden adentro del muro y fuera del paso de la tranquera;
  - el tamaño en Sites y el guardado;
  - las etapas de la obra y que el muro cierre justo;
  - el trazado y el panel.
- Sonda nueva `sonda_cementerio`, con fotos de las estacas, el muro a medias, el cementerio terminado, las tumbas, la fosa a medias y la fosa tapada.
- **Lo que arregló el revisor independiente:**
  - El trazado revisaba en cada cuadro todos los árboles y rocas del mapa, girando cada uno. Ahora descarta primero los lejanos y solo vuelve a revisar cuando cambian el rectángulo, el giro o las obras.
  - Un trazado rechazado quedaba clavado donde se soltó: ahora vuelve a seguir al mouse.
  - El menú decía 19 piedras, un número que no correspondía a ningún tamaño. Ahora muestra lo de uno de 6 × 2 (17 piedras, 113 s), y una prueba lo compara con `Cemetery.spec(6, 2)`.
  - Lo que tapa de los lugares de pesca sale del tamaño trazado y no del tipo (`Sites.cover_radius(tipo, obra)`). Se vuelve a tapar cuando el cementerio recibe su tamaño, que llega después de `place()`.
  - Una tumba cuyo muerto no está en la partida se ve asentada; antes quedaba como fosa abierta para siempre. Las tumbas se asientan por días enteros, a la mañana del cuarto día.
  - Las estacas de cada lado se van cuando su muro se cierra.
  - La pila de madera y el cartel de obra quedan afuera, junto a la tranquera; antes caían entre las tumbas.
  - Pruebas nuevas: el cementerio girado (el trazado, las tumbas y lo que tapa), una partida vieja sin columnas, cómo se ve cada tumba y lo del menú. La sonda cuenta el TIMEOUT como falla, y el lote corre ahora también las sondas del mercado y del cementerio.

## La muerte, parte c: el entierro (paso 11.5·4c) (4 de diciembre, noche)

Como decidió el usuario (`docs/ALDEANOS.md` 5.14 y 5.19): llevan el cuerpo los peones, como en Farthest Frontier, sin cortejo. Referencia: `vida_7_cementerio.jpg`, paneles 4 a 6.
- **El peón libre entierra** (Decider, tarea "enterrar"): es lo último que hace, después de llenar el granero.
  - No lo hacen los chicos, ni de noche.
  - Un viaje que no termina antes de acostarse no se empieza. Se cuenta la caminata y también el trabajo: cavar son 30 s, hora y media de juego.
- **Los pasos**:
  - Va al cuerpo y se lo carga al hombro: la mortaja deja de verse en el suelo y se ve en su hombro, más chica si era un chico.
  - Lo lleva al primer lugar libre del cementerio terminado más cerca y lo deja atravesado a los pies de la tumba.
  - Cava con la pala, y mientras tanto la tumba se ve como fosa abierta.
  - Lo entierra: la tumba queda fresca, con la cruz, y sale el aviso "Enterraron a Ilda Corvo en el cementerio.".
- **El que no es de la aldea** (`enemigo`) va a la fosa común: se echa sin cavar y no hay aviso. Cada uno reserva su cupo, así dos peones no salen por la última plaza.
- **`Burials`** (src/people/burials.gd, puro) lleva quién va a buscar a cada muerto y qué lugar se está cavando, así dos peones no toman el mismo. Un cuerpo al que no se llega queda de lado un rato, con un solo aviso.
- **Si lo interrumpen** (hambre, la noche, se muere), deja el cuerpo donde está, y la fosa que había empezado se tapa: el lugar vuelve a quedar libre.
- **Al cargar una partida**, quién lleva a quién no se guarda (`PeopleSim.restore_burials`).
  - El que estaba cavando sigue.
  - El que lo llevaba al hombro decide de nuevo, y el cuerpo queda en el suelo donde estaba él.
  - Las fosas abiertas que ya no cava nadie se tapan.
  - El revisor encontró que, sin esto, el mismo muerto terminaba en dos tumbas.
- `Deaths` guarda en qué obra quedó cada uno (`obra`), si era de afuera (`enemigo`) y, para la fosa común, `tumba = PIT`. "Sin enterrar" es `tumba == -1`.
- **El panel del cementerio** muestra, abajo, lo que dicen las últimas cinco lápidas: "Acá descansan: · Ilda Corvo · 61 años · de una fiebre".
- **Con el mouse quieto sobre una tumba** aparece al lado del puntero lo que dice su lápida (`GraveTip`, con `Cemetery.plot_at`, que dice qué lugar hay en un punto del cementerio, girado o no). Es lo de 5.19. La fosa que se está cavando todavía no tiene lápida.
- **Lo que arregló el revisor independiente**:
  - el doble entierro al cargar a mitad de la fosa;
  - la fosa común, que no reservaba cupo;
  - la pala, que salía con la cabeza del pico encima;
  - la hora límite, que no contaba lo que se tarda en cavar;
  - pruebas que pasaban sin probar nada: `Dictionary.merged` no pisa sin `true`, así que la prueba de la noche preguntaba a las 9 de la mañana.
- **El segundo revisor** no encontró nada grave en esos arreglos. Del cartel de la tumba:
  - quedaba viejo cuando se movía la cámara con el mouse quieto (la rueda, Q/E): ahora se mira cada 0,12 s;
  - se apaga con cualquier herramienta activa, con el mouse sobre la interfaz o fuera de la ventana.
- Pruebas en `test_entierro` (11):
  - adónde va cada uno y quién lo lleva;
  - el peón que elige enterrar, y que no lo hace tarde ni siendo chico;
  - la fosa abierta y la tapada;
  - el cupo de la fosa común;
  - al hombro, enterrado y guardado;
  - el que no se alcanza;
  - las lápidas del panel y el cartel de la tumba bajo el mouse;
  - cargar a mitad del entierro.
- Sonda nueva `sonda_entierro`: muere una aldeana, la cargan al hombro (fotos de costado y de atrás), cavan (foto) y la entierran (foto, aviso y lápida); un forastero va a la fosa común (foto); se interrumpe al que lleva otro cuerpo y al que le cava la tumba, y se simula cargar la partida a mitad de la fosa.


## La muerte, parte d: el luto (paso 11.5·4d) (4 de diciembre, noche)

Como decidió el usuario (`docs/ALDEANOS.md` 5.14 y 5.19). Referencia: `vida_7_cementerio.jpg`, panel 5.
- **Quién queda de luto:** al morir alguien, su pareja, sus hijos y sus padres (`Mourning.kin`). Cada uno guarda a quién llora (`Person.mourns`, se guarda) y a lo sumo se acuerda de 6. Por un enemigo no hay luto.
- **Cuánto dura** (`Mourning.until`):
  - Sin tumba, 6 días desde la muerte.
  - Con tumba, 3; si el entierro tardó más, el luto termina cuando lo entierran.
  - La fosa común no es tumba.
  - En la sonda, enterrada al rato, el luto pasó de 6 días a 3.
- **De luto:**
  - El ánimo baja 15 y caminan un 10 % más lento (`Needs.mood`, `Needs.speed_factor`).
  - La carta lo dice: "de luto por Ilda Corvo (2 días más)".
  - Por quién está de luto ahora (`Person.grief`) lo recalcula cada uno en el paso de las necesidades; el bebé en la cuna también.
- **La aldea con sus muertos sin enterrar:** sin un cementerio terminado y con cuerpos de la aldea en el suelo, todos tienen 5 menos de ánimo, y la carta dice "con muertos sin enterrar". Se mira una vez por segundo (`Mourning.village_gloom`).
- **La visita a la tumba:**
  - Una vez por día se tira si va (45 %). Si le toca, de día y fuera del atardecer, va a arrodillarse 40 s a los pies de la tumba (el paso "esperar" con `duelo`, animación "duelo").
  - El puntaje (0.62) está por encima del puesto, así el que trabaja también va. El hambre, la sed o el frío fuertes lo cortan.
  - La tirada y la visita del día se guardan.
- **La casa de luto** (`MourningView`): mientras alguien que vive ahí está de luto, la cinta negra en la puerta y la burbuja con la gota al lado del alero, que se mece apenas. Pasado el luto, la casa vuelve a estar como siempre.
- **El arte:**
  - La cinta, la burbuja y la animación "duelo" se las propuse a una sesión aparte, con esos nombres. Hasta que lleguen, la cinta y la burbuja se arman en código y el que va a la tumba queda de pie.
- **Lo que arregló el revisor independiente:**
  - el bebé en la cuna quedaba de luto hasta los 2 años, con la cinta en la puerta;
  - la tirada de la visita se gastaba aunque perdiera contra el puesto, así que el que trabajaba no iba nunca;
  - la visita del día no se guardaba;
  - pruebas que no probaban nada (las del plan quedaban dentro de un `if` que podía no correr nunca);
  - la sonda forzaba la visita en vez de dejar que la eligiera el Decider.
- Pruebas en `test_luto` (8):
  - cuánto dura;
  - quiénes y por quién;
  - la carta;
  - el ánimo y el paso;
  - la aldea sin cementerio;
  - el guardado;
  - la visita a la tumba;
  - la casa de luto.
- Sonda nueva `sonda_luto`:
  - una familia en su choza, con un bebé en la cuna;
  - muere la madre: luto de los suyos (y de nadie más), la carta, la aldea triste y la casa de luto (foto);
  - el cementerio: la entierran y el luto se acorta;
  - el viudo elige ir a la tumba (foto);
  - pasado el luto, nadie de luto, tampoco el bebé, y la casa como siempre.
- **El registro de la partida emulada era compartido:** todas las sesiones de la máquina escribían `/tmp/salmar_sondas/reinicio/partida/registro.md`, y con tres sesiones corriendo años a la vez, uno leía el registro de otra. Con `SALMAR_SONDAS=x`, `partida_emulada.gd` ahora escribe en `partida_x/`, y el lote usa el suyo.
- **El año emulado y la carga de la máquina** (medido el 4-dic, semilla 1234, 28 días):
  - Corrido solo, antes de juntar el mercado y el buey: 2 muertes de hambre (días 27 y 28).
  - Con otras dos sesiones corriendo Godot: 5 muertes con el commit de antes de juntar y 6 con todo junto, y en los dos se acaba la comida el día 25.
  - La diferencia entre juntar o no queda dentro del ruido. Lo que pesa es la carga: la simulación no es del todo independiente de los cuadros, y con la máquina ocupada el año sale peor.
  - Hay que medir el equilibrio con la máquina quieta, o con varias semillas.


## El mercado, partes b y c: el reparto a las casas (paso 10·4b–c) (5 de diciembre, madrugada)

Lo pidió el usuario el 4 de diciembre a la noche ("el resto del mercado"), con la investigación de cómo lo hacen Farthest Frontier y Manor Lords (`docs/investigacion/animo_mercado.md`). Diseño en `docs/ALDEANOS.md` 5.18. Referencias: `logistica_3_mercado.jpg`, paneles 4 y 5, y `logistica_4_interfaz.jpg`, paneles 4 y 5.
- **El radio:** el puesto abastece las casas cuya puerta queda a menos de 30 m (`Market.RADIUS`, propuesto) y que no tienen otro puesto más cerca.
- **El reparto:**
  - Cuando una de esas casas queda baja de comida, leña o agua (las mismas marcas con que hoy sale uno a buscar, contando lo que viene en camino), el mercader carga en el puesto y se lo lleva: un canasto de 6, un atado de 4 o un balde de 4.
  - Va primero la que más le falta. La leña de una casa vacía va primero con frío; templado, pesa la mitad.
  - La comida es la que menos tiene la casa: así come variado.
  - El reparto le gana a llenar el puesto.
- **Los vecinos dejan de ir solos:** una casa cubierta (con puesto, con mercader que pueda trabajar y con eso en el puesto) no manda a nadie. Sale igual en tres casos:
  - si no tiene nada ni le viene nada (nadie espera al mercader con la casa vacía);
  - si al puesto se le acabó;
  - si hace frío y le queda menos de un atado. Es la red de seguridad: lo más criticado de Farthest Frontier es la gente que se congela con leña en el almacén.
- **El mercader que atiende detrás del mostrador sale** cuando una casa queda baja, con las mismas compuertas que el Decider: no al puesto al que no se llega, no de noche ni al atardecer, no si no vuelve antes de acostarse. Solo al que atiende, y una vez por plan.
- **Interrumpido con la carga:** lo que sacó del puesto vuelve al puesto, agua incluida, y lo que traía de una pila vuelve a la pila.
- **Lo que se ve:**
  - el radio al ubicar el puesto y al elegirlo: el disco dorado de las zonas de trabajo, con un canasto sobre cada casa que abastece;
  - el panel: "Abastece 3 casas: les lleva comida, leña y agua";
  - el aviso al terminarlo: "El mercado abastece 3 casas";
  - una vez por día, "Al puesto de mercado le falta leña: en las pilas no hay para llevarle", solo si tiene casas y mercader, y no al cargar la partida.
- **Lo que arregló el revisor independiente:**
  - el mercader se cortaba cada 2 s aunque no fuera a repartir;
  - la leña de una casa vacía le ganaba al hambre sin frío;
  - un puesto sin mercader "cubría" casas;
  - la carga de una sola ración le quitaba la ración reservada a otro, también al cargar la partida;
  - el agua del puesto se tiraba al interrumpirlo;
  - avisos al cargar o de puestos sin casas;
  - pruebas y sonda con falsos OK.
- **Pendiente, anotado:**
  - el canasto del radio se cachea por cuántas casas son, no por cuáles;
  - `homes_of` recorre todas las obras por cada casa cada 2 s, que es barato con decenas y conviene cachear con cientos.
- Pruebas en `test_reparto` (10). Sonda nueva `sonda_reparto`:
  - el aviso;
  - el canasto en camino (foto);
  - dos casas abastecidas y ninguna salida de sus vecinos;
  - el puesto que se ve menos lleno;
  - nada a la casa de afuera;
  - el panel y el radio (foto).

## Que el ánimo tenga consecuencias (paso 11.5·6) (5 de diciembre, madrugada)

Lo pidió el usuario el 4 de diciembre a la noche. Diseño en `docs/ALDEANOS.md` 5.20; investigación en `docs/investigacion/animo_mercado.md`; referencia, el panel "Village mood" de `interfaz_5_caza_salud_animo.jpg`.
- **`Mood`** (nuevo, puro): el ánimo de días suavizado (`smooth`, 24 horas), las bandas, el factor de trabajo, el ánimo de la aldea (sin los bebés), el factor de las llegadas, los pasos del que piensa irse (`leave_step`, `can_leave`, `family_of`) y los textos.
- **`Needs.mood_parts`:** el ánimo partido en sus razones; `mood` es su suma, y una prueba con valores fijos cuida que no se agregue un término sin su razón.
- **`PeopleSim`:** el ánimo de días se actualiza en el paso de las necesidades; `work_factor` escala el tiempo de los pasos de trabajo; `check_moods` y `leave` (la familia sale como al morir, sin cuerpo ni luto: suelta lo suyo, la pareja que queda sola, las camas y los puestos se reacomodan).
- **`Arrivals.should_announce`** recibe el factor del ánimo de la aldea.
- **Lo que se ve:** el medallón en `TopBar` (la cara es una imagen generada, con la sonrisa dibujada; el globo es `Mood.village_lines`) y la banda en la carta.
- **Calibración:** las bandas de la investigación (desesperado bajo 20 sobre una base de 50) no servían: el año emulado da entre 40 y 58 un día normal y unos 30 al final del invierno. Con las de la investigación, media aldea quedaba "desanimada" todo el invierno y no llegaba nadie.
- **Lo que arregló el revisor independiente:**
  - la vuelta seguía procesando a la pareja que acababa de irse (salía "piensa en irse" después de "se fueron");
  - un chico desesperado se iba solo: ahora avisa y decide un adulto, y se lleva a los chicos de los dos;
  - un hijo grande se iba sin su pareja: ahora se queda;
  - la carta de alguien de luto no decía que pensaba irse;
  - la prueba de que las razones suman era tautológica (ahora con valores fijos), y faltaban la pausa de 5 días, el mínimo de 6 y el chico;
  - la sonda podía fallar si el ánimo se reponía solo mientras esperaba.
- **Pendiente, anotado:** cuándo se fue la última familia no se guarda: al cargar, la pausa de 5 días arranca de nuevo.
- Pruebas en `test_animo` (5). Sonda nueva `sonda_animo`: el medallón con su cara y su globo (foto), el aviso a los 3 días, la carta, la familia que se va y nadie con pareja fantasma. `sonda_luto` y `sonda_llegadas` siguen bien.

## El mercado, parte d: medirlo con el año emulado (paso 10·4d) (5 de diciembre, madrugada)

El año emulado con la siembra, 28 días, sin y con puesto, en las semillas 1234, 7 y 314 (código b8782a0, en una copia congelada).
- **Lo que salió:**
  - repartos del mercader: 0 en las tres;
  - mandados de la gente para su casa, sin puesto / con puesto: 0 / 117, 58 / 65, 71 / 37.
- **Por qué no mide nada todavía:**
  - el jugador emulado pone el puesto recién cuando tiene dos chozas terminadas, y eso pasa los días 18 y 19, ya en invierno;
  - en los nueve días que quedan el puesto no llega a levantarse ni a tener mercader, y los mandados de una corrida a otra cambian por otras cosas (los 0 mandados de la 1234 sin puesto no están explicados: el año del lote, con la misma semilla y el mismo código, tuvo 114).
- **Las muertes de esas corridas no se pueden comparar:** corrieron con la máquina cargada (dos modelados en Blender y las sondas a la vez), y el año depende de la carga. Muertes contadas en su sección: sin puesto 8, 8 y 8 (la aldea entera); con puesto 1, 8 y 5.
- **Sí son fallas de reglas vigiladas, no ruido:** "murió de hambre con raciones en las pilas" (Ilda y Zoila en la 1234 sin puesto; Ilda y Caetano en la 314 sin puesto; Ximena en la 314 con puesto) y "murió de sed con el pozo a mano" (Ilda en la 314 con puesto). Las sondas de la comida y el agua pasan; hay que reproducirlas con la máquina quieta.
- **El mecanismo funciona** (`sonda_reparto`: el mercader reparte y los vecinos no salen). Lo que falta es medirlo bien:
  - que el jugador emulado levante las chozas y el puesto a mitad del verano;
  - o una medición controlada de varios días, con tres chozas y el puesto contra las mismas sin puesto.
  - Queda para la próxima.

## La línea de base del ánimo (paso 11.5·6) (5 de diciembre, madrugada)

El año con la siembra sobre 454aa54 (el ánimo con sus consecuencias, antes de la fauna), semillas 1234, 7 y 314.
- **Se fueron de la isla:** nadie, en ninguna de las tres.
- **El ánimo de días de la aldea** fue de 57 a 48 a lo largo del año (semilla 1234) y terminó entre 29 y 33 en las tres.
- **Las muertes** son las del invierno sin comida, la decisión pendiente del usuario: 2 en la 1234 y 8 (la aldea entera) en la 7 y en la 314, por hambre y frío. Antes del ánimo (sin puesto) fueron 8, 8 y 8. También corrieron con la máquina cargada. Sin fallas de reglas vigiladas en las tres.
- `sonda_animo` OK sobre ese código.

## La fauna (paso 12a) (5 de diciembre, madrugada)

Lo pidió el usuario el 4 de diciembre a la noche. Diseño en `docs/ALDEANOS.md` 5.21; investigación en `docs/investigacion/caza_pieles_ropa.md` y `amenazas_salud.md`; referencias en `docs/referencias/fase12/`.
- **`WildlifePlanner`** (puro) elige los lugares con su propio azar (`SALT`; regla 13) y no se guardan:
  - **manchones de ciervos:** cuatro, en un claro con bosque alrededor, a 60–230 m del campamento, mejor cerca;
  - **guaridas de lobos:** dos, a 175–340 m, en un claro chico (ningún árbol a menos de 9 m: no se tala nada para ponerla y se ve) con bosque cerrado alrededor; la boca mira al campamento.
- **`Wildlife`** guarda la población y cada animal:
  - el ciervo crece logístico como la manada de Manor Lords: r = 0,0625 por día, sin crías con menos de 2, más en primavera y casi nada en invierno;
  - la guarida repone un lobo por estación mientras le quede alguno;
  - las crías se juntan en un acumulador sin azar: el mismo año da lo mismo de a un día o de un saque.
- **`WildlifeRun`:**
  - **el ciervo:** pasta y pasea en su manchón; se alerta a 24 m de una persona (la mira, tieso) y huye a 13 m; la manada corre con él; lejos, mira un rato y vuelve;
  - **cómo camina:** por la malla, con su propia fila de caminos con presupuesto; arranca, frena y dobla de a poco; pensando cada 0,4 s de juego en sub-pasos (regla 11), y lejos, cada 4 cuadros con todo el tiempo juntado.
- **`WildlifeView`:** el modelo de cada uno, inclinado con la pendiente; caminar y correr a la velocidad a la que no patinan; pastar, alerta, echado; la guarida.
- **Los modelos nuevos** (`tools/blender/salmar_fauna.py`, al nivel del buey: facetados, esqueleto, patas con IK que no patinan):
  - ciervo, cierva, jabalí y lobo;
  - las animaciones: pastar, alerta, hozar, acechar, gruñir, atacar, aullar, echado, morir, muerto y cargado;
  - la guarida, en `tools/blender/salmar_caza.py`.
- Pruebas en `test_fauna` (7). Sonda `sonda_fauna`: el manchón, la alerta, la manada que huye y vuelve, nadie en el agua (fotos).

## La caza (paso 12b) (5 de diciembre, madrugada)

- **La cabaña del cazador** (`Sites` "cazador", tecla I, modelo y armazón de `salmar_caza.py`): pide 8 troncos, tiene un cazador y su zona de 55 m. El secadero de carne se llena con su pila.
- **`Hunting`** (puro):
  - el límite de caza: deja 3 en cada manchón y cuenta las presas ya reservadas por otro cazador (la queja de Manor Lords);
  - acierta más de cerca: 95 % a 6 m, unos 2 de 3 a 15;
  - la presa: la más cerca de su zona, que no huya y que no esté en el territorio de los lobos;
  - por qué no caza: "deja 3 ciervos por manchón", "no hay ciervos en su zona".
- **El paso "cazar"** (PeopleSim):
  - se acerca al paso; desde 32 m va agachado y despacio, y el ciervo lo ve mucho menos (`WildlifeRun.reach`);
  - a tiro tensa el arco 1,6 s y suelta, y la flecha vuela (`ArrowsView`);
  - si acierta, el ciervo cae y la manada huye; si erra, la flecha queda clavada, la manada huye y él espera agachado (tres tiros como mucho);
  - después se carga el ciervo al hombro (camina más lento), lo lleva a la mesa y lo carnea 45 s: 12 de carne fresca a su pila (se pudre en días, como el pescado fresco) y una piel.
  - Interrumpido con el ciervo al hombro, queda en el suelo y vuelve a buscarlo.
- **El gesto (`Archer`):** un modificador del esqueleto, como el anciano encorvado; el script de los personajes no se toca porque está en dos ramas.
  - agachado: la cadera baja y las piernas con IK de dos huesos, con los pies donde los puso la animación;
  - apuntando: el pecho de costado y la cabeza al blanco, el brazo del arco estirado y la cuerda hasta la mejilla.
  - El arco va de pie en el mundo y la cuerda llega a la mano. Lo ajustó `sonda_arquero`, con fotos de lado, de frente y de tres cuartos.
- **El panel:** "En su zona: un manchón con ciervos (5 de 8). Deja 3 en cada uno…", y un medallón de ciervo sobre cada presa de la zona (`harvest_mark.gdshader`, kind 5).
- Pruebas en `test_caza` (7, una caza entera en la simulación). Sondas `sonda_caza` (toda la caza en el juego, fotos) y `sonda_arquero`.

## Los lobos atacan (paso 12c) (5 de diciembre, madrugada)

- **`Fight`** (puro), la aritmética con su prueba de distribución en `test_pelea`:
  - el lobo muerde cada 1,3 s y al que corre le cuesta más (50 % contra 72 %);
  - el que tiene el hacha pega cada 1,6 s; el lobo herido (18 de 50) huye;
  - con 22 de vida cae: los lobos lo sueltan y se vuelven, así que nadie muere en el acto;
  - con el hacha contra un lobo, 93 % herido y el lobo huye; desarmado, alcanzado cerca del borde, herido; tres lobos y una carrera larga, cae.
- **El lobo:**
  - de día, echado adelante de la boca de su guarida; al atardecer y de noche recorre su territorio (26 m);
  - al que entra lo ve (16 m de día, 28 de noche), lo acecha despacio y a 9 m la manada se le tira encima; el echado tarda 1,6 s en levantarse;
  - suelta si se mete en una casa, si sale de su territorio más 10 m de día (22 de noche) o si cae;
  - los ciervos huyen del lobo despierto.
- **La gente:**
  - el acechado sin herramienta en la mano corre (1,75 veces su paso) a la puerta más cerca y se mete adentro hasta que se van;
  - el mordido con el hacha, el pico, la pala o el martillo se planta y pelea;
  - los de alrededor huyen; el cazador a menos de 70 m sale a tirarle (sin agacharse);
  - el aviso: "¡Lobos! Acechan a Ilda cerca de su guarida."
- **El caído:**
  - tendido, con la barrita y la cuenta regresiva en su paso ("le quedan 8 horas si nadie la levanta"); se desangra 2,2 por hora de día;
  - lo levanta el más cerca que no esté en peligro (el rescate le gana a todo menos a lo urgente) y lo lleva al hombro a la cama más cerca, donde se repone;
  - sin nadie, muere de sus heridas.
- **El peligro filtra los destinos:** el Decider no manda a cosechar, a trabajar en su zona ni a cazar adentro del territorio de una guarida con lobos.
- **Lo que arreglaron las sondas:**
  - de noche una hora dura 9 s y no 20, así que se desangraba el doble de rápido; y la llevaban a su carpa a 240 m: se moría al hombro;
  - ahora se mide en horas de día, al hombro pierde un 30 % y va a la cama más cerca;
  - la guarida en bosque cerrado no se veía de ningún lado: ahora va en un claro;
  - la aldeana que entraba a 11 m de un lobo echado caía siempre: con el levantarse y la persecución corta de día, si los ve a tiempo llega a la choza sana.
- **Lo que arregló el revisor independiente:**
  - errarle a un lobo rompía el juego (la flecha espantaba al lobo como a un ciervo);
  - defendiendo, el cazador se paraba a 32 m y nunca tiraba; ahora va derecho a tiro;
  - al cargar la partida se perdía lo que se llevaba al hombro (el herido, el ciervo), y el ciervo al hombro no iba con el que lo llevaba;
  - el lobo herido se levantaba y se echaba cada 0,4 s;
  - para levantar al caído se interrumpía cada 6 s al más cerca, aunque durmiera, huyera o estuviera herido. Ahora no se elige al herido ni al que huye; al que duerme se lo despierta una sola vez (el rescate le gana a dormir) y se recuerda cada dos horas que sigue tendido;
  - el rescate, buscar un cuerpo o enterrar a un muerto ya no mandan gente al territorio de los lobos de noche;
  - el cazador ya no se lleva el ciervo de la mesa de otra cabaña;
  - el lobo ya no persigue en línea recta por el agua: ahí va por la malla;
  - el Decider armaba en cada decisión la lista de presas y de caídos aunque nadie cazara ni hubiera caídos;
  - se levantaba al caído desde lejos, y uno se escondía a la intemperie si no llegaba a la puerta;
  - el cuerpo reusado quedaba agachado;
  - los textos de la cierva y de con qué se mató al lobo.
- **Lo que mostró el año emulado:** "todo bien", sin muertes por lobos. Una muerte por hambre al final del invierno, de alguien que "reponía sus heridas" en la cama cuando la vida baja era por hambre: ahora a la cama va solo el que puede curarse ahí (comido, tomado y abrigado).
- **Lobo muerto:** el cazador lo trae y le saca la piel y 3 de carne (5.21 propone que no vaya a la fosa común; a confirmar con el usuario).
- Pruebas en `test_lobos` (9) y `test_pelea` (5). Sonda `sonda_lobos`, con fotos: la guarida, el acecho, la huida a la choza, la pelea con el hacha, el caído y el rescate al hombro.
- **Pendiente, anotado:**
  - la campana (panel ALARM), que manda a todos adentro;
  - destruir una guarida;
  - el jabalí, que tiene el modelo pero todavía no su lugar ni su conducta;
  - las cabañas y obras no miran los árboles al ponerse (la sonda de la caza tuvo que buscar un lugar sin árboles);
  - del revisor: si el nodo más cerca de una zona está en peligro, toda la zona dice "hay lobos cerca" aunque haya nodos seguros (habría que buscar el siguiente); el estado de cada animal (qué hace, su azar) no se guarda: al cargar, un lobo que atacaba vuelve a estar echado;
  - el año emulado todavía no pone la cabaña del cazador ni se acerca a las guaridas: "sin muertes por lobos" no prueba nada hasta medirlo con `caza=1`.
- **¿La fauna empeoró el año?** Una corrida de 5222869 perdió a los 8 en la semilla 1234. Para saberlo, el mismo año con fauna y sin fauna (`SALMAR_SIN_FAUNA=1` vacía los lugares), dos veces cada uno, sobre una copia quieta del árbol:

  | | corrida 1 | corrida 2 |
  |---|---|---|
  | con fauna | 1 muerte, todo bien | 2 muertes, 1 falla |
  | sin fauna | 6 muertes, 5 fallas | 4 muertes, 2 fallas |

  Todas las muertes de las cuatro corridas son de hambre en los últimos cuatro días del invierno (días 24 a 28), con las raciones en cero; ningún lobo atacó. La fauna no es la causa: el año es caótico (el presupuesto de caminos va por tiempo de reloj) y lo que mata es la comida que se acaba antes de la primavera (decisión pendiente del usuario, "El primer invierno, la comida").

## La curandera (paso 12d) (5 de diciembre, de madrugada)

Lo que el usuario preguntó: "si recibe daño o se enferma, ¿quién lo cura?". Diseño en `docs/ALDEANOS.md` 5.21; referencia `salud_4_curandero.jpg`. Primero solo las heridas; la enfermedad va aparte, porque es una causa nueva de bajas en un invierno que ya mata.
- **`Healing`** (puro):
  - la herida es de verdad (una mordida, un golpe; `Person.wounded`), no la vida que baja por hambre o frío;
  - lo que cura es la rapidez con que se repone: curado con hierbas, 2,5 veces; sin hierbas, 1,6; en una cama de ella, 1,3 más. La cura dura un día;
  - con hambre, sed o frío no se repone nadie, curado o no.
- **La choza de la curandera** (`Sites` "curandera", tecla 8, modelo de `salmar_curandera.py`):
  - tiene una curandera, dos camas para pacientes (`camas_cura`: "camas" a secas la hacía una casa) y su huerta;
  - la huerta se ve más llena según las hierbas que tiene y queda pelada en invierno.
- **Ella:**
  - primero cura a quien espera sentado a su mesa o está en una de sus camas sin una cura que le dure, con una hierba si tiene; si alguien se sienta mientras junta hierbas, deja la huerta (la sonda la encontró juntando y después almorzando mientras la herida esperaba);
  - si no, junta hierbas de su huerta (con el cuchillo) de primavera a otoño, hasta 12.
- **El herido que camina** (con menos de 70 de vida) va a su mesa, se sienta y espera. Curado, sale con la venda en el antebrazo, que se ve mientras le dura la cura (en la canilla la tapaba la falda de las mujeres).
- **El caído:**
  - lo llevan a una cama de la curandera si hay libre y no queda más de 60 m más lejos que la cama más cerca;
  - las camas se reservan sin tocar el guardado de las obras: quién ocupa cada una sale de los planes (como la caza), así dos rescatadores no van a la misma;
  - el paciente está adentro, igual que el que repone en su casa. Cada estadía dura 160 s de juego y después vuelve a decidir: si tiene hambre o sed sale a comer o a tomar, y si sigue grave vuelve a una cama;
  - grave y sin cama libre de ella, va igual a su mesa antes que a su casa.
- **La carta** dice "herida: la curaron con hierbas", "herido: tiene que curarse", "tendida: le quedan unas 5 horas si no la levantan" o "débil", cuando la vida baja sin herida.
- Pruebas en `test_curandera` (12):
  - las reglas y el guardado;
  - la cura a la mesa con hierba; la huerta y el invierno;
  - dos caídos a las dos camas y el tercero a la cama más cerca;
  - la herida se marca con una mordida o un golpe y no con el hambre, y se cierra a los 95 de vida;
  - curado se repone 2,5 veces más rápido;
  - grave, a una cama de ella, y ella lo cura ahí; sin cama libre, a la mesa;
  - a la tarde ya no va a la mesa, y ella no se atiende a sí misma;
  - la carta;
  - deja la huerta cuando alguien se sienta a su mesa (y el atado a medias no cuenta).
- Sondas `sonda_curandera` (la huerta, la espera sentada, la cura, la venda, el caído a su cama y la cura ahí; fotos) y `sonda_venda` (que la venda se ve, va en el antebrazo y se saca al sanar; fotos de cerca).

### Lo que arregló el revisor
- **La espera a la mesa no se cortaba**: a la tarde ella deja de atender y el herido quedaba sentado hasta la madrugada. Ahora a la mesa se va hasta las 17 h y la espera se corta a las 18:30.
- **Una choza contaba como disponible con la curandera tendida o en cama** (en su propia choza). Ahora cuenta solo con una curandera adulta, de pie y con vida para trabajar.
- **El grave sin cama libre no se curaba nunca**: la cama de su casa le ganaba a la mesa. Ahora va a la mesa.
- **Desde lejos**: ella curaba aunque su camino no hubiera llegado a la mesa. Ahora, a más de 4,5 m, no cura; y el que todavía llega no cuenta como esperando (el asiento está a 1,4 m de la mesa).
- **Se helaba en la cama**: el paciente contaba como a la intemperie. La choza de ella tiene fuego: cuenta como una casa.
- **El rescate despertaba a los pacientes** para mandarlos a levantar a otro. Ya no.
- **La huerta en invierno** se veía con hojas si había hierbas guardadas. Ahora queda pelada.
- **La choza para el caído** era la primera de la lista, no la más cerca, y la curandera podía acostarse en la suya. Ahora es la más cerca y nunca la propia.
- Textos: "va a que le curen la herida", "espera sentada" o "sentado", "herida" o "herido" según quién.

## El jabalí (paso 12c-2) (5 de diciembre, de madrugada)

Los "cerdos agresivos" del pedido del usuario. Diseño en `docs/ALDEANOS.md` 5.21 ("12c-2 El jabalí"); como Farthest Frontier desde la 0.9.6, donde los jabalíes salen de guaridas y son "non-hostile by default".
- **El revolcadero** (`WildlifePlanner`, "jabali"):
  - va en el bosque espeso, a 110–300 m del campamento y a más de 45 m de los ciervos y los lobos;
  - en un hueco chico entre los árboles, sin una roca encima y casi plano (la mancha de barro no se dobla con el suelo). La primera sonda lo encontró debajo de una roca grande, y en pendiente flotaba;
  - el modelo (`salmar_caza.py`, "revolcadero"): el barro con su charco, la tierra hozada en terrones, la cama de ramas y hojas secas, y un tronco caído embarrado donde se rascan.
- **La piara** crece como la de ciervos, hasta 6. Una partida guardada antes del jabalí recibe su piara al cargar.
- **Cómo anda** (`WildlifeRun._think_boar`):
  - de día hoza con el hocico en la tierra y se mueve de a pocos metros; de noche se echa en el revolcadero;
  - al que se le acerca a 12 m le gruñe, plantado de frente, y los de su piara también;
  - si se le sigue acercando (6 m) o no se va (6 s), carga y da colmillazos; lo suelta afuera de su lugar (radio + 6 m) o si cae;
  - herido, se echa a reponerse hasta curarse (si no, se levantaba y volvía a huir sin fin).
- **La gente** (`PeopleSim.boar_grunt / boar_charge / boar_gore`):
  - el que oye el gruñido se aleja a paso ligero, sin correr, y el aviso dice "Un jabalí le gruñó a Ilda: se aleja de su revolcadero";
  - al que le carga, huye corriendo para afuera de su lugar;
  - nadie lo pelea con el hacha. La prueba de distribución (mil peleas) lo justifica: plantado con el hacha cae la mitad de las veces; corriendo, casi nunca; nunca muerto en el acto.
- **El cazador lo caza solo si se lo piden** (la casilla "Cazar jabalíes" de su cabaña, como Farthest Frontier):
  - deja 2 por guarida;
  - le tira desde 22 m (al ciervo, desde 15), así le entran unas cuatro flechas mientras viene cargando;
  - si lo alcanza, retrocede y le sigue tirando de cerca (2,4 s para tensar, 70 % de acierto). Con el cuchillo perdía: 4 de daño por segundo contra 6 del jabalí, y caía en 2 de cada 12 cazas;
  - da 30 de carne y 2 pieles, y al hombro pesa más (camina a 0,6 de su paso).

  En 24 cazas con 24 semillas: 24 jabalíes, ningún cazador caído; en 14 el jabalí lo alcanzó y lo dejó con 45 a 84 de vida (herido: va a la curandera).
- **Los textos** nombran a la presa: "acecha al jabalí", "caza un jabalí", "carnea el jabalí" (antes decía "caza una cierva" también para el jabalí).
- **El modelo** suma dos animaciones (`salmar_fauna.py`):
  - gruñir: la cabeza baja con los colmillos adelante, la crin erizada, las quijadas castañeteando, un tirón al resoplar y escarbando con una mano;
  - echado: la panza en el suelo, las manos dobladas debajo y el hocico apoyado.
- **Lo que arregló de paso:**
  - **el leñador ya no se queda parado** si el árbol más cerca está en peligro: elige el árbol seguro más cerca (`Harvest.nearest_in` con `skip`). Lo había anotado el revisor del 12c, y con el jabalí en el bosque espeso pasaba siempre;
  - **la carne del cazador entra en la cuenta de las raciones:** el año con `caza=1` daba "las raciones no cuadran" todos los días (25 fallas en la semilla 77);
  - **`partida_emulada` con la cabaña del cazador** daba un SCRIPT ERROR: movía zonas suponiendo que toda obra con zona cosecha nodos;
  - **`sonda_bueyes`** fallaba a veces: en la espera de 1,5 s un peón alcanzaba a llevar un tronco a mano, y con 5 faltantes ya no hay arrastre (sin aviso, que está bien). Ahora el chequeo es enseguida.
- Pruebas en `test_jabali` (9): el revolcadero y su lugar, la piara y la partida vieja, la pelea, el gruñido sin carga, la carga y la suelta, la noche, el pedido del cazador, una caza entera y lo que arregló el revisor. Sonda `sonda_jabali`, con fotos: el revolcadero con la piara hozando, el gruñido, la carga, la carga contra el cazador, el jabalí al hombro y la noche.

### Lo que arregló el revisor
- **El jabalí herido soltaba al cazador enseguida:** la correa se medía con la posición del cazador, que tira desde 22 m (afuera de su lugar). Al que lo hirió ahora lo persigue hasta 20 m más allá, medido con el jabalí.
- **El panel del cazador contaba la guarida de jabalí como "un manchón con ciervos".**
- **El que iba a levantar a un caído junto al revolcadero se daba vuelta** con el gruñido, y el caído se desangraba: ahora sigue.
- **El que lleva a un herido o una presa al hombro** soltaba la carga en el revolcadero si el jabalí le cargaba: ahora sigue a su paso (el jabalí lo suelta a los 20 m).
- **El gruñido levantaba al jabalí herido** que se reponía echado.
- **Al desangrarse, la causa decía siempre "los lobos":** ahora nombra lo que lo lastimó (se guarda).
- **El peón que cosecha lo marcado** se quedaba sin nada por un solo árbol junto al jabalí: ahora toma el marcado seguro más cerca.
- **El jabalí volvía a su lugar al paso de caminar** (0,8 m/s): ahora al trote.
- **De noche no se rescataba a nadie junto al revolcadero:** eso era para los lobos, que rondan de noche; el jabalí duerme.

### El lote sobre 8c10ad3 (12a–d) y el año con el cazador
- **El año con `caza=1`** (tres semillas, sin el arreglo de la carne):

  | Semilla | Muertes | Ciervos cazados | Ataques de lobos |
  |---|---|---|---|
  | 1234 | 2 | 1 | 0 |
  | 77 | 8 | 5 | 0 |
  | 4242 | 8 | 1 | 0 |

  Todas las muertes son de hambre (y una de frío) entre los días 23 y 28, el mismo problema de la comida al final del invierno. Una más: "Olalla murió de sed con el pozo a mano", la falla vigilada que ya había aparecido; queda para reproducirla.
- **El lote** (46 sondas sobre una copia quieta de 8c10ad3, la partida de 8 días, la regresión y el rendimiento):
  - en verde salvo dos sondas, y ninguna de las dos era un bug del juego:
    - **`sonda_bueyes`** daba el aviso del buey sin guía solo a veces (la espera; arreglada arriba);
    - **`sonda_vida`**, "se guarda sin él", buscaba el número del muerto en todo el guardado, y desde la fauna (12a) los animales también guardan "id" con números que coinciden con los de la gente. Ahora mira solo la sección de la gente;
  - la partida de 8 días: todo bien. La regresión: 0 de 14 fotos para revisar. El rendimiento: 120 FPS.

## El mercado, parte d: la medición controlada (paso 10·4d) (5 de diciembre, de madrugada)

El año emulado ponía el puesto recién en invierno y no medía nada. Ahora hay una medición aparte (`tools/sondas/medir_mercado.gd`):
- tres chozas terminadas, con el puesto entre ellas (`puesto=1`) o sin él (`puesto=0`);
- una cabaña del leñador y dos chozas de recolectora con su zona sobre su recurso, para que el tiempo que ahorra el mercado se pueda ir en trabajo (sin oficios, la primera prueba dio 0 s de trabajo: la gente solo esperaba);
- 4 días de verano a ×30, sobre una copia quieta del árbol.

| Semilla | Mandados sin puesto | Mandados con puesto | Repartos | Metros caminados (sin → con) | Trabajo (sin → con) |
|---|---|---|---|---|---|
| 1234 | 29 y 28 | 16 y 16 | 8 y 9 | ~5.850 → ~6.060 | 228–237 s → 257–261 s |
| 77 | 31 y 33 | 17 y 24 | 8 y 9 | ~5.800 → ~5.780 | 28–40 s, casi sin trabajo de oficio en las dos |

- **Lo que dice:**
  - el puesto hace lo que tenía que hacer: los mandados de las casas bajan entre un 27 % y un 48 %, y el mercader hace 8 o 9 repartos;
  - los metros caminados no bajan: el mercader camina lo que antes caminaban los vecinos (llena el puesto desde las pilas y reparte);
  - en la 1234 el trabajo sube un 11 % (el tiempo de los mandados se va en trabajo);
  - en la 77 casi nadie trabaja en su oficio (las zonas quedaron con poco), así que no dice nada del trabajo.
- **Para decidir con el usuario:** con tres chozas el mercado cambia mandados por los pasos del mercader y cuesta un trabajador. Como en Farthest Frontier, conviene con más casas en su radio. La medición que sigue es con 6 o 9 chozas, o que el reparto también lleve lo fresco (bayas, pescado) directo de la pila a la casa, que es una de las decisiones anotadas en `docs/ALDEANOS.md` 5.18.

## La campana (paso 12c-3) (5 de diciembre, de madrugada)

El panel ALARM de la referencia de los lobos. Diseño en `docs/ALDEANOS.md` 5.21.
- **El poste de la campana** (`Sites` "campana", tecla 9, 4 de madera; modelo nuevo en `tools/blender/salmar_campana.py`):
  - un poste de tronco sobre un pie de piedras, el brazo con su riostra, la campana de bronce (grande, que se lea desde la cámara del juego) y la soga hasta la mano;
  - la campana y la soga van en nodos propios, con el origen en el eje, y el dibujo los balancea mientras alguien tira.
- **Tocarla es del jugador**, con el botón de su ficha ("Tocar la campana" / "Ya pasó: que vuelvan a lo suyo"):
  - el adulto libre más cerca corre a la soga y la toca 14 s;
  - todos se meten en la casa o la carpa más cerca, a paso ligero, y se quedan adentro mientras suene. No se meten los que pelean, los que levantan o llevan a un caído, ni el que toca;
  - el cazador no se esconde: vigila con el arco junto a la campana, y sale si los lobos atacan (como siempre);
  - con "Ya pasó", todos vuelven a lo suyo. Los avisos: "Suena la campana: todos a las casas." y "Ya pasó: vuelven a lo suyo.";
  - cuando los lobos acechan a alguien y hay campana callada, el aviso suma "Tocá la campana";
  - se guarda sonando.
- **Lo que encontró la sonda, de paso:** el dibujo ocultaba solo a los que duermen o se abrigan, no a los que se refugian de los lobos, reponen heridas o están en una cama de la curandera (12c y 12d). La simulación los daba por adentro y se los veía parados en la puerta. Ahora el dibujo usa la misma regla que la simulación (`Person.hidden`).
- Pruebas en `test_campana` (3): la tocan y todos adentro, se guarda sonando y tocada, y salen con "Ya pasó"; con hambre sale y la campana se calla sola; si cortan al que toca, la toca otro. Sonda `sonda_campana`, con fotos: el poste; el que tira de la soga con la campana balanceándose; la plaza vacía, que sigue vacía con el que tocó ya adentro y nadie dibujado en la puerta; se guarda sonando; "Ya pasó" y vuelven.

### Lo que arregló el revisor
- **Mientras sonaba, nadie salía a comer ni a tomar**, sin tope: si el jugador se olvidaba, la aldea moría adentro. Ahora el que tiene hambre o sed sale (y no se lo vuelve a mandar adentro por una hora), y la campana se calla sola a las 4 horas, con su aviso.
- **La campana podía quedar sonando y muda:** "tocada" se marcaba al mandar a alguien, no al terminar de tocar; si al que iba lo mordía un lobo o lo mandaban a levantar a alguien, nadie más la tocaba. Ahora se marca al terminar, y si lo cortan, va otro.
- **Con la campana sonando nadie levantaba a un caído** (todos estaban refugiados). El refugio de la campana no impide el rescate; el de los lobos, sí.
- **Al que tocaba lo elegía mal:** podía ser uno que dormía, uno refugiado de los lobos, la curandera curando o el que tenían los lobos encima.
- **La cura a la mesa** se cortaba: la curandera y su herido siguen.
- **El cazador no dormía ni comía mientras sonaba:** de noche o con hambre, se mete como todos.
- **El dibujo recorría todas las obras cada cuadro** para balancear la campana: ahora solo si hay campana.
- **Una puerta a la que no se llega** lo mandaba otra vez cada cuarto de segundo: ahora espera una hora.
- **Al terminar el refugio de los lobos con la campana sonando,** salía y volvía a entrar: ahora se queda.
- **Al cargar la partida,** la volvían a tocar (ahora se guarda tocada), avisaba "Suena la campana" o "Ya pasó" de más, y se perdían la vigilia del cazador y el paso ligero.
- **La caminata del que llega por mar** no se corta.
- Recorrer los planes cuatro veces por segundo ya no copia el plan de cada uno.

## La curtiduría y el abrigo de piel (paso 12e) (5 de diciembre, de mañana)

Lo que pidió el usuario: "cazar para obtener piel y carne… para crear ropa". Diseño en `docs/ALDEANOS.md` 5.21; investigación en `docs/investigacion/caza_pieles_ropa.md`; referencia `caza_2_cuero_ropa.jpg` (paneles TANNERY, THE TANNER, CLOTHES y WINTER).
- **Como Farthest Frontier:** la curtiduría hace un abrigo con una piel y dos baldes de agua, y cada aldeano usa uno, que dura y abriga. Lo que no se tomó: el abrigo no es una necesidad nueva que castigue al que no lo tiene (el frío ya mata en el primer invierno), sino una ventaja. Quién arranca con abrigo lo decide el usuario.
- **La curtiduría** (`Sites` "curtiduria", tecla 0, 6 de madera; modelo en `tools/blender/salmar_curtiduria.py`):
  - un galpón abierto con techo de paja y la cumbrera a lo largo del frente;
  - dos tinas de curtiente bajo el techo, dos bateas de remojo con su piel, dos bastidores con pieles estiradas, el caballete de raspar y los cueros enrollados;
  - la pila de abrigos: abrigos doblados con el cuello de pelo alternado (`pila_abrigo`).
- **El curtidor** (`Decider`, rama "curte"):
  - si a las tinas les faltan dos baldes, trae agua del pozo o del lago (la curtiduría guarda la suya, "agua_tinas"; "agua" es la de las casas);
  - si no, agarra una piel de la pila del cazador, la lleva al caballete y la curte (raspar, remojar y coser: 90 s); el abrigo queda en su pila;
  - espera y dice por qué: "no hay pieles: hace falta un cazador", "la pila de abrigos está llena (6)" o "no tiene de dónde traer agua para las tinas".
- **El abrigo** (`Clothing`; `Person.coat_until`, se guarda):
  - el que no tiene, o al que se le gasta (menos de 3 días), va a la pila (hasta 150 m), lo agarra y se lo pone. En otoño e invierno, si ya tiene frío, eso le gana a trabajar;
  - el reparto: primero los adultos sin abrigo; un chico, si sobran abrigos para los adultos; el que renueva el suyo, si sobran para todos;
  - dura 56 días (dos años de juego, unos 10 de vida: el "Hide Coat" de Farthest Frontier dura 120 meses);
  - abriga 6 °C afuera, en la carpa o en una casa sin leña; adentro con fuego no hace falta;
  - se ve: una capa de cuero sin mangas, abierta adelante, con el cuello de pelo, como la del panel CLOTHES. Las mangas no van: el brazo de arriba queda dentro de los hombros del torso de bloques y las cajas salían de costado;
  - la carta lo dice en la barra del calor: "con abrigo de piel (le dura 20 días)" o "sin abrigo".
- Pruebas en `test_abrigo` (4): las reglas y el guardado; la curtiduría entera (llena las tinas en dos viajes, curte, gasta una piel y dos baldes, la cuenta cierra), alguien se lo pone y abriga 6 °C afuera; con un solo abrigo se lo lleva el adulto sin abrigo y no el chico ni el que todavía tiene el suyo (sin la regla, la prueba falla); desde más de 150 m nadie va a buscarlo. Sondas:
  - `sonda_curtiduria`: el curtidor trae agua, curte en el caballete, el abrigo queda en la pila y alguien se lo pone (fotos);
  - `sonda_abrigo`: el abrigo de cerca desde cinco lados, en un hombre y una mujer, y que se va al gastarse.
- **Lo que arregló el revisor:**
  - el agua de las tinas sumaba los tragos que lleva el balde (`carry_n`), no los baldes: el abrigo salía con medio balde. Ahora cada viaje es un balde, entran 6;
  - el abrigo puesto no salía de la cuenta del pueblo (lo cosechado no cerraba con lo que hay más lo gastado): ahora `consumed`;
  - el primer abrigo se lo podía llevar un chico, o alguien a quien todavía le quedaban dos días del suyo, y dejar sin nada a un adulto: el reparto de arriba;
  - en otoño dejaban su puesto el primer día fresco para ir a buscarlo: ahora solo si ya tienen frío;
  - una caja copiada en la vista (`_box_xyz`, igual a `_box_into`): fuera.
- **La medición** (`tools/sondas/medir_abrigo.gd`, dos días de invierno con y sin abrigo, semillas 1234 y 77, dos corridas cada una) **no dice nada todavía**:
  - el medidor de horas con frío leyó 0 en las ocho corridas, con y sin abrigo; no está comprobado que mida (nunca lo vi marcar algo);
  - el trabajo: con la semilla 1234, 51 y 48 s sin abrigo y 99 y 99 s con abrigo; con la 77, 34 y 28 s sin y 31 y 19 s con. Una semilla dice que sí y la otra que no;
  - hubo una muerte en dos corridas (una sin abrigo y una con), y no miré de qué.
  Lo que sí está probado es la regla: abriga 6 °C afuera, en la carpa o en una casa sin leña (`test_abrigo`). Queda medir con un medidor de frío que se compruebe primero, y para el usuario: si los ocho del naufragio arrancan con abrigo.

## La enfermedad (paso 12f) (5 de diciembre, de mañana)

Lo que pidió el usuario: "si recibe daño o se enferma quién lo cura". Diseño en `docs/ALDEANOS.md` 5.21 (12f); investigación en `docs/investigacion/amenazas_salud.md` (puntos 5 a 7: pocas enfermedades, cada una con su causa y su defensa a la vista, ni ignorable como en Manor Lords ni opaca como en Farthest Frontier); referencia `salud_4_curandero.jpg` (paneles SICK y TREATING) e `interfaz_5_caza_salud_animo.jpg` (ALERTS).
- **Primero se midió, después se eligieron los números.** El año emulado cuenta ahora de dónde sale cada trago (el pozo, el lago, el agua de la casa traída del pozo o del lago) y las horas de gente con frío, adentro y afuera (`SALUD día …` en la salida y en el registro). Con eso se vio que hoy casi nadie toma del lago (el pozo viejo está en el medio del campamento) y que el frío es del invierno: ver las tasas en `docs/ALDEANOS.md`.
- **De dónde viene el agua** (`Sites.lake_water_of`, `take_water_from`; `Person.water_lake`): el agua del lago lleva su marca en el plan ("lago"), en el balde y en la casa, que recuerda cuántos de sus baldes vinieron del lago (se toman primero: en el barril se mezcla). Se guarda.
- **La disentería** (`Sickness`): cada trago de agua del lago (directo o de la casa) tiene un 3 % de enfermar. **El resfrío:** se juntan las horas con frío y al calor se sueltan; pasadas tres, cada hora más con frío tiene un 15 % (se tira en cada paso de la simulación, con la chance de ese rato). El azar es suyo (regla 13): sale de la semilla, la persona y el momento.
- **El enfermo** (`Decider`, `PeopleSim`): no trabaja (conserva el puesto), no rescata ni toca la campana; hace cama en su casa o en la carpa (tres horas de juego por vez) y se levanta a comer y a tomar; camina más lento y de cerca se le ve la cara verdosa. De día va a la mesa de la curandera, que lo atiende: con una hierba le queda la mitad, sin hierba tres cuartos. Al pasársele, el aviso lo dice.
- **La carta y los avisos:** "con disentería (tomó agua del lago): le falta un día · la atendió la curandera con hierbas"; "Bran se enfermó de disentería: tomó agua del lago. Un pozo cerca de las casas lo evita." con el ícono del agua (el del resfrío, el frío; la curandera que atiende, las hierbas; el que se repone, el corazón).
- **Decidido por el usuario (5-dic):** la enfermedad no mata, y los ocho del naufragio y los que llegan por mar arrancan con su abrigo de piel (`People.create_survivors`, `add_arrivals`, `add_family`; el bebé que nace, no). Tampoco se contagia en esta versión.
- Pruebas en `test_enfermedad` (6): las reglas, el guardado y los íconos; el agua de la casa recuerda de dónde vino; de trescientos tragos del lago se enferman algunos y del pozo ninguno; el resfrío llega después de juntar horas de frío, no al calor, y se pasa; el enfermo ni considera trabajar (el sano de control sí acarrea) y hace cama; la curandera lo atiende con hierbas y se le pasa antes. Sonda `sonda_enfermedad`: el aviso con la causa, la carta, camina más lento, la cara verdosa (fotos desde cuatro lados en la mesa de la curandera), ella lo atiende (foto), hace cama, el resfrío en la carta, se guarda y se le pasa.
- **Lo que arregló el revisor:**
  - **el resfrío casi no pasaba:** la tirada era una por hora, pero se comparaba con la chance de cada paso (unas 0,025 horas), así que el 15 % por hora quedaba en 0,4 %. La prueba no lo veía porque llamaba con una hora entera por vez. Ahora es una tirada por paso con la chance de ese rato, y la prueba usa los pasos del juego: veinte al frío dos días, se resfrían casi todos y ninguno antes de juntar las tres horas (con el error, 5 de 20: la prueba falla);
  - la curandera enferma seguía contando como que atendía: los enfermos iban a su mesa, esperaban y volvían. Ya no cuenta;
  - al reponerse seguía con las horas de frío juntadas y, si seguía al frío, recaía en el mismo paso: ahora arrancan de cero (también al enfermarse);
  - la velocidad de enfermo se perdía en los lugares que ponen la velocidad sin pasar por las necesidades (soltar al rescatado, el buey): ahora va en `_paced`, por donde pasan todos;
  - el balde que carga el mercader en un puesto con un poco de agua del lago salía todo "del lago": ahora, solo si la mayor parte lo era.
- **Lo que mostró el año emulado con la enfermedad** (semillas 1234, 77 y 4242, ya con el arreglo del resfrío):
  - **una muerte por la enfermedad:** en la 4242, Leandro se resfrió la primera noche y murió de sed el día 2 con 145 raciones. La cama (tres horas de juego) no la cortaban el hambre ni la sed: `_urgent` solo corta ir y esperar. Ahora, en cama (enfermo o herido), con hambre o sed fuertes se levanta; el frío o el sueño no lo sacan (ya está acostado). La prueba `test_en_cama_con_sed_se_levanta_a_tomar` falla sin el arreglo;
  - **los resfríos del naufragio:** en dos de tres semillas dos se resfriaban las dos primeras noches en la carpa, sin nada con qué defenderse, y perdían tres días de trabajo al arrancar (en la 77 la comida se acabó cinco días antes). Ahora los dos primeros días no se resfría nadie (PROPUESTO);
  - **la disentería no apareció** en ninguna: casi nadie toma del lago con el pozo viejo en el campamento (lo que decían las tasas de base);
  - en el invierno, de 3 a 6 resfríos por semilla entre ocho personas, casi todos "pasó frío afuera, sin abrigo".
- **Con abrigo desde el arranque, el mismo código con y sin enfermedad** (`enfermedad=0` del año emulado apaga la enfermedad para comparar; semillas 1234, 77 y 4242):

  | Semilla | Con enfermedad | Sin enfermedad |
  |---|---|---|
  | 1234 | 10 resfríos (días 22 a 26), chozas al 0 %, 6 muertos de frío y de sed en la carpa | chozas al 100 %, ningún muerto |
  | 77 | 2 resfríos (días 24 y 25), 1 muerto de hambre | 3 muertos de hambre |
  | 4242 | 1 resfrío (día 24), 1 muerto de frío | 5 muertos (hambre, frío y sed) |

  - **la enfermedad no suma muertes:** 8 con y 8 sin. Con el abrigo desde el arranque se muere mucho menos que antes (el lote del 12a–d: unos 8 por semilla);
  - **lo de la 1234 no lo causó la enfermedad:** el primer enfermo es del día 22, dos semanas después de poner las chozas; hasta ahí nadie se enfermó y la lógica es la misma. Lo que cambia es el ritmo de la máquina (el año es caótico): unas veces las chozas se levantan y otras no, porque todos tienen puesto y el que espera en su puesto no ayuda. Es lo que sigue en la cola;
  - los resfríos son del invierno: uno o dos en un año normal y muchos cuando el invierno los agarra en la carpa (ahí la causa dice "pasó frío en la carpa", ya con abrigo). La disentería no apareció.

## Las casas primero, y el enfermo en la casa fría (5 de diciembre, de mañana)

La cola que el usuario aprobó a la mañana ("hacelo así entonces"): primero las chozas que quedaban al 0 %, después las reglas vigiladas.
- **Lo que pasaba** (semilla 1234, tres veces en cinco años): las dos chozas para el invierno quedaban al 0 % y el invierno mataba a todos de frío en la carpa. No eran los animales (la traza: a 10 m del campamento, sin peligro) ni faltaba madera (se talaron más troncos que antes): los ocho tenían puesto, y el que espera en su puesto (la leñera que llegó a su meta, la granja en invierno) no ayudaba; solo los peones llevan material y construyen. Que unas veces se levantaran y otras no era el ritmo de la máquina.
- **Ahora** (`Decider`, `Sites.next_haul`/`next_build` con `only_homes`): el que espera en su puesto lleva material y construye una CASA mientras alguien duerma sin cama. Por cualquier otra obra no deja su puesto (eso es de los peones). Pruebas en `test_ayudan_a_las_casas` (2): con su puesto parado lleva madera a una choza (sin el arreglo se queda en el puesto: la prueba falla) y por un depósito no se mueve.
- **El año emulado con eso** (semillas 1234 dos veces, 77 y 4242, con la traza nueva `traza=1`): las chozas al 100 % en las cuatro. Las muertes: ninguna y una en la 1234; cuatro en la 77 y seis de hambre en la 4242 (con 0 raciones: la comida del final del invierno, para decidir con el usuario).
- **Las cuatro de la 77 eran de la enfermedad** (12f, ya subida): se resfriaron en la carpa, se mudaron el día 24 a una choza sin leña y se helaron con 30 atados en las pilas, porque el enfermo solo come, toma y hace cama. Ahora el enfermo va a buscar leña para su casa, pero solo si está sin leña y hace frío (`test_enfermo_en_la_casa_fria_va_a_buscar_leña`; sin el arreglo, hace cama en la casa helada y la prueba falla).
- **El menú de construir se salía por arriba de la pantalla** (lo encontró `sonda_choza`, que no estaba en los lotes de esta noche): con los cuatro edificios del paso 12 son 19 entradas y en dos columnas la primera fila (el depósito, la choza) quedaba detrás de la barra de arriba. Ahora va en tres columnas con más de 14. Los cuatro nuevos no tenían medallón: la cabaña del cazador, la curandera y la curtiduría usan el del pipeline viejo que se les parece, y la campana el ícono de recurso; falta hacerles el suyo con su modelo, como los demás.
- **La traza** (`traza=1` del año emulado): una vez por hora de juego, el que tiene hambre o sed por debajo de 20, qué hace y por qué. La primera lectura (Zoila, semilla 1234, muerta de hambre con 8 raciones): era la cazadora y carneaba una cierva a la una de la mañana con la comida en 1 y el agua en 8 (un trabajo no lo corta el hambre); después el frío le ganó a comer y a tomar, y cada mandado era un viaje largo al frío. Es lo que sigue.

## Las reglas vigiladas: el hambre corta el trabajo, y el cazador sale comido (5 de diciembre)

El punto 2 de la cola: nadie muere de hambre con raciones en las pilas ni de sed con el pozo a mano. Con la traza (`traza=1`), el caso de Zoila (semilla 1234): salió a cazar con la comida en 40 (razonable: la caza 0,6 contra comer 0,56), pero la caza duró trece horas de juego (acechar, cargar la cierva seis horas a paso de cargado, carnearla de noche) y un plan de TRABAJO no lo cortaba el hambre: `_urgent` solo cortaba ir y esperar. Terminó a las dos de la mañana con la comida en 0, el agua en 4 y helada, y desde ahí el frío le ganó a todo.
- **El hambre y la sed fuertes cortan también el trabajo** (`PeopleSim._urgent`, `_starving`): el que construye, caza, carnea o acarrea deja y va a comer o a tomar (lo que lleva queda en el suelo: la presa, para volver a buscarla). No corta lo que ya come o toma, el sueño, el calor, la cama, ni lo que no se suelta a mitad (un herido al hombro, una pelea, el refugio, la campana, la curandera curando, un muerto que se lleva a enterrar: `URGENT_KEEP`). Una vez por hora de juego como mucho, por si lo que hay para comer no se alcanza. Pruebas en `test_reglas_vigiladas` (2): construyendo, con hambre deja y va a comer (sin el arreglo, sigue: falla); con un herido al hombro, no lo corta.
- **Lo que mostró:** con eso casi no quedan muertes "con raciones en las pilas" (una en cuatro años), ni de sed con el pozo, ni de frío. Pero el cazador de la semilla 1234 cazó 0 y 1 en vez de 4 y 3: salía medio comido y el hambre le cortaba la caza antes del tiro.
- **El cazador sale comido y tomado** (`Hunting.FED_TO_HUNT`, 45): con menos, espera y dice "come antes de salir a cazar"; come y después sale. `test_sale_a_cazar_comido` (sin el arreglo sale a cazar con hambre: falla).
- **El año con todo eso** (seis semillas, sin ventana, a ×30, en paralelo): 21 muertos en total, casi todos los días 25 a 28 y con 0 raciones o casi. Quedan cinco fallas de las reglas vigiladas (tres de hambre con raciones, dos de sed con el pozo), todas al final de una hambruna: con la comida y el agua en cero van primero a buscar la poca comida que queda, lejos, y se secan en el camino. El fondo es la comida del final del invierno (decisión del usuario pendiente). El cazador caza menos que antes de cortar el trabajo por hambre (8 presas en seis semillas): una caza dura medio día y la sed baja 5 por hora caminando; queda para mirar.
- **Cómo se mide ahora el año emulado** (el usuario, 5-dic: "hay que mejorar cómo lo pruebas, perdemos mucho tiempo"): sin ventana (`--headless`), a ×30 y las semillas en paralelo (la máquina tiene 12 núcleos): seis años en seis minutos, contra cuatro en 28 con ventana y de a uno. **A ×120 no sirve:** el mismo código y las mismas seis semillas dieron 39 muertos (días 13 a 25) contra 21 a ×30 (días 25 a 28). Algo de la simulación depende de cuánto juego pasa por cuadro, y la regla 11 dice que no debería: queda anotado para buscarlo.

## La velocidad ya no cambia lo que pasa (5 de diciembre)

El cierre que pidió el usuario ("que quede todo perfecto antes de seguir"), primero lo que mide todo lo demás. A ×120 el mismo código daba 39 muertos (días 13 a 25) contra 21 a ×30, y la regla 11 dice que la velocidad no cambia nada.
- **La causa:** el camino que se pide en un cuadro llega en el siguiente (`PathQueue`), y mientras tanto la persona queda parada. Esa espera se contaba en CUADROS: a ×30 un cuadro es 1 s de juego y a ×120 son 4; con unos 40 caminos por día, la gente quedaba parada el 8 % del día a ×30 y un tercio a ×120 (a ×5, lo del jugador, poco más del 1 %). Las mediciones a ×30 eran un poco más duras que el juego de verdad.
- **El arreglo** (`PeopleSim._sim_t`, `_asked_at`, `_path_credit`): lo que esperó su camino en la fila se le devuelve al plan cuando el camino llega (hasta 12 s; no a las necesidades, que ya corrieron). `test_velocidad`: diez idas y vueltas con la fila de verdad, a ×3 y a ×120, tardan lo mismo (sin el arreglo, 124 s contra 85).
- **Seis años a cada velocidad, mismo código:** ×120, 25 muertos; ×30, 17, los dos entre los días 24 y 28. Lo que queda de diferencia es el azar del año (la misma semilla 1234 dio 4 y 0 a ×120; la 314 y la 4242 se invierten entre las dos velocidades). A ×30, tres de seis semillas sin ningún muerto.

## La comida del primer año, como Farthest Frontier normal, y lo que el jugador no veía (5 de diciembre)

El cierre que pidió el usuario: "lo de la comida analízalo bien, acorde; que quede perfecto". Investigación en `docs/investigacion/comida_ff_ml.md`.
- **Lo que se medía** (seis años a ×30): se comen unas 20 raciones por día para ocho (540 por año); lo del naufragio (150) cubría el 27 % del año, contra el 75 % de Farthest Frontier normal; un ciervo daba 12 raciones y el pescador rendía por segundo doce veces menos que las bayas. Con la mejor jugada la comida alcanzaba justo; cualquier tropiezo era hambruna al final del invierno.
- **La decisión del usuario: "como Farthest Frontier normal".** Lo salvado del naufragio pasa a 255 raciones (medio año de juego), el ciervo a 24 de carne y el jabalí a 50, y el pescador saca 3 por rato (el lugar descansa 3 horas en vez de 4).
- **Lo que el jugador no veía, y ahora el juego dice:**
  - la obra que nadie construye porque no quedan peones libres ("La choza del pescador no avanza: nadie la construye… Sacá a alguien de un puesto"), en la ficha y en un aviso (`Sites.stalled_why`, `PeopleSim._check_stalled`);
  - la obra que lleva tres días sin avanzar aunque haya peones ("…los peones están con otras obras; dale prioridad desde su ficha", `Sites.slow_why`). La leñera de la semilla 314 seguía al 0 % a fin de año sin que nadie lo dijera, y el invierno los agarró sin leña.
- **Con hambre fuerte se come lo más cerca, no lo más variado** (`Decider.nearest_food`): una aldeana se murió con 167 raciones en las pilas yendo cinco horas a buscar bayas, lo que menos había comido.
- **El jugador emulado juega como una persona que lee los avisos:** saca a uno de un puesto cuando una obra no tiene quién la construya (y se lo devuelve sin obras), le da prioridad a la obra que no avanza y a la choza del pescador, pone un pozo donde se enferman de disentería (el aviso dice que lo evita: en la semilla 314 un labrador con disentería en los días de sembrar dejaba 38 celdas sin sembrar), lleva al pescador al mar si hay costa a menos de 160 m, y el puesto que dejó en cero a propósito ya no cuenta como falla.
- **Seis años con todo eso: ningún muerto en ninguna** (antes, entre 17 y 25). La comida al final del invierno: 72, 164, 42, 40, 16 y 34 raciones: se siente el invierno y alcanza.
- **El cazador** caza poco en el año emulado (0 a 5 ciervos) porque su cabaña (8 troncos, lo más caro de los primeros días) se termina tarde: los troncos de un solo leñador se reparten entre ocho obras. Cuando la tiene, caza y carnea bien (`sonda_caza`). La comida ya no depende de él.
- **Los medallones de los cuatro edificios del paso 12** (cazador, curandera, campana y curtiduría), dibujados desde su modelo con `tools/blender/salmar_iconos.py`, como los demás.
- **El lote del cierre:** 628 pruebas pasan; 64 sondas (de a cuatro en paralelo: 16 minutos), 62 limpias y dos con una falla cada una, las dos revisadas: `sonda_jabali` tenía la carne fija en 30 (ahora lee la del juego, 50) y `sonda_puestos`, con cuatro sondas a la vez, terminaba las chozas a medianoche y los recolectores se acostaban agotados (sola pasa; y `test_agotado_se_despierta_igual_con_cuadros_largos` muestra que el sueño no depende del largo del cuadro). La regresión de las estaciones, 0 de 14 para revisar; el rendimiento, 120 cuadros por segundo en el campamento.
- **Lo que arregló el revisor** (sobre los tres commits del día):
  - la espera del camino quedaba anotada cuando se cortaba el plan (o al recargar la gente) y un pedido horas después cobraba hasta 12 s de regalo: ahora se borra con el plan, y lo pendiente por devolver también (`test_interrumpido_mientras_espera_no_cobra_tiempo_viejo`; sin el arreglo, falla);
  - "dale prioridad" salía también cuando a la obra le faltaba material que no había en ninguna pila (la prioridad no la destraba): ahora dice "le falta madera y no queda en las pilas"; y los peones enfermos o caídos ya no cuentan como libres;
  - al cargar una partida no se repiten de golpe los avisos de obras (la primera vuelta solo anota, como el aviso del mercado);
  - limpieza de lo que queda de una persona que se va (`_urgent_cut`) y de las obras terminadas;
  - el jugador emulado distingue los dos avisos (con "nadie la construye" saca a uno de un puesto; con "no avanza hace…", da prioridad), y la regla vigilada de "nadie más de 5 s sin nada que hacer" descuenta la espera de lo lejano (piensa cada 8 cuadros con el tiempo juntado: a ×30 son 8 s que se recuperan);
  - `sonda_puestos` deja descansada a la gente al empezar la ventana que mira: los que construyeron hasta medianoche dormían la siesta del agotado justo ahí, y según quién fuera fallaba un oficio u otro.
  - Seis años después de los arreglos: ningún muerto en ninguna; la comida al final del invierno, 108, 90, 37, 46, 0 y 87.
- **Las trazas nuevas del año emulado:** `oficio=<tipo>` (qué hace cada uno de ese edificio, hora por hora, y por qué); así se encontró lo del pescador, la leñera y la granja.

## Los caminos, parte 13a: trazar y apisonar (5 de diciembre)

El pedido del usuario: "los caminos, que se construyan como Manor Lords, tengan la funcionalidad y que se puedan mejorar como Farthest Frontier". Lo decidido está en `docs/ALDEANOS.md` 5.22; las referencias, en `docs/referencias/fase13/`. Esta parte es trazar y apisonar; la velocidad (13b) y la mejora a grava y empedrado (13c) vienen después.
- **Se traza como en Manor Lords, con la R** (o el botón de la barra, entre el hacha y la bolsa):
  - cada clic pone un punto y la curva pasa suave por todos y por el mouse;
  - las puntas se pegan al fin de otro camino, al medio de uno (que se parte: queda un cruce) o a la puerta de una obra, con un aro que brilla;
  - terminar en uno de esos lo traza solo; si no, Enter o doble clic; la herramienta sigue prendida para el siguiente;
  - con construir o campos prendidos, la R sigue girando lo que se pone (la C ya era de los campos).
- **Lo que no se puede, en rojo y con el porqué:** el agua, la pendiente, encima de una obra, un campo, el campamento, las ruinas o las matas de bayas; una curva muy cerrada; cruzarse consigo mismo; cruzar otro camino por el medio (se empieza o se termina en él). Se revisa en el medio y en los dos bordes, cada metro.
- **Los árboles y las rocas del trazado no lo impiden:** quedan marcados para talar ("3 árboles o rocas en el camino: quedan marcados para talar") y ese tramo espera. Quitar el camino desmarca lo que marcó él y no lo que había marcado el jugador.
- **Lo apisonan los peones libres**, tramo por tramo (unos 10 m, 20 s de trabajo cada 10 m, con la pala), después de cosechar, acarrear y construir. Primero se tala lo que tapa. Una obra o un campo ya no pueden ir encima de un camino.
- **Cómo se ve:**
  - lo planeado: estacas a los dos lados y una línea de puntos clara, como el panel 4 de la referencia;
  - lo hecho: una cinta facetada de tierra ocre con dos huellas tenues y el borde que se pierde en el pasto, que se saca de abajo y vuelve si se quita el camino;
  - no asoman tocones en el medio;
  - en invierno, nieve pisada: menos y más gris que la del prado (`trod` en el shader de la nieve).
- **La ficha** (clic sobre el camino): el nombre por su nivel, el largo, cómo va (planeado, a medio apisonar, esperando la tala, terminado), cuántos lo trabajan y "Quitar". No promete velocidad hasta 13b.
- **Los avisos:** "Camino trazado", "Camino terminado" y uno por camino cuando pasa un día sin avanzar y el jugador lo puede arreglar (los árboles que nadie marcó, enseguida).
- **Íconos nuevos** con `tools/blender/salmar_iconos.py` (grupo `caminos`): la herramienta y un tramo de cada nivel.
- **Las pruebas:** 32 puras (`test_caminos`) y 5 con la gente (`test_caminos_gente`); doce mutaciones (nueve de las reglas y tres de los arreglos del revisor), todas atrapadas. `sonda_caminos` en el juego, con teclas y clics de verdad: 53 de 53.
- **El lote completo:** 661 pruebas pasan; 65 sondas sin fallas; la regresión de las estaciones, 0 de 14 para revisar; el rendimiento, 120 cuadros por segundo en el campamento.
- **Lo que arregló el revisor:**
  - el cementerio se podía trazar encima de un camino;
  - un árbol que tapaban dos caminos quedaba marcado sin dueño al quitar los dos (ahora la marca pasa al que lo sigue necesitando);
  - un cruce que partía un camino lo repartía en tramos nuevos y el que caía entre uno hecho y uno sin hacer volvía a planeado (ahora se corta justo en el cruce);
  - pegar "al medio" a menos de 3 m de una punta movía la punta después de revisada (ahora se pega a la punta);
  - el cruce consigo mismo era todas las muestras contra todas (ahora con una grilla), y la herramienta revisa como mucho cada 60 ms;
  - el pasto se saca de a seis tramos por cuadro (al cargar una partida con muchos caminos se trababa);
  - el peón que apisona se defiende con la pala y el ánimo lo afecta, como al que entierra.
- **El año emulado sin caminos:** cinco semillas sin muertes de hambre ni de frío. La 7 sigue en el filo: con el mismo código da años muy distintos (dos corridas con el código de antes: el día 12, 84 y 209 raciones). Lo que sí apareció, y viene de antes, es el espiral del enfermo en el invierno: helado, con hambre y sin agua camina tan lento que no llega a nada, y llevar leña a la casa le gana a tomar agua en cero. Es la pieza que sigue.

## El invierno del enfermo: come y toma adentro de su casa (5 de diciembre, de noche)

Después de 13a, el año emulado de la semilla 7 dio muertes con comida y agua a mano en tres de cada ocho corridas (con el código de antes de los caminos también: es azar, no los caminos). El patrón, con la traza nueva (`traza=1` ahora dice dónde está cada uno, cuánto caminó en la hora y a qué distancia va):
- un enfermo helado se calentaba en su choza el rato entero con la sed y el hambre en cero y agua y comida guardadas adentro, y se moría ahí;
- otra, helada en su choza sin leña, llevaba leña ocho horas con la sed en cero (la leña le gana a todo con la casa fría: el arreglo del 3-dic);
- las caminatas "de horas" son de noche: **las horas de noche duran 9 s y las de día 20**, y las necesidades bajan por hora. Caminar anda bien; de noche, cada metro cuesta el doble de hambre y sed.
- **Primer intento, descartado:** con la comida o el agua en cero y la fuente cerca, eso le ganaba a helarse. Los ocho años dieron muertes de frío en cinco semillas que no tenían ninguna: el helado salía a comer y se terminaba de congelar. La regla vieja (helado, primero calentarse) tenía razón.
- **Lo que quedó:** el que se calienta adentro de su casa, con hambre o sed fuertes, come y toma de lo guardado ahí sin salir y sin dejar de calentarse (`PeopleSim._eat_drink_inside`). La prioridad del frío no cambia (`test_helado_primero_se_calienta` la cuida).
- **Ocho años** (las seis semillas y dos corridas más de la 7): ninguna muerte y ninguna falla de reglas vigiladas en ninguna. La 7 sigue en el filo (0 raciones al final, las tres veces), como decidió el usuario, pero sin nadie que muera de algo tonto.

## Los caminos pintados en el terreno (13a, segunda vuelta) (5 de diciembre, de noche)

El usuario, viendo la cinta: "qué feo cuando se conecta uno a otro; que se difumine con el césped como un camino; el final, que no sea recto". La cinta de malla no podía: dos cintas encimadas en un cruce, un borde recto y una punta cortada.
- **Ahora lo hecho va pintado en el terreno** (`RoadMask`): una textura sobre toda la isla, medio metro por píxel, que lee el shader del terreno igual que la capa del suelo. Lleva:
  - cuánto camino hay en cada punto;
  - a qué distancia del medio está (para las huellas);
  - cuánta huella;
  - el nivel (para 13c).
- **El borde** se come con ruido a dos escalas y se pierde en el pasto, que además se ralea en la orilla en vez de cortarse en línea.
- **Dos caminos son una sola mancha.** En un cruce de tres se pinta además un disco un poco más ancho (las esquinas redondeadas de la referencia) y las huellas se apagan antes de llegar: el cruce es tierra lisa.
- **La punta sin salida** se angosta los últimos 2,5 m y termina redonda.
- **La luz** sigue saliendo de cada cara del terreno: el camino es facetado como todo.
- **En invierno**, nieve pisada: más fina y más gris que la del prado. Con lluvia, la tierra del camino junta algún charco más.
- **Dos errores que se encontraron mirando:**
  - la textura se leía sin filtrar y el borde salía en escalones de medio metro;
  - el píxel justo en el límite entre dos tramos se pintaba dos veces y ganaba el que medía hasta la punta del primero, que corría las huellas (ahora, en el medio, gana el que lo tiene más cerca).
- **Lo que arregló el revisor:**
  - al arrancar cualquier partida se borraba el mapa entero byte por byte (16 millones de escrituras, uno o dos segundos): ahora la máscara es una `Image` (borrar es nativo) y sin nada hecho ni se pinta ni se sube;
  - cada tramo apisonado repintaba el camino entero y subía 16 MB: ahora solo el tramo que cambió (los rectángulos que se pisan se juntan), y los cruces cercanos se buscan una vez por tramo y no por píxel;
  - el disco de un cruce quedaba cortado si el rectángulo repintado tocaba su esquina y no su centro;
  - el disco casi no cambiaba la forma del cruce (1,45 medio anchos): ahora 1,8, con las esquinas redondeadas que se ven;
  - en la punta sin salida, el pasto se sacaba con el ancho entero y quedaba un parche pelado: ahora se angosta como la tierra;
  - la nieve del camino cubría también la playa y lo empinado, que en el prado no;
  - las pruebas que no probaban lo que decían (la simetría comparaba dos ceros; la esquina pasaba sin el disco). Ahora hay una que repinta cada tramo y un rectángulo que toca la esquina del cruce, y lo compara byte a byte con el pintado completo.

## Los caminos, parte 13b: usarlos (5 de diciembre, de noche)

- **Sobre un camino se camina más rápido:** tierra +25 %, grava +40 %, empedrado +60 %. Cada pedazo del recorrido lleva su factor y se avanza por tiempo (`PathWalk.advance_time`), así que el resultado no depende de cómo se reparte el tiempo entre cuadros. Lo lejano (que piensa cada 8 cuadros) también.
- **La ruta honesta** (`RoadRoutes.best`, puro): de A a B se compara ir derecho con entrar al camino más cerca, seguir la red (Dijkstra sobre los cruces, con el tiempo de cada tramo por su nivel) y salir frente a donde va. Va por el camino solo si llega antes, con un margen (5 % y 2 s) para no dar vueltas por nada. Ni lo de Farthest Frontier (un camino que rinde tan poco que nadie lo usa) ni lo contrario (gente que da un rodeo por el camino y tarda más).
- **Sin tocar los planes:** un viaje por el camino son dos pedidos a la navegación (hasta la entrada y desde la salida) y los puntos del camino en el medio. Una partida guardada a mitad de camino lo recalcula sola. La caza y la huida van por el campo; un viaje de menos de 25 m, derecho.
- **La carretilla y el buey** van con quien los lleva: también aceleran.
- **La ficha** ahora dice lo que acelera ("Terminado: por él se camina un 25 % más rápido").
- **En el juego** (`sonda_caminos`), por un camino recto de 60 m: va por el camino, con 60 pedazos más rápidos, a 1,375 m/s en vez de 1,1. Con los caminos cortos y curvos de la sonda la ruta honesta iba derecho, que era lo correcto: en línea recta se llegaba antes. Ahí apareció un error de la sonda (sus esperas contaban desde que se encolaban y, tras una espera larga, los chequeos corrían en fila): ahora cada una cuenta desde la anterior.
- **Lo que gana el año entero** se mide en 13d, cuando el jugador emulado trace caminos.
- **Lo que arregló el revisor:**
  - la decisión medía entrar y salir en línea recta: con un lago entre la persona y la entrada, la navegación daba un rodeo de 300 m y el camino tardaba más. Ahora, con los tramos de verdad en la mano, se vuelve a hacer la cuenta (`RoadRoutes.still_worth`): si no gana, derecho (y si llegar a la entrada ya es un rodeo, ni se pide lo demás);
  - el tramo de la salida no se revisaba: si no empieza en la salida o no llega, va derecho, en vez de contarse como un destino al que no se llega;
  - un camino planeado más cerca tapaba al hecho al elegir la entrada;
  - las cajas de los caminos se rehacían en cada viaje de cada persona: ahora se guardan hasta que la red cambie (`Roads.version`);
  - la limpieza al cargar, la entrega vieja y la señal conectada dos veces;
  - la parte asíncrona no tenía pruebas: ahora hay siete con la fila de verdad (la espera de los dos pedidos se cuenta una vez, la entrada que no se alcanza, el rodeo, la salida que no llega, interrumpido en el medio, el planeado que tapaba).
- **¿Cambió la comida?** Sin caminos trazados, 13b no cambia cómo camina nadie (los factores son 1), pero los años dieron menos comida al final del invierno y se midió en serio: cuatro semillas, dos corridas con el código de antes y dos con el de ahora. Sin muertes en ninguna; promedio 56 antes y 42 después, con corridas de la MISMA semilla y el mismo código que van de 0 a 78 (la 314) o de 16 a 65 (la 77). La diferencia es menor que el ruido: es el azar del año.
- **Otro espiral del invierno, de antes:** una enferma helada con la casa sin leña llevaba leña a su choza (47 m, casi cuatro horas a su paso) y la sed le cortaba el viaje cada hora: la leña volvía a la pila, decidía lo mismo y empezaba de nuevo. Ocho horas yendo y viniendo, sin tomar nunca. Lo que alguien lleva a SU casa ya no se corta a mitad (la regla del frío ya lo respetaba; la del hambre y la sed, no).

## Los caminos, parte 13c: mejorarlos (6 de diciembre)

Como Farthest Frontier, con la ficha de Manor Lords (paneles 2 y 3 de `docs/referencias/fase13/caminos_2_interfaz.jpg`). Diseño en `docs/ALDEANOS.md` 5.22.
- **Se pide desde la ficha:** "Mejorar a grava" (o a empedrado) con la piedra y las horas de trabajo que pide; de a un nivel, como la referencia (de tierra a empedrado son dos mejoras). Se pide para el camino entero y se hace tramo por tramo: cada tramo acelera apenas se termina, y mientras tanto se camina con el nivel que tenía (el error de Farthest Frontier: el tramo que se mejoraba frenaba más que uno de tierra).
- **La piedra:** grava 2 cada 10 m, empedrado 5; un pedazo corto pide al menos una (`Roads.stone_for`, la única cuenta: la ficha, el acarreo y el aviso suman eso). Los peones libres la traen de la pila (o con la carretilla del depósito, si conviene) y la dejan en una pila al costado del tramo; recién con toda su piedra se echa la grava (con la pala) o se asienta el empedrado (agachado, con el martillo). **Las obras van primero** (PROPUESTO): un camino solo toma la piedra que sobra después de lo que esperan las obras (`Decider.road_stone_free`).
- **La piedra no se pierde nunca:** al quitar el camino, cancelar la mejora o partir un tramo que la esperaba, vuelve a la pila (`Roads.returned`); la puesta queda en `Roads.spent` (se guarda). Una prueba hace 400 cosas al azar (entregar, trabajar, pedir, cancelar, partir, quitar) y cuenta la piedra después de cada una.
- **La ficha:** el largo y la velocidad ("Velocidad: +25 %"), los tres niveles en medallones con el de ahora encendido, el botón de mejorar con su costo, y la mejora en curso con su barra ("4 de 6 piedras · 0 de 3 tramos"), quién la trabaja (también los que traen piedra) y "Cancelar la mejora" (pide confirmar; lo ya mejorado queda). Ícono nuevo, `road_upgrade` (la pila de adoquines con la flecha dorada).
- **El aviso:** "La mejora a grava del camino de 34 m no avanza: no hay piedra libre en las pilas (mandá a picar rocas)", enseguida (la piedra que llega también cuenta como avanzar).
- **Cómo se ve** (todo pintado en el terreno, como la tierra):
  - la grava: arena clara manchada con piedritas de varios tamaños y tonos, el borde neto pero desparejo, y piedras sueltas en la orilla (las piedritas del suelo, más oscuras);
  - el empedrado: piedras redondas con su junta de tierra, el relieve que marca el sol, y el cordón oscuro a cada lado; de lejos se aplana al mismo gris (sin titilar);
  - el tramo que se mejora, con su pila de piedra al costado.
- **Lo que mostraron las fotos de cerca** (`sonda_caminos_mejora`, 26 chequeos y 14 fotos):
  - entre un tramo de tierra y uno empedrado aparecía una franja de grava: el nivel iba en un canal (A = nivel / 3) y la textura filtrada pasaba por 1/3. Ahora va en dos (A: tierra o piedra; B: en la piedra, grava o empedrado) y las huellas se apagan antes de llegar a la piedra;
  - el disco del cruce, con el cordón del empedrado, hinchaba el camino del lado donde no llegaba nadie (parecía un pez). Ahora la esquina de adentro se redondea con una unión suave de los brazos (`RoadMask.paint_join`) y el resto del camino queda como lo pinta él; en un cruce mezclado la tierra llega hasta el borde del empedrado y no se mete (`_put`: adentro de un camino, manda el nivel más alto);
  - de lejos, el cordón se comía el empedrado (el borde se suavizaba en proporción a la distancia): ahora con tope;
  - las piedritas de la grava con relieve parecían pozos: van planas;
  - la pila de piedra flotaba a 12 m: sumaba dos veces la altura del suelo.
- **Lo que cuesta dibujarlo:** con la pantalla llena de empedrado, 150 cuadros por segundo contra 152 de la tierra (sin tope, calidad baja).
- **Lo que encontró el revisor** (confirmó que la piedra cuadra en todos los casos: plan cortado, partida cargada, camino partido, quitado o cancelado, la carretilla, dos que llegan a la vez):
  - la ficha y el aviso decían "no hay piedra libre en las pilas" mientras un peón la traía en la mano (lo reservado no cuenta como libre): ahora solo falta la piedra que nadie trae (`Roads.stone_short`);
  - la esquina redondeada de un cruce miraba 7 m de cada camino aunque el tramo de la punta fuera más corto (de 3 a 4 m, como queda después de un cruce): pintaba camino sobre el tramo de al lado sin hacer, o empedrado sobre el de tierra. Ahora el brazo termina donde termina lo del nivel del cruce. La primera prueba que escribí pasaba también sin el arreglo (miraba a 8,5 m, fuera de lo que pinta la esquina, y con un tramo de 6 m la punta redonda ya cubría la diferencia); la de ahora usa un tramo de 3,5 m y falla sin él;
  - una partida tocada a mano con piedra de más en un tramo la dejaba atrapada: al cargar, lo que no pide pasa a la cuenta de la puesta.
  - Quedó anotado, de diseño: una obra a la que no se llega retiene la piedra que pide y los caminos no la usan (las obras van primero).
- **El lote:** 707 pruebas pasan; 66 sondas sin fallas; la regresión de las estaciones, 0 de 14 para revisar; el rendimiento, 119 cuadros por segundo en el campamento.

## Los caminos, parte 13d: el jugador emulado los traza (6 de diciembre)

`partida_emulada.gd caminos=1`: el jugador emulado traza caminos y se mide el año con y sin ellos. No dio lo que se esperaba, pero encontró dos cosas del juego:
- **En el primer año los caminos no se hacían nunca:** 0 tramos en 16 días. Apisonar va después de cosechar, acarrear y construir, y con la cosecha que el jugador marca cada día y las obras del año siempre hay algo de eso. Ahora el camino tiene PRIORIDAD ALTA en su ficha, como una obra (`Roads.set_priority`; `Decider.ROAD_PRIORITY` 0,04: le gana a lo normal pero no a una obra con prioridad, porque las casas del invierno van primero), y el aviso de un camino que no avanza teniendo peones libres dice "los peones están con otras cosas; dale prioridad desde su ficha". Con prioridad, los mismos caminos quedaron hechos el día 9.
- **Casi nadie los usaba:** 2 viajes en 16 días. La ruta honesta miraba solo el camino más cerca del origen; si ese no llevaba al destino, la gente iba derecho aunque otro camino sí llevara (los que traza el jugador desde distintos lugares del borde del campamento no se tocan). Ahora prueba los tres más cerca de cada punta y se queda con el par que llega antes: 25 viajes en los mismos 16 días. `test_si_el_camino_mas_cerca_no_lleva_prueba_otro` falla con una sola entrada.
- **El jugador emulado:**
  - traza a la puerta de cada obra llegando de frente (la recta llegaba de atrás y pisaba el edificio), saliendo del borde del campamento o de un camino que ya existe, para armar una red;
  - prueba la ruta de la navegación y rodeos por los costados, y descarta lo que da un rodeo de más del 25 % (por ahí nadie gana tiempo);
  - lee los avisos de los caminos: les da prioridad, o saca a alguien de un puesto si no hay peones;
  - manda a grava el camino de la granja si sobra piedra;
  - cuenta la piedra cada día (pilas + manos + obras + caminos + puesta = lo de al llegar + lo picado) y cuánto ahorran los viajes por camino (`ahorro_camino_s`, contra ir derecho en línea recta: lo menos que ganan).
- **La medición, ocho años con caminos y ocho sin (cuatro semillas, mismo código):**
  - trazándolos temprano y con prioridad: comida al final 48 contra 70, y tres muertes con comida o agua a mano (el espiral del invierno: la segunda choza no se terminaba y cuatro pasaban el invierno en la carpa). Los caminos les sacaban peones a las obras cuando más hacían falta, y se usaron entre 0 y 64 viajes por año;
  - trazándolos con las obras terminadas (como un jugador que no quiere frenar las casas): 57 contra 76, sin muertes con caminos y ocho sin ellos (la semilla 77, las dos corridas, sin un solo camino). Los caminos llegan en otoño o invierno y nadie los usa: 0 viajes.
  - O sea: el ruido del año es mucho más grande que lo que pueden dar los caminos en una aldea de 8 que vive a menos de 70 m de todo. Y una pista para seguir: la misma semilla sin caminos dio 0 muertos con 16 años corriendo a la vez y 4 con 20 (la carga de la máquina vuelve a cambiar lo que pasa, como a ×120).
  - **Decidido por el usuario (6-dic): queda así**, como en los dos juegos (los caminos son de la aldea que crece); se miden en el año 2 con el ahorro directo.
- **Lo que encontró el revisor:** una mejora sin piedra en las pilas dejaba al jugador emulado con dos puestos sacados todo el año (ahora espera solo si hay piedra y como mucho 4 días); la prioridad del camino empataba con la de una obra prioritaria (bajó de 0,06 a 0,04); las obras pegadas al campamento se volvían a probar cada 4 días. Anotado: hasta 9 búsquedas por viaje en una red de decenas de caminos son milisegundos; si la red crece mucho, se arman las aristas una vez por viaje.
- **La sonda de la mejora** se equivocaba sola: con la prioridad, un peón reservaba piedra para el tramo y la sonda le entregaba de más y tiraba lo que sobraba. Ahora lo devuelve, como un peón.
- **El lote:** 709 pruebas; las dos sondas de caminos sin fallas (57 y 29 chequeos); cuatro años con caminos, todo bien.

## Los talleres y la casa que crece (6 de diciembre, mañana)

Pedido del usuario: "el pan, la ropa de lino y la casa que crece, calzado, construcción: aserradero, horno de tejas y cantera; tenés una hora, lanzá los agentes que necesites". Diseño en `docs/ALDEANOS.md` 5.23; referencia del usuario en `docs/referencias/fase14/talleres_y_casa.jpg`.
- **Los talleres, en un solo sistema:** la receta es un dato del edificio (`Sites.BUILDINGS[tipo].taller`) y lo puro va en `Crafts`. El que trabaja trae lo que pide de la pila más cerca, lo trabaja en su mesa (el paso `taller`, con la herramienta de la receta) y deja lo que sale en la pila del taller; para con la pila llena y dice por qué espera. Nueve: molino, panadería, telar, sastrería, zapatería, aserradero, barrero, horno de tejas y cantera, con sus bienes nuevos (harina, pan como comida, tela, ropa, zapatos, tablones, arcilla, tejas). En el menú de construir (cuatro columnas) y en la ventana de oficios.
- **En el juego** (`sonda_talleres`): los nueve terminados alrededor del campamento, seis con gente; las cadenas andan solas (el molino le da harina a la panadería, que hornea pan; el telar le da tela a la sastrería). `test_talleres`: la receta, por qué espera, el Decider y dos bucles enteros (del grano al pan, la cantera y el aserradero) en los que la comida, la harina, los troncos y la piedra cuadran.
- **La casa que crece:** la lógica pura (`HouseLevels`, 24 pruebas, la escribió un agente): niveles, requisitos, costos, camas, calor y despensa. La integración queda para la próxima (5.23 dice qué falta).
- **Los agentes:** dos de modelos en Blender (`salmar_talleres_a.py` y `_b.py`), uno de íconos y uno de la casa que crece. Los íconos de harina, pan y tablones reemplazan a los viejos del juego anterior (los nuevos siguen la referencia).
- **Lo que hubo que tocar:** la ventana de oficios (una fila por edificio con puestos), el color de lo podrido del pan, y la prueba del mercado (sus pilas van en fila y con los bienes nuevos la de leña quedó más lejos). La sonda de la mejora de caminos ahora cuenta también la piedra en la mano.
- **El lote:** 738 pruebas; 66 de 67 sondas sin fallas (la de la mejora de caminos, ya arreglada); la regresión, 0 de 14. El rendimiento dio 88 cuadros por segundo con Blender corriendo al lado; medido solo, con los modelos nuevos, 119,5 (como antes).

## El pulido de los talleres y la casa que crece (6 de diciembre, tarde)

Pedido del usuario: "dejá bien pulido todo, para después seguir con otra cosa". Detalle en `docs/ALDEANOS.md` 5.23.
- **La casa que crece, en el juego:** la mejora es una obra sobre la casa habitada. Los peones le llevan tablones, tejas y piedra y la levantan con la familia adentro. Al terminar cambia el modelo, suma camas (4 → 6 → 8) y reacomoda a la gente. Cada casa anota qué comió y qué días le faltó leña; cuando tiene lo que pide, avisa. La ficha muestra los requisitos con ✓/✗, el costo, el botón Mejorar y, mientras tanto, "Cancelar la mejora" (con confirmación; el material vuelve a la pila). `sonda_casa_crece` la lleva de choza a casa en el juego, 12 de 12, con fotos de antes, durante y después.
- **La ropa de lino y los zapatos se usan** (como el abrigo): el adulto sin ropa va a la pila y se la pone; duran 28 días; la túnica abriga +2 °C.
- **Los hornos queman leña** (panadería 1, horno de tejas 2 por tanda). El que trabaja los carga y, sin leña, espera y lo dice. La leña quemada entra en la cuenta.
- **Dónde se ponen:** la cantera, junto a las rocas; el barrero, a la orilla de un lago.
- **Los medallones** de los nueve talleres, la casa y la casa de piedra (un agente, grupo `fase14` de `salmar_iconos.py`). Aparecen en el menú de construir y en la ficha; la casa muestra el de su nivel.
- **Lo que encontró el revisor (todo arreglado, con su prueba):**
  - el material de una mejora terminada se perdía al guardar y cargar, y la cuenta de la piedra dejaba de cerrar. La carga filtraba lo llegado por lo que pide la choza; ahora suma lo de cada mejora hecha. Verificado por mutación;
  - la mejora heredaba la prioridad que tuvo la choza al construirse, y no había cómo bajarla: ahora arranca en 0 y la ficha muestra la prioridad mientras se mejora;
  - los caminos se llevaban la piedra que esperaba una mejora; el aviso de obra trabada y los bueyes no la veían. Ahora las tres cosas usan `Sites.in_works`;
  - el "¿Seguro?" de cancelar pasaba de una casa a otra;
  - la despensa de 16 o 20 no se usaba (nadie llenaba por encima de 5 + 4). Ahora la casa más grande repone antes (`Sites.food_low_of`: 5, 7 y 8) y el mercader la llena hasta su tope;
  - el paciente de la curandera sentía el calor de su propia casa;
  - una prueba con un assert que pasaba siempre;
  - además, el aviso de "puede crecer" ya no se repite al cargar.
- **El lote:** 754 pruebas. De las 68 sondas, 67 sin fallas; la de los talleres dio 3, todas de la sonda: medía con la pila de cada taller, que ahora gastan el siguiente taller y la gente que se viste, y no le daba leña al horno. Mide con lo producido y queda sin fallas (la panadería hizo 3 panes; la túnica de la sastrería se la llevaron para ponérsela). La regresión, 0 de 14. El rendimiento, 119,5 cuadros por segundo.

## Las decisiones del paso 12 (6 de diciembre, noche)

Las tres que quedaban en `docs/ALDEANOS.md` 5.21; el detalle, en 5.24.
- **El lobo muerto:** queda como estaba (piel y carne).
- **Las obras en el bosque se talan al trazar**, como Farthest Frontier. Primero se reprodujo el hueco: el chequeo rechazaba solo un tronco adentro del círculo del edificio, no de su planta. De 660 lugares alrededor del campamento que dejaba, 82 tenían árboles o rocas adentro de la casa. Ahora, al poner la obra con el clic, lo de su huella se marca para talar. La obra junta el material igual, pero se levanta con el lugar limpio. La ficha y el aviso dicen por qué espera. Cancelarla desmarca lo suyo y le pasa a otra obra o a un camino lo que todavía los tapa. `sonda_obra_bosque`, en bosque cerrado: 4 abedules marcados, talados, la casa levantada recién al final. Las sondas y el jugador emulado siguen poniendo en lugar limpio.
- **Los lobos, más peligrosos y letales:** la manada remata al que voltea (50 % con tres, 25 % con dos, 10 % con uno; nunca al que pelea con la herramienta) y al que suelta lo deja a punto de morir (unas 5 horas). Además muerden más seguido (1,15 s) y persiguen un poco más lejos (27 y 12 m). Con tres lobos y una carrera larga, ahora muere la mitad (antes nadie).
- **Un error de 12c que apareció al medir:** a nadie que corriera lo mordían. El lobo lo perseguía a 1,5 m, justo fuera de su alcance (1,4), porque apuntaba a donde estaba la presa hace un momento. Ahora la alcanza de un salto (1,8 m). Por eso el año emulado no tenía mordidas en las huidas, y "sin muertes por lobos" no probaba nada.
- **El revisor de los lobos** encontró dos cosas que importaban, las dos arregladas y con su prueba. El cazador que salía a defender huía a la primera mordida, y huyendo ya no peleaba: lo podían rematar. Ahora sigue tirando. Al que ya se había metido en la casa lo podían seguir mordiendo un instante y, si caía, rematarlo. Además arregló la lápida ("de la manada de lobos"), el lobo que acechaba a un muerto del mismo cuadro y los tocones en las esquinas.
- **La rama de "la remata"**, recorrida en el juego (`test_lobos`): con los tres lobos encima, la rematan o la dejan a punto de morir, según el azar; al que pelea con el hacha o el arco, no.
- **El revisor de la tala** encontró cinco cosas (todas arregladas, con prueba y mutación donde se puede): la huella más chica que el círculo de antes en la cantera, las marcas de obras y caminos que no se veían, los del puesto parado que no talaban para las casas, el aviso que no decía que lo marcado estaba junto a los lobos y el tocón adentro de la choza.
- **El lote:** 765 pruebas; 68 de 69 sondas sin fallas, con las seis que ponen obras con el clic, la de lobos (Dora quedó tendida con 10 de vida) y la del bosque. La del ánimo dio 2 fallas en el lote: la familia no llegó a irse antes del tope de tiempo real. Sola pasa entera (se van Ilda y Teodric, 8 → 6). Es la dependencia de la carga de la máquina, ya anotada. La regresión, 0 de 14. El rendimiento, 120 cuadros por segundo.

## La aldea entera: el jugador emulado juega años (6 de diciembre)

Pedido del usuario: medir el año con caza y "medir todo": construir todos los edificios, jugar como un jugador, muchos aldeanos, cada cosa funcional, una aldea con sus calles. Detalle en `docs/ALDEANOS.md` 5.25.
- **El año con caza y los lobos nuevos:** "todo bien" en cuatro semillas, pero con 0 ataques: las guaridas quedan lejos y el primer año no las toca. No mide a los lobos.
- **El jugador emulado gana dos modos:** `aldea=1` (la partida orgánica: el primer año de siempre y, desde el segundo, la aldea) y `muestra=1` (la aldea de muestra: con manos y despensa de sobra). Planea una calle con lotes a los lados y otra que la cruza, pone los 28 tipos de edificio, reparte a la gente cada mañana, traza los campos que hacen falta, deja camas para que llegue gente y dice de cada edificio si funcionó, si no le tocó o si falló. `sonda_aldea_fotos` carga la partida guardada y saca las fotos.
- **Con este jugador emulado, la partida orgánica no pasa del segundo año:** produce la mitad de lo que come (412 raciones contra 621 en 40 días) y el primer año pasa por la comida del naufragio. Un campo da una cosecha por año y alimenta a dos o tres personas; la semilla alcanza para un campo de cada cosa; las distancias se comen el día. Vale para este jugador (una granja, cuatro labradores): no prueba que ningún jugador pueda.
- **La aldea de muestra** (con la despensa llena) llegó a 30 personas, 39 edificios de los 28 tipos, la calle con sus dos ramales y 23 tipos funcionando: las cadenas del lino a la ropa, del trigo a la harina, la sal y el saladero, la curandera, el mercado. Lo que la mata es el frío: 93 atados de leña en tres años para ocho casas. Ojo: el jugador puso una sola leñera y no sumó otra; eso dice que este jugador no escala la leña, no que la leña esté mal equilibrada (falta medir con dos o tres).
- **Tres defectos del juego que aparecieron, arreglados con su prueba:** lo que tapa una obra se tala primero (dos chozas en lotes con árboles quedaron 16 días al 0 % y la gente se heló); con sed fuerte, el agua cercana va antes que la comida lejana; el bote no llega a una playa cuyo camino cruza un revolcadero (un jabalí mató a casi todas las familias que llegaron por mar en la semilla 1234).
- **Para decidir con el usuario (equilibrio):** con este jugador, lo que rinde una persona por día no alcanza para lo que come la aldea (la leña queda sin medir bien: ver arriba). Opciones medibles: (a) que los cultivos rindan el doble o den dos cosechas por año; (b) que la gente coma menos seguido; (c) más semilla al empezar; (d) que la leñera rinda más o las casas quemen menos; (e) acortar las distancias (más velocidad al caminar o un día más largo). Con cualquiera, el jugador emulado ya puede medir si la aldea se sostiene.
- **Un cuarto defecto, arreglado después** (75e8cae): no se pone ni se levanta una obra junto a los lobos o a un revolcadero ("es el territorio de los lobos: nadie iría").
- **A revisar, sin arreglar** (el detalle, en 5.25):
  - ~~el camino de la casa al trabajo pasa junto a un revolcadero~~: mal medido; lo que mataba era otra cosa (arreglado, en la entrada siguiente);
  - ~~el cementerio, con 0 tumbas en las tres aldeas de muestra~~ (arreglado, en la entrada siguiente);
  - el horno de tejas, la panadería, la zapatería y la curtiduría, que con gente y con lo que piden no dieron nada en alguna semilla (solos, en su sonda, andan);
  - de sed con el pozo a mano y de hambre con las pilas llenas: 38 en las tres aldeas, casi todas con frío; 11 de las 21 de sed murieron yendo al pozo. Van y vienen entre calentarse en una casa sin leña y salir a tomar.
- **El lote:** 771 pruebas; las 70 sondas sin fallas; la regresión, 0 de 14; el rendimiento, 120 cuadros por segundo.

## Las pruebas y las emulaciones, más rápidas (6 de diciembre)

Pedido del usuario: "las pruebas y emulaciones duran demasiado; ¿qué proponés, sin perder calidad?". Aprobó el paso fijo, el corte temprano y las pruebas en paralelo, validando primero que el paso fijo dé lo mismo. Detalle en `docs/ALDEANOS.md` 5.26.
- **El paso fijo** (`--fixed-fps 30 … -- paso=fijo`): cada cuadro avanza un segundo de juego y no espera al reloj. El año de cuatro semillas pasó de 6 a 7 minutos a 2, y con la misma semilla sale igual, línea por línea.
- **Validarlo destapó tres errores de la herramienta** (ninguno del juego): Godot se queda con `--fixed-fps` y el modo no se activaba; el horneado de la malla en hilos; y las regiones de navegación, que Godot actualiza en hilos aparte del mapa. Con ese último adentro, dos de cuatro semillas salían distintas entre corridas y la partida era más mala que con el reloj (la cabaña del leñador de la 77 al 0 % todo el año). Sin hilos en las regiones, las cuatro dan "todo bien" con 8 vivos, igual las dos veces.
- **La regla que deja:** antes de creerle a un cambio del paso fijo, las cuatro semillas dos veces y comparar los registros.
- **Contra el reloj:** el mismo código con reloj (382 s) da también "todo bien" con 8 vivos, las mismas obras terminadas y casi lo mismo cosechado en las cuatro semillas (en la 1234, nabos 171 y 171, habas 127 y 127). Las raciones del día 28, en el mismo rango (paso fijo 93, 34, 64 y 73; reloj 106, 61, 69 y 42).
- **La aldea de tres años** (84 días, cuatro partidas en paralelo, tres de ellas con 30 personas): 6 min 38 s; con reloj eran de 30 a 50 minutos. Esa corrida queda de referencia (`docs/ALDEANOS.md` 5.25): repite lo que había que revisar (el cementerio sin tumbas con 44 y 47 muertes, el jabalí con 17 y 9, 18 de sed y 14 de hambre con las pilas llenas, el horno de tejas, la zapatería y la curtiduría sin producir).
- **El corte temprano:** la partida termina cuando no queda nadie.
- **Las pruebas en paralelo** (`tools/pruebas.sh`): las 773 en 22 s, en seis procesos, cada uno con su carpeta de partidas (en una sola pasada tardaban unos 10 minutos).
- **Los scripts quedan en el repo:** `tools/pruebas.sh`, `tools/sondas/anio.sh`, `tools/sondas/aldea.sh` y `tools/sondas/lote.sh`.
- **Sin hacer (propuesto):** arrancar las emulaciones desde una partida guardada y pasar las sondas de lógica a tiempo de juego. Las 70 sondas siguen atadas al reloj: 18 minutos de a cuatro.

## El jabalí y el cementerio, arreglados (6 de diciembre, noche)

Pedido del usuario: "arreglá el camino del jabalí y el cementerio". Detalle en `docs/ALDEANOS.md` 5.27.
- **Lo que había anotado del jabalí estaba mal medido:** con el radio bueno (20 m: el revolcadero + `suelta`) ningún camino de una casa a un edificio pasa por un revolcadero. El jugador emulado ahora anota qué había decidido cada uno cuando el jabalí le gruñó, y se vio lo que mataba: el primero de cada cadena pasaba por el medio del revolcadero yendo de otro lugar (un árbol marcado, la obra) a tomar agua, a comer o a su casa; los demás caían yendo a levantarlo (nueve seguidos en la 77), porque el rescate solo esperaba si el jabalí ya gruñía o cargaba y el que iba a levantar a alguien no hacía caso del gruñido.
- **Los arreglos del jabalí:** el camino rodea el revolcadero y el territorio de los lobos (`SafeRoute`); el rescate espera que el jabalí se aparte del caído (`WildlifeRun.boar_guarding`); el que va a levantarlo se aparta si le gruñen (el que ya lo lleva al hombro, no); un camino de la aldea que pasa por una zona no se usa.
- **El cementerio:** enterrar era lo último del peón (decisión del 4-dic, como Farthest Frontier) y en una aldea de 30 siempre había algo antes; con la aldea guardada, 23 cuerpos esperando y un solo peón que podía, con una obra con prioridad que le ganaba. Ahora el recién muerto sigue al final, pero el que espera pasa adelante (+0,01 por hora, hasta 0,605: pasadas las 5 horas le gana a construir y pasadas las 8, a una obra con prioridad). Además: el cuerpo junto al jabalí ya no traba a los demás, el aviso "El cementerio está lleno: trazá otro." (decidido, faltaba) y el jugador emulado que traza otro.
- **Medido (la aldea de 84 días, con el código final):** muertes por jabalí 9 → 0 y 17 → 0, y nadie más cayó (47 caídos → 0 en la 314); tumbas 0 → 14, 23 y 22; vivos al final 2 → 11 y 2 → 8. El frío sube en la 77 y la 314: son los que ya no mata el jabalí, que mueren en el invierno como los demás. En la 1234, sin muertes por jabalí, enterrar no le costó nada (44 muertes antes y después, un edificio más). El año de base, igual (las cuatro "todo bien", las mismas raciones).
- **El revisor encontró siete cosas, todas arregladas:** el que despierta al más cercano para que vaya a levantar a un caído (`_send_rescuer`) se salteaba la espera del jabalí y cortaba al que se alejaba (la cadena seguía abierta por ahí); ir y alejarse sin fin cuando el jabalí está entre el que va y el caído (ahora ese caído espera hora y media); el que llevaba al herido a una cama del otro lado cruzaba el revolcadero (ahora sale y entra por el borde de su lado; el que huye, derecho, como antes); el rodeo se aplicaba también a los animales, los bueyes y el bote; el costo (ahora cuentas de segmento contra círculo: de 1,5 ms a 0,055 ms por rodeo); el aviso del cementerio lleno que salía de más; y detalles. Con su prueba al azar (3.000 caminos entre zonas que se pisan), ninguno cruza una zona sin avisar.
- **Pruebas:** 789, con mutación; las sondas del área sin fallas; la del jabalí suma una fase con la malla de verdad: rodea el revolcadero a 23,9 m sin que le gruñan.
- **Lo que queda:** el cementerio que traza el jugador emulado es chico (12 lugares) y el segundo tarda con la aldea diezmada; la última helada no deja quién entierre.
- **Después, a pedido del usuario: el aviso de por qué nadie va a levantar a un caído** ("Nadie se acerca a levantar a Olalla: hay un jabalí al lado. Esperan a que se aparte (le quedan unas 19 horas)."), una vez por caída, con lo que puede hacer el jugador (el cazador o la campana). Visto en la sonda del jabalí.

## Dos tandas de agentes en paralelo (6 de diciembre, noche)

Pedido del usuario: "un agente para cada una, 20 minutos" y, en la segunda, girar libre las construcciones e imantarlas a los caminos "como Manor Lords". Detalle en `docs/ALDEANOS.md` 5.28 y 5.29; sin commits.
- **La leña:** el frío era del jugador emulado (una leñera sola), no del equilibrio: con una cada 3 casas, las muertes de frío en tres años bajan de 84 a 41 y los vivos al final suben (11 → 18, 8 → 18, 3 → 13).
- **Construir:** la rueda gira de a 5°, R al ángulo recto, clic y arrastrar gira libre; cerca de un camino la construcción se imanta mirándolo (Ctrl no); el camino se pega a cualquiera de los cuatro lados de una construcción.
- **Talleres junto a su insumo** (en el jugador emulado): tejas 0 → 20. **Los lobos**, medidos: rematan como se decidió; caer junto a la guarida es morir (el usuario: queda así). **Sed y hambre:** un arreglo chico y dos opciones medidas que no alcanzan; lo de fondo es guardar agua y comida para el invierno.
- **Sondas:** 55 a tiempo de juego. **La comida:** dos opciones medidas para que el usuario elija (los cultivos al doble equilibra el primer año).
- 804 pruebas bien.

## La tercera tanda: guardar para el invierno, replantar, el pan y el cementerio (6 de diciembre, noche)

Detalle en `docs/ALDEANOS.md` 5.30. La comida, decidido por el usuario: no se tocan los rindes.
- **Guardar para el invierno:** las casas llegaban vacías (16 de 17 muertes de sed o hambre con despensa y agua en 0); desde el otoño se llenan y guardan de más. Sed y hambre 17 → 7 hasta el día 56; el frío sube.
- **Replantar** (la casilla en el leñador y la leñera; 14 días para crecer), **el pan** (la leña del horno salía tarde y volvía a la pila), **el cementerio** del jugador emulado (el primero de 55, el siguiente al 75 %), **construir pulido** (imán desde el borde, guía de 45°, el clic derecho que cancela), **58 sondas a tiempo de juego**.
- Investigado (Manor Lords, Farthest Frontier, Banished): la despensa y el agua de las casas, el guardabosques y el cementerio.
- 824 pruebas bien.

## La revisión de lo hecho rápido (6 de diciembre, noche)

Pedido del usuario: revisar si todo lo hecho rápido estaba bien hecho. Tres revisores independientes encontraron unos 20 puntos. Cada uno se verificó, y los defectos llevan una prueba que falla con el código de antes. Detalle en `docs/ALDEANOS.md` 5.31.

- **El invierno:** replantar, llenar la casa de más (también en invierno) y el agua del mercader le ganaban a traer leña con frío. Arreglado con `PLANT_SCORE`, `Sites.fills_up` (llena de más solo en el otoño) y la falta del mercader contra el tope de siempre. Helado, ya no sale a buscar comida o agua. Bajar también las ganas de llenar en el otoño apagaba el guardado (agua el día 21: 3,7 de 6 contra 5,8): se probó y se deshizo.
- **Replantar:** ya no planta en la huella de las obras ni entre las tumbas, busca dónde plantar en 0,8 ms en vez de 10 y lo que no alcanza queda de lado.
- **El aviso del caído:** de noche dice que esperan la mañana, las horas son de reloj, no se repite y avisa también cuando no hay nadie cerca. Probado sobre la aldea 314 guardada.
- **El imán en la punta del camino:** ya no salta de costado.
- **Las sondas:** el chequeo de frío roto, la leñera repetida, las leñeras encimadas y el lote que daba por buena una sonda cortada.
- **Medido** (84 días, 77/314/1234, el código final): muertes 55 → 53, de frío 25 → 26, fallas vigiladas 32 → 27 y vivos al final 69 → 66: en total queda igual, y por aldea se reparte distinto (la 77 peor, la 1234 mejor). El otoño guarda, el invierno gasta y replantar planta (42 a 50 retoños el primer año).
- **Lo que más mata ahora es el reparto, y ya estaba:** casas sin leña, comida ni agua con las pilas llenas (en la 77, 8 de 10 muertes de frío, con 69 a 91 atados en las pilas).
- Quedan tres defectos abiertos (el reparto y dos de los lados del camino) y nueve puntos para que decida el usuario (5.31).
- 835 pruebas bien; el lote entero sin fallas (74 sondas, regresión 0 de 14, 119,5 FPS).

## Las nueve decisiones y el reparto (6 de diciembre, noche)

El usuario aprobó las nueve recomendaciones y pidió seguir con el reparto. Detalle en `docs/ALDEANOS.md` 5.31 y 5.32.
- **Construir** (un agente en una copia aparte, juntado y verificado):
  - con la obra pegada al camino, la rueda hace zoom y el aviso dice cómo soltarla;
  - el imán suelta si su lugar no sirve y el del mouse sí;
  - frente a la puerta gana el camino;
  - el cementerio gira de a 15° con la rueda;
  - los lados del camino ya no caen sobre las pilas ni la huerta, y salen del medio de la planta.
- **El cementerio del jugador emulado:** el más grande que entre a menos de 60 m.
- **El reparto:** con la traza nueva (`pobres=1`), la leña de las casas que se quedaban sin nada estaba a 84–145 m (6 a 10 horas de juego ida y vuelta). La mitad de la gente estaba enferma, y el sano que quedaba iba a comer lejos por variedad: seis horas por pescado fresco con nabos a 36 m.
  - Arreglado en el juego: la variedad se elige entre lo que está cerca.
  - Arreglado en el jugador emulado: la leñera nueva va junto a la casa peor servida.
  - Queda para decidir: un peón que lleve la leña a una pila junto a las casas.
- **Medido** (84 días, 77/314/1234): de cada casa a la leñera más cerca, 48/57/97 m → 33/35/45 m, y ninguna casa a más de 80 m (antes 5). Muertes 55 → 48, de frío 27 → 14, vivos al final 62 → 82. Contra el principio de la revisión: muertes 55 → 48, de frío 25 → 14, vivos 69 → 82.
- **Comer:** la primera versión (siempre entre lo cercano) hacía pudrir el pescado de la costa (`sonda_pudre`); quedó solo con frío.
- **Las líneas a los que trabajan** (pedido del usuario, como Manor Lords): con una obra elegida, un arco blanco hasta la cabeza de cada uno de sus trabajadores, que los sigue y se ve a través de todo (5.33).
- **Lo que queda:** el círculo del invierno en pocas casas (sale, se enfría, se calienta, y suben la sed y el hambre), que son las fallas vigiladas de siempre. Está para decidir en 5.32.
- 845 pruebas bien.

## El almacén y el granero con su gente (6 de diciembre, noche)

Pedido del usuario: "almacén y granero juntos, dejalo bien hecho y bien medido" (`docs/ALDEANOS.md` 5.34 a 5.36).
- **El almacén (nuevo):** guarda leña, tablones, tejas, pieles, abrigos, tela, ropa y zapatos, hasta 200. Sus dos almaceneros salen con la carretilla a buscar a las pilas de los talleres: la más cargada primero, nada a menos de 10 m, nada de otro almacén, y no el insumo que un taller tiene al lado.
- **El granero:** guarda toda la comida de despensa, con dos despenseros propios; los peones libres ya no lo llenan.
- **El modelo y la ficha**, de las referencias del usuario (`docs/referencias/almacen/`): galpón de tablas con tejas y frente abierto; en la ficha, lo guardado con su barra, una grilla de casilleros, las carretillas y su gente. Avisos de lleno y de sin gente. La referencia del granero no llegó.
- **Arreglado al probar:**
  - la ficha de los 11 talleres se cortaba (ya pasaba antes);
  - el tope se pasaba (214 de 200) porque los que cosechan dejaban en sus pilas; ahora cuenta también lo que traen los almaceneros;
  - la nota "los almaceneros lo llevan" no seguía su regla (en el cazador nombraba las pieles que usa la curtiduría de al lado);
  - la ficha del granero tapaba su título.
  - Borrado el módulo viejo `Granary`. El otro granero del jugador emulado (`_more_stores`) quedó escrito sin correr.
- **Medido una vez, preliminar** (84 días, tres semillas, antes de los últimos arreglos): muertes 48 → 34; hambre 16 → 9; sed 17 → 7; leña a las casas 53 → 46 m; fallas 33 → 16. El frío no bajó (14 → 17, dentro del ruido), y llegaron menos botes (47 → 41), así que parte de las muertes de menos es gente que no llegó.
- **Decisión del usuario:** no emular años durante la auditoría; al final, todo junto.
- Lote de cierre: 858 pruebas bien, 76 sondas sin fallas, regresión de fotos 0 de 14.

## La auditoría del cazador y cómo comen (6 de diciembre, noche)

Primera estructura de la auditoría (`docs/ALDEANOS.md` 5.37 y 5.38). Una sonda nueva, `tools/sondas/auditoria_cazador.gd`, pone la cabaña donde la pondría un jugador y anota paso por paso lo que hace el cazador.
- **Por qué el cazador del usuario nunca cazaba:**
  - el manchón tocaba el borde de la zona y sus ciervos pastaban afuera, pero el aviso decía "los animales se alejaron";
  - el ciervo que huía y caía fuera de la zona quedaba tirado para siempre;
  - el hambre le cortaba el viaje a la mesa y nunca carneaba.
- **Arreglado:** el aviso dice la razón verdadera y la ficha cuenta los ciervos de adentro; cada cuerpo sabe de qué cabaña es; con la presa al hombro sigue si le alcanza para carnear; "es tarde" no cuenta el carneado; los despenseros traen primero lo que se pudre; la ficha corta la línea de la pila.
- **Decisión del usuario:** comen y toman hasta llenarse de una sentada (la mitad de los viajes, la misma comida), y la sed baja 3 por hora en vez de 4. El día y el hambre no se tocan (lo investigado de Manor Lords y Farthest Frontier, en 5.37). Se valida en la emulación final.
- **Medido** (tres días): bien puesta, 3 ciervos, 72 de carne y 3 pieles, con la carne en el granero, la piel en el almacén y la curtiduría usándolas; antes, 1 ciervo sin carnear y nada de carne.
- **Para decidir:** la zona sola sobre el manchón más cerca, el aviso de cabaña lejos, y la carne que se pudre (el ahumadero).
- 863 pruebas bien; sondas de caza, jabalí, lobos, curtiduría, abrigo, pudre, almacén y granero bien.

## La auditoría de la noche, estructura por estructura (7 de diciembre, madrugada)

Pedido del usuario antes de dormir: auditar todas las estructuras en bucle, sumando las ya probadas a una simulación conjunta (`tools/sondas/auditoria.gd`: tres días de verano, semillas 1234, 77 y 314), decidiendo yo. El informe detallado está en `docs/AUDITORIA_NOCHE.md`.
- **Auditadas, con todo junto:** las 27, del cazador a la fosa común.
- **Lo que se arregló en el juego** (cada uno con su prueba):
  - el cazador;
  - cómo comen;
  - los topes de acarreo (80 m lo que se pudre, 130 m lo demás);
  - los talleres que salían tarde;
  - la familia que no se mudaba nunca;
  - la leña del verano que frenaba la casa que crece;
  - la piedra que no le llegaba a la mejora;
  - el del puesto parado que iba lejos a levantar casas;
  - el acarreo de noche;
  - la ficha de la despensa que mentía;
  - la familia que salía de la carpa a una casa lejos.
- **Lo que queda para el usuario:** el que vive lejos de toda comida, el ahumadero (prompt escrito) y los números PROPUESTOS. Todo se valida en la emulación final.
- **Verificación:**
  - 891 pruebas bien;
  - la simulación acumulada con las 27 juntas: en 4 días las tres semillas bien; en 3 días quedan cosas que no llegan a tiempo (la choza, la mejora, el horno lejos);
  - el lote final: las 76 sondas sin fallas, regresión de fotos 0 de 14, 120 FPS;
  - tres revisores independientes.
  - El detalle, en `docs/AUDITORIA_NOCHE.md`.

## La noche solo visual (7 de diciembre, mañana)

Pedido del usuario después del informe: "¿El gran problema es la noche? Manor Lords y Farthest Frontier no descansan". Un agente investigó (`docs/investigacion/noche_y_descanso.md`) y el usuario eligió las tres cosas: caminar igual por hora de juego, la noche solo visual y el descanso sin cama obligatoria. Detalle en `docs/ALDEANOS.md` 5.39.
- **Cómo quedó:** todas las horas duran 20 s de juego; de noche el motor corre 20/9 más rápido, así la noche se ve pasar en 9 s por hora y el día sigue durando 6 min 10 s. Se duerme por cansancio (descanso bajo 25), en la cama si queda a 45 m o hace frío, si no en el suelo al 80 %.
- **Lo que se sacó:** todo el código de "es tarde, no vuelve antes de la noche" (146 líneas menos en el juego, entre el Decider, el almacén, el mercado, los bueyes y el reloj; 63 menos en las pruebas) y 3 pruebas que lo probaban. Quedan las reglas de distancia.
- **Medido** (84 días, el jugador emulado): la semilla 314 pasó de 10 muertes (8 de hambre) a 0 y de 44 a 52 personas, pero la comida se acaba hacia el día 86 (antes, el 83): el hambre se corrió, no se fue. La 77, de 30 a 33 personas, con 6 muertes del último día del invierno. La limpieza no cambia nada: la 77 sobre el código limpio da lo mismo, muerte por muerte.
- **Verificación:** 294 scripts compilan, 890 pruebas bien, el lote final con las 76 sondas bien, regresión de fotos 0 de 14 y 120 FPS (plaza y choza adaptadas a la regla nueva; `giro_iman` falló una vez en un lote anterior, causa sin confirmar, y después pasó siempre).
- **Abierto:** en la semilla 77 el horno de tejas y el saladero esperan porque el jugador emulado los pone a más de 130 m de un insumo.

## El fuego de la casa cura el frío (7 de diciembre)

Con la noche nueva los resfríos del invierno se triplicaron. Investigado (`docs/investigacion/invierno.md`): en Manor Lords y Farthest Frontier se sigue trabajando en invierno y el frío que mata es el de la casa sin leña. Acá la mitad de los resfríos eran de gente que se enfermaba adentro de su casa con leña, calentándose. Ahora adentro de una casa con fuego no se resfría nadie y el frío juntado se va en 2 horas (`docs/ALDEANOS.md` 5.40).
- **Medido** (84 días): los resfríos bajaron de 116 a 25 (semilla 77) y de 81 a 28 (314), menos que con la noche vieja. Las muertes que quedan son de gente que pasa el invierno en una carpa a −10°.
- **Verificación:** 294 scripts, 891 pruebas bien (una nueva: entrar helado a la choza con leña no enferma; sin leña, sí).

## Crecer con cama y con comida para el invierno (7 de diciembre)

Los nacimientos pedían una cama libre en la casa de los padres sin contar a los que esperaban en carpa: en la semilla 314 nacieron dos bebés con la aldea sin camas y una familia que había llegado en bote pasó el invierno en la carpa (dos murieron de frío). Ahora nace un bebé solo si la aldea tiene una cama libre, contando a los de la carpa, y desde el otoño los nacimientos y las llegadas piden comida hasta la primavera (`docs/ALDEANOS.md` 5.41).
- **Medido** (84 días): la 314 crece hasta 49 en vez de 55 y termina el invierno con 594 raciones en vez de 123; una muerte por semilla, las dos de frío en carpa.
- **Verificación:** 892 pruebas bien; sondas de familias, llegadas y ánimo bien.

## Con frío, a cualquier casa (7 de diciembre)

La pareja de la semilla 77 que murió en la carpa: en verano no se mudó por el límite de distancia (la casa con lugar a 70 m, su límite 33), al otro día un bebé partió las dos camas y en el otoño el límite de 60 m más que la carpa seguía dejándola afuera. Encontrado con la traza nueva `casas=` de la emulación. Ahora, en otoño e invierno se va de la carpa a cualquier casa, y el que nace no le quita la casa a una familia que espera en la carpa (`docs/ALDEANOS.md` 5.42).
- **Medido** (84 días): ninguna muerte de frío en las dos semillas (una de vejez en cada una). La aldea crece más despacio: la 314 termina con 40 en vez de 49; el cuello de botella son las casas.
- **Verificación:** 894 pruebas bien; sondas de familias, llegadas, mudanza y campamento bien.

## El aviso de la carpa y los peones del invierno (7 de diciembre)

- **El aviso de la carpa** (`docs/ALDEANOS.md` 5.43): cuando alguien duerme en la carpa sin una casa donde entrar con los suyos, el juego lo dice una vez ("falta una casa con 2 camas libres juntas… Hacé otra choza."), con el ícono de las casas; el jugador emulado lo lee y levanta la choza. Probado en el juego con `sonda_carpa.gd` (foto); en la emulación de 84 días no saltó nunca: con las reglas de 5.42 ninguna familia quedó sin casa.
- **Los peones del invierno** (5.44): el del puesto parado en invierno acarrea, construye y cosecha lo marcado (no los servicios). Efecto chico: en invierno casi no hay trabajo de peón.
- **El prompt del ahumadero**, ampliado a carne y pescado (`docs/referencias/prompt_ahumadero.md`): espera la imagen del usuario.
- **Verificación:** 295 scripts, 895 pruebas bien, sondas carpa y ayudan a las casas.

## El ahumadero (7 de diciembre)

Con la imagen del usuario (un cobertizo abierto, no una casa): ahuma carne y pescado fresco con leña, como el de Farthest Frontier (`docs/ALDEANOS.md` 5.45). Primer taller con dos recetas: el ahumador hace primero lo que más se pudre. Modelo, armazón, pilas e íconos en Blender (`tools/blender/salmar_ahumadero.py`); lo ahumado va al granero.
- **Medido** (84 días): funciona en las dos semillas y salva un 10–20 % del pescado que se pudría; el ahumador camina más de lo que ahuma, porque el pescador queda lejos y su casa también.
- **Verificación:** 296 scripts, 897 pruebas, `sonda_ahumadero` (12 chequeos, fotos), talleres, saladero y granero bien; revisor independiente (cuatro arreglos).

## La carbonera, el gallinero y el corral de cabras (7 de diciembre, a la noche)

Después de comparar con Manor Lords y Farthest Frontier (`docs/investigacion/lo_que_falta_ml_ff.md`), el usuario pidió gallinas y cabras ("por tener": después se compran con dinero) y el carbón en vez de los incendios y las plagas. Con sus tres imágenes de referencia; los modelos los hicieron tres agentes en paralelo y la lógica, en esta sesión.
- **El carbón realista** (5.46): dos atados dan una bolsa, una bolsa calienta como dos atados. Las casas guardan bultos y deciden por el calor; el que busca y el mercader traen carbón primero. La carbonera arde con su propio reloj, en cuatro etapas a la vista.
- **Los corrales** (5.47): gallinas y cabras que vienen con el edificio, dan de la primavera al otoño, comen del comedero en invierno y se mueren de hambre; la leche se vuelve queso con sal. Se ven en su patio.
- **Revisor independiente:** dos arreglos: la leña apilada en la carbonera cuenta para el invierno, y el carbonero deja la reserva de las casas en la pila.
- **Verificación:** 303 scripts, 906 pruebas, `sonda_carbonera` y `sonda_corrales` (10 y 10). Por pedido del usuario, **sin el lote completo ni la emulación de semillas**: entran en la próxima pasada, junto con lo que se sume.

## Yacimientos que se agotan, la mina de hierro y el horno de metales (7 de diciembre, a la noche)

Pedido del usuario después de los corrales (`docs/ALDEANOS.md` 5.48). La piedra, la arcilla y el hierro salen de yacimientos que se agotan y que viven en el suelo; 5 vetas de hierro chicas por isla (dos cerca); la mina y el horno (mineral y carbón → lingote) andan en la lógica y esperan las imágenes del usuario para el modelo y el menú.
- **Revisor independiente:** la cantera se ataba a un yacimiento agotado aunque hubiera otro con piedra en el radio, y el radio de la piedra era más chico que el de las rocas; arreglados con prueba.
- **El arte** (con las dos imágenes del usuario): el horno, la mina (que se ve agotada) y la veta en el mapa, por dos agentes en paralelo; íconos nuevos del mineral y del lingote. La mina y el horno, al menú.
- **Verificación:** 912 pruebas; `verifica_vetas.gd` en tres semillas. Sin lote ni emulación (pedido del usuario).

## La arquería, la empalizada y el portón (7 de diciembre, a la noche)

El usuario pidió "muros como Farthest Frontier, puertas, torre de arqueros" y los arcos también para los cazadores; antes, la investigación de cómo funciona todo eso en Farthest Frontier (`docs/investigacion/defensa_ff.md`). Con sus dos imágenes (`docs/referencias/defensa/`).
- **La arquería** (`docs/ALDEANOS.md` 5.49): flechas (18 por tronco) y arcos (un tablón y lino). El cazador va a buscar el arco y 10 flechas antes de salir y gasta una por tiro. Los del naufragio van a la primera cabaña del cazador. De paso, el taller de dos recetas cargaba siempre la primera.
- **La empalizada y el portón** (5.50): se trazan de punto en punto, se pegan a puntas y a medios, cruzan otro muro sin romperlo, se cortan con un portón. La gente pasa por el portón y los animales no, en ningún movimiento.
- **Después, con el usuario:**
  - sin los puntales (no le gustaron);
  - qué pasa si se encierra a la gente sin portón: nadie sale, el juego avisa una vez y con portón salen (`sonda_encierro`);
  - las puntas sueltas de un muro a medio cerrar (`sonda_muro_suelto`). La caja de la malla se ensanchó porque el recorte se comía las esquinas y el freno nuevo de la gente la dejaba trabada.
  - La gente tampoco atraviesa un muro: ni por un camino viejo, ni mientras la malla se rehace, ni por el camino de la aldea.
  - Revisor independiente: 9 hallazgos arreglados (ciervos trabados, mordidas a través del muro, árboles que no se talaban bajo un portón, y otros).
- **La pasada completa** (pedida por el usuario):
  - 927 pruebas;
  - 83 sondas: tres fallaban y se arreglaron:
    - choza y puestos: con 40 entradas, el menú de construir se salía por arriba; ahora las filas son más bajas;
    - el jabalí: la sonda no le daba el arco al cazador y le daba poco tiempo;
  - regresión 0 de 14, 120 FPS;
  - el año emulado en 4 semillas: 28 días, todo bien, los 8 vivos.
  - la aldea de tres años (`aldea.sh 84`, modo `muestra`, semillas 77, 314, 1234 y 4242), en el código final:
    - al día 84 tienen 41, 38, 35 y 38 personas, con 352 a 1.011 raciones;
    - muertes: 2, 0, 1 y 6 (frío, hambre y vejez); ningún error de script;
    - es lo mismo que la referencia anterior (la 314: 38 contra 40);
    - los edificios nuevos se ponen tarde en el plan y se miden poco: la mina de hierro funcionó (9 de mineral); el corral de cabras no llegó a ponerse; la arquería, el horno, el gallinero y la carbonera tuvieron 1 o 2 días con gente;
    - fallaron la curtiduría y el horno de tejas, como ya fallaban antes.
  - el modo `aldea` (la partida orgánica) se sigue muriendo de hambre en el segundo invierno: al día 84 quedan 0, 3, 5 y 4.
- **Sigue:** la torre de vigía, que usa los mismos arcos y flechas.

## La vitrina: una aldea de 100 personas (7 de diciembre, a la noche)

El usuario pidió ver "cómo se ve una aldea grande con 100 personas, todo construido, muros y calles, como una aldea medieval auténtica". `tools/sondas/sonda_vitrina.gd` no es una partida jugada: arma la aldea con las herramientas del juego y sus mismas reglas (lo que no entra, no se pone).
- **El trazado:**
  - el claro;
  - cuatro calles que salen de la plaza, empedradas adentro del cerco y de tierra afuera, y una ronda;
  - la empalizada de ocho lados con un portón donde cruza cada calle;
  - adentro, 33 casas mirando a la calle (de piedra junto a la plaza, de madera y chozas hacia el muro), el mercado, los pozos, la campana y los talleres;
  - afuera, las granjas con sus campos, los corrales, el molino, el cementerio y los oficios del bosque.
- **La gente:** 100 personas con casa y puestos llenos; el reloj corre de las 6 a las 11 para que anden.
- **Lo que mostró:** con todo construido, los peones sin obra esperan en el campamento y se amontonan. Con más granjas, leñadores, recolectoras y pescadores, de 49 bajan a 23.
- Fotos en `/tmp/salmar_sondas/reinicio/vitrina/`.

## El mercado por área, como Manor Lords (7 de diciembre, a la noche)

El usuario pidió el mercado como Manor Lords: no casitas sueltas, sino un área que se traza punto por punto y adentro entran las tiendas según el tamaño, cada una distinta. Mostró una captura de cómo se coloca allá y mandó la imagen de referencia (`docs/referencias/mercado/mercado_1.jpg`; el prompt y lo investigado, en `prompt_mercado.md`).
- **La forma:**
  - de 3 a 10 puntos (rectángulo, triángulo, una L);
  - los puestos que caben enteros, en filas que se miran a través de un pasillo, paralelas al lado más largo;
  - la cerca, con una entrada en cada lado de más de 7 m;
  - cada puesto es un obstáculo, y los pasillos quedan libres (`Marketplace`, `test_mercado_area`).
- **Trazando** (`MarketTool`, la tecla M), como en la captura del usuario:
  - las líneas blancas punteadas, más tenues las del mouse;
  - los puntos, como círculos blancos;
  - una X blanca por puesto;
  - las entradas;
  - el cartel junto al mouse con los puntos y los puestos.
- **Los modelos** (hechos por un agente aparte, `tools/blender/salmar_mercado.py`):
  - verduras, con lona a rayas;
  - pescado y carne, con tejuelas;
  - leña y carbón, con paja;
  - paños y cuero, con lona azul;
  - cada uno con tres niveles de mercadería, el armazón, la cerca de troncos y el ícono.
  - Por ahora el mercado solo se ve: el rubro de cada tienda, sus mercaderes y el alcance son el paso siguiente.
  - Para eso, `Market` tiene que sumar el carbón y la ropa: los modelos ya traen `Nivel_carbon` y `Nivel_ropa`.
- **Verificado:** `test_mercado_area` (5) y `sonda_mercado_area` (13). La vitrina de 100 personas ya lo usa.

## La lógica del mercado por área (7 y 8 de diciembre)

El usuario: "sí, y bien hecha". El diseño, en `docs/ALDEANOS.md` 5.51.
- **Cada lugar del área es un puesto de verdad**, con su mercader y uno de cuatro rubros, cada uno con su modelo:
  - verduras y agua;
  - pescado y carne;
  - leña y carbón;
  - paños, con sus propias pilas de abrigos, túnicas y zapatos.
- **El rubro lo decide lo que hay en la aldea**, como en Manor Lords: el jugador no lo elige (`Marketplace.assign_rubros`, `Market.supply`).
- **El alcance: toda la aldea, sin rango, como Manor Lords.** Las que se quedaron sin nada primero, después las más cerca. Cada casa recibe cada cosa del puesto más cerca de ese rubro que la tenga.
  - Primero lo hice con un corte de 30 m. El usuario preguntó por qué, si en Manor Lords no hay rango, y tenía razón: mi propia nota de la investigación decía que los 80 m de Manor Lords ordenan y no cortan.
  - Medido con el corte: en la 1234 el mercado quedó lejos de las casas y en 36 días no repartió nada, y la ficha decía "lleno".
- **El reacomodo diario** (`Marketplace.rebalance`, puro):
  - un puesto que pasa 18 horas sin nada que hacer cambia al rubro que más falta;
  - si a un rubro le faltan puestos, el que menos tiene de otro deja de traer, reparte lo que le queda y cambia cuando se vacía;
  - si en 2 días no se vació, vuelve a lo suyo.
- **Dos revisores independientes**, cada hallazgo verificado en el código antes de arreglarlo:
  - El primero: el rubro en la comida, los niveles del modelo al cambiar, el reacomodo rehecho por horas de ocio, el orden de apertura, los avisos y el rendimiento.
  - El segundo encontró siete, y los siete eran ciertos:
    - el rubro paños quedaba en cero cuando su puesto se llevaba toda la ropa;
    - la ropa podía quedar atrapada en un puesto que ya no era de paños y perderse al cargar;
    - un `cambia_a` que nunca se resolvía;
    - un puesto que cambiaba de rubro con el mercader en camino;
    - el reacomodo no se guardaba;
    - el puesto de al lado con solo agua le dejaba la casa sin comida;
    - el modelo nuevo se cargaba dos veces.
  - Cada arreglo tiene su prueba (`test_mercado_area`, 18).
- **Una falla de la partida emulada:** había 22 errores de script de niveles de un modelo ya borrado, en la tanda anterior al arreglo; después, 0. El informe ahora trae los repartos por rubro y el área como fila propia.
- **El jugador emulado** ya no traza el mercado sobre la calle que él mismo planeó: en la 4242 la tapaba del día 22 al final. Busca lugar hasta 65 m de las primeras chozas y elige el que queda más en el medio de las casas y los lotes de la calle (`Marketplace.mean_dist`).
- **Verificado:**
  - todas las pruebas unitarias (una de tiempo real falla con la máquina cargada y sola pasa);
  - las sondas `mercado_logica` (11), `mercado_area` (13), `mercado` (19) y `reparto` (12);
  - la aldea de muestra de 3 años, 4 semillas, sin errores de script y con los troncos y las raciones cuadrando.
- **Lo medido, sin adornos** (la aldea de muestra, 84 días = 3 años, semillas 77/314/1234/4242, el código final):
  - La comparación es contra el **puesto suelto** de antes: la tanda sin `mercado=1` no es una aldea sin mercado.

    | | Gente al final | Total | Muertes | Repartos |
    |---|---|---|---|---|
    | Puesto suelto | 32 / 39 / 34 / 28 | 133 | 2 / 2 / 5 / 3 (12) | 153 / 63 / 186 / 106 (508) |
    | Área sin rango | 31 / 48 / 31 / 30 | 140 | 0 / 5 / 4 / 3 (12) | 84 / 306 / 69 / 84 (543) |

  - El jugador emulado lo puso en el medio de las casas (a 22–28 m en promedio de las casas y los lotes), fuera de la calle.
  - Sin errores de script, y con los troncos y las raciones cuadrando.
  - Lo mismo o un poco mejor que el puesto suelto, dentro de lo que varían las corridas: con 4 semillas no se puede decir que el área haga crecer la aldea.
  - El límite está a la vista: el jugador emulado casi no pone mercaderes (entre 38 y 150 días-puesto con mercader, de 504 posibles). Donde puso más (la 314, 150), repartió 306, el triple. Como en Manor Lords, llenar los puestos es decisión del jugador.
  - Las muertes de hambre con raciones en las pilas en invierno ("tiene frío: va a su choza" hasta morir) aparecen igual con el puesto suelto: es el círculo del invierno que ya estaba abierto, no el mercado.
  - **Con el código final** (`AREA_WAIT`, el reacomodo que no se traba): 30 / 44 / 30 / 31 = 135 personas y 6 muertes, contra 133 y 12 del puesto suelto. Los puestos cambiaron de rubro de 0 a 3 veces por partida y ninguno abandonó un cambio.
  - **Con un mercader en cada puesto** (`mercaderes=1`): 35 / 33 / 30 / 27 = 125 personas, 11 muertes y 696 repartos. Esta tanda corrió antes de los últimos cinco arreglos del tercer revisor. Los mercaderes salen de otros oficios: el mercado reparte más, pero la aldea no crece más.

## Lo básico que faltaba (8 de diciembre)

El usuario preguntó qué cosa básica faltaba y eligió las cuatro primeras: demoler, las muertes de frío, el menú por categorías y la portada con las partidas. Mandó las tres referencias (`docs/referencias/demoler/demoler_1.jpg`, `menu_construir/menu_construir_1.jpg`, `inicio/inicio_1.jpg`, con los prompts en `docs/referencias/prompt_*.md`).

- **Demoler** (ALDEANOS 5.52): botón de la maza y la barreta con confirmación, medallón rojo, los peones la desarman (la mitad del trabajo de levantarla) y baja de arriba hacia abajo; todo lo que costó vuelve, con lo guardado que todavía existe. Ícono nuevo en `salmar_iconos.py` (`demolish`). El revisor encontró ocho cosas y todas se arreglaron: la harina que volvía a la pila del molino que se cerraba (`forget_sites` mira lo que le QUEDA del plan, y después se vuelve a revisar adónde va todo), el cementerio que seguía recibiendo muertos, la ficha sin el porqué cuando se traba, la mejora de una casa que se desarma, cortar planes urgentes de los que vivían ahí, el pozo, el nombre de lo cargado en el horno, el portón sobre un tramo que se desarma.
- **El menú por categorías** (5.53): la primera versión iba detrás del mazo; el usuario esperaba el de Manor Lords y la referencia ("yo creí que el menú iba a quedar así"), así que se rehizo: la barra de siete medallones abajo al centro siempre a la vista, la hoja con marco de madera y flechas arriba de ella, tarjetas cuadradas con retrato (38 retratos nuevos, grupo `tarjetas` de `salmar_iconos.py`), la nota al costado, el candado de la mina sin hierro y el aviso del material que nadie hace. Las sondas que eligen del menú tocan el medallón de su pestaña.
- **La portada y las partidas con nombre** (5.54): `inicio.tscn` es la escena de arranque; la portada usa de fondo la última partida guardada, desde el mar hacia el naufragio a la hora dorada; Nueva partida con el mapa chico de la semilla (en otro hilo: la isla tarda 0,8 s), Cargar, Guardar con nombre y foto, Esc para la pausa.
- **El frío** (5.55): un agente trazó cada muerte de los años emulados (`quien=<nombre>` en la partida emulada, que quedó). La única de frío de verdad era una falla: el viaje de leña se eximía del corte por helado aunque la casa tuviera fuego. Arreglado.
- **Medido** (84 días, semillas 77/314/1234/4242, contra la medición del mercado de ayer): gente 135 → 136, muertes 6 → 5, de frío 1 → 0 (Ximena, 4242). Lo demás igual: Aldonza (77, sed, el equilibrio del frío que queda para decidir), Delfina (1234, hambre con raciones en las pilas: sin diagnosticar). La carbonera, el saladero y los hornos que no dieron nada en algunas semillas ya fallaban antes.
- 971 pruebas, sondas nuevas `sonda_demoler` (19), `sonda_menu_construir` (11) y `sonda_inicio` (11); las cinco que usan el menú pasan (la de leña tuvo una vez una verificación de la barra de arriba que pasó al repetirla).

## Las cuentas de la aldea (8 de diciembre)

- Lo primero que faltaba de lo básico (el usuario: "sí, arrancá"). El libro de cuentas anota cada día y la ventana lo muestra como la referencia del usuario (`docs/referencias/cuentas/cuentas_1.jpg`): la curva de la gente con las estaciones, los cuatro números, las causas de muerte con su barra, la tabla de producción y la vara de estaciones (ALDEANOS 5.56).
- La primera foto mostraba las causas escritas letra por letra en una columna (un Label que corta sin ancho): ahora los textos cortos no cortan y los largos tienen su ancho.
- El revisor encontró siete cosas, todas arregladas: el autoguardado de medianoche se escribía antes de anotar el día (ahora `SaveFlow` guarda al final del cuadro), la flecha ‹ del año 1, el que nace o llega y muere el mismo día no se contaba, los muertos de una partida vieja, la flechita de la primera estación, las teclas que atravesaban el libro abierto (y el Esc que cerraba lo de abajo) y el peso del guardado (lo que hay solo en el último día de cada estación, seis años de días).
- Desde hoy, por pedido del usuario, la emulación de semillas no se corre por un cambio solo: lo que cambia la simulación se anota en `docs/POR_MEDIR.md` y se mide todo junto.

## El ayuntamiento, las mantas y la torre (8 de diciembre)

- El usuario: "sigamos con el ayuntamiento, como Farthest Frontier… las tres carpas juntas del inicio prefiero quitarlas". Investigado y decidido con él (`docs/AYUNTAMIENTO.md`): cinco niveles que desbloquean, mantas al raso, una torre de vigía por nivel, candado con motivo en el menú, las partidas viejas con las reglas nuevas (ALDEANOS 5.57).
- Las mantas: la primera foto mostraba a los ocho apilados en tres puntos (las entradas de las carpas): ahora cada uno tiene su lugar y se acuesta en ronda alrededor del centro del campamento, sobre el jergón de la curandera. Al pasar al raso se corrigió lo que el "adentro de la carpa" hacía de rebote: el descanso, la alarma, la campana y quién la toca.
- La torre: el modelo de la empalizada ya traía el puesto del arquero a 4 m; el vigía se dibuja ahí arriba (en la foto asoma la cabeza sobre la baranda) y le tira al lobo que entra en su alcance.
- La ficha del ayuntamiento con estrellas, torres, lo que falta, el costo y lo que desbloquea; la tarjeta bloqueada con el número de nivel.
- Los cinco modelos del ayuntamiento y su obra, de la referencia, los hizo un agente aparte (`salmar_ayuntamiento.py`): la casa comunal de troncos y paja, el salón con porche y espadaña, el de tejas rojas con campanario, el de piedra con reloj y chimenea, y el salón del concejo de piedra y pizarra. La vista no cambiaba el modelo al subir de nivel (solo lo hacía para la casa y el puesto del mercado): arreglado.
- Una segunda revisión: la casa que ofrecía crecer sin el ayuntamiento necesario, textos de "casa" en la mejora del ayuntamiento, el aviso de lo que desbloquea la casa comunal y el equipo del naufragio para la arquería; además, la casa comunal ahora pide de verdad 2 chozas con gente. Todo arreglado. El disco se llenó con fotos de sondas: se borraron las carpetas temporales `/tmp/salmar_*` (con permiso del usuario).
- 1000 pruebas; `sonda_torre` (30) y las sondas que tocaban la carpa (campamento, enfermedad) pasaron al raso. Sin emulación: lo nuevo va a `docs/POR_MEDIR.md`.

## El contrato de los modelos (8 de diciembre)

- El usuario quiere darle el arte (modelos y animaciones) a otro agente, Gemini, sin que toque la lógica. El riesgo: el código lee los modelos por nombre y, si un nombre se pierde, `find_child` devuelve null y el juego sigue sin quejarse (la carbonera sin etapas, toda la gente con la misma piel).
- `tools/contrato_modelo.py` (Python 3 puro, sin Blender ni librerías; corre en la Mac y en la PC): compara cada `.glb` contra el de `reinicio` (`--cambiados` revisa todos los que difieren) y sale con 1 si hay una FALLA:
  - las piezas que el código busca (los textos de las líneas con `find_child`/`get_node`/`NodePath`, con los patrones `Lleno_%d` y los prefijos `"Etapa_" + k`);
  - los materiales que el código lee por nombre (los archivos con `resource_name`) y que no se pierda ningún papel de `BoneBake.role_of` (piel, pelo, ropa; las palabras se leen de `bone_bake.gd`);
  - los huesos y las animaciones (ninguno se puede perder);
  - un hueso por vértice si el viejo lo cumplía (lo exige el horneado de la gente);
  - el piso (5 cm), el centro de la planta (15 cm), la planta (no crece más de un 5 %) y los triángulos (tope 30 %, más solo con permiso del usuario).
- Verificado: los 335 modelos de hoy contra sí mismos no dan nada (3,4 s); `tools/test_contrato_modelo.py` (19 pruebas) rompe modelos reales de cada forma (una etapa de la carbonera, la rueda de la carretilla, el pelo del aldeano, un hueso, un vértice con dos huesos, una animación, levantarlo, correrlo, agrandarlo, el doble de triángulos) y el chequeo lo dice en cada caso; contra git (`--ref`) con el jabalí que ganó dos animaciones.

## La revisión de Gemini (8 de diciembre)

- El usuario le dio a Gemini el repo para que revisara el commit `e4bd538` (solo lectura, con un pedido con reglas: citar archivo:línea, separar seguro de sospecha). Dejó `revision_gemini.md` con 10 hallazgos y los 10 resultaron reales: verificados contra el código y, los de la simulación, con pruebas que los reproducían (el vigía decidía 53 veces en 2 s con la torre marcada para demoler; subía a vigilar a 12 m de la escalera; el que duerme al raso seguía durmiendo con el gruñido del jabalí).
- Arreglados:
  - el gruñido despierta al que duerme al raso (`boar_grunt` usa `out_of_reach`, como lo que ve el jabalí) y el colmillo no alcanza al que ya entró o subió (como el lobo);
  - la escalera a la que no se llega deja la torre de lado (`vigilar` en `_unreachable_work`) y nadie sube desde lejos;
  - con la torre marcada para demoler, el vigía espera abajo ("la están desarmando") en vez de re-decidir en cada cuadro;
  - al herido lo llevan a la casa más cerca o, sin casas, a su manta (`_bed_near` ya no usa las carpas viejas);
  - las mantas se rearman al cargar (`PeopleSim.restore_mantas`, desde los planes);
  - el fantasma del ayuntamiento (y de la casa) usa el modelo de su primer nivel (`Sites.model_for`);
  - la ficha de la torre: su medallón (`assets/ui/buildings/torre_vigia.png`, de `salmar_iconos.py`), lo que hace el vigía (`Watchtower.watch_text`) y sin "En su pila";
  - el vigía arriba con el arco y el carcaj, mirando y tensando hacia lo que le tira; se lo elige con clic y se lo marca arriba (`Person.perched_at`);
  - `docs/AYUNTAMIENTO.md` decía que la alarma no despierta al de la manta: sí lo despierta.
- Un revisor independiente confirmó los diez y encontró dos detalles, arreglados: con todas las mantas tomadas el rescate iba a la puerta de una carpa vieja (ahora al centro del campamento) y, al cargar, al acostado lejos de toda manta se le dibujaba una en otro lado.
- 1008 pruebas (8 nuevas); `sonda_torre` (35, con el vigía de cerca y la ficha de la torre).
- El plan para que siga auditando, por fases y de lo básico (el aldeano) a lo demás, con las clases de error que ya aparecieron: `docs/AUDITORIA_GEMINI.md`.
- El chequeo del contrato de los modelos (`tools/contrato_modelo.py`) pasó por su propia revisión: fallaba abierto si git no encontraba la rama base, y no protegía las piezas que el código busca con comodines (`Nivel_*`, `Capa_*`) o en listas (`Hoja_izq`, `Carga_lena`), ni lo que hornea la gente (una sola malla, el hueso del slot 0). Corregido; 37 pruebas.

## La fase 1 de la auditoría de Gemini: el aldeano (8 de diciembre)

- `revision_gemini_fase_1.md`: 11 hallazgos, los 11 reales. Los de simulación, reproducidos con pruebas antes de tocar nada; los de puntajes, con las cuentas de las constantes de verdad. El apartado de Delfina son hipótesis (bien marcadas así): solo se confirmó que hay 20 nombres de mujer y se repiten; lo demás espera la traza `quien=Delfina`.
- Arreglados:
  - **lejos de la cámara** (más de 90 m) el tiempo caminado no gastaba hambre, sed, frío ni descanso, y el que huía no corría (`SimStep.Lod.walked`, `think(p, dt, walked)`; `_walk_only` con `corre`/`lento`). Cambia las mediciones del año emulado: la gente lejos gastaba de menos;
  - **el carbón** para la casa fría se cortaba en bucle (`_urgent` reconocía el viaje por el texto "guarda leña"; ahora la marca `fuego`);
  - **el paciente** de la curandera se levanta con hambre o sed (se moría acostado), y **el refugiado** junto a una guarida sale con hambre o sed (no salía nunca);
  - **la manta al raso** no abriga más que trabajar: abrigarse ahí vale 0 (`Decider.shelter_score`); los sin casa dejaban la obra de su choza para helarse igual. Venía de sacar las carpas;
  - **la leña primero** solo si la casa fría no abriga, y con hambre o sed fuertes ni la leña, ni el rescate, ni dormir le ganan a comer o tomar (`strong_need_score`);
  - **la despensa** de su casa cuenta para despertarse y para cortar (`_food_left(p)`, `has_water(p)`);
  - **el abrigo** es el de la casa donde entró (`shelter_of` con la casa del paso); la regla de la carpa más cerca se fue;
  - **el mercader** que reparte se corta con hambre fuerte (`_keeps`: solo lo que le queda del plan, y la despensa ajena no cuenta);
  - la cuna a los 2 años, el ánimo que nombra el dormir al raso y frena los oficios nuevos, un comentario viejo.
- 1018 pruebas (10 nuevas en `test_revision_fase1.gd`); una prueba de la mudanza pasó de la carpa a la manta al raso.
- Un revisor independiente no encontró bucles; dejó dos sospechas, cerradas: levantarse de la cama con hambre o sed, una vez por hora como mucho (sin comida que le sirva iba y venía), y del refugio no sale si un lobo lo está acechando.
- Las 77 sondas con paso fijo: 1158 OK. Siete sondas tienen fallas (almacén 1, bueyes 3, campana 1, carpa 7, corrales 2, obra 1, plaza 1), **las mismas, una por una, en el commit `e4bd538`** (una copia aparte, corrida igual): no las trajo lo de hoy, ya estaban.
- Arregladas por tres agentes, cada uno en una copia aparte con su parche, revisado y aplicado:
  - **carpa y campana** (la sonda): esperaban el aviso "en la carpa" y que con la campana todos quedaran escondidos; desde el 8-dic el aviso dice "duermen al raso… Hacé otra choza" y, sin casas, el refugio es la manta a la vista. La sonda de la campana levanta las dos chozas que pide la casa comunal (la que desbloquea la campana); el caso sin casas lo prueba `test_sin_casas_a_su_manta_a_la_vista`. Las fases 6 y 7 de esa sonda no corrían desde el 8-dic (la 5 cortaba): ahora corren bien;
  - **almacén y corrales** (la sonda medía mal): los 2 atados que "faltaban" los llevó una vecina a su choza (legítimo: la conservación ahora cuenta pilas, manos, casas, lo quemado y lo gastado), y los huevos y el queso sí se hacían pero se comían antes de contarlos (ahora cuenta lo producido);
  - **bueyes y obra** (la sonda): el aviso de los bueyes salía antes de que la sonda empezara a contar; la cerca se mide con 42 caminos de adentro hacia afuera (ninguno la cruza) en vez de una distancia al borde de la malla;
  - **plaza** (el juego): la ronda se giraba hacia cada uno que llegaba, los lugares no coincidían y la de adentro se llenaba con siete; ahora los lugares son fijos (`Decider.ring_start`), prueba `test_la_ronda_de_la_plaza_entra_a_diez`. `around` tiene otros ~20 usos (puertas, mesas) con el mismo giro: sin revisar.
- Todo junto: 1020 pruebas; las ocho sondas tocadas, 0 fallas.
- Queda para decidir con el usuario: la leche y los huevos se comen antes de juntar para el queso (en tres días, 13 jarros ordeñados y 9 tomados; una sola tanda de queso), contra "lo que llega al invierno es el queso" (5.47).

## Las fases 2 y 3 de la auditoría de Gemini: los estados y llegar o no llegar (8 de diciembre)

- `revision_gemini_fase_2.md` (8 hallazgos) y `_3.md` (6): todos reales. Dos de la fase 2 valen menos de lo que decía (una ventana de un cuadro); de la fase 3, dos se reprodujeron con pruebas antes de tocar nada (con el camino cortado a 25 m de su casa se acostaba "adentro" en medio del campo; el rescatador de un caído encerrado decidió 28 veces en 30 s). Se escribieron antes de los arreglos de la fase 1 y ninguno quedó resuelto por ellos.
- Fase 2, arreglado:
  - al cazador acostado, herido o enfermo no lo llaman a defender de los lobos (lo sacaban de la cama de la curandera con 14 de vida);
  - el rescate no baja al vigía de la torre (como la alarma y la campana);
  - la carga del jabalí y el acecho de los lobos no sacan al que ya está a cubierto; lo que ven los animales se vuelve a mirar dentro del cuadro;
  - los ciervos no se espantan de un caído; el que duerme en el suelo no toca la campana (como el de la manta); el vigía no ocupa un lugar al pie de la torre; la barra de vida del vigía, arriba; la ficha cuenta los peones libres como el aviso (sin enfermos ni caídos).
- Fase 3, arreglado:
  - **lo que se hacía desde lejos**: al cuarto intento el camino que no llega se acepta, pero el paso que sigue queda marcado `lejos` y, si hay que hacerlo ahí, no se hace (`PeopleSim._far_step`): dormir y reposar, en el suelo donde quedó y a la vista; abrigarse, nada; tomar, dejar, guardar, beber, curtir, carnear, etc., se dejan (lo que lleva vuelve) y decide de nuevo. Lo que se puede hacer donde quedó: `FAR_OK`;
  - **lo que queda de lado**: los oficios que faltaban (curtiduría, carnear, huerta, carretilla, curarse, curar, la cama del paciente, la soga de la campana), la casa a la que no pueden llevar al herido (lo llevan a otra) y el caído encerrado (esperan una hora y avisan);
  - **la campana** a la que no se llega: nadie va a la soga; **la curandera** con su choza de lado no va;
  - **el mundo que cambia**: con la malla al día después de un muro, una obra con cerca o una demolición, los que caminan piden su camino de nuevo y lo que quedó de lado se vuelve a probar (`PeopleSim.world_changed`); mientras la malla se rehornea, chocar con el muro nuevo no hace dejar el destino.
- Un revisor independiente encontró cinco cosas en estos arreglos, todas corregidas:
  - el fallo de UNA persona no deja de lado la campana, la choza de la curandera ni la casa del herido para todos: ahora es un veto por persona de una hora (`_veto_for`, `vetoed`); la campana la toca otro y al caído lo intenta otro (`_rescues_for`);
  - la marca `lejos` se borra si después el camino sí llega (un portón nuevo);
  - el que no llega a lo que eligió espera un rato (`FAR_PAUSE_S`, 15 s) antes de decidir de nuevo: si no, pedía caminos sin parar;
  - el filtro de los ciervos sin armar un arreglo por ciervo; los comentarios de `mark_unreachable` en su lugar.
- **La malla en las costuras** (agente aparte): los obstáculos entran en cada tesela por su extensión, no por su centro (`NavBuilder.extent_of`, `bin_obstacles`). El hueco real era el muro de un cementerio grande junto a la costura; la empalizada de 12 m no llegaba a dejarlo. 7 pruebas nuevas.
- **El corral guarda la tanda** (decisión del usuario: "que la gente no saque de la pila del corral lo que necesita la receta, como ya se hace con la leña de los puestos"; agente aparte): en la pila de leche del corral de cabras quedan siempre los 4 jarros de una tanda (`Stocks.keep_of`, `Livestock.recipe_floor`); lo que pasa de ahí se come o se lleva, y el piso se corta igual. En tres días el queso pasó de 2 a 4. Los huevos no son insumo de nada: siguen libres.
- 1036 pruebas. Las 77 sondas con todo junto: 1181 OK; la única falla fue "el fantasma va al lugar y se puede" de `sonda_obra` (el ratón y la cámara con cuatro Godot a la vez: inestable, ya visto antes), que corrida de nuevo pasó dos veces.

## Las fases 4, 5 y 6 de la auditoría de Gemini: guardar y cargar, la economía y los peligros (8 de diciembre)

- Verificadas por tres agentes, uno por fase, cada uno en una copia aparte y sin arreglar nada; los graves, controlados de nuevo. 26 hallazgos, todos reales; Gemini infló varias gravedades. Tres de la fase 4 los habían causado los arreglos de hoy (`Plan.sanitize` rearmaba cada paso con una lista fija de campos y perdía las marcas nuevas, entre ellas la casa del herido acostado en una casa ajena). El 5.3 de la fase 6 (el jabalí dormido que cuida su revolcadero) no es un error.
- Arreglados entre tres (dos agentes con archivos propios en sus copias y yo con la gente y las decisiones):
  - **guardar y cargar**: los pasos conservan sus marcas y sus ids (`Plan._keep_extras`); la familia en bote espera la malla y reintenta en vez de perderse (`ArrivalsRun`); lo que va en camino a las obras se rearma desde los planes (`Sites.restore_hauls`); la campana recuerda quién la tocaba y desde cuándo suena; las gavillas podridas del aviso; el puesto de paños dibujado; las mantas de los sin casa despiertos; el lobo herido lejos de su guarida vuelve;
  - **la economía**: lo que vuelve sin pila abierta de su tipo queda suelto hasta que se abra una (`Stocks.loose`; antes caía en las galletas); la leña, la despensa y el saladero reservan todo lo que llevan; nadie se lleva la ración que reservó otro; el granero no se llena de lo del campamento; la obra recibe lo que entra; la ropa en la mano del mercader cuenta; la semilla de la franja tomada; los avisos del almacén; y el hambriento no elige una pila que no alcanza o que está en una guarida (`Decider.food_pile`, el veto de pilas);
  - **los peligros**: el lobo herido no se suma a la manada y el que se levanta no muerde hasta terminar; la mordida y el colmillazo respetan la correa del territorio en cada sub-paso; el buey y el cazador que retrocede no atraviesan la empalizada; lejos de la cámara el muro se mira tramo por tramo; no se entierra en lo que se demuele; el cazador va hasta la presa antes de cargarla; de día el cuerpo en una guarida se va a buscar si los animales no están al lado; se manda a rescatar hasta donde se decide rescatar.
- **La hora de los lobos**: el agente igualó la de los lobos a la del reloj (las 20), con lo que rondaban una hora menos; se volvió atrás para no facilitar el juego y es la gente la que usa la hora de los lobos (las 19) para el rescate y el entierro (`WildlifeRun.roams`).
- Un revisor independiente encontró tres cosas, corregidas: la presa que no se alcanza se volvía a elegir sin fin (antes lo tapaba cargarla desde lejos: ahora queda vetada un rato para ese cazador, `_hunts_for`); al demoler se borraba de un diccionario mientras se lo recorría y podían perderse tipos; y si todas las pilas de un tipo están en una guarida se va igual a la más cerca (si no, nadie comía de ellas).
- 1067 pruebas (31 nuevas). Las 77 sondas: 1179 OK; las tres fallas son de las que apuntan con el ratón (el fantasma de `sonda_obra`, la nota de la panadería de `sonda_menu_construir`) y pasan corridas solas.
- Las fases 7 a 10 las arregla Gemini en su rama (pedido del usuario: ponerlo a prueba); las reglas para arreglar están en `docs/AUDITORIA_GEMINI.md`, 0b.

## Las fases 7 a 10 de la auditoría, arregladas por Gemini (8 de diciembre)

- Rama `gemini/arreglos-fases-7-10` desde `212bae8` (`reinicio`), con un commit por fase y 34 pruebas nuevas en `test_revision_fase7.gd` (11), `test_revision_fase8.gd` (7), `test_revision_fase9.gd` (7) y `test_revision_fase10.gd` (9): 1101 de 1101 pruebas en verde en 100 archivos, `COMPILADOS=355 FALLAS=0`, y 16 sondas de paso fijo de las áreas tocadas con 328 OK y 0 fallas (`arreglos_gemini_fases_7_10.md`).
- **Fase 7 (obras, caminos, bueyes, carretillas y herramientas):**
  - `Barrows.near_free` saltea depósitos inalcanzables (`sites.blocked`), evitando el bucle infinito de acarreo con carretilla y piedra de caminos;
  - `_on_site_cancelled` ya estaba resuelto en la fase 5 (`Stocks.keep_loose`); se completó la misma protección (`Stocks.deposit_or_loose`) para la piedra devuelta por `roads.returned`;
  - `Main.demolish_site` comprueba las cargas en mano de quienes serían interrumpidos (`PeopleSim.carried_by_affected` → `Demolition.why_not`) antes de llamar `forget_sites`, evitando despedir o desalojar si la demolición se frena;
  - el boyero respeta corrales inalcanzables (`Decider`, `Oxen.hold` y el caso `"buey"` en `PeopleSim._unreachable_work`), pasando a ayudar como peón y liberando `ox_hold` para el acarreo manual;
  - `BuildTool` y `FieldTool` reciben los obstáculos de ruinas (y `FieldTool`, las vetas); `BuildTool.check_trace` (cementerio) y `MarketTool.check` validan candados del ayuntamiento y peligro de fauna (`wildlife.danger_place`); `MarketTool.check` valida además caminos y cruce de aristas (`_polys_overlap`) con campos y otros mercados; `VillagerCard.tools` incluye `market_tool`; `WallTool` valida candados, ignora pilas cerradas (`cerrada: true`) y rechaza portones sobre muros en demolición;
  - `Sites.fence_obstacles` de `"mercado"` no duplica cajas cuando el mercado ya abrió sus puestos ni tapa `Market.COUNTER` antes de abrir;
  - `SiteCard` revalida los requisitos de mejora de casa o ayuntamiento en el clic de `_grow_btn`; `BuildTool._unhandled_input` ignora `KEY_NONE`; `Roads._merge_small` limpia `mejora` si el tramo fusionado ya alcanzó `meta` y `Roads.cancel_upgrade` devuelve piedra sobrante aunque `meta <= nivel` (la fusión de un tramo corto mejorado con uno largo sin mejorar mantiene el nivel del más largo y queda anotada como decisión de diseño).
- **Fase 8 (familias, casas, llegadas y libro de cuentas):**
  - `Ledger.counters` suma en `usado` los materiales entregados a obras, mejoras y caminos, y `Ledger._piles_now` suma en `hay` las despensas de casas, puestos de mercado, carboneras y `stocks.loose`;
  - `Homes.plan` (paso 0) y `FamiliesRun.home_for` respetan «una casa, una familia» y excluyen casas en demolición;
  - un bebé cuya casa fue demolida (`home < 0`) pasa con su cuna al campamento (`PeopleSim.think`, `CradlesView.refresh`) en vez de desaparecer en el lote vacío;
  - `ArrivalsRun.free_beds` y el aviso de gente al raso (`FamiliesRun.waiting_notice`, `Main._check_waiting`) excluyen casas en demolición y casas que ya pertenecen a una familia;
  - `People.add_family` y `People.add_arrivals` emiten `added` por persona en vez de `changed` (no borran las caminatas de la aldea, no rearman `PeopleView` ni cierran `VillagerCard`);
  - `ArrivalsRun.landing` revalida el acceso a la playa cuando sube `people_sim.world_version` (`world_changed`);
  - `PeopleSim.leave` suelta e interrumpe al rescatador si un familiar que abandona la isla iba cargado al hombro.
- **Fase 9 (la interfaz):**
  - `TopBar._refresh` sincroniza los botones de velocidad (el bucle había quedado inalcanzable tras `return` en `_face`);
  - `ProfessionsWindow` envuelve los 31 oficios en un `ScrollContainer` con tope inferior, excluye enfermos y caídos de `"Peones libres"`, separa `"desarman"` de `"Construyen ahora"`, y junto con `SiteCard` impide subir el cupo de un corral por encima de sus bueyes;
  - `SiteCard.stall_text` muestra únicamente los bienes del rubro del puesto e incluye el inventario de ropa del puesto de `"panos"`; `SiteCard.store_pickup_note` elige el mejor almacén o granero disponible en lugar de cortar en el primero; `SiteCard._fill_unlocks` cae al medallón si falta una tarjeta;
  - `Toolbar.ITEM_ICON` suma los 10 bienes faltantes cuyos PNG ya existen en `assets/ui/icons/resources/` (los 4 activos de arte ausentes de F9-08 quedan anotados para el pipeline de Blender, sin arte provisorio).
- **Fase 10 (rendimiento a ×5 con 100–300 personas):**
  - `Homes.plan` precalcula distancias persona-casa en $O(N \cdot H)$ y evalúa intercambios por simetría ($j > i$) con poda exacta;
  - `Main` separa cambios de muros (`_walls_check` → `_check_enclosure` deduplicado por celda en `Walls.apart_from_camp`) de obras comunes con cerca (`_nav_world_dirty` → `PeopleSim.world_changed(areas)`, que conserva las caminatas lejanas);
  - `Sites.get_site` y `Roads.get_road` pasan a $O(1)$ con índice `_by_id`; `Jobs.assign` precalcula bases y agrupa por puesto; `Main` (`Jobs.site_sig`) y `FellingView` (`_footprint_sig` + `break`) ignoran `sites.changed` meramente operativos; `RoadRoutes._shortest` cachea el grafo de adyacencia por `roads.version`;
  - `PeopleSim._decide` cachea por cuadro fuentes de agua, caídos, rescates y una grilla espacial de 40 m para `_taken_near`, e invalida `_ox_hold` solo ante materiales pesados o bueyes; `WildlifeRun.tick` indexa `folks` en grilla espacial para `_near` en $O(1)$; `MourningView.mourning_houses` y `PeopleSim._bell_tick` pasan a $O(N + S)$; `HealthBars._process` no reenvía buffers vacíos a la GPU.

## La revisión de los arreglos de Gemini, fases 7 a 10 (8 de diciembre)

Cinco revisores independientes (uno por fase, dos para la 10), las 77 sondas y comparaciones de versión vieja contra
nueva con casos al azar. De 34 arreglos, unos 26 estaban bien. Las 77 sondas pasaban (1182 OK) con seis errores
adentro; los arreglos, cada uno con su prueba en `test_revision_gemini_arreglos.gd` (cae con el código de Gemini):
- **`world_changed`** (fase 10): `_walk_touches_areas` quedó metida en medio de la función y `roads.clear_unreachable()`
  y `burials.clear_unreachable()` quedaron debajo de su `return`: caminos y tumbas inalcanzables no se volvían a probar.
- **El encierro** (fase 10): una obra que no es muro ya no lo miraba; una choza en el hueco de la empalizada encerraba
  sin aviso. `_process` lo mira siempre (sin muros no pide caminos). `sonda_encierro` suma la choza que tapa el portón
  y su demolición (16 OK; sin el arreglo, falla).
- **El libro de cuentas** (fase 8): `usado` sumaba lo que había HOY en las obras y al cancelar tapaba lo usado ese día;
  una partida vieja saltaba la primera noche. Ahora lo de las obras va con una marca de máximo por material
  (`Ledger.works_now` / `works_delta`, `obras_max` en el guardado): solo cuenta lo que pasa lo más que llegó a haber en
  obras, así lo que va y vuelve (cancelar, demoler, un portón sobre una empalizada a medio hacer) no se cuenta dos
  veces. La piedra de un camino, la puesta (`Roads.spent`) más la que espera en sus tramos. Lo perdido al demoler va a
  `Stocks.works_lost` (`consumed_in_works`) para no contarlo dos veces. `VERSION` 2: un libro viejo se rebasa al cargar
  (`rebase_works`). El primer intento (un contador de entregas que solo sube) lo tiró el revisor: lo devuelto quedaba
  usado para siempre (78 troncos anotados con 42 en las obras).
- **La demolición** (fase 7): `carried_by_affected` filtraba `"muerto"`, que no es una carga; una presa o un cuerpo en
  la mano la frenaban con "no hay otra pila donde dejar presa_ciervo". `_drops_to_pile(p)` decide lo mismo que `_drop`
  (cuerpo, herido, presa, lo del puesto que vuelve al puesto, lo que no tiene pila).
- **La nota del almacén** (fase 9): comparaba contra `"cerca"` y `Storage._skip` devuelve `"al lado"`.
- **"Boyeros 2/0"** (fase 9): la ventana de oficios topaba los puestos por bueyes y la simulación no. `summary` separa
  `puestos` (lo de `Jobs.cupos`) de `tope` (hasta dónde sube el "+").
- Menores: `main.gd` preguntaba por `_job_sigs` después de borrarlo; `Homes.plan` vuelve a recorrer los intercambios en
  el orden de antes con las distancias precalculadas (3000 + 600 casos al azar contra `463b653`: 0 diferencias; la de
  Gemini daba 15); dos comentarios `##` que habían quedado sobre la función equivocada.
- **Las reglas de población, como antes de Gemini** (decisión del usuario): dos familias comparten casa si caben, la
  pareja se queda primero en la casa de uno de ellos (también el hijo adulto en la de sus padres) y el cupo de los botes
  cuenta todas las casas (`Homes.plan` paso 0, `FamiliesRun.home_for`, `ArrivalsRun.free_beds`). Queda lo que sí era un
  arreglo: nadie se muda a una casa que se demuele, y quien vive en una (`waiting_groups`) ya espera otra, así un
  nacimiento no le quita la cama. El aviso de gente al raso y los nacimientos, como antes de Gemini (su
  `waiting_notice` se fue). Probé que respetaran la regla de los solteros (`Families.room_for_all`) y el revisor la
  tiró: un hijo que espera solo contaba como soltero (el aviso frenaba nacimientos que el reparto sí alojaba), y con un
  solo al raso y ninguna casa sin familia frenaba a todas las madres. Queda como antes: el aviso cuenta para un soltero
  las camas de la casa de una familia, donde `Homes.plan` no lo mete (ya era así).
- Queda para el usuario: si el corral en automático debe topar los boyeros a sus bueyes.
- `test_caza` y `test_muros` fallan a veces (3 de 10 corridas): `Person.rng` es un `RandomNumberGenerator.new()` sin
  semilla. Ya pasaba antes; va a la fase 12 de Gemini.
- 1112 pruebas; las sondas de lo tocado sin fallas y con los mismos OK. A `docs/AUDITORIA_GEMINI.md`: lo aprendido en
  0b.9, cuatro clases de error nuevas y las fases 12 (¿las pruebas prueban algo?), 13 (los puntajes cruzados) y 14 (dos
  en el mismo cuadro).

## La fase 12 de Gemini: ¿las pruebas prueban algo? (8 de diciembre)

`revision_gemini_fase_12.md`: 12 hallazgos, 10 reales, uno a medias (dijo que los corredores no ven un Parse Error, y
Godot lo imprime como `SCRIPT ERROR: Parse Error`) y uno que no era hueco (`sonda_torre` arma el sueño al raso a mano a
propósito; que el Decider lo marque lo prueba `test_campamento`). Su tabla de mutación era cierta: con el entierro en
una fosa que se demuele y el aviso de gente al raso deshechos pasaban las 1114 pruebas (la sonda de la carpa sí atrapa el
aviso). Lo arreglado:
- **Los huecos** (`test_revision_fase12.gd`, 10 pruebas; cada una cae con su arreglo deshecho, comprobado una por una):
  - el paso de enterrar en `PeopleSim` con la fosa en demolición;
  - `Main.demolish_site` con el aserrador que lleva tablones sin otra pila: se frena antes de despedirlo (con `main.gd`
    instanciado sin `_ready`);
  - la tarjeta que falta (la regla "tarjeta o medallón" pasó a `Toolbar.card_icon_path`, que usan la barra y la ficha);
  - los tocones que no se rearman por un cambio que no mueve la obra.
- **Las de la fase 10, con resultados en vez de forma:**
  - una mudanza de dos que viven lejos de su trabajo;
  - la grilla de lugares ocupados y la de la fauna contra el recorrido completo (la de la fauna comparaba contra sí misma:
    `_near` mira `_folks_grid_list == folks` y `==` entre arreglos compara el contenido);
  - la ruta que se rehace al sacar un tramo, con un rodeo para que se note;
  - las barras de vida que se apagan;
  - un solo rescatador con dos decidiendo en el mismo cuadro.
- **Pruebas que no podían fallar:**
  - comer y la leña/despensa, sin los `if` ni el `or … != "comer"` (la de la leña era mía, de las fases 4 a 6);
  - la ventana de oficios en 720 px;
  - dos asserts que siempre daban verdadero;
  - los lagos sin `pass_test`;
  - el `w.job` que nadie cambiaba en `test_f7_03`.
- **Sondas:**
  - `sonda_lena`: la espera del copo arranca cuando se termina la leña, con tope de 60 s. Gemini leyó mal ese `_wait`:
    el reloj de la fase ya pasaba los 6 s y esperaba sin tope; dar vuelta la condición, como proponía, la rompía.
  - `sonda_lena`: la fila de la meta, siempre.
  - `sonda_lena`: la luz de noche con leña de verdad, sacada de una pila para que la cuenta de los atados cierre.
  - `.all()` sobre listas que pueden quedar vacías (despensa, jabalí, fauna).
  - El `or true` de la empalizada.
- **El corredor:** `sondas_fijo.sh` sale con 1 y lista las que salieron mal; `lote.sh`, igual. `tools/sondas/sondas_mal.sh`
  lo decide: fallas, errores, TIMEOUT, Godot cortado, o una sonda con chequeos sin ningún OK.
- **El azar de cada persona** (`Person._seeded_rng`, semilla fija de arranque): el juego siembra el de cada uno al crearlo y
  lo guarda, así que no cambia nada jugando. Las pruebas que arman gente con `Person.new()` ya no fallan a veces: antes
  3 de 10 corridas tenían alguna falla (test_caza, test_muros); ahora 10 de 10 en verde.
- **Lo que encontró el revisor de este paso:**
  - el detector también marca la sonda que no dejó línea;
  - el veredicto sale antes del marcador `SONDAS_FIJO_LISTAS`;
  - `lote.sh` no mete la línea de problemas en `sondas.txt`;
  - la leña de `sonda_lena` sale de lo libre de la pila;
  - otro `.all()` sin guarda en `sonda_fauna`;
  - que el reparto del mercado sea determinista.
- **Queda:**
  - 31 `_check(… .all(` sin guarda de vacío en otras sondas, que Gemini no listó;
  - la prueba de la tarjeta prueba `card_icon_path` pero no que `_fill_unlocks` la use: hoy todo lo que desbloquea el
    ayuntamiento tiene tarjeta, así que el medallón de reemplazo no se ve en ninguna ficha.
- 1124 pruebas; las sondas de lo tocado sin fallas y con los mismos OK (lena 38, fauna 14, despensa 13, jabalí 30,
  empalizada 40, torre 35, caza 15, interfaz 4, menú 15, demoler 19, obra 10).

## La corrida de las cuatro aldeas: caminar lejos de la cámara era gratis (9 de diciembre)

- **La corrida no arrancaba desde `212bae8`.** En el arreglo de la fase 4 (`suena_desde` de la campana) `sites.gd` nombró
  el autoload `Clock`. El jugador emulado se carga con `-s` y compila sus dependencias antes de que existan los
  autoloads, así que no compilaba. Las pruebas y las sondas no lo ven porque cargan el juego entero. Ahora usa
  `Sites._now_hours()`, que busca el reloj sin nombrarlo.
- **`aldea.sh 84` en las cuatro semillas, con todo junto:**
  - gente 12/43/37/34 = 126;
  - 38 muertes: 17 de frío, 9 de hambre, 11 de sed y 1 de vejez;
  - 14 vigiladas: sed con el pozo a mano o hambre con raciones;
  - la 77 se derrumba en el tercer invierno (días 79 a 83).
  Casi todas las de frío dicen lo mismo: "tiene frío: va a su choza", afuera, con calor 0 y leña en la casa.
- **La historia, con las mismas cuatro semillas:**

  | Punto | Gente | Muertes |
  |---|---|---|
  | `e4bd538`, antes de la auditoría | 158 | 2 |
  | `212bae8`, fases 1 a 6 | 94 | 69 |
  | `e110450`, Gemini 7 a 10 | 88 | 58 |
  | hoy | 126 | 38 |

- **La causa:**
  - Es un arreglo de la fase 1. Lejos de la cámara, `PeopleSim` junta el tiempo para pensar a cada persona cada tanto, y
    antes restaba lo caminado (`lod.acc += delta - _walk_only(…)`): caminar no gastaba hambre, sed, calor ni descanso.
    En la partida emulada casi todos están lejos de la cámara casi siempre.
  - Variante V1, hoy con ese arreglo deshecho: 144 personas y 6 muertes.
  - Variante V2, la pausa de `_far_step` cortable por hambre y sed: igual que hoy, no influye.
  - El arreglo es correcto, porque también pasaba jugando: lo que no se miraba vivía más fácil. Pero el equilibrio de
    distancias, leña, agua y comida se calibró con caminar gratis.
- **Delfina** (1234) ya no muere; la de la 77 murió de frío el día 81.

## La fase 13 de Gemini: los puntajes cruzados (9 de diciembre)

`revision_gemini_fase_13.md`, verificada. Lo arreglado (`test_revision_fase13.gd`, 8 pruebas; cada una cae con su arreglo
deshecho), sin mover números de equilibrio:
- **H13-06:** la ida con las manos vacías a buscar algo para su casa la corta el hambre o la sed (`_bringing_home` solo
  protege lo cargado).
- **H13-07:** ir a buscar un muerto se corta hasta que lo carga (`_keeps`).
- **H13-01:** helado, dormir no le gana a calentarse ni a buscar leña; y dormido y helado en su casa sin fuego, con leña en
  una pila, se despierta.
- **H13-02:** curarse y reposar entran al tope del hambre fuerte.
- **H13-05:** `ranked` ordena por el puntaje exacto y pone primero lo elegido. Antes empataba al redondear y el orden
  alfabético mentía: escondía el error de H13-02 en mi propia prueba.
- **D1 (Delfina):** `craft_try` no manda a una pila vetada (`pile_ok`).
- **El revisor:**
  - el primer H13-06 caía en un bucle: cortada la ida por leña con hambre, en la choza sin leña abrigarse (que ahí no
    sirve) le ganaba a la leña bajada por el tope del hambre, cada 3 s;
  - la raíz: en esa casa, abrigarse ya no le gana a buscar leña (`wood_first`); con hambre fuerte come primero (la regla
    del 8-dic, `test_el_hambre_fuerte_le_gana_a_la_leña_y_a_dormir`) y si no, va por la leña.
- **Sin tocar, para el usuario:**
  - **H13-08:** el corte por frío interrumpe el ir a comer o a tomar: el círculo del invierno.
  - **H13-03:** con 30 de calor abrigarse no le gana al trabajo. Le gana desde 29,1; se corrige el comentario, no el número.
- **La corrida de las cuatro aldeas:**

  | Semilla | Gente | Muertes |
  |---|---|---|
  | 77 | 0 | 40 |
  | 314 | 43 | 4 |
  | 1234 | 43 | 1 |
  | 4242 | 32 | 10 |
  | **Total** | **118** | **55** (vigiladas 12; a la mañana 126, 38 y 14) |

  - La 77 se queda sin comida en el tercer invierno: 73 raciones el día 77, ninguna el 84. Las muertes de los días 80 a
    84 son todas con "quedaban 0 raciones". A la mañana pasaba igual: le quedaban 3 el día 84.
  - Con paso fijo, cualquier cambio reparte la partida de nuevo. La fase 13 no empeora: bajan las vigiladas y la 1234
    mejora.
  - Lo que domina no es una decisión: es el frío caminando lejos de casa y la comida de la 77 ahora que caminar cuesta.
    El 6-dic el usuario decidió no tocar los rindes: las fuentes nuevas son del jugador emulado.

## La fase 14 de Gemini: dos en el mismo cuadro y lo que no se suelta (9 de diciembre)

`revision_gemini_fase_14.md`: 9 hallazgos, todos reales (verificados leyendo el código), ninguno mata gente. Arreglados
los tres de gravedad media (`test_revision_fase14.gd`, 5 pruebas; cada parte cae con su arreglo deshecho):
- **#5:** un herido que se muere o se va libera a quien lo llevaba al hombro y también a quien iba a buscarlo para
  acostarlo (`_release_rescuers_of`, que ahora usan `die` y `leave`). Antes seguía hasta la cama con la cama de la
  curandera tomada; al soltarlo se le recalcula la velocidad.
- **#6:** las presas de una cabaña que se demuele quedan en el suelo, donde estaba la mesa, y pasan a la cabaña de
  cazador más cerca, cuyo cazador las busca aunque estén fuera de su zona (`_adopt_carcasses`, también al cargar una
  partida vieja). Sin otra cabaña, de nadie.
- **#7:** al cargar se rearman las reservas de talar, plantar, rastrillar, apisonar y la piedra de un camino
  (`PeopleSim.restore_works`, junto a `restore_hauls`). Se rearman como al decidir: el peón sin oficio, solo lo marcado;
  el tramo, solo si es el mismo (no partido).
- **El revisor de este paso** encontró los huecos de la primera versión: la presa seguía siendo de la cabaña demolida;
  quedaba el rescatador en camino; el árbol desmarcado se reservaba; un pedazo de camino partido lo tomaban dos.
- **Al escribir #6 metí el bloque en medio del bucle de `forget_sites`** (la trampa de la sección 0b): lo atrapó el
  compilador porque lo que quedó colgando usaba la variable del bucle.
- **Sin tocar, de gravedad baja:**
  - cachés de un cuadro (#1, #2, #4);
  - el arco reservado sin las flechas (#3);
  - el orden de señales del mercado (#8);
  - la demolición diferida (#9).
- **Tampoco se rearman al cargar** (el revisor): las franjas de los campos (`Fields._strips`) y la pila de piedra
  reservada en `Stocks`.
- 1137 pruebas; las sondas de guardado, caza, demoler, lobos, curandera y familias, sin fallas.

## La fase 15 de Gemini: las muertes del invierno, una por una (9 de diciembre)

`revision_gemini_fase_15.md`: Gemini corrió las cuatro aldeas, siguió a cada muerto con la traza y separó 53 muertes.
- **25 por errores de decisión,** agrupados en R-01 a R-09.
- **28 por la aldea mal armada del jugador emulado,** E-01 a E-06.

Todo verificado contra el código antes de arreglarlo; ningún número de equilibrio se movió. Las reglas nuevas están en
`docs/ALDEANOS.md` 5.58.
- **R-08, el frío lejos de casa** (opción B, la eligió el usuario). Hay una sola cuenta, `Decider.returns_from` /
  `returns_via`, que responde "¿le alcanza el calor para ir y volver llegando con FREEZING?". La usan:
  - el corte, `PeopleSim._freezing`;
  - la emergencia del Decider, `far_cold`;
  - los filtros de lo que elige el peón: cosecha, obra, acarreo con su pila, caminos, entierro;
  - lo que eligen el leñador o la recolectora en su zona y el cazador;
  - el puesto, que si queda lejos hace que ese día no vaya, con el aviso "X no va al aserradero…".
  
  En la 77, 13 de 15 muertes de frío eran gente volviendo de trabajar a 150–330 m: el corte llegaba con 15 de calor,
  cuando ya no alcanzaba para volver.
- **R-01:** termina de comer o tomar si llega, termina y vuelve a su refugio con calor. Cuenta el tiempo quieto de agarrar
  y comer, el camino por la pila, la despensa y el puesto.
- **R-03:**
  - La casa fría que calienta (3 a 8 °C) ya no lo echa a la puerta cada 3 s.
  - Sin fuego, el hambre o la sed fuertes le ganan a abrigarse, y el corte no interrumpe ese viaje
    (`_strong_meal_cold_home`, con cualquiera de las dos necesidades, como el tope del Decider).
- **R-04:** con frío, nadie se muda de una casa con fuego a una sin leña. La familia tampoco, salvo que alguien duerma en la
  manta.
- **R-05:** la leña de lejos, solo con la casa en cero, que es lo único que el corte no interrumpe.
- **R-02:** el resfriado hace cama en su casa caliente si no le alcanza para ir a la curandera, esperar y volver.
- **R-09:** la causa de muerte es el daño mayor; antes, con orden fijo, el helado salía "de sed".
- **E-01 (el jugador emulado):**
  - prueba todas las granjas, de menos a más campos;
  - despeja también para 5 × 5;
  - si no entra un campo, o todas están llenas, pone otra granja, con las reglas del plan.
  
  La hambruna de la 77 era de la herramienta de medir.
- **Tres revisores:** todo lo seguro quedó arreglado; lo que es decisión, anotado abajo. Lo arreglado incluye:
  - dos bucles de cortar y volver a elegir (el tope de abrigarse contra el corte, con la otra necesidad);
  - el aviso "no va" que salía al terminar el turno;
  - el acarreo que no contaba la pila;
  - la granja nueva del jugador emulado que chocaba con la del plan.
- **Dos pruebas viejas que fallaban a veces con la máquina cargada:** la de la fauna (el motor procesaba un animal sin
  terreno) y la de los caminos por tiempo real. Las dos, arregladas.
- **Pruebas y sondas:**
  - 1157 pruebas; `test_revision_fase15.gd` tiene 20, y cada una cae con su arreglo deshecho;
  - lote de cierre: 92 sondas, regresión de fotos 0 de 14, 120 FPS;
  - las sondas de despensa y leña fallaron una vez con las aldeas corriendo al lado y pasan solas, dos de dos: son chequeos
    de interfaz que miran el tiempo real.

**La medición** (cuatro aldeas de 84 días, paso fijo):

| | Gente | Muertes |
|---|---|---|
| Fase 13 (antes) | 118 (0/43/43/32) | 55 (12 vigiladas) |
| Fase 15, primera tanda | 158 (25/49/46/38) | 31 (4 vigiladas) |
| Final | 143 (28/38/48/29) | 22 (14 de frío, 3 de hambre, 4 de sed, 1 de vejez; 7 vigiladas) |

- La final tiene menos gente que la primera tanda porque llegan menos familias (54 llegadas contra 59) y nacen menos chicos.
- El precio de R-08: en helada no se trabaja lejos, se construye más lento y hay menos camas.
- Además, el jugador emulado ahora pone de 3 a 7 granjas más y les da gente.
- Las dos cosas se pueden separar con una corrida más; no se hizo.

## La auditoría número 1, cerrada (9 de diciembre)

Quince fases en dos días (8 y 9-dic). Gemini auditó y Claude verificó cada hallazgo contra el código antes de arreglar.
- En las fases 7 a 10, Gemini también arregló: de 34 arreglos metió 6 errores y tomó 3 decisiones sin preguntar.
- Detalle por fase, en las entradas de arriba. El plan y las lecciones, en `docs/AUDITORIA_GEMINI.md`.

| | Gente | Muertes |
|---|---|---|
| `e4bd538` (con el error de que caminar lejos de la cámara no gastaba) | 158 | 2 |
| `212bae8` (fases 1 a 6) | 94 | 69 |
| `e110450` (Gemini, 7 a 10) | 88 | 58 |
| Fase 13 | 118 | 55 |
| Hoy | 143 | 22 |

**Lo aprendido:**
- Una corrida de varias aldeas, con traza por persona, encuentra lo que ninguna prueba suelta ve.
- Cada arreglo tiene que tener una prueba que caiga con el arreglo deshecho. Se probó con mutación en todo lo de hoy.
- El revisor independiente encontró algo real en cada tanda, también en las de hoy.

**Quedó afuera:**
- **E-02 a E-06:** dónde pone el jugador emulado las casas, los pozos y las leñeras, y que tala lejos en invierno.
- **Decisiones del usuario:**
  - R-06: sale de casa con 55 de calor;
  - la espera de la curandera: con helada fuerte nadie va por un resfrío;
  - el margen de trabajo de R-08: al límite va, llega y vuelve.
- **El mercader y los bueyes,** que no miran el frío.

## Lo que guarda cada puesto, la pesca de invierno y los pedreros (9 de diciembre, a la noche)

El usuario jugó su primera partida y pidió tres cosas. Antes de hacerlas pidió un plan con lo que hacen Manor Lords y
Farthest Frontier (`docs/PLAN_COMIDA_PUESTOS.md`). Descartó cocinar el pescado y la carne: como Manor Lords, se comen como
están. Decisiones en `docs/ALDEANOS.md` 5.59.
- **Cada puesto guarda 24**, como el "Generic Storage Full" de Manor Lords.
  - Es el mismo `Crafts.FULL` que ya tenían los talleres, la carbonera y los corrales. Ahora también lo tienen el leñador, la recolectora, el pescador, el cazador, la salina y el saladero.
  - El cazador no sale a cazar, pero carnea lo que ya cazó.
  - La granja y la leñera no tienen tope: la cosecha no espera, y a la leñera la para su meta de invierno.
  - Avisa una vez ("La choza del pescador está llena…; un granero cerca la vacía"), y vuelve a avisar recién si la pila bajó a la mitad.
- **En invierno sale un tercio del pescado:** cada pesca da 1 en vez de 3 y tarda lo mismo. La primera versión tardaba el triple, y el pescador quedaba 3 a 5 horas sentado al frío por pesca (lo vio el revisor).
- **Pedreros:**
  - 6 por isla, de 5 a 8 rocas, el primero a menos de 150 m del campamento. Cada roca da 1 piedra.
  - Solo en partidas nuevas: la vegetación tiene versión, guardada en `mundo.vegetacion`, y una partida vieja se rearma sin pedreros para no correr la numeración de lo cosechado.
- **El revisor encontró cosas reales, y se arreglaron:**
  - el género del aviso;
  - el aviso que se repetía en cada viaje del granero;
  - la leñera trabada debajo de su meta;
  - la pesca larga al frío;
  - faltaba probar los hitos con los pedreros.
- **Pruebas y sondas:** 1170 pruebas, con mutación: cada pieza cae deshecha. 15 sondas del área, sin fallas.
- **Medición:** 133 personas y 23 muertes. Tres semillas con 0 o 1 muerte. La 77 se queda sin comida con o sin cada cambio (ver `POR_MEDIR.md`): es la siembra del jugador emulado.
- **Lo que no se hizo:** avisar del trabajo lejos o reacomodar los puestos. El usuario lo descartó el 7-dic ("ya mucha facilidad estamos dando"), y se le volvió a preguntar.

## La tanda de los 21 detalles (10 de diciembre)

Lo que el usuario fue sumando a partir de "lo de almacenamiento, como Manor Lords" hasta 21 detalles, aprobado con
"Sí, arrancá". Detalle y números en `docs/ALDEANOS.md` 5.60.
- **Cómo se hizo:** cinco agentes en copias aisladas, uno por parte (almacenes, intemperie, carteles, reglas e
  información). Las diferencias se juntaron con `patch` y dos choques se resolvieron a mano (`stocks.gd`: `drop_refuse` y
  `on_stored`; `storage.gd`: los insumos por la receta elegida).
- **Dos revisores independientes**, uno de reglas y otro de interfaz, encontraron 14 cosas.
  - Las más serias: el depósito siempre "lleno", "sin insumo" sin mirar la receta elegida, la reserva para obras que
    contaba obras bloqueadas o junto a lobos, y la producción que sumaba lo que dejaban los peones.
  - Todas arregladas, con prueba, y se comprobó que cada prueba cae si el arreglo se deshace.
- **Lo que no fue la tanda:**
  - Las sondas del mercado y de la curandera fallaban siempre. Una búsqueda por partes (cada parte sola, el commit
    `cf009f7` y apagar cada cambio del 9-dic) señaló a los pedreros: suman nodos al `Harvest` y el azar de la aldea se
    desfasa. Las dos sondas miraban una foto a hora fija; ahora miden lo que pasó en la ventana, o fijan lo que no prueban.
  - `test_f10_06` fallaba 1 de cada 10 corridas por un animal movido sin terreno: ahora tiene un terreno plano.
  - La sonda `carta` fallaba también en `cf009f7` ("la cámara lo sigue", 3,3 a 3,4 m con tope de 3): a ×3 la cámara
    suavizada va detrás del que camina según los cuadros por segundo. El tope pasó a 4,5 m.
- **Lo que se volvió atrás:** el revisor sospechó que un cupo puesto en 0 no debía mostrar "sin gente". Se probó, rompió
  la sonda de carteles y contradice a Manor Lords y Farthest Frontier, que lo muestran en todo puesto vacío: quedó como
  estaba.
- **Lo que destaparon las aldeas** (pedido del usuario: "Sí, arreglalo"):
  - Con la tanda, la 314 y la 4242 tuvieron 7 muertes por reglas vigiladas, contra 0 sin ella.
  - La búsqueda (cada parte sola, y dentro de las reglas cada una apagada) señaló a `wait_help`, que cambia la historia
    de la aldea. La traza de Fermina mostró dos huecos de las reglas del frío de la fase 15: en la pila, volver a tiempo
    le cortaba la comida, y junto a su fuego, con el pozo a 8 m, esperaba 55 de calor para salir a tomar.
  - Arreglados con "lo de a mano antes de volver" y "el calor del viaje al pozo" (ALDEANOS 5.60).
  - El revisor tumbó la primera versión, que a −10 °C empeoraba las cosas. La segunda usa una sola cuenta del calor
    para el Decider y el corte, y marca el paso elegido así.
- **Para el usuario:**
  - los números PROPUESTOS: la mejora del granero y del almacén, la intemperie, y la pesca (20 por lugar, 2 por día);
  - los acopiadores, que se llevan 2 peones;
  - la barra de arriba, que pide 1426 px de ancho;
  - los íconos provisorios;
  - la curandera, que duerme antes de curar al herido en su cama.

## Los modelos de Gemini, lotes 2 a 9 (10 de diciembre)

El usuario puso a Gemini a rehacer los modelos 3D y quiere que el juego se vea "tal cual" sus GIF. Detalle en ALDEANOS 5.61
y el contrato en `docs/CONTRATO_GEMINI.md`. Se integraron en la rama `gemini-aldeanos` (worktree aparte) y se pasaron a
`reinicio` recién con todo verificado.

- **El primer intento** fue combinar sus mallas con las animaciones viejas, porque sus animaciones de trabajo, puestas
  tal cual, dejaban la azada en el aire. El usuario vio sus GIF y pidió las suyas. La causa no eran las animaciones sino
  las herramientas: Gemini las pone en cada cuadro entre las manos y el juego las tenía fijas en la mano, calibradas
  para las animaciones viejas.
- **La solución** fue copiar su `place_tool` (`ToolGrips` + `ToolHold`) y comparar cada GIF suyo cuadro por cuadro con
  `sonda_gemini`. Coinciden.
- **Lo que costó:**
  - el golpe medido sin correr la animación: `seek` no pone la pose hasta que corre el esqueleto, así que la pose se arma
    desde las pistas (`AnimProbe`);
  - lo del hombro, que giraba con la clavícula;
  - el herido al hombro, que de lejos quedaba enterrado.
- **Los animales (lotes 3 y 4)** entraron directo. Las sondas dan los mismos chequeos con los viejos y con los nuevos.
- **Los edificios (lotes 5 a 9, 57 modelos)** también. Se compararon los nodos con nombre (todos están, a menos de 5 cm),
  una foto por modelo antes y después (`sonda_modelo`), la aldea entera (`sonda_vitrina`) y las sondas de cada edificio.
- **Lo que costó con zsh:** una variable con espacios no se parte en palabras (`for n in $L`, `set -- $g`). Dos veces se le
  pasó a una herramienta una lista como un solo nombre. Con zsh se usa `${=L}` o se escriben los nombres.

## Casas con patio, caminos vestidos y los colores juntos (10 de diciembre, a la tarde)

- **Los FPS.** Medido con la vitrina en alta, alternando las versiones dos veces cada una: los edificios de los lotes 5
  a 9 costaban 7 % y las casas con patio otro 10 % (a 50 FPS en esta Mac). La causa eran los materiales: Gemini pinta
  cada tono aparte y cada uno es un dibujo. Ahora **la importación junta los colores** (`addons/salmar_import`,
  `ColorMerge`), antes de los niveles de detalle: 3,031 superficies de edificios quedan en 906, los dibujos bajan de
  8,030 a 3,065 y los FPS suben de 50 a 57. Las fotos salen iguales. Por calidad: baja 82, media 70, alta 56.
- **Lo que costó medir:** la primera medición dio 60 contra 140, al revés de lo esperable. macOS no dibuja una ventana
  tapada, y con la sincronización vertical la que estaba al frente quedaba topada a 60. La vitrina ahora apaga tope y
  sincronización, y dice `dibuja=false` cuando la ventana no dibujó.
- **Las casas con patio (lote 0 v2).** Pegadas como dejaba el constructor, los patios se pisaban y la cerca caía sobre
  el camino. El usuario eligió agrandar el terreno: la choza ocupa un radio de 4.5 m (PROPUESTO).
  - La puerta queda en la cabaña (`"puerta"`), si no la gente entraba por la cerca.
  - El camino se pega enfrente del patio. La sonda de caminos lo encontró: con el frente justo en el borde del círculo,
    la curva se metía y decía "pisa una obra".
  - El imán deja la cerca a ~1 m del camino.
  - Pasa a POR_MEDIR: el barrio se estira.
- **Los caminos vestidos (lotes 11 y 11 v2).** Los módulos 3D de Gemini van sobre lo pintado: rodadas, grava con su
  hilera de piedras, adoquines con cordón. Suman faroles, hitos, alcantarillas, el poste del cruce y lo que espera una
  mejora. Pedido del usuario: matas, pasto alto, helechos, brezo y flores en las orillas "para que no se vea simple".
  Todo por celdas de 64 m. El empedrado de cerca cuesta 2 %.
- **Lo que costó con las sondas:** `obra_bosque` fallaba en el lote y sola pasaba. El clic en Cancelar no llegaba: con
  `Input.parse_input_event` el clic pasa por el sistema, y con seis ventanas de Godot abriéndose a la vez la de la sonda
  pierde el foco. Ahora le entrega el clic directo a su ventana (`root.push_input`). Las otras sondas que hacen clic de
  la misma manera pueden fallar igual con la máquina cargada: si una falla en el lote y sola pasa, mirar esto primero.

## La fase 16 de Gemini: las fuentes de comida (10 de diciembre, a la noche)

- **La auditoría** (`revision_gemini_fase_16.md`): midió cada fuente de comida en las 4 aldeas y propuso cinco nuevas.
  Sus 10 errores son reales en el código; dos tienen parte de diseño (el trigo de otoño y el grano crudo).
- **Los arreglos:**
  - El arco y las flechas vuelven a las pilas al dejar el puesto o al morir (`Archery.return_gear`,
    `PeopleSim.return_idle_gear`). Un arco con menos de la mitad de sus tiros se tira (PROPUESTO).
  - Quien se calienta con hambre o sed fuertes sale apenas tiene calor para ir y volver, si hay afuera lo que le falta.
  - El puesto "verduras y pan" lleva pan.
  - Lo puesto en un corral sin animales se recoge.
  - Los carteles de los corrales dicen lo que de verdad falta, y el gallinero se llena.
  - La ficha del pescador no cuenta lo agotado.
  - La segunda ración de una sentada no borra la comida más vieja.
  - El aviso de las hierbas mojadas no promete el granero.
- **La reserva de la aldea** (`FoodReserve`, pedido del usuario):
  - qué guarda: el grano del molino y de las gallinas y las gavillas de las cabras;
  - quién no la toca: la gente no la come, el mercader no la lleva y la granja no la trilla;
  - la salida de emergencia: con hambre fuerte y nada más, se come (el revisor: si no, se morían al lado del grano);
  - lo que cuentan los días de comida y la regla de la emulación: solo lo comible.
- **Lo que se vio en la emulación:**
  - Mejora el pan, pero no lo bastante.
  - Las gavillas guardadas para las cabras se pudren a la mitad antes del invierno.
  - La caza se corta porque nadie la atiende, no por el arco.
  - Queda para decidir (POR_MEDIR).
- **Las cinco fuentes nuevas:** el plan está en `docs/FUENTES_COMIDA.md`, el arte es el lote 12 de Gemini y los prompts
  de referencia están en `docs/referencias/prompt_fuentes_comida.md`. Van una por vez: secadero, marisqueo, nasas,
  huerta y cerdos.
- **Tres decisiones del usuario, después de la emulación:**
  - **El trigo se siembra el mismo otoño** en que se cosecha el cultivo de primavera (`Farming.finish_year`). Sigue siendo
    una cosecha por año, como el trigo de invierno de Manor Lords. Farthest Frontier mete varios por año: eso facilitaba.
  - **Las cabras comen grano** (1 por día, PROPUESTO: 1 grano = media gavilla). Las gavillas guardadas para ellas se
    pudrían a la mitad antes del invierno, y con una cosecha chica no se trillaba nada.
  - **Con molino y panadería terminados, el grano es del molino:** el pan rinde 69 % más que el grano. La reserva quedó
    en dos partes: lo que no se come (`FoodReserve.held`) y el invierno de los animales (`FoodReserve.feed`), que ni el
    molino muele.
  - **Lo que corrigió el revisor:**
    - Con el molino solo, sin panadería que hiciera el pan, el grano dejaba de ser comida.
    - Solo se comía con hambre urgente, así que la gente oscilaba en 25 al lado del grano.
    - Ahora la reserva es **lo último que se come** (`Decider.last_resort_food`): sin ninguna otra cosa, con cualquier
      hambre.
    - Por eso los días de comida y la regla de la emulación vuelven a contar todo.

## El secadero de pescado (10 de diciembre, a la noche)

La primera de las cinco fuentes de comida nuevas (`docs/FUENTES_COMIDA.md`), propuesta por Gemini en la fase 16.

- **Qué es:** bastidores de palos al aire donde el pescado se seca con el viento frío, como los *hjell* de Noruega. Sin
  sal ni leña. El secador cuelga 12 frescos de a 4; el tiempo los seca; seco, los descuelga: 10 secos en su pila.
- **Los números del plan no servían.** Con 72 h entre 0 y 10 °C y daño sobre 12 °C, `tools/sondas/medir_secadero.gd`
  (el clima real hora por hora, 4 semillas, 3 años) dio 8 secos por año: las tardes de primavera y otoño pasan los 12 °C
  y el invierno dura 7 días. **El usuario eligió** 48 h entre 0 y 12 °C, daño sobre 16 °C o con lluvia, y que el secador
  no cuelgue con calor ni con lluvia. Da 36 secos por año (nada en verano), un octavo de lo que saca un pescador.
- **Cómo está hecho:** `Drying` (puro, como `Charcoal`); el tiempo corre en `Sites.dry_racks`, al lado de la sal de las
  salinas; lo colgado cuenta en `Sites.stored_food` (las raciones cuadran), vuelve al demoler y se guarda.
- **Arte provisorio:** el modelo del puesto de pescado, el ícono del saladero y la pila del pescado salado
  (`Toolbar.ICON_STAND_IN`, `CampView.PILE_STAND_IN`) hasta el lote 12 de Gemini. El granero todavía no lo guarda.
- **Gemini:** fases 17 a 20 escritas en `docs/AUDITORIA_GEMINI.md` (la cadena del grano, el hierro, el ayuntamiento y
  los niveles, las partidas largas), las cuatro que eligió el usuario.

## Las nasas de anguilas (10 de diciembre, a la noche)

- **El marisqueo, descartado por el usuario:** dependía de la marea baja y en `reinicio` el mar no tiene marea.
- **La nasa:** una obra menor sin puesto en la orilla de un lago, que revisa el pescador cuya zona la cubre. Pica poco
  en primavera y verano, mucho en otoño (más con lluvia) y nada en invierno. Lo de adentro se pudre a las 48 horas; se
  rompe a las 10 revisiones y se remienda con lino. `Traps` (puro), como el gallinero: lo atrapado no es comida hasta
  que se saca.
- **Medido:** 19 anguilas por nasa y año, casi todo en otoño; un pescador saca unos 290 pescados. Todas las semillas
  tienen lagos, a 88–182 m del campamento.
- **Lo que costó:** la regla general de construir no deja ninguna obra en la orilla de un lago (la capa del lago entra
  varios metros); la nasa pide solo el centro en seco y se gira sola hacia el agua. La ficha va en el renglón de las
  obras sin puesto, como el pozo. En el menú, la salina pasó a Materiales para que Comida entre en tres filas.
- **El secadero, de paso (el consejo):** una tanda a medio colgar no se arruinaba nunca y guardaba pescado fresco gratis
  todo el verano; ahora se arruina con lluvia o calor como la llena.

## Las fichas: la auditoría y el diseño nuevo (10 de diciembre, a la noche)

- **La auditoría** (el usuario con las capturas de las 33 fichas, `tools/sondas/sonda_fichas.gd`):
  - la barra de "parar en / volver bajo" seguía al tope y la marca quedaba siempre en el mismo lugar: parecía que no se
    actualizaba (`SiteCard.limit_span`, escala fija);
  - lo que hay cuenta lo que se lleva en la mano, como la regla que lo para;
  - "En su pila" dice el tope del 9-dic: "0 de 24" (`Decider.capped_outputs`; la carbonera ahora avisa llena);
  - las fichas altas se metían debajo de la barra de arriba: el cuerpo va en un scroll.
- **El diseño nuevo** (el usuario eligió el A de Gemini con lo de B, mirando cómo ordena Manor Lords, no su arte):
  - la escena pintada del edificio arriba, en estilo de manuscrito con nuestros aldeanos de bloques;
  - los aldeanos y la pila "N/24" siempre a la vista;
  - pestañas General, Trabajadores (quién y qué está haciendo, y "Automático") y Avanzado (el límite, la meta de leña,
    replantar, el jabalí);
  - las piezas del kit de Gemini: la viga, el pergamino con esquinas, el − y el + de madera, las caras redondas, la
    cinta de sección, la barra y el sello de demoler.
- **De dónde salen las piezas:** las hojas de Gemini en `docs/referencias/ficha_edificio/` (prompts en
  `docs/referencias/prompt_banners_fichas.md`, `prompt_ui_fichas.md` y `prompt_ficha_edificio.md`), recortadas por
  `tools/ui/recortar_fichas.gd` (saca el magenta y achica cada pieza a su tamaño en la ficha) en `assets/ui/ficha/`.
  `CardSkin` las da como estilos; si falta una, la ficha usa la de antes. Al llegar una hoja corregida se vuelve a
  correr el recorte. Se abre creciendo desde su esquina y se cierra esfumándose (0,16 y 0,1 s, en tiempo de verdad:
  en pausa la velocidad es 0 y con el tiempo del juego quedaba invisible). La viga se arma sin los nudos tallados del
  medio (el título quedaba encima). El revisor encontró que las barras de la pila quedaban en 0 al pasar con ◀ ▶ de un
  edificio a otro (Godot renombraba las filas nuevas mientras las viejas esperaban borrarse): arreglado. Falta la tanda 5 de escenas (depósito, almacén, granero, corral, arquería, torre de vigía) y las
  demás tandas con las cabezas cuadradas.

## Una partida jugada a mano y lo que salió de ella (10 de diciembre, a la noche)

El usuario pidió jugar una partida "como jugador real" y anotar todo. Se jugó con la ventana, el mouse y el teclado
hasta el día 3 del primer invierno (semilla 854084): murieron 4 de 8 de hambre. Las notas, día por día y con un
resumen al principio, están en `docs/PARTIDA_JUGADA.md`. Se arreglaron los errores confirmados en el código:

- **"Ilda, Teodric vuelven a peón" con los dos ya en el granero.** `Jobs.assign` da dos cambios por quien pasa de un
  edificio a otro (sale → −1, entra al nuevo) y `_on_jobs_changed` contaba el primero como "vuelve a peón". Ahora
  `Jobs.notices` (puro, con pruebas) arma los avisos y salta a quien empieza en otro lado.
- **"Sumá gente con el +." se leía "Sumá gente con el".** `UIStyle.plain`, que saca los emojis del historial de
  avisos, sacaba también el "+." (no tiene letras). Ahora el "+" y el "−" se quedan.
- **La ayuda de construir se salía de la pantalla justo en el aviso** ("…clic derecho sale · LEJOS: a 71 m de donde
  vive la ge"). `BuildTool.hint_text` pone los controles arriba y "NO:", lo que hay que talar y "LEJOS" en un renglón
  aparte, con autowrap.
- **`sonda_obra_bosque` fallaba desde el commit de las fichas** (4463932): la línea de estado de la obra ("Juntando
  material · espera que talen 4 árboles o rocas de su lugar") no bajaba de renglón, la ficha se ensanchaba a 572 px y
  su ✕ quedaba debajo de la barra de construir, que se comía el clic. La línea ahora baja de renglón.
- Textos: "le faltan troncos" (era "le falta"), "comida para un día" (era "unos 1 días") y "1 chico, 1 anciano"
  en las cuentas (`Ledger.people_text`).

Quedan para investigar, sin tocar: por qué se pudrió el pescado fresco mientras se comía la reserva (lo más probable:
la pila a 85 m con el aire bajo 8 °C, cuando cada uno come solo de lo cercano), dos leñadores fijados que el granero
se llevó igual, la pila del pescador "llena (25)" con tope 24 y la temperatura de la primera hora (15° → 5°).
Pruebas: 1301 de 1301; sondas puestos, cuentas, giro_iman, obra_bosque, granero, pesca y fichas, todas bien; un
revisor independiente no encontró errores.

## Lo que sigue

- **La auditoría estructura por estructura** (pedido del usuario, 6-dic): que cada una funcione sola y con las ligadas (el almacén y el granero, siempre). El cazador: bien puesto ya caza y produce (5.38); con la cabaña lejos de la comida todavía caza poco, y eso espera decisiones del usuario (la zona sola sobre el manchón, el aviso de cabaña lejos, la carne que se pudre). Después sigue la leña: leñador, leñera y aserradero. Sin emular años: solo pruebas, sondas y fotos; al final, una emulación de todo junto.
0. **La noche del 4 al 5 de diciembre** (pedido del usuario), lo que queda del paso 12 (`docs/ALDEANOS.md` 5.21):
   - 12a, 12b y 12c, hechos (5222869); 12d, la curandera, hecho (ee75085);
   - después, en este orden: el jabalí (los "cerdos agresivos" del pedido y más pieles), la campana, la curtiduría y el abrigo; la enfermedad, aparte;
   - medir el año con `caza=1` y con la máquina quieta, y correr el lote completo sobre 5222869;
   - el 8d del mercado, con una medición que sirva;
   - reproducir con la máquina quieta las fallas de reglas vigiladas de la medición del mercado (hambre con raciones en las pilas, sed con el pozo a mano).
1. **Pulir la cosecha en una sesión aparte** (propuesto al usuario el 4 de diciembre): gráficos, modelos, funcionalidad y bugs de la granja y los campos, en su propia rama.
2. **La logística (paso 10) y la vida (paso 11.5)**, decididos con el usuario el 4 de diciembre (`docs/ALDEANOS.md`, 5.13 y 5.14): bueyes con guía como Manor Lords, la carretilla del depósito, el mercado con repartidores como Farthest Frontier y metas por edificio; nacimientos y gente que llega por mar, parejas al haber casa, edades como Farthest Frontier, cementerio, funeral y luto. Las referencias, pedidas (`docs/referencias/prompt_10_11.5.md`).
3. ~~**El primer invierno, la comida**~~: decidido y hecho el 5-dic ("como Farthest Frontier normal").
4. **Arte nuevo, todo en el estilo de `docs/referencias/`** (pedido del 1 de diciembre): personas, niños, ancianos, animales de granja y salvajes, vegetación, terreno y props. Las casas se conservan y se pulen. Ver `.claude/memoria/arte-nuevo.md`. El primer intento de gráficos sigue en `_pendiente_graficos/`.
5. Recompilar la GDExtension (traer godot-cpp) para cerrar lo que es C++: eficiencia por habilidad y estados que no cuentan como trabajo.
6. El nombre del proyecto en `project.godot` sigue siendo "Medieval Village 3D". Cambiarlo mueve la carpeta `user://` (partidas y ajustes), así que va con `config/use_custom_user_dir` y una migración.
