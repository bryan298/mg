# La siembra y la cosecha: análisis y diseño (3 de diciembre de 2026, noche)

El usuario pidió analizar cómo lo hacen Manor Lords (ML) y Farthest Frontier (FF) antes de hacerlo ("aquí sí hay que hacer análisis, investigar cómo lo hacen") y, al irse a dormir, que avance y decida solo ("autoconfírmate"). Abajo, primero **lo que se decidió y por qué**; después, la **investigación completa** con sus fuentes.

## 1. Lo que se decidió para Salmar

La lectura de fondo: **ML tiene la mejor forma de jugarlo** (campos a mano, la granja con su gente, el calendario por estación, la línea de tiempo del campo) y **FF tiene el mejor suelo** (fertilidad por celda que se gasta y se repone, tolerancias de cada cultivo a la helada y la sequía, el rinde "previsto / base" con su porqué). Lo que más critican los jugadores de los dos es lo que hay que evitar: en ML, campos grandes que nunca se terminan y cosechas que se borraban sin aviso; en FF, la sobrecarga de números y las enfermedades que no se ven venir ni se pueden tratar; en los dos, **mover a mano a los granjeros en cada estación**.

| # | Decisión | Por qué |
|---|---|---|
| 1 | **El campo es un rectángulo que se arrastra y se gira** (mínimo 3 × 3 celdas de 4 m, máximo 10 × 10) | Legible, fácil de promediar y de dibujar en low poly (FF); se gira libre porque el mapa no es de grilla (ML). El GDD pide "campos trazados a mano". |
| 2 | **La granja** es el puesto: un edificio con cupo que se llena solo (como el leñador) y un **área de trabajo** que cubre todos los campos que caen adentro, atendidos por prioridad | Junta lo mejor de ML (la granja con su gente y su área) sin su atadura (familias movidas a mano). |
| 3 | **El cupo automático sigue a la estación**: alto en siembra y cosecha, bajo en invierno (solo la trilla) | Resuelve la queja más repetida de los dos juegos sin pedirle nada al jugador. Lo que fije el jugador a mano no se toca (decisión C). |
| 4 | **Cultivos de primavera y de invierno** (ML): las tareas van en su estación | Con 4 estaciones de 7 días se lee solo: primavera arar y sembrar, verano crecer, otoño cosechar y sembrar el trigo, invierno trillar. |
| 5 | **Un cultivo por campo por año**; la rotación es el plan del campo, siempre activa, con una plantilla buena puesta de entrada | Con estaciones de 7 días dos cultivos seguidos quedan sin margen; ML aprendió que una rotación opcional sin contra no es una decisión. **El trigo que sigue a un cultivo de primavera se siembra ese mismo otoño** y es la cosecha del año que viene (H16-04, decisión del usuario del 10-dic). |
| 6 | **Nada se borra en silencio**: lo maduro espera una **gracia** y después pierde rinde de a poco; al llegar el invierno, lo de primavera sin cosechar se pierde, con aviso antes | El peor error de ML según sus propios desarrolladores fue la cosecha que desaparecía al rotar. |
| 7 | **El suelo**: el mapa de fertilidad que ya existe (SoilPlanner) es el **techo**; cada celda tiene su fertilidad viva que **baja con cada cosecha**, **sube en barbecho y con legumbres**, **nunca pasa el techo** y **persiste aunque se borre el campo** | El techo es la idea de ML; la celda que se gasta y se repone, y que no se hace trampa borrando, es FF. |
| 8 | **Una sola fertilidad**, y la razón para rotar es el **cansancio**: repetir el mismo cultivo en el mismo campo rinde menos | La fertilidad por tipo de ML confunde (las guías se contradicen); las 16 enfermedades de FF frustran. El cansancio enseña lo mismo y se ve venir. |
| 9 | **La sal y el agua** del mapa también cuentan: la sal de la costa ya baja la fertilidad del mapa; el agua de abajo da resistencia a la sequía | Ninguno de los dos juegos lo tiene; Salmar ya tiene esas capas. |
| 10 | **Sin malezas, sin piedras aparte**: las rocas son las que ya hay en el mapa y se cosechan antes (como cualquier obra) | Las malezas recurrentes de FF confunden; despedrar ya existe. |
| 11 | **Cuatro cultivos, cada uno con su papel**: **trigo** (de invierno; base del granero; hay que trillarlo), **nabo** (raíz rápida, aguanta la helada, salva el primer año), **habas** (legumbre: comida que repone el suelo; sensible a la helada), **lino** (no es comida: cuerda y redes para la pesca, más adelante) | 4 a 6 con un papel claro (ML), con 3 o 4 números legibles cada uno (FF). |
| 12 | **Hay semillas** (el GDD: en el naufragio se elige salvar la caja de herramientas, la de comida o la de **semillas**). Las primeras vienen del naufragio; la granja **aparta semilla de cada cosecha** antes de mandar el resto a las pilas; sin semilla de un cultivo no se siembra | Da tensión al primer año (comerse la semilla o guardarla) y le da sentido a la caja del naufragio. Ninguno de los dos juegos lo tiene. |
| 13 | **La trilla** (solo el trigo): las gavillas quedan apiladas al borde del campo, expuestas a la lluvia (se pudren rápido); los peones las llevan a la granja y ahí, en invierno, se trillan: el grano dura mucho | Le da trabajo real al invierno (ML) y una razón visible para trillar. El molino y la panadería del GDD vienen después; mientras, el grano se come cocido en casa. |
| 14 | **El clima** pega por cultivo: helada y sequía con su tolerancia (FF), la sequía **reduce** el rinde y no lo borra (ML), la lluvia daña lo cosechado expuesto | Conecta con el clima que ya existe; el panel muestra la tolerancia antes de sembrar. |
| 15 | **Sin bueyes ni animales que coman campos por ahora** | Los bueyes de ML fueron una fuente crónica de errores; vienen con el ganado (después). |
| 16 | **El panel del campo** lleva la **línea de tiempo** del año (ML, adaptada a 28 días) y el **rinde previsto con su porqué** (FF: fertilidad, cansancio, sequía, falta de gente); al colocar, la fertilidad del lugar y el **trabajo contra el cupo** ("con 2 labradores no llegan a cosechar esto en otoño") | La trampa número uno de ML (el campo grande que no se termina) no se avisaba en ninguna parte. |

