# Una partida jugada a mano (10 de diciembre, a la noche)

Pedido del usuario: "jugá una partida vos mismo como jugador real y andá anotando cada cosa: mejoras, bugs, si los
aldeanos hacen lo que tienen que hacer". Jugada con el mouse y el teclado sobre la ventana del juego (Godot, modo
debug, sonido apagado), mirando la pantalla como un jugador. Lo que se anota: lo que se vio, cuándo (día y hora del
juego) y qué haría con eso.

Marcas: **[BUG]** algo que funciona mal · **[MEJORA]** algo que funciona pero se puede hacer mejor ·
**[BIEN]** algo que anda como debe · **[DUDA]** no está claro si es error o diseño.

## Resumen (lo que sale de la partida)

**Cómo fue**: semilla 854084, 8 náufragos. En 22 días se hicieron:

- leñador;
- recolectora;
- dos chozas;
- leñera;
- pescador;
- casa comunal;
- granero, con una tercera choza junto al pescador.

La comida no alcanzó. El día 3 del primer invierno murieron de hambre Teresa, Teodric, Aldonza e Ilda, en tres horas.
Quedan 4. Entre verano y otoño se pescaron más de 50 pescados, y más de 30 se pudrieron en la pila de la choza.

Parte de eso fue culpa mía como jugador:

- puse al pescador lejos aunque el juego avisó "LEJOS";
- el granero llegó tarde;
- dejé a los leñadores parados sin moverlos.

**Errores confirmados en el código**:

- **El aviso "Ilda, Teodric vuelven a peón" sale para gente que pasó a otro puesto.**
  - Jobs.assign devuelve dos cambios por persona: la saca del leñador (→ −1) y la pone en el granero.
  - main.gd:1076 (`_on_jobs_changed`) anota el primero en `back`.
  - Arreglo: no anotar en `back` a quien está en `started`.
- **"El granero no tiene despenseros… Sumá gente con el"**: el final ("+.", storage.gd:267) no se ve en el historial.
- **La ayuda de construir se corta en el borde derecho**, justo en la advertencia: "LEJOS: a 71 m de donde vive la ge".
- **Textos**:
  - "le falta troncos" y "le falta piedras" → "le faltan";
  - "unos 1 días" → "un día";
  - "1 chicos, 1 ancianos" → "1 chico, 1 anciano".

**Para investigar** (los vi, pero no los confirmé en el código):

1. **Comen la reserva y dejan pudrir el pescado fresco.**
   - Día 1 de otoño: 13 pescados hechos, 1 comido, 7 podridos, mientras se terminaban el pan, el queso y el pescado
     seco.
   - No es la variedad: `preferred_food` lo habría elegido.
   - Lo más probable es la distancia (85 m) con el aire bajo 8 °C, cuando cada uno come solo de las pilas cerca
     (`near_foods`).
   - Es lo que más pesó en la partida. Confirmarlo con una sonda antes de tocar nada.
2. **El granero se llevó a dos leñadores que yo había fijado con el "+" de Oficios.**
   - Un cupo fijado no lo toca nadie, según el código.
   - O fue un clic mío o algo lo pisa.
3. **La choza del pescador "llena (25 pescados)"** con una pila de 24.
4. **La temperatura de la primera hora**: 15° a las 08:01 y 5° a las 09:07. ¿Es el valor por defecto de `air_c`?
5. **Mover la zona lejos hizo desaparecer el círculo** en vez de ponerlo rojo. No lo reproduje.

**Mejoras que no tocan decisiones del jugador**:

- **El hambre avisa tarde.**
  - El ánimo siguió en "Contento" con comida para 0 días.
  - Entre "se acabó la comida" y la primera muerte pasaron cuatro días sin un aviso por persona.
- **Las obras no dicen por qué esperan.**
  - El pescador estuvo tres días en 0 mientras la casa comunal, puesta después, se llevaba la madera.
  - El aviso "no avanza" podría decir adónde va el material y nombrar la prioridad alta.
- **Los puestos cambian sin que se vea.**
  - Un "+" en la recolectora sacó a la leñadora y a la hachera, por la regla de dejar 2 peones.
  - La regla está bien. Lo que falta es que se vea antes.