**Las duraciones**, llevadas de FF a un año de 28 días (7 por estación; regla de tres, para calibrar con la partida emulada):
- **Nabo:** se siembra en primavera, madura en 6 días; aguanta la helada.
- **Habas:** primavera, 8 días; la helada les pega (−80 %); reponen el suelo.
- **Lino:** primavera, 9 días; no es comida.
- **Trigo:** se siembra en otoño, pasa el invierno dormido y madura a los 10 días de crecer (en verano del año siguiente); la helada le pega poco (−20 %); hay que trillarlo.

**Calibrado con la partida emulada de un año (4-dic):** los rindes del primer diseño (nabo 4, habas 3, trigo 2,5 por celda) daban 57 raciones al año con dos campos chicos y el clima pegaba entero cada día; quedaron nabo 6, habas 4,5, trigo 4 gavillas (8 de grano), lino 3, semilla 0,15 por celda (trigo 0,2) y el clima saca por día CLIMATE_HIT (0,15) de su tolerancia. Con tres campos de 7 × 7 y una estrategia razonable dan ~320 por año y nadie pasa hambre (el invierno lo frenan la madera y la leña: ver el devlog).

**El orden de trabajo** (una cosa por vez, terminada y verificada):
1. **La lógica pura** (sin escena): el catálogo de cultivos, el calendario, la fertilidad de cada celda, el cansancio y el rinde. Pruebas GUT.
2. **Los campos y la granja en la simulación**: arar, sembrar, crecer, cosechar, las gavillas, la semilla apartada, la trilla, el cupo por estación. Pruebas GUT con el bucle entero.
3. **El arte y la interfaz**, con la imagen de referencias del usuario (`docs/referencias/prompt_siembra.md`): la granja, el campo en cada etapa y cada cultivo, la herramienta de trazar, el panel con la línea de tiempo. Sondas con fotos.
4. **La partida emulada** sembrando y cosechando un año entero: ¿se pasa el primer invierno?

---

## 2. La investigación

La hizo un agente con búsquedas web el 3-dic-2026 (las versiones vigentes: ML 0.8.117 del 31-oct-2026, que rehízo la agricultura; FF 1.1.0 de abril de 2026). **[Fuente]** es lo leído en la página citada; **[Deducción]**, razonamiento; **[No encontrado]**, buscado sin resultado. La wiki oficial de ML y Reddit no se pudieron abrir: las críticas salen de los foros de Steam y de Crate.

### 2.1 Manor Lords

**Cómo se pone un campo.** Se dibuja libre, en cualquier parte, moviendo las esquinas; el área en *morgen* [Fuente: wiki oficial (fragmentos), IndieDB]. Hace falta una **Granja** (3 de madera; el campo no cuesta nada) [Fuente: Escapist]: ahí viven los puestos (familias, hasta 8), se trilla, se guarda y van los bueyes. No se encontró un tope de campos por granja; los jugadores limitan con el área de trabajo [Fuente: Steam]. La receta de la comunidad: **campos chicos (0,4–0,5 morgen)**, porque los grandes no se terminan a tiempo [Fuente: Steam].

**El ciclo.** Arar, sembrar, crecer, cosechar y, para trigo y centeno, trillar en la granja [Fuente]. Desde 0.8.110/0.8.117: cultivos de invierno (trigo, centeno; se pueden sembrar en primavera con menos rinde) y de primavera (lino, cebada, avena); cada tarea en sus meses; abonar barbechos en verano; rotación en otoño; el cultivo crece sobre todo al final [Fuente: notas 0.8.110 y 0.8.117]. **Antes de 0.8.110 la cosecha no levantada se borraba al rotar**: los propios desarrolladores lo nombraron como el problema principal; ahora lo no cosechado en octubre "will begin to slowly die and lose their yield" y la pantalla lo pinta en rojo [Fuente]. Lo no sembrado al 100 % antes del invierno muere [Fuente: wiki, fragmento]. No hay helada que mate lo sembrado [No encontrado].

**El suelo.** Fertilidad por tipo de cultivo (trigo, cebada —que comparte con la avena—, lino, centeno), con capas en el mapa [Fuente]. **La fertilidad natural es el techo**: barbecho y pasto no la superan [Fuente: guías y jugadores]. Cultivar gasta la de ese tipo; repetir la hunde; a 0 no se puede sembrar [Fuente: Gamer Guides]. Se recupera con barbecho (más lento desde 0.8.117), mientras crece otro tipo, con ovejas en el barbecho y, desde 0.8.117, con **estiércol vuelto abono en el estercolero, lo único que levanta el techo, por poco más de 2 años** [Fuente]. Cada región tiene fortalezas al azar ("Rich Fertility"); el desarrollador sospecha que muchos creen que "farming sucks" porque no entienden que hay regiones malas para cultivar [Fuente: GamesRadar, titular]. No hay piedras ni malezas [No encontrado].

**Los cultivos.** Trigo y centeno (pan, por trilla, molino y horno), cebada (cerveza), avena (se come, pero la dejan para el final; forraje), lino (ropa). Verduras y frutas van en huertas y huertos, no en campos [Fuente].

**Rotación.** Tres "años" en el panel (p. ej. trigo → cebada → barbecho); **obligatoria desde 0.8.117** porque "not using it didn't have any benefits" [Fuente].