- **Los avisos de una obra no traen "ver »"**, y encontrar un edificio de noche cuesta. Falta una lista de edificios
  con "ir".
- **Hay piedras y troncos de adorno** que se ven igual que los cosechables.
- **"El pozo del campamento no cuenta" no se dice**: la casa comunal pide "✗ Un pozo" con uno a diez metros.

**Cosas que vi pero que son decisiones del jugador** (la regla del 7-dic: no facilitar el juego). Las dejo anotadas,
no propuestas:

- leñador, recolectora y leñera se quedaron sin nada en su zona el día que se terminaron, y mover la zona sí muestra
  qué entra;
- "mucha pendiente" en casi toda la ladera junto al bosque;
- el pescador que no sale con helada aunque haya hambre;
- quien espera en su puesto no ayuda como peón fuera del invierno (`winter_helper`, a propósito, como Manor Lords).

**¿Hacen los aldeanos lo que tienen que hacer?** Sí, en casi todo:

- talan lo marcado, también de noche;
- llevan la madera a las obras y construyen;
- pescan, juntan bayas y se mudan cerca del trabajo;
- cada ficha dice qué hace la persona y por qué, con puntajes.

Lo raro fue qué comieron (el punto 1 de lo que hay que investigar).

**Lo que anda muy bien**:

- La ficha nueva con su escena.
- Los avisos con "ver »" y el historial.
- Las cuentas por estación.
- Oficios.
- La ficha de la casa comunal, con lo que falta para el siguiente nivel.
- La carta de la persona.
- El otoño rojo, el invierno con nieve y la lluvia.

## El arranque

- **Semilla 854084**, al azar. Día 1 de primavera, 8 sobrevivientes (7 adultos y Nerea, de 9 años), 255 raciones
  (14 días), madera, piedra, tablones y lo cuarto en 0. El invierno llega en 21 días.
- **[BUG?] La temperatura de la primera hora.** A las 08:01 la barra decía 15° "templado" y a las 09:07, 5° "fresco":
  a la mañana no puede bajar 10°. Parece el valor por defecto (`PeopleSim.air_c = 15`) antes del primer cálculo del clima.
- **[MEJORA] La ventana arranca chica** (800 × 480 en una pantalla de 1372 × 887): con la ficha y la barra de arriba,
  la escena casi no se ve. Arrancar maximizada o recordar el tamaño.
- **[BIEN] La cámara en pausa:** W/A/S/D mueven la cámara con el juego en pausa.
- **[MEJORA] W mueve la cámara muy rápido:** un segundo de tecla son unos 100 m (del campamento al lago). Para mirar
  cerca, cuesta.
- **[MEJORA] El cartelito de "Gente (F2)" queda pegado** arriba a la derecha mientras la lista está abierta.
- **[MEJORA] La lista de la gente no dice qué está haciendo cada uno**: solo edad, puesto y casa. La carta sí lo dice
  ("Ahora: come queso", con el porqué); en la lista ayudaría una palabra ("come", "acarrea", "duerme").
- **[BIEN] La carta de la persona** es muy clara: cada necesidad con su barra y su palabra, qué le suma y qué le resta
  al ánimo, qué hace ahora y por qué (con los puntajes), qué lleva y qué comió.
- **[MEJORA] La carta de la persona tiene el estilo viejo** (los botones "Seguir" y "×" grises y planos): no casa con la
  ficha nueva de los edificios (el kit de Gemini).
- **[DUDA] El primer día se pasa sin que nadie haga nada útil**: a las 18:36 los 8 estaban parados en el campamento.
  Es lógico (no hay obras), pero un jugador nuevo no sabe por dónde empezar: no hay ninguna pista de "construí un
  leñador / una recolectora".

## Días 1 a 3: la primera madera, las primeras casas