**El trabajo.** Familias asignadas a mano a cada granja (cada una rinde para ~0,6–1 morgen por año, según jugadores). Bueyes con el desarrollo Heavy Plough y un guía; fueron una fuente crónica de errores (araban en invierno, no respetaban prioridades) y en campos grandes a veces rinden menos que las familias [Fuente]. Controles: prioridad, "force early harvest", prioridad de trilla, área de trabajo [Fuente]. **En invierno no hay trabajo de campo y la recomendación unánime es reasignar a mano las familias cada estación** [Fuente: Steam].

**La cosecha.** Gavillas en el almacén del campo o la granja; trilla; granero o molino; pan. Lo que queda a la intemperie se daña con lluvia y nieve [Fuente].

**Riesgos.** Sequía de verano (desde dic-2025 reduce el rinde en vez de dejarlo en cero) y lluvia o nieve sobre lo cosechado [Fuente]. No se encontraron enfermedades ni plagas [No encontrado].

**Interfaz.** Capa de fertilidad por cultivo; panel con desplegable de cultivo y su %, la rotación, **una línea de tiempo de los próximos 12 meses** (0.8.110), rinde previsto y días a la cosecha; indicadores flotantes en rojo si se muere [Fuente].

**Críticas.** El calendario (cosechar uno y ponerse a arar en vez de cosechar el siguiente; cosechas que desaparecían), "insanely inefficient" (arado lento, bueyes que vuelven sin arar), **la trampa del campo grande**, mover familias cada estación, fertilidad al azar e implacable, opciones sin sentido (la rotación opcional), confusión con la fertilidad del centeno [Fuente: Steam, Beebom]. **Elogios:** campos libres que siguen el terreno, la integración con regiones y cadenas, y el rediseño de 2026 que apunta justo a las críticas.

### 2.2 Farthest Frontier

**Cómo se pone un campo.** Un rectángulo de 5 × 5 a 12 × 12 casillas (de 5 × 5 m), agrandable desde su panel; al colocarlo muestra tamaño, fertilidad y suelo [Fuente: guía oficial, wiki]. **No hace falta edificio**: el campo es el puesto (1 a 7 granjeros según el área). El costo es **trabajo**: despejar piedras y árboles y labrar (5 × 5 = 1152; 12 × 12 = 6864); en terreno difícil "can take years" [Fuente: wiki, Journey Log #03].

**El ciclo.** Año agrícola de abril a diciembre; el invierno, tierra helada. Cada cultivo: siembra (10 días) + maduración (41 a 128) + ventana de cosecha (30). Varios cultivos por año si caben. Lo no cosechado pasa a "late harvest" con **10 días de gracia** y después se pudre. **La helada** se revisa cada mes no estival y mata una parte de cada campo según la tolerancia del cultivo; el **calor** sobre 32 °C, igual; la **sequía** sale del clima [Fuente: wiki, tablas 1.1.0].

**El suelo** (el más rico de los dos). **EFF** fijo por lugar que multiplica lo que sube la fertilidad; **fertilidad por casilla** en puntos, que **persiste aunque se borre el campo**; sube con compost (+6 %), trébol (+3), arvejas y frijoles (+1) y pastoreo; baja de −1 a −8 por siembra; la meta es llevarla a más de 95 % y mantenerla neutra. **Malezas** que crecen solas y piden mantenimiento; **pedregosidad** que solo baja con mantenimiento y no vuelve; **mezcla arcilla/arena** (±10 %, "so cheap", casi no decide) [Fuente: wiki].

**Los cultivos** (12; rinde por casilla a 100 %, fertilidad, días, pérdida por helada / calor / sequía): arveja 6 legumbre +1, 10+51+30, 0/75/50 %; frijol 8 legumbre +1, 10+85+30, 80/0/30 %; nabo 5 raíz −3, 10+41+30, 0/35/40 %; zanahoria 8 raíz −3; repollo 14 hojas −4; puerro 17 hojas −6; alforfón 6 grano −1; centeno 14 grano −6, inmune a todo el clima; trigo 16 grano −8, 10+118+30, 20/0/40 %; heno 8; lino 6 fibra −5; trébol (no rinde nada, +3) [Fuente: wiki 1.1.0, Bloxodes].

**Rotación.** Tres filas, una por año, con varios cultivos cada una; separar los cultivos que comparten enfermedad; escalonar campos (ABC, BCA, CAB) para emparejar el trabajo; "rotación de preparación" con mantenimiento y trébol en tierra pobre [Fuente].

**El trabajo.** Granjeros contratados por campo pero que **se ayudan entre campos**; más ventanas superpuestas piden más gente; sin arados ni bueyes; **en invierno quedan ociosos** y hay que despedirlos y recontratarlos a mano [Fuente: wiki, foro de Crate].

**La cosecha.** Primero en dos casillas de esquina del campo; después al Root Cellar (el almacén principal; barriles +50 % de vida) o al granero; el grano al molino y la panadería [Fuente].

**Riesgos.** Helada, calor y sequía por cultivo; **16 enfermedades** con meses activos, que se acumulan en el suelo y se contagian (la roya hasta 300 m) y pueden quitar hasta 90 % del rinde; "very little can be done to save the harvest"; ciervos, ganado y (DLC de 2026) marmotas que se comen los campos [Fuente].

**Interfaz.** Capa de fertilidad (F); panel con trabajadores, las 3 filas de rotación con la barra del año, íconos de enfermedad, barras de fertilidad y malezas, pedregosidad, EFF, **rinde "previsto / base"**, lo almacenado y los rindes anteriores; ficha de cada cultivo con sus tolerancias [Fuente].

**Críticas.** Abruma ("complex tables and sheets can be a turn-off"); números sin sentido (el trébol con "+25" de pedregosidad); las enfermedades no se tratan y sus íconos se esconden; el tedio de manejar 72 campos; el rinde impredecible; granjeros ociosos en invierno [Fuente: GamePressure, Steam, foro de Crate]. **Elogios:** "Most Detailed Farming System Ever"; la rotación de tres hojas realista; legumbres y trébol que se entienden rápido; el campo como inversión que se planifica [Fuente].

### 2.3 Comparación

| Aspecto | Manor Lords (0.8.117) | Farthest Frontier (1.x) |
|---|---|---|
| Forma del campo | Polígono libre | Rectángulo 5×5 a 12×12 |
| Edificio | Granja (hasta 8 familias), trilla, bueyes | Ninguno: el campo es el puesto |
| Costo de abrir | Gratis; el costo es arar | Mucho trabajo (despejar y labrar) |
| Calendario | Cultivos de invierno y de primavera; tareas en su mes | Abril–diciembre; varios cultivos por año |
| Si se llega tarde | Muere de a poco desde octubre | 10 días de gracia y se pudre |
| Helada | No mata lo sembrado | Mata según la tolerancia |
| Fertilidad | Por tipo; el mapa es el techo | Por casilla; EFF multiplica las subas |
| Otros estados del suelo | Ninguno | Malezas, piedras, mezcla |
| Cultivos | 5 con su cadena | 12 con su ficha |
| Rotación | 3 años, obligatoria | 3 filas con reglas contra enfermedades |
| Trabajo | Familias por granja, a mano | Pozo de granjeros con cupo |
| Invierno | Solo trillar; reasignar a mano | Ociosos; despedir y recontratar |
| Riesgos | Sequía; lluvia sobre lo cosechado | Clima, 16 enfermedades, animales |
| Panel | Línea de tiempo; rinde previsto | Muchas barras; rinde "previsto / base" |
| Crítica central | Tiempos y bueyes; campos grandes | Abruma; enfermedades sin remedio |

### 2.4 Fuentes

**Manor Lords:** [notas 0.8.117](https://patchbot.io/games/manor-lords/articles/2039-version-08117-gets-promoted-to-the-default-branch) · [beta 0.8.110](https://patchbot.io/games/manor-lords/articles/1567-new-beta-version-is-available-for-testing-08110) · [Major Update #8](https://patchbot.io/games/manor-lords/articles/1255-major-update-8-wide-valley-cows-cider-advanced-construction-more) · [GameLeap 0.8.117](https://www.gameleap.com/articles/manor-lords-0-8-117-patch-notes-all-changes) · [Simulation Daily 0.8.110](https://simulationdaily.com/news/manor-lords-0-8-110-beta/) · [Gamer Guides, fertilidad](https://gamerguides.com/manor-lords/guide/resources/farming/farming-fertility-explained) · [Gamer Guides, rotación](https://gamerguides.com/manor-lords/guide/resources/farming/crop-rotation-explained) · [Escapist](https://www.escapistmagazine.com/manor-lords-farming-guide-all-crops-how-to-farm/) · [Charlie Intel](https://charlieintel.com/games/manor-lords-farming-explained-fertility-rotation-crops-321818) · [Switchblade, clima](https://www.switchbladegaming.com/manor-lords/seasons-weather-guide/) · Steam: [cultivos sin cosechar](https://steamcommunity.com/app/1363080/discussions/0/4358998287107725060), [rotación](https://steamcommunity.com/app/1363080/discussions/0/4342111082253191790), [ineficiencia](https://steamcommunity.com/app/1363080/discussions/0/4358998116398390730) · [GamesRadar](https://www.gamesradar.com/games/city-builder/manor-lords-dev-suspects-players-think-farming-sucks-because-of-other-city-builders-and-isnt-sure-players-actually-understand-each-region-has-its-strengths) · [Beebom](https://beebom.com/manor-lords-needs-these-changes)

**Farthest Frontier:** [guía oficial](https://www.farthestfrontier.com/guide/gameplay/farming) · [wiki, Farming](https://farthestfrontier.wiki/wiki/Farming) · [wiki, Crop Field](https://farthestfrontier.wiki/wiki/Crop_Field) · [wiki, Root Cellar](https://farthestfrontier.wiki/wiki/Root_Cellar) · [Journey Log #03](https://forums.crateentertainment.com/t/journey-log-03-harvest-time/114563) · foro de Crate: [enfermedades](https://forums.crateentertainment.com/t/how-to-deal-with-crop-diseases/159125), [granjeros ociosos](https://forums.crateentertainment.com/t/idle-farmers/115935?page=2) · [Steam, "I no longer understand farming"](https://steamcommunity.com/app/1044720/discussions/0/4355617246784427353) · [GamePressure](https://www.gamepressure.com/e.asp?ID=1977) · [Bloxodes, cultivos](https://bloxodes.com/wiki/farthest-frontier/crops)

## 3. Lo hecho en el arte y la interfaz (parte 3, 4-dic)

Con las siete referencias del usuario (`docs/referencias/fase11/siembra_*.jpg`):
- **Lo que se ve:** la granja con su obra y sus cinco pilas (J); cada campo dibujado por celda según lo que la simulación deja (`FieldsView.cell_states`: pasto, arado, sembrado, cultivo, cosechado, rastrojo, tierra, barbecho), las matas de cada cultivo en tres etapas, el clima por instancia (salud, tardío, muerto por el invierno) y por los globales (helada, nieve); los gestos del trabajo y lo que se lleva al hombro.
- **Lo que se toca:** trazar (C): rectángulos de 3 a 10 celdas en el área de una granja, sin agua, pendiente, árboles, rocas, bayas, pesca, obras ni otros campos; el panel del campo (la rotación por año, la línea del año, la fertilidad, el rinde previsto con su porqué, la prioridad, «Cosechar ya», quitar); el panel de la granja (semillas, gavillas, trazar).
- **Reglas nuevas de la simulación:** «Cosechar ya» desde el 30 % del crecimiento rinde lo que alcanzó a crecer; el año en marcha de la rotación no se cambia (sí los que siguen); el aviso de falta de semilla, una vez por cultivo y estación; una obra no va encima de un campo.
- **Medido:** doce campos a la vista, 118 FPS; un campo de 10 × 10 cuesta 4,7 ms por franja arada y 10,8 ms por franja cosechada.

## 4. Los campos de cuatro puntos, como Manor Lords (pedido del usuario, 4-dic)

**Lo que hace Manor Lords** (investigado el 4-dic): el campo se traza con cuatro puntos y puede ser cualquier figura de cuatro lados; los dos primeros puntos son el frente; los puntos se pegan a los caminos y a lo que hay al lado; no hay cuadrícula. Un jugador dice que con Alt y la rueda se curva un borde (sin confirmar en fuentes oficiales). Los campos que usa la gente son de 1 a 2 *morgen*; los largos y angostos convienen para arar con bueyes y son peores para cosechar (se camina más); la forma no da bonos: la diferencia sale de lo que se camina. Fuentes: [GameRant](https://gamerant.com/manor-lords-flexible-plots-explained/), [Steam: los puntos](https://steamcommunity.com/app/1363080/discussions/0/4355619963545535392/), [Steam: los bueyes](https://steamcommunity.com/app/1363080/discussions/0/4362376656106469543/), [Steam: el arado pesado](https://steamcommunity.com/app/1363080/discussions/0/4337608555589823873/).

**Cómo quedó en Salmar:**
- **La figura** (`FieldShape`, puro): cuatro esquinas en el orden del campo, el frente de la primera a la segunda y el resto a su lado (`canonical`). Sirve cualquier cuadrilátero convexo: no se cruzan los lados, ninguna esquina hacia adentro ni más aguda que 30°, por lo menos 8 m de ancho, ningún lado de más de 64 m (`why_bad`), y de 9 a 100 celdas.
- **Las celdas siguen siendo de 4 m**, en una grilla alineada al frente con el origen en la primera esquina: una celda es del campo si su centro cae adentro (así la cuenta sigue al área). Lo que queda de la figura en celdas que no son del campo (las puntas del borde) se dibuja con la vecina del campo más cerca (`cells_of`: "draw", la celda y su dueña): el borde se ve liso, sin escalones, y lo que se trabaja es lo que se ve. Un rectángulo viejo da las mismas celdas en el mismo orden: las partidas guardadas no cambian.
- **Los surcos corren a lo largo del frente** y el trabajo avanza fila por fila desde él (`Fields.strip_spot`, `Farming.cell_center`). El suelo de cada celda se recorta al borde solo en las celdas que corta (`partial`, calculadas una vez por campo); el terrón baja también por el lado recortado.
- **Trazar** (`FieldTool`): C o el botón de la granja. Clic, clic: el frente; con dos esquinas se ve el paralelogramo hacia el mouse; tercer y cuarto clic cierran la figura. Con las cuatro, las esquinas (estacas que brillan) se arrastran, y Enter o un clic adentro lo traza; el clic derecho borra la última esquina (sin esquinas, sale). Arrastrar de entrada traza un rectángulo de esquina a esquina (R lo gira), que también se ajusta. Las esquinas se pegan a las de otros campos (3 m) y a sus bordes (2 m), para que queden juntos sin huecos; dos campos pegados borde con borde no se pisan. La ayuda dice cuántas celdas y m² y, si no se puede, por qué.
- **Se guarda** con sus cuatro esquinas ("puntos"); un campo de antes (centro, giro y celdas por lado) se carga como sus cuatro esquinas.
- **Queda para después:** los bordes curvos y rehacer un campo ya trazado.
- **Medido:** un campo de 10 × 10 cuesta 5,5 ms por franja arada (16,3 en el peor caso) y 12,4 ms por franja cosechada, contra 4,6 / 16,2 / 10,6 antes, en la misma máquina; uno torcido de 87 celdas (27 cortadas por el borde), 6,0 ms por franja arada (15,2 en el peor caso) y 18 ms por franja cosechada.