- **[MEJORA] Para empezar hay que adivinar que se marcan árboles.** Todo cuesta madera y se arranca con 0. La salida
  es "Cosechar (H)" y marcar árboles, pero nada lo sugiere. Un aviso el día 1 ("Marcá árboles con H para tener
  madera") o unos troncos de arranque en el campamento lo resolverían.
- **[BIEN] Cosechar (H):** la ayuda arriba ("arrastrá sobre árboles, rocas o matas de bayas · Mayús desmarca · clic
  derecho sale · 20 marcadas") es clara; los medallones verdes se ven bien y el aviso confirma "Marcadas para cosechar 20".
- **[BIEN] Los peones talan de noche** (03:34 del día 2: ya había 2 de madera), como se decidió (la noche es solo luz).
- **[BIEN] Poner una obra:** la ayuda dice lo que pide, cómo girarla y por qué no se puede ("NO: mucha pendiente"); al
  ponerla, el aviso dice "Los peones le van a llevar 5 troncos".
- **[MEJORA] "Mucha pendiente" en casi toda la ladera junto al bosque.** El leñador tuvo que ir bastante más abajo, lejos
  de los árboles. Con el fantasma rojo no se ve dónde sí se puede; ayudaría pintar el suelo apto o correr la obra sola
  al lugar plano más cerca.
- **[MEJORA] La recolectora no dice cuántas matas tiene en su zona** mientras se la pone (la del pescador sí avisa "lejos
  del agua"). Desde cerca, la zona cubre toda la vista y solo se ven los medallones de lo que hay; un "8 matas de
  bayas en su zona" en la ayuda ayudaría a elegir el lugar.
- **[DUDA] La rueda del mouse:** con la herramienta de control (que manda el desplazamiento continuo, como un trackpad)
  la cámara no acerca ni aleja; el juego solo atiende `MOUSE_BUTTON_WHEEL`. Con un mouse anda, pero con el trackpad de
  una Mac (gestos de desplazar y pellizcar: `InputEventPanGesture` / `InputEventMagnifyGesture`) probablemente no. Probarlo.
- **[BIEN] La lluvia** del día 2 a la mañana se ve fuerte y la gente sigue trabajando; a las 11:18 ya habían llevado la
  madera a las obras.
- **[BIEN] El aviso "4 personas duermen al raso, sin casa. Hacé otra choza."** cuando terminó la primera choza.
- **[BIEN] Día 3, 17:35:** las dos chozas terminadas, las mantas del campamento ya no están y el ánimo pasó a "Contento".
- **[MEJORA] La ficha de una obra todavía tiene piezas del estilo viejo:** la barra de avance (una franja negra lisa),
  la casilla de "Prioridad alta" y el botón rojo de cancelar. El kit de Gemini trae la barra, la casilla y el sello.
- **[MEJORA] A 5x, entre un clic y otro pasan horas de juego:** sin pausa automática al abrir el menú de construir o una
  ficha, se pierde medio día eligiendo dónde poner una obra. Manor Lords y Farthest Frontier dejan construir en pausa,
  que acá funciona, pero el jugador tiene que acordarse de pausar.
- **[DUDA] La comida no baja:** 212 raciones el día 3 a las 08:32 y 212 a las 17:35. Puede ser que coman de lo que
  juntan o de las despensas; mirarlo.

## Días 4 a 6: el leñador mal puesto, la recolectora sin matas, el pescador lejos

- **[BUG/MEJORA] El leñador se queda sin árboles al día siguiente de terminarse** (día 4, 07:00: "no tiene más árboles
  en su zona"). Lo tuve que poner lejos del bosque porque junto a él todo daba "mucha pendiente", y "Mover la zona" no
  llega al bosque: dos leñadores parados. Lo que lo evitaría:
  - que la ayuda al ponerlo diga cuántos árboles tiene en su zona ("12 árboles en su zona");
  - o que el fantasma avise "su zona no tiene árboles" antes del clic, como "LEJOS" para el pescador.
- **[DUDA] Mover la zona lejos hizo desaparecer el círculo**, en vez de ponerlo rojo como dice el código
  (site_card.gd:838, "roja si se pasa de lejos"). No lo reproduje: puede que el puntero no tocara el suelo
  (`_ground` da INF y la zona vuelve a su lugar, tapado por la ficha) o que el rojo no se vea. Probarlo con una sonda.
- **[MEJORA] Para elegir un edificio hay que tocar su base**: un clic en el techo de la cabaña del leñador no la abrió.
- **[BIEN] La ficha nueva en el juego**: la escena del leñador y de la recolectora, los arcos de la cabaña a cada
  trabajador, "1/24" de la pila, "En su pila: 10 de 24 puñados de bayas · se pudre uno por día".
- **[MEJORA] La recolectora también se queda sin nada en su zona al terminarse** (día 6, 07:40): en esta isla hay pocas
  matas cerca del campamento (juntó 8 puñados en la estación). Mismo arreglo: que diga al ponerla cuánto hay en su zona.
- **[BUG] La ayuda de construir se corta en el borde derecho de la pantalla:** "…clic derecho sale · LEJOS: a 71 m de
  donde vive la ge". La advertencia, que es lo importante, va al final y es lo que no se lee. Ponerla primero, partirla
  en dos renglones o achicar la parte de los controles.
- **[BIEN] El historial de avisos** (botón Avisos): cada aviso con su día y hora, en orden; el de "LEJOS" completo
  ("…poné una choza al lado, el que trabaja lejos se muda solo…"), y "ver »" lleva la cámara al lugar.
- **[DUDA] Con 8 personas y 5 puestos, quedan pocos peones para construir.** La recolectora estuvo dos días con 0 de 3
  troncos esperando que la madera pasara primero por las chozas y el leñador. No es un error, pero el jugador nuevo no
  ve por qué una obra no avanza: la ficha dice "Juntando material" y nada más (no dice "la madera fue a otra obra" ni
  "no hay troncos en ninguna pila").
- **[MEJORA] Las cuentas: "8 personas (1 chicos, 6 adultos, 1 ancianos)"**, con el plural para uno.
- **[MEJORA] Las columnas de las cuentas son solo íconos** (martillo, carretilla, plato, pescado, fuego, bolsa), sin
  nombre: no se entiende cuál es "hecho", "llevado", "comido" o "podrido".
- **[BIEN] Las casas echan humo** de noche (tienen fuego) y la barra de arriba muestra la leña: "6 · 2 días".

## Verano, días 1 a 3: la comida baja y la madera se va a la obra equivocada

- **[BIEN] Mover la zona muestra los árboles que entran** (cada uno con su marquita verde) y al soltarla la ficha
  dice "En su zona: 38 árboles". Es justo lo que faltaba al PONER el edificio (ver la nota del leñador, arriba).
- **[MEJORA] La leñera también se quedó sin árboles el mismo día que se terminó** (día 6, 23:00). Con la recolectora y
  el leñador son tres de tres edificios de recursos que nacen sin nada en su zona. El fantasma de construir tendría
  que mostrar lo mismo que "Mover zona": los árboles/matas que le tocan y el número.
- **[ACLARADO] La leñera no se come los troncos**: tala y parte en su propia zona (decider.gd:473). La barra de
  madera en 0 desde el día 4 es porque cada tronco va derecho a una obra. La leña subió de 11 a 32 en dos días apenas
  le moví la zona al bosque.
- **[MEJORA] Las obras se sirven en el orden que no es el del jugador.** Puse el pescador a las 07:40 y la casa comunal a
  las 21:22; tres días después la casa comunal tenía 8/10 troncos y el pescador 2/4. Probablemente por distancia (la
  comunal queda en medio de la aldea). El aviso "no avanza" debería decir por qué y ofrecer el arreglo: "la madera va
  a la casa comunal · marcá PRIORIDAD ALTA". Hoy el jugador tiene que adivinarlo.
- **[MEJORA] "le falta troncos"** → "le faltan troncos".
- **[MEJORA] El aviso del pescador que no avanza no tiene "ver »"**, y la obra estaba tapada por un árbol: me costó
  tres clics encontrarla de noche. Todo aviso de una obra debería llevar "ver »".
- **[MEJORA] Un árbol grande tapa el clic de la obra que está detrás.** El rayo del clic debería atravesar árboles y
  matas cuando hay una obra o un edificio detrás.
- **[DUDA] Al sacar a los dos recolectores, uno volvió a peón y la otra fue derecho a la leñera** ("Nuevo puesto en la
  leñera: Mencía (hachera)"), que ya estaba en su tope de leña. Yo los quería de peones. El puesto automático no
  debería llenar un edificio que ya cumplió su meta, o la ficha debería dejar claro que tiene un lugar vacío que se
  llena solo.
- **[MEJORA] "Se pudrió un puñado de bayas" sale todos los días a las 00:00.** Es ruido: con una vez por estación, o
  "se pudrieron 7 esta semana", alcanza.
- **[DUDA] La recolectora sin matas sigue sumando**: "Esta estación: 8 puñados · La anterior: 8" en el día 2 de verano,
  y la pila pasó de 10 a 16 cuando la ficha decía "no queda nada en su zona". O vuelven a crecer matas y el aviso se
  adelanta, o el contador de la estación no se reinició. Revisar.
- **[BIEN] Prioridad alta** está a mano en la ficha de la obra y se ve marcada.
- **[DATO] Comida**: 205 el día 4 de primavera, 151 el día 1 de verano, 115 el día 3 de verano: unas 9–10 raciones por
  día para 8 personas, y la única fuente (bayas) se terminó. Sin el pescador, a la aldea le quedan 6 días.

## Verano, días 4 y 5: el pescador da de comer

- **[BIEN] El pescador terminado** dice lo justo: "En su zona: 3 lugares de pesca. Sus trabajadores duermen a 85 m:
  hacé una choza al lado y se mudan solos." Puse la choza al lado y le faltan los 6 troncos.
- **[BIEN] La comida dejó de caer en picada** apenas pescaron: 100 → 97 en un día, y después 91.
- **[MEJORA] "En su zona: 3 lugares de pesca" pasó a 2 al otro día** sin decir por qué (¿se agotó uno? ¿lo ocupa la
  otra persona?). Si un lugar se cansa, que lo diga ("uno descansa hasta el día X").
- **[DATO] Se le pudren unos 3 pescados por día en la pila de la choza** (8 de 24). Hasta tener secadero, ahumadero o
  algo que guarde, la pesca de verano se pierde a medias. La cabaña del cazador y casi toda la comida piden la casa
  comunal: el camino es pescador → casa comunal → lo demás, y la casa comunal pide 10 troncos y 4 piedras que compiten
  con todo lo demás.
- **[MEJORA] Las cuentas y la ficha no dan el mismo número**: la ficha del pescador decía "Esta estación: 12 pescados"
  (día 5, 05:16) y las cuentas, a las 22:30 del mismo día, "hecho 9". Las cuentas anotan al terminar cada día
  (ledger.gd: "al cambiar de día anota el día que terminó") y la ficha va en vivo. No es un error, pero el título
  debería decirlo: "Verano del año 1 · hasta ayer".
- **[DATO] Verano hasta el día 4**: bayas 16 hechas, 10 comidas y 4 podridas; madera 21 hecha y 20 a obras; leña 21
  hecha y 0.4 quemada (33 en pila); pescado 9 hecho y 3 comido.

## Verano, día 6: el "+" de un edificio vacía otro sin avisar

- **[BIEN] Las matas vuelven a crecer**: la recolectora que "no tenía nada" el día 6 de primavera tenía 3 matas con
  bayas un verano después; la llevé un poco más allá y quedó con 4.
- **[MEJORA] Poner dos recolectores sacó a la leñadora y a la hachera de sus puestos**, sin que yo lo pidiera:
  "Nuevo puesto en la choza de la recolectora: Aldonza" → "Teresa vuelve a peón" → "…Caetano" → "Ilda vuelve a
  peón", todo a las 21:18. Es la regla de jobs.gd: los edificios en automático se achican para dejar siempre 2 peones
  libres (KEEP_FREE). La regla está bien, pero el jugador no la ve: aprieta "+" en una choza y pierde a su leñadora en
  otra, a 9 días del invierno. El "+" debería avisarlo antes ("para dejar 2 peones, Ilda deja el leñador") o el
  tooltip del "+" decir a quién le saca.
- **[DATO] "Se pudrieron 5 pescados frescos y un puñado de bayas"** en un solo día (día 6, 00:00): un tercio de lo que
  pescan se pierde en la pila de la choza.
- **[DATO] Día 6 de verano, 21:18**: 81 raciones (4 días), 32 de leña (11 días), 0 madera, 0 piedra. La casa comunal
  sigue en 8/10 troncos y 3/4 piedras; la choza junto al pescador en 0/6.

## Otoño, día 1: la pesca se pudre en la choza

- **[MEJORA] Hay piedras y troncos caídos que se ven igual que los de verdad y no se pueden marcar.** Arrastré Cosechar
  sobre tres cosas (dos piedras y un tronco en el pasto): marcó una sola. Si son adorno, que no se parezcan a lo
  cosechable, o que el recuadro diga "esto no se cosecha".
- **[BUG?] "La choza del pescador está llena (25 pescados frescos)"** y su pila es de 24 (la ficha dice "N/24"). O
  la pila admite uno de más o el aviso cuenta otra cosa (¿lo que lleva el pescador en la mano?). Revisar.
- **[BIEN] El aviso de la choza llena dice qué hacer**: "no hace más hasta que se la lleven; un granero cerca la
  vacía", con "ver »".
- **[MEJORA] El "ver »" del aviso flotante se va antes de poder tocarlo**: el aviso se apagó entre la foto y el clic.
  Desde el historial (Avisos) sí lleva la cámara (lo probé con el del leñador): la duda del día 4 de primavera era eso.
- **[DATO/MEJORA] Pesca perdida**: "se pudrieron 7 pescados frescos" (día 7 de verano). Los peones no llevan el
  pescado a ninguna parte sin granero, y la ventana de Oficios lo muestra crudo: "Peones libres: 2 · Construyen ahora:
  0 · acarrean: 0" mientras se pudre la comida. ¿No deberían acercar la comida a las casas aunque no haya granero
  (una pila junto al fuego)? Si es a propósito (el granero es la decisión), el aviso del primer pescado podrido
  debería nombrar el granero, no solo el de la choza llena.
- **[BIEN] Oficios (P)** muestra cuántos peones quedan libres y deja pasar gente de un oficio a otro con + y −. Saqué un
  pescador (la pila estaba llena) y puse un segundo leñador; quedaron 2 peones libres.
- **[DATO] Día 1 de otoño, 09:30**: 82 raciones (4 días), 31 leña (11 días), 0 madera, 0 piedra. El invierno llega en
  7 días. Casa comunal 8/10 y 3/4; choza 0/6; el granero cuesta 6 troncos y 2 piedras.

## Otoño, día 2: comen la reserva y dejan pudrir el pescado

- **[DUDA, la más importante] Comen la reserva y dejan pudrir el pescado fresco.** Día 1 de otoño (cuentas): pescado
  fresco 13 hecho, **1 comido y 7 podridos**; el mismo día se comieron 8 de bayas, 5 de pan, 3 de queso, 2 de pescado
  seco y 2 manzanas —la reserva que dura—. La comida bajó de 82 a 53 en un día. **No es la variedad**: primero lo
  creí, pero `Needs.preferred_food` elige lo que menos comió y, con empate, lo que antes se pudre, así que el
  pescado fresco habría ganado si se lo hubieran ofrecido (Ilda y Teresa no lo comieron ni una vez en sus últimas
  comidas). Lo más probable es la distancia con frío: la pila del pescador estaba a ~85 m de las casas, y con el
  aire bajo 8 °C (las noches y mañanas de otoño) cada uno come solo de las pilas cerca (decider.gd:85, `near_foods`);
  con calor, lo de más de 70 m solo si se pudre. Es en parte consecuencia de dónde puse al pescador (el juego avisó
  "LEJOS") y de que el granero llegó tarde. Confirmarlo con una sonda antes de tocar nada.
- **[DATO]** "La comida para 2 días" el día 2 de otoño, con el invierno a 6 días. El jugador no tiene ninguna palanca
  para decir "coman el pescado": la única es el granero (6 troncos y 2 piedras) que lo acerca a las casas.
- **[BIEN] Los árboles se ponen amarillos en otoño** y la temperatura baja (10°, "fresco").
- **[ACLARADO] Las bayas sí dan en otoño**: el día 1 no entró ninguna, pero las cuentas del día 5 dicen 16 hechas en
  el otoño (harvest.gd:170 solo las corta en invierno).

## Otoño, días 3 y 4: sin madera, a 4 días del invierno

- **[DUDA] El aviso y la barra redondean distinto los días de comida**: el aviso de las 00:00 dijo "unos 3 días: 48
  raciones" y la barra, a las 05:47, "46 · 2 días". No fue en el mismo momento: puede ser solo el redondeo.
- **[DATO] En tres días de otoño no entró ni un tronco** (las cuentas no tienen la fila de madera). El leñador taló
  los 20 árboles de su zona en verano (21 troncos) y se quedó esperando: la ficha de Ilda dice "Ahora: espera en su
  puesto: no queda nada en su zona". Esta vez no hubo aviso (o salió y no lo vi entre los "se pudrió"). Con dos
  leñadores parados, el granero de prioridad alta sigue en 0/6.
- **[DATO, es a propósito] Quien espera en su puesto sin nada para hacer no ayuda como peón fuera del invierno**
  (decider.gd:1488, `winter_helper`: "en Manor Lords el jugador pasa esas familias a otra cosa a mano"). Dos
  leñadores pasaron tres días parados porque no los moví yo. La ficha de cada uno lo dice ("espera en su puesto: no
  queda nada en su zona"); el edificio, con el medallón de arriba, no tanto.
- **[MEJORA] Encontrar un edificio de noche es muy difícil**: con la herramienta que usé para jugar la rueda no acercaba
  la cámara (no sirve de prueba: con un mouse de verdad puede andar), los edificios se tapan entre sí, y no hay una lista de edificios. Una lista (como la de la gente, F2)
  con "ir" resolvería esto.
- **[MEJORA] El pozo del campamento no cuenta para el salón del pueblo**: la casa comunal dice "✗ Un pozo" con un pozo
  a diez metros (el del arranque, que no es obra: town_hall.gd pide "un pozo terminado"). Decirlo: "Un pozo construido
  (el del campamento no cuenta)".
- **[BIEN] La ficha de la casa comunal** dice qué falta para el siguiente nivel, con lo que hay ("5 casas con gente
  (hay 2)", "2 tipos de comida en 3 días (hubo 6)"), lo que cuesta y lo que desbloquea.
- **[MEJORA] El recuadro de Cosechar con la cámara baja marca todo el bosque de atrás**: un arrastre sobre el borde
  marcó 84 cosas. Limitar la profundidad (MAX_DIST 320 es mucho para un recuadro) o mostrar el número antes de soltar.
- **[DATO] Día 4 de otoño, 04:37, 3 °C**: 39 raciones (2 días), 29 leña (10 días), 0 madera, 0 piedra. Granero 0/6 y
  0/2. El invierno llega en 4 días.

## Otoño, días 5 y 6: se acaba la comida

- **[MEJORA] "Queda comida para unos 1 días: 22 raciones"** → "para un día". (Después dice bien "para menos de un día".)
- **[BIEN] La ficha de cada persona dice qué hace y por qué**: Teresa, peón, a las 03:25 "Ahora: tala un árbol · Por
  qué: cosechar lo marcado 55 · esperar en el campamento 40 · calentarse adentro 0" y lo que comió. La lista de gente
  (Gente) ya muestra el oficio de cada uno (Aldonza recolectora, Teresa peón…), no solo la edad.
- **[DATO] Las edades suben 2–3 años en 19 días**: es la decisión B (un año de juego = 5 años de vida), no un error.
  Pero a la vista choca: Nerea pasó de 10 a 12 en un otoño. Quizá mostrar la edad sin decimales y en la ficha "cumple
  años cada ~6 días".
- **[DATO/MEJORA] La tala marcada rinde muy poco**: en cinco días de otoño entraron 4 troncos (y 1 piedra), con 84
  cosas marcadas, 2 peones y 2 leñadores sin árboles. Para el que juega, "marqué 84 árboles y no entra madera" es
  incomprensible. La ficha de la obra podría decir "3 peones talando, el próximo tronco en ~2 h".
- **[MEJORA] El ánimo sigue en "CONTENTO" con comida para 0 días.** Cuando la comida está por terminarse, la carita
  debería preocuparse antes del primer hambre.
- **[DATO] Otoño hasta el día 5**: pescado 32 hecho, 19 comido, **24 podrido**; bayas 16 hechas y 32 comidas; pan,
  queso, manzanas y pescado seco del arranque: todo comido (0). Madera 4, piedra 1.
- **[BIEN] El otoño se ve hermoso**: el bosque rojo y naranja, con hojas cayendo.

## Otoño, día 7: el granero, la comida en 0

- **[BUG] "Ilda, Teodric vuelven a peón" cuando en realidad pasaron al granero.** A las 22:14 salió "Nuevo puesto en
  el granero: Ilda (despensera), Teodric (despensero)" y en el mismo minuto "Ilda, Teodric vuelven a peón"; la lista
  de gente los muestra despenseros. Causa (main.gd:1076, `_on_jobs_changed`): Jobs.assign devuelve dos cambios por
  persona (sacarla del leñador → −1, y ponerla en el granero), y el que la saca cae en `back`. Arreglo: no anotar en
  `back` a quien también aparece en `started`; mejor aún, decir "Ilda y Teodric dejan el leñador por el granero".
- **[DUDA] El granero se llevó a los dos leñadores, que yo había fijado.** El día 1 de otoño subí los leñadores a 2/2
  con el "+" de Oficios, que fija el cupo (`set_cupo` pone `auto = false`, y Jobs.cupos no toca un cupo fijado). Al
  terminarse el granero, Oficios decía "Leñadores 0/2" e Ilda y Teodric eran despenseros. No encontré código que baje
  un cupo fijado: o un clic mío sin querer, o algo lo pisa. Reproducirlo con una sonda.
- **[BIEN] "Se acabó lo que se salvó del naufragio: ya no queda nada para comer"** (día 7, 00:00): un aviso claro y con
  sabor.
- **[BIEN] El ánimo baja a "TRANQUILO"** cuando se acaba la comida (tarde, ver arriba, pero se mueve).
- **[BIEN] La lista de Oficios se desplaza con la rueda** y tiene todos los oficios, con los que todavía no hay
  edificio en gris.

## Invierno, días 1 a 3: mueren cuatro de hambre

- **[DATO] Cuatro muertes de hambre en tres horas** (día 3 de invierno): Teresa 04:48, Teodric 06:15, Aldonza 06:27,
  Ilda 07:58. Quedan 4 (Caetano, Mencía, Nerea, Tirso). La comida estaba en 0 desde el día 7 de otoño.
- **[MEJORA] No hubo aviso de "Fulano tiene mucha hambre" antes de la primera muerte.** El último aviso de comida fue
  "Se acabó lo que se salvó del naufragio" (salió dos veces: día 7 de otoño y día 3 de invierno). Entre ese y la primera
  muerte pasaron cuatro días sin nada nuevo: un aviso rojo por persona con hambre fuerte ("Teresa no come hace 2
  días") le daría al jugador la última oportunidad.
- **[BUG] "El granero no tiene despenseros: nadie le trae comida. Sumá gente con el"**: el final ("+.") no se ve en
  el historial (storage.gd:267 termina en "con el +."). O el renglón se corta o el "+" no se dibuja. Mejor escribirlo
  con palabras: "…con el + de su ficha" o "en Oficios".
- **[DUDA] Con la comida en 0, el pescador se queda en casa**: "Tirso no va a la choza del pescador: con esta helada no
  llegaría a volver a su casa" (día 2, 07:29), lo mismo Caetano con la recolectora e Ilda con el granero. La regla
  protege del frío, pero con hambre y sin nada en las pilas quedarse es morir igual. ¿Con hambre fuerte no debería
  pesar más ir a buscar comida?
- **[BIEN] El invierno se ve muy bien**: nieve en manchas sobre el suelo facetado, techos nevados, −9 °C de noche y
  3 °C al mediodía, "El invierno termina en 6 días" en la barra.
- **[BIEN] Cada muerte tiene su "ver »"** y la causa entre paréntesis; el ánimo baja a "DESANIMADO" con la carita
  triste.

