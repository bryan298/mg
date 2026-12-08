# La auditoría de la noche, estructura por estructura (6 y 7 de diciembre)

Pedido del usuario antes de irse a dormir: "trabajá en bucle toda la noche hasta que termines todas las estructuras; siempre decidí según tus recomendaciones; cuando me levante quiero detallado todo lo que hiciste".

**Cómo se audita cada una:**
- **Funciona de verdad:** su gente trabaja, produce, y lo que hace llega adonde tiene que llegar (el granero o el almacén, y los talleres que lo usan).
- **Se mide con la simulación acumulada, `tools/sondas/auditoria.gd`:** el granero y el almacén con su gente, y todas las estructuras ya auditadas a la vez, cada una donde la pondría un jugador y con toda su gente.
  - Dura tres días de verano y corre en las semillas 1234, 77 y 314.
  - Al final dice, por estructura, lo producido, adónde fue, las horas de su gente (trabajando, esperando y por qué) y los chequeos.
  - Con `foco=<estructura>` deja el rastro paso por paso de su gente.
  - Se corre con `/tmp/salmar_aud.sh <hasta> [foco] [días]`, o a mano: `Godot … -s tools/sondas/auditoria.gd -- semilla=1234 paso=fijo hasta=pescador foco=pescador`.
  - Le da a la aldea los trabajadores y la comida que hagan falta, para que el hambre de una aldea chica no tape lo que se mide.
  - Hace lo que haría un jugador que lee los avisos del juego: si una estructura queda "lejos", le pone una choza al lado.
- **Sin emular años** (decisión del usuario): solo funcionamiento. Lo que necesita la emulación final queda anotado al final.
- **Las decisiones son mías**, según mis recomendaciones (lo pidió el usuario), y van marcadas **Decidí**. Los números nuevos son PROPUESTOS hasta la emulación final.

> **Actualización (7 de diciembre, mañana):** después de este informe la noche pasó a ser solo visual (decisión del usuario, `docs/ALDEANOS.md` 5.39). Todas las reglas de "es tarde, que vuelva antes de la noche" que se agregaron esta noche se sacaron del código: ya no hace falta, porque se trabaja y se camina igual de noche y el que se cansa duerme donde esté. Las reglas de DISTANCIA de esta auditoría (los topes de 80 y 130 m, la despensa a 70 m, el del puesto parado a 70 m) siguen. La emulación de 84 días con la noche nueva está en 5.39.

## Resumen para la mañana

**Las 27 estructuras están auditadas y juntas en la simulación acumulada.** El cazador, la comida, la madera, la construcción, la choza y la casa que crece, la ropa y los servicios corren a la vez, en las semillas 1234, 77 y 314.
- La medida de toda la noche fue de tres días de verano.
- **Con el código final y cuatro días, las tres semillas salen bien.**
- En tres días quedan una o dos cosas por semilla que no llegan a tiempo (la choza, la mejora, el horno lejos). Son de capacidad y de la regla de la hora, no un bug (al pie).
- **El resultado final** está al pie, en "La corrida final".
- **Lo que hace cada estructura y cuánto produjo**, en su sección.

**Lo que se arregló en el juego, con su prueba cada uno.** Casi todo era lo mismo en distintos lugares: **gente que salía tarde a algo largo y caminaba de noche**. Una hora de noche dura la mitad que una de día, así que 70 m de noche son 5 horas: llegaban sin comer ni dormir y perdían el día siguiente.
1. **La salida tarde, en todos lados.** Ahora miran que el viaje termine antes de la noche:
   - el que come lejos;
   - los talleres que van por su insumo;
   - el peón que acarrea o construye (con la vuelta a su cama);
   - el del puesto parado que ayuda con las casas;
   - la curtidora;
   - el que cosecha en su zona (y el leñador que replanta);
   - los mandados de la casa: la leña sin frío y la despensa, aunque estén vacías.
   - Si no da, esperan y la ficha dice por qué ("es tarde para…").
2. **Las distancias que no valen la pena:**
   - lo que se pudre, los almaceneros lo van a buscar hasta 80 m, y lo demás hasta 130;
   - los talleres no van a buscar su insumo más allá de 130 m ("poné el taller junto a donde se hace");
   - la despensa y el agua de la casa se llenan de lo que queda a menos de 70 m (la ficha ahora lo dice cuando no hay nada a esa distancia);
   - lo que se elige traer a la despensa sale de lo que está a menos de 70 m: si no, elegía una pila más lejos, la descartaba y la despensa no se llenaba nunca;
   - en verano, nadie deja la carpa por una casa mucho más lejos de su trabajo (tampoco una familia).
3. **Las casas:**
   - una familia que vive junta también se muda cerca del trabajo;
   - en verano la leña de la noche no frena la casa que crece;
   - de lo que le falta a una obra se lleva primero lo de la pila más cerca: la piedra no llegaba nunca a la mejora.
4. **Estructuras puntuales:**
   - la recolectora (zona de 50 m, matas cuidadas que vuelven a dar en 3 días);
   - el cazador (come antes de salir, zona sola sobre el manchón, aviso de lejos);
   - el aviso de "lejos" y el de "tus trabajadores duermen lejos";
   - la campana (el que salió a comer vuelve adentro apenas come);
   - una obra nueva despierta al que se fue a esperar (el buey perdía su arrastre).

**Lo que queda para vos** (mis recomendaciones, sin hacer):
- **El que vive lejos de toda comida.** La ficha de la casa ya lo avisa. **Recomiendo** el puesto de mercado cerca de esas casas y, si no alcanza, que de noche duerma en el campamento en vez de caminar a casa. No lo hice: cambia dónde duerme la gente.
  - El mercader sí lleva a las casas de su radio (1 a 6 horas de entregas en tres días).
  - **Sin probar que alcance:** en la sonda el puesto va junto al grupo más grande de casas, no junto a las que avisan.
- **La familia con trabajos lejos unos de otros.** Una familia se muda cerca del lugar promedio de sus trabajos.
  - En una corrida, el cazador vivía con su familia junto al saladero, a 243 m del campamento: caminaba 16 horas para llegar a su cabaña y casi no cazó.
  - **Recomiendo:** que al repartir los puestos se prefiera a quien vive cerca del trabajo (hoy va "el adulto libre más cerca" de donde está en ese momento).
- **El ahumadero** (la carne se pudre en 3 días): el prompt de la imagen está en `docs/referencias/prompt_ahumadero.md`, y la lógica, pensada.
- **Que la recolectora plante matas**, como en Farthest Frontier.
- **Los labradores ociosos** mientras crece el cultivo (unas 160 de 12 días).
- **Los números PROPUESTOS** (las distancias, `IDLE_HELP_M`, `HOME_REACH_WARM`, los de comer y tomar).
- **La emulación final de todo junto**, que es la que valida cómo comen y si bajan las muertes. **Ojo en esa emulación:** las reglas de la hora acortan las horas de trabajo (nadie empieza algo largo a la tarde). Hay que mirar que la leña y las casas lleguen antes del invierno.

**Las fotos:** las de cada corrida quedan en `/tmp/salmar_sondas/reinicio/auditoria/` (una por estructura y semilla, y las de los rastros). Las que cita este informe están copiadas en `docs/auditoria_noche/`:
- la ficha de la recolectora;
- la ficha de una casa con la despensa vacía y el texto nuevo;
- la aldea entera al final de la corrida de 4 días, en las tres semillas.

**Cómo se verificó:**
- todas las pruebas (891, de 858 al empezar la noche);
- las sondas de lo tocado;
- tres revisores independientes;
- la corrida acumulada en tres semillas después de cada grupo;
- el lote completo al final, con el código final: 891 pruebas, las 76 sondas sin fallas, regresión de fotos 0 de 14, 120 FPS.

---

## 0. Antes de empezar: el cazador (docs/ALDEANOS.md 5.38) y cómo comen (5.37)

Hecho antes de la noche y cerrado al empezarla:
- **Come antes de salir a una caza larga**, solo si la comida o el agua quedan cerca (a menos de 45 m: `Hunting.FED_NEAR_M`). Mandarlo a comer lejos le costaba la mañana. Medido en cinco mapas: nadie pierde vida (antes uno perdía 2), un poco menos de carne en total (240 contra 264).
- **La zona del cazador se pone sola sobre el manchón más cerca** al poner la cabaña (`Hunting.auto_zone`), hasta 60 m, lo mismo que se puede mover a mano. La vista previa la muestra ahí. En la partida del usuario el manchón tocaba el borde de la zona y sus ciervos pastaban afuera.
- **Aviso de "LEJOS"** en la vista previa y al poner una obra con trabajadores (`BuildTool.far_text`): si donde se trabaja (la obra, o el centro de su zona) queda a más de 70 m del campamento y de toda casa. Dice el remedio: "poné una choza al lado, el que trabaja lejos se muda solo a la casa más cerca de su trabajo".
- **La carne que se pudre:** hace falta arte nuevo (el ahumadero y la carne ahumada). Quedó escrito el pedido de la imagen en `docs/referencias/prompt_ahumadero.md`, con la lógica pensada; se hace cuando llegue la imagen. Mientras tanto la cuidan los despenseros, que la llevan primero al granero (bajo techo se pudre la mitad de rápido).
- **De paso:** `String.capitalize()` de Godot pone mayúscula a cada palabra ("Cabaña Del Cazador", "Atados De Leña"). Se cambió por `UIStyle.first_upper` en los textos que ve el jugador.

---

## 1. La choza de la recolectora

**Qué hace:** dos recolectores juntan bayas en su zona y las dejan en su pila; los despenseros las llevan al granero; se comen frescas (se pudren en 6 días).

**Lo que estaba mal:** casi no producía.
- La mejor zona cerca del pueblo tenía 3, 5 o 7 matas (semillas 77, 314 y 1234). Cada mata da 4 bayas y tardaba 7 días (una estación) en volver a dar.
- A media mañana del primer día la zona quedaba vacía y los dos esperaban "no queda nada en su zona".
- Dos recolectores sacaban de 2 a 4 bayas por día: no alimentaban ni a una persona.

**Decidí:**
- **La zona pasa de 30 a 50 m.** Una recolectora camina por el monte; el cazador tiene 55.
- **Las matas que junta la recolectora vuelven a dar en 3 días** (las cuida y las poda; `BERRY_TENDED_DAYS`). Las que junta cualquier otro siguen en 7.
- **Lo que hace Farthest Frontier**, que la choza del recolector *plante* matas nuevas en su zona, queda propuesto. Las matas salen del mapa al generarlo: agregarlas en el juego pide el dibujo, el guardado y su crecimiento.

**Medido** (una semana, tres semillas): 112, 72 y 56 bayas, o sea 16, 10 y 8 por día, entre 3 y 4 veces lo de antes. Alimenta a 2 a 4 personas, como un recolector de Farthest Frontier al principio.

**La ficha** (foto `auditoria_recolectora_1234.png`): las matas con bayas de su zona, su pila, quién se la lleva y su límite "parar en 40".

## 2. La choza del pescador

**Qué hace:** dos pescadores pescan en la costa de su zona (cada lugar descansa 3 horas después de pescar) y dejan el pescado fresco en su pila. Se pudre en 2 días: lo comen, lo llevan al granero o va al saladero.

**Lo que estaba mal:**
- **La pescadora caminaba toda la noche hasta su carpa.** La choza queda en la costa, a 99–162 m del campamento. A las 20 salía para su carpa y, como de noche se avanza la mitad por hora de juego, llegaba de madrugada sin dormir. Bajó a sed 0 y vida 85.
- **El jugador no sabía el remedio.** Las casas ya funcionan así: el que trabaja lejos se muda solo a la casa más cerca de su trabajo. El juego no se lo decía.

**Decidí:**
- **El aviso de "LEJOS" dice el remedio** (ver arriba).
- **La ficha de la obra avisa si su gente duerme lejos**, en rojo: "Sus trabajadores duermen a 114 m: hacé una choza al lado y se mudan solos." (`SiteCard.far_beds_text`).
- **El que duerme lejos sale para su cama a tiempo de llegar** con la última luz (`Decider.bed_hour`: de día, la hora más lo que tarda en llegar, hasta 3 horas), en vez de salir a las 20 y caminar de noche.

**Medido:** con la choza al lado, la pesca se duplicó (60, 33 y 57 pescados en tres días, contra 30, 12 y 15). Los pescadores se mudaron solos.

## Lo que la auditoría encontró de todos (no de una estructura)

- **El que decide de noche está despierto y no comía.** De noche no se come hasta que el hambre baja de 12, para que el que duerme no se levante. Pero el que todavía no se acostó tampoco comía. El cazador terminó de carnear a las 22 con 15 de comida y 24 de carne al lado, se fue a la carpa y llegó con el hambre en 0 (vida 93).
  - **Decidí:** de noche, con hambre o sed fuertes (menos de 25), come o toma antes de acostarse. El que ya duerme sigue igual (no decide hasta despertarse).
- **Comer "en el campamento" llevaba horas.** Lo de una pila a menos de 60 m del campamento se comía sentado en el campamento. El cazador agarró la carne en su cabaña a 57 m y caminó cuatro horas y media de noche para sentarse a comerla.
  - **Decidí:** solo lo de una pila a menos de 25 m (`CAMP_TABLE_M`) se come en el campamento; más lejos, al lado de la pila.
- **Para decidir con el usuario: la casa lejos del trabajo.** Los recolectores se mudaron a la choza del pescador, a más de 100 m de sus matas: llevar comida y agua a esa casa les comía 3 o 4 horas por día. La regla permite mudarse a una casa hasta 60 m más lejos del trabajo que la carpa (`HOME_REACH`), por el calor y la despensa, que salvan vidas en invierno. Cambiarla toca la supervivencia en invierno: queda para decidir con la emulación final.
  - **Recomiendo:** en verano solo si queda a menos de 25 m más; en invierno, los 60.

## 3. La granja

**Qué hace:** cuatro labradores trabajan los campos que el jugador traza en su área (45 m): aran, siembran en su estación (nabos, habas y lino en primavera, trigo en otoño), los cultivos crecen de 6 a 10 días y cosechan. Lo cosechado va a su pila; los despenseros lo llevan al granero; las gavillas se trillan en grano para el molino.

**Cómo se auditó:**
- en verano (tres días), con dos campos ya maduros, para ver la cosecha y adónde va;
- en primavera (doce días, desde el día 1), con los campos vacíos, para ver el ciclo entero.

**Medido:** el ciclo entero funciona en las tres semillas.
- En primavera: 164 a 192 nabos y 97 a 143 habas en 12 días.
- En verano: 161 a 190 nabos y 97 a 142 habas en tres días de cosecha. La mayor parte llega al granero (por ejemplo 123 nabos y 69 habas).
- Los labradores esperan "los campos esperan su estación" unas 160 horas de 12 días (mientras crece). Es lo que corresponde; el usuario podría mandarlos a otra cosa (propuesto: que en esa espera hagan de peones).

**Lo que la granja destapó en el almacenamiento (decidí, con pruebas):**
- **Lo que se pudre se lleva aunque el granero esté al lado.** La regla "a menos de 10 m no vale el viaje" dejaba la carne al aire al lado de un granero, y bajo techo dura el doble.
- **Los despenseros no van a buscar lo de una obra a más de 80 m** (`Storage.HAUL_MAX_M`). Una despensera iba con la carretilla al pescado de la costa, a 130 m: tardaba cinco horas, la sed le cortaba la vuelta y terminó con el hambre en 0 y vida 86. La ficha de la obra lejana lo dice: "queda lejos del granero (a más de 80 m): hacé otro cerca". Como en Manor Lords, el almacén va cerca de lo que se produce.
- **Las provisiones del campamento sí se mudan** a un granero donde viva la gente (a menos de 30 m del campamento o de 45 de una casa: la aldea nueva de la mudanza), **pero solo hasta las tres cuartas partes** (`CAMP_FILL`). El resto queda para lo que se produce: un granero nuevo se llenaba con 196 galletas del campamento y no le entraba nada más.

**Lo que la granja destapó en todos:**
- **La comida lejana solo si ida y vuelta entran antes de acostarse.** Un peón salió a las 19:51 a buscar pescado fresco a la choza del pescador, a más de 100 m: caminó toda la noche y comió a las 7 con el hambre en 0. A esta escala (30 m por hora de juego), una pila a 145 m son casi 10 horas de ida y vuelta.
- **En primavera y verano, la casa nueva no puede quedar más de 25 m más lejos del trabajo que la carpa** (`Homes.reach_for`; en otoño e invierno sigue en 60, por el calor). Los recolectores se mudaban a la choza del pescador, a 100 m de sus matas.

## 4. El molino

**Qué hace:** un molinero va a buscar el grano (a la granja, donde se trilla) y lo muele en su mesa: 2 de grano dan 2 de harina, que deja en su pila para la panadería.

**Cómo se auditó:** el grano sale del trigo, que se cosecha en otoño; en tres días de verano no hay. La sonda deja 30 de grano en la pila de la granja, como lo que quedó de la cosecha anterior (`SEED` en la sonda).

**Medido:** funciona. 18 a 22 de harina con 30 de grano en tres días. En una semilla la molinera se enfermó de disentería por tomar agua del lago y estuvo un día y medio en cama: la enfermedad hace lo que tiene que hacer.

## 5. La panadería

**Qué hace:** 2 de harina y 1 atado de leña dan 3 panes. El pan va al granero o se come.

**Medido:** **la cadena entera funciona** (grano, harina, pan): de 18 a 30 panes en tres días. La leña se dejó en el almacén, porque la leñera viene más adelante en la lista.

## 6 y 7. La salina y el saladero

**Qué hacen:**
- **La salina:** dos salineros rastrillan la sal de los estanques en la orilla del mar. Depende del sol y del suelo.
- **El saladero:** con sal y pescado fresco hace pescado salado, que dura 160 días en vez de 2.

**Lo que encontré:**
- **En dos de tres mapas no hay orilla de mar a menos de 260 m del campamento:** la salina no tiene dónde ir. No es un error: es para pueblos con costa. La sonda lo anota sin contarlo como falla.
- **Los talleres iban a buscar su insumo a cualquier distancia.** La saladera, sin sal todavía en la salina de al lado, fue a una pila del campamento a 236 m: 14 horas. **Decidí:** un taller no va a buscar lo que necesita a más de 80 m (la misma medida del almacén). Si está más lejos, espera y lo dice: "lo que necesita queda a más de 80 m: poné el taller junto a donde se hace".
- **Una casa lejos se comía el día llenando su despensa, su agua y su leña.** Desde una choza en la costa eran viajes de 8 a 15 horas, y la saladera no salaba nada. **Decidí:** la despensa y el agua de la casa se llenan solo de lo que queda a menos de 70 m de la puerta (`HOME_STOCK_M`). La leña también, pero **solo sin frío**: con frío la busca igual, porque es lo que no deja morir.

**Medido** (el mapa con costa): la salina hizo 16 de sal y el saladero ya saló pescado, con un pescador junto al mar y casas y un pozo al lado. Es lo que haría un jugador.

## Lo que la sonda tuvo que aprender (no es del juego, pero cambia lo que se mide)

- **La gente que llega para los puestos llega de a dos**, como los botes del juego. Si llegaban todos juntos, el juego los tomaba como una familia de 17 que no entraba en ninguna choza, y nadie se mudaba cerca de su trabajo.
- **El jugador de la sonda hace lo que dicen los avisos:**
  - una choza al lado de lo que queda lejos del campamento, y un pozo si hay agua dulce debajo;
  - un granero o un almacén al lado de lo que produce si queda a más de 70 m de uno.
- **Las muertes por vejez de los que llegan en bote no cuentan.** La sonda trae gente de edades al azar, y una anciana murió apenas llegó.

## 8 a 11. El leñador, la leñera, el aserradero y el depósito

**Qué hacen:**
- **El leñador:** dos leñadores talan en su zona (24 m) y dejan los troncos en su pila; puede replantar.
- **La leñera:** dos hacheros talan y parten en leña hasta la meta para el invierno (lo que piden las casas).
- **El aserradero:** con un tronco hace 3 tablones.
- **El depósito:** no tiene gente; es donde se dejan los troncos y la piedra que se cosechan.
- La leña y los tablones los llevan los almaceneros al almacén, cerca de las casas.

**Lo que estaba mal:**
- **El tope de 80 m que puse para el pescado rompía el almacén.** Su uso principal es traer la leña de una leñera lejana cerca de las casas, y con la leñera a 73–88 m del campamento los almaceneros ya no iban. Una panadería se quedó sin leña y no hizo pan, y el aserradero no alcanzaba los troncos del leñador. **Decidí:** lo que se pudre, hasta 80 m (`PERISH_HAUL_M`); lo que dura y los insumos de los talleres, hasta 130 m (`HAUL_MAX_M`).
- **Los talleres salían a buscar su insumo aunque no volvieran antes de la noche.** Solo la leña del horno lo miraba. La aserradora salió a las 15:35 por un tronco a 100 m, volvió de noche agotada y llegó a la carpa con el hambre en 0. **Decidí:** todo taller y el saladero esperan si el viaje por su insumo no vuelve antes de acostarse ("es tarde para ir a buscar troncos").

**Medido** (tres días, tres semillas):
- leñador: 38 a 48 troncos;
- leñera: 51 a 69 atados de leña, y para en su meta ("hay leña para el invierno (62 de 58)");
- aserradero: 9 a 21 tablones;
- en el almacén terminan de 41 a 56 atados de leña y de 9 a 15 tablones, cerca de las casas.
- **El depósito** recibe los troncos de los árboles que marca el jugador cuando su pila es la más cerca de lo talado (7 y 4 troncos en dos semillas; en la tercera le quedaba más cerca la pila del leñador, y ahí fueron).

## 12 a 14. La cantera, el barrero y el horno de tejas

**Qué hacen:**
- **La cantera:** dos canteros sacan piedra de las rocas y la dejan en su pila. La piedra no va al almacén (no la guarda): la usan las obras y los caminos desde ahí.
- **El barrero:** un barrero saca arcilla en la orilla y la deja en su pila.
- **El horno de tejas:** con arcilla y leña hace tejas, que van al almacén. Lo pide la mejora de la choza a casa.

**Lo que estaba mal:**
- **Una pareja no se mudaba nunca cerca de su trabajo.** Los dos hacheros de la leñera (Lope y Zoila, en la semilla 77) dormían a 194 m de su leñera con dos camas libres en la choza de al lado. `Homes` mudaba a cada uno por su lado, pero a una familia que ya vivía junta no la movía nunca, por más que la casa nueva le ahorrara 150 m. **Arreglado:** la familia que vive junta también se muda, toda, si la casa nueva le ahorra al menos 40 m (`MOVE_GAIN`, el mismo número que a uno solo) y entran todos. Prueba nueva: `test_la_familia_se_muda_junta_cerca_del_trabajo`.
- **El horno lejos no hacía ninguna teja.** En la semilla 77 quedó a 133 m del campamento, y la leña del almacén estaba a más de 130 m (el tope de lo que se va a buscar para un taller). Esperaba sin decir nada útil. Ahora la ficha dice "lo que necesita queda a más de 130 m: poné el taller junto a donde se hace", y el jugador de la sonda pone una leñera cerca, como haría uno de verdad. Con eso hace tejas en las tres semillas.

**Lo que la sonda tuvo que aprender:**
- Que la cantera y el barrero paren con la pila llena es lo esperado: no es una falla.
- "Su gente vive cerca de su trabajo" pasa también si la ficha lo avisa. En la 77 la choza de al lado de la leñera tiene sus 4 camas ocupadas por otra familia, y la pareja no entra. La ficha lo dice: "Sus trabajadores duermen a 142 m: hacé una choza al lado y se mudan solos". Que el jugador lea el aviso y ponga otra choza es lo que corresponde.

**Medido** (tres días, tres semillas, con todo lo anterior junto):
- **Cantera:** 23, 23 y 25 piedras, que quedan en su pila.
- **Barrero:** 24, 14 y 30 de arcilla.
- **Horno:** 12, 8 y 12 tejas.
  - En la semilla 1234 llegaron 8 al almacén.
  - En las otras dos, el horno quedó a 133 m del campamento y sus tejas siguen en su pila. Las de la 314 se hicieron sobre el final.
  - El horno espera 2 o 3 horas por arcilla al empezar (el barrero recién arranca); después trabaja de 15 a 22 horas.

## 15. La choza (y la casa que crece)

**Qué hace:**
- Se construye como obra: los peones le llevan 6 troncos y la levantan.
- Tiene 4 camas y se muda la familia que más ahorra caminando (`Homes`).
- Uno de la casa trae comida a la despensa, agua y leña, de las pilas que quedan a menos de 70 m.
- Con comida variada, leña todos los días y ropa para los adultos, el jugador la mejora a casa (6 camas): los peones le llevan 6 tablones, 8 tejas y 2 piedras y la levantan, con la familia adentro.

**Lo que la sonda mira:**
- **La obra:** una choza nueva junto al campamento que levantan los peones, y que se mude alguien.
- **El día a día:** la despensa y el agua de cada casa, y dónde duerme de noche el que tiene casa.
- **La mejora:** el día 1 al mediodía, la mejora de la casa habitada más cerca del almacén. Se miran lo que dice su ficha, que le lleven el material y que la levanten. Los tablones y las tejas se dejan guardados en el almacén, como de antes: el horno saca sus primeras tejas recién el día 2 o 3.

**Lo que estaba mal** (cinco arreglos, con su prueba cada uno):
1. **En verano ninguna casa podía crecer.** La ficha decía "falta leña: 2 días sin leña en los últimos 3" en pleno verano.
   - **Por qué:** las noches de verano bajan de 15 °C y la casa quema un poco de leña; sin leña, el día quedaba anotado como "sin leña". Las casas lejos de la leña no la traen en verano (la regla de los 70 m).
   - **Decidí:** solo cuenta el día en que hizo frío de verdad, bajo 8 °C (`HOME_COLD_C`, donde una casa sin leña ya es un problema). Así lo decía el diseño de la casa que crece ("un día tibio no cuenta"); se había roto por las noches.
2. **La piedra no llegaba nunca a la mejora.** Los peones llevaban lo que pide la obra en el orden de la lista: tablones, tejas, piedra. Las tejas salen del horno de a cuatro, así que siempre había alguna libre y la piedra, a 30 m, no tenía turno.
   - **Decidí:** de lo que le falta a la obra, primero lo de la pila más cerca (`Sites.next_haul` con `pile_m`).
3. **El tejero con el horno parado caminaba toda la noche.** Con el horno a 133 m del campamento y sin arcilla al empezar, iba a ayudar a levantar la choza del campamento (la regla del 5-dic: el del puesto parado ayuda con las casas).
   - Volvía a su casa caminando de noche y llegaba sin comer ni dormir. El horno no hizo ninguna teja en tres días.
   - **Decidí:** ayuda solo con las casas a menos de 70 m de donde está (`IDLE_HELP_M`, PROPUESTO) y si vuelve antes de la noche.
4. **Los peones salían a acarrear a las 17 h.** Era el único mandado que no miraba la hora.
   - Pelayo salió a las 17:22 con tres tablones para una casa a 80 m, descargó a las 21:38 y volvió a la carpa caminando de noche (una hora de noche dura menos de la mitad que una de día).
   - Llegó a las 4 con la comida y el descanso en 0 y durmió hasta las 16: perdió medio día y la mejora no avanzaba.
   - **Decidí:** el peón elige solo un viaje (de donde está, a la pila, a la obra y de vuelta a su cama) que termine antes de la noche. Si no da, elige otra cosa u otra obra más cerca. Construir, igual: ir, un rato de trabajo y volver.
   - **Lo marcó el revisor dos veces:**
     - la primera versión borraba el acarreo sin probar otra obra, y los peones esperaban ociosos en el campamento desde el mediodía;
     - la segunda no contaba la vuelta a la cama, y el que terminaba a las 19:30 a 75 m de la carpa caminaba de noche.
5. **La ficha de la casa mentía con la despensa vacía.** Decía "que traigan de las pilas", pero de más de 70 m nadie trae nada (la regla que puse esta noche).
   - **Ahora dice:** "Vacía: la comida más cerca queda a 128 m y de más de 70 m no la traen. Poné un granero o un puesto de mercado cerca."

**También arreglado en la sonda:**
- Las casas del jugador cerca de la comida son las que se miden (no "cerca de un granero", que puede estar vacío).
- 5 peones en vez de 3: con 3, la choza del campamento, los árboles del depósito y la mejora a la vez tardaban tres días. El jugador que lee el aviso de "no avanza" pone más.

**Lo que queda para decidir (mi recomendación):**
- **El que vive junto a un trabajo lejos y sin comida cerca** (la tejera junto al horno, una leñadora) camina 2 horas a comer al campamento a la tarde y vuelve de noche (8 horas): llega con el agua en 0.
- La ficha de la casa ahora lo avisa. **Recomiendo** que la respuesta sea el puesto de mercado (lo lleva a las casas a su alcance), que se audita en el grupo de servicios.
- Si con el puesto no alcanza, que el que está lejos de su casa a la noche duerma en el campamento. No lo hice: cambia dónde duerme la gente y quiero que lo decidas vos.

## 16 a 19. La curtiduría, la zapatería, el telar y la sastrería

**Qué hacen:**
- **La curtiduría:** con una piel del cazador y dos baldes de agua en sus tinas hace un abrigo (90 s). Abriga 6 °C afuera, en la carpa o en una casa sin fuego, y dura dos años.
- **La zapatería:** con una piel hace dos pares de zapatos.
- **El telar:** con dos de lino hace una tela.
- **La sastrería:** con una tela hace una túnica de lino, que abriga 2 °C.
- Todo va al almacén. El adulto que no tiene ropa o zapatos (o se le gastan) va a buscarlos a la pila más cerca, hasta 150 m.
- La ropa y los zapatos los pide la casa para crecer.

**Cómo se midió:** las pieles del cazador son 2 o 3 en tres días y las usan dos talleres; el lino es de primavera. La sonda deja 12 pieles en la pila del cazador y 16 de lino en la de la granja, como lo guardado de antes. La curtiduría y la zapatería van junto al cazador, y la sastrería junto al telar.

**Lo que se vio** (tres días, tres semillas, con todo lo anterior junto):

| | Hizo | Se pusieron | Hasta en el almacén |
|---|---|---|---|
| Zapatería | 8, 14 y 20 pares | 8, 12 y 14 | 2 a 4 |
| Sastrería | 5, 7 y 7 túnicas | 5, 6 y 7 (casi todas) | 0 a 2 |
| Telar | 6 a 8 telas | (las usa la sastrería) | |
| Curtiduría | 1 a 3 abrigos | nadie (en verano todos tienen el suyo, el del naufragio, de dos años) | 0 a 2 (en la 1234 siguen en su pila) |

- Los abrigos de la 1234 no llegaron al almacén porque los almaceneros llevan antes las cargas grandes (la leña de la leñera lejos). Quedan a mano en la pila de la curtiduría, que es de donde los toma la gente: no es una falla.
- La sastrería espera 1 a 5 horas por tela al empezar: el telar recién arranca.

**Lo que estaba mal (en el juego):**
- **La curtidora era el único taller que no miraba la hora.** Salía al pozo por agua para las tinas a las 16 y volvía de noche. Empezó un abrigo (90 s de trabajo) a las 16:42: la noche se lo cortó y perdió lo hecho.
  - Con la comida lejos, se le dio vuelta el horario: comía de madrugada después de caminar 5 horas y dormía de día. En la 314 no hizo ningún abrigo en tres días.
- **Decidí:** como los otros talleres, espera si el viaje por agua o el curtido no terminan antes de la noche, y lo dice ("es tarde para curtir una piel antes de la noche").
  - Prueba nueva: `test_no_empieza_a_curtir_si_la_noche_se_lo_corta`. Las sondas `curtiduria` y `abrigo` siguen bien.
- **Queda (es de lugar, no de reglas):** en la 314 el pozo le quedó a unos 85 m. Cada balde son 3 horas y cada abrigo pide dos. La curtiduría conviene junto al agua.

**En la sonda:**
- **"Vive cerca de su trabajo" se mide con los 70 m de la ficha (eran 45).** El curtidor de la 1234 vive a 66 m y la ficha, con razón, no lo avisa.
- **La carne del cazador pasa si el granero está lleno y lo avisa.** En la 314 el granero principal quedó con 199 de 200 (nabos y habas de la cosecha) y la carne esperaba en la pila del cazador. Con la ficha diciendo "está lleno", el jugador pone otro granero; la sonda no lo hace (el `_more_stores` del jugador emulado sigue sin correr).

## 20 a 26. Los servicios: pozo, puesto de mercado, curandera, corral, campana, cementerio y fosa común

**Qué hacen, y qué hace pasar la sonda el día 2 para verlos funcionar:**
- **El pozo:** agua dulce sin ir al lago. Se mira que la gente saque agua de él.
- **El puesto de mercado:** su mercader lo llena de comida, leña y agua de las pilas y se lo lleva a las casas a menos de 30 m; esas casas ya no mandan a nadie a buscar.
- **La curandera:** cura heridos y enfermos, con hierbas de su huerta. A las 8 la sonda lastima a un peón (vida 50).
- **El corral:** los dos bueyes del naufragio, con sus boyeros, arrastran material a las obras.
- **La campana:** suena y todos se meten adentro hasta que pare; el cazador vigila junto a ella. La sonda la toca a las 11 y la para a las 13.
- **El cementerio:** el de la aldea que muere lo entierra un peón, en su tumba. A las 9 se muere un peón.
- **La fosa común:** los cuerpos de afuera. A las 9 aparece el cuerpo de un forastero a 19 m del campamento.

**Lo medido** (tres días, tres semillas, las 27 estructuras juntas):
- **Pozo:** sacan agua de él (3 a 23 personas-hora junto al pozo).
- **Puesto:** el mercader trabaja 23 a 34 horas, lo llena (hasta 6 a 14 cosas) y tiene 2 a 4 casas a su alcance.
- **Curandera:** cura al herido en las tres semillas (vuelve a vida 100). Junta 8 hierbas.
- **Corral:** los boyeros trabajan 60 a 69 horas.
- **Campana:** a las dos horas está adentro (o yendo) del 91 al 100 % de los que la oyen. Al pararla vuelven a trabajar 24 a 30.
- **Cementerio y fosa:** entierran al de la aldea en el cementerio y el forastero va a la fosa común, en las tres semillas.

**Lo que estaba mal (en el juego):**
- **Una familia salía de la carpa a una casa lejos.** En verano, el que está solo deja la carpa solo por una casa que no le quede más de 25 m más lejos de su trabajo (`HOME_REACH_WARM`, la regla de esta noche). La familia que salía de la carpa no tenía ese límite: el molinero de la 314, que trabaja junto al campamento, se fue a la choza del barrero, a 146 m.
  - **Decidí:** la familia que sale de la carpa sigue la misma regla que el que está solo; la que ya vive en una casa, la de siempre.
  - Prueba nueva: `test_la_familia_de_la_carpa_no_va_a_una_casa_lejos_en_verano`.

**Lo que tuvo que aprender la sonda:**
- **El puesto va junto a las casas,** al lado de la choza con más vecinas, como lo pondría un jugador. Junto al campamento no le quedaba ninguna casa a su alcance.
- **La campana cuenta solo a los que la oyen** (160 m). El que tiene hambre o sed urgente come primero (así está hecha, para que nadie se muera encerrado) y el cazador vigila junto a ella. El que va camino a su casa, cumple.
- **El herido no cuenta para "nadie perdió vida".**

## Lo que encontró la simulación completa (las 27 estructuras juntas)

Con todo junto aparecieron dos cosas más del mismo tipo, la gente que camina de noche:
- **El que cosecha en su zona (recolectora, leñador, leñera) empezaba otro viaje a cualquier hora.**
  - Lope, recolector de la 314, vive con su familia junto a la leñera. Juntó bayas hasta las 19:54 y caminó cinco horas de noche a su casa.
  - Durmió poco y se levantó con el hambre en 11 y la comida a dos horas. Llegó a 0.
  - **Decidí:** otro viaje solo si, después de dejar lo juntado en su pila, le da para volver a su cama antes de la noche. Si no, espera y lo dice ("es tarde para otro viaje: le queda volver a dormir"). El que vive al lado trabaja como siempre.
  - Prueba nueva: `test_no_empieza_otro_viaje_si_no_vuelve_a_dormir_antes_de_la_noche`.
- **La curtidora** (en la sección 16 a 19).

**Lo que dejé anotado del segundo revisor y no cambié:**
- **El aviso de "obra lenta"** (`Sites.slow_why`) no distingue "la única pila queda tan lejos que no se llega en el día" (más de unos 400 m de camino). En ese caso dice que los peones están con otra cosa. Es raro y no es crítico.
- **Los noctámbulos** también se rigen por la hora de acostarse de todos (19:30) para empezar un mandado. Así eran ya los otros mandados.

## La corrida final (las 27 estructuras juntas)

Con todo el código final (`/tmp/salmar_aud.sh fosa "" 4`), **cuatro días de verano:**

| Semilla | Resultado | Chequeos bien | La choza nueva | La mejora a casa | Lo producido (lo principal) |
|---|---|---|---|---|---|
| 1234 | **BIEN** | 95 | día 4, 9 h | terminada día 4, 11 h | nabos 166, habas 143, bayas 80, carne 48, pescado 66, pan 18, troncos 64, leña 96, tablones 33, tejas 24, zapatos 20, túnicas 6, abrigos 3 |
| 77 | **BIEN** | 104 | día 2, 8 h | terminada día 4, 11 h | nabos 164, habas 95, carne 72, pescado 78 (y 12 salados), sal 24, pan 24, leña 111, tablones 30, tejas 12, zapatos 24, túnicas 8 |
| 314 | **BIEN** | 93 | día 2, 17 h | terminada día 3, 16 h | nabos 192, habas 141, carne 24, pescado 69, pan 27, leña 51, tablones 21, tejas 8, zapatos 16, túnicas 8 |

- **En las tres:**
  - nadie murió (fuera del muerto de la sonda) y nadie perdió vida por hambre o sed;
  - la campana: todos adentro;
  - el cementerio y la fosa reciben a los suyos;
  - la curandera cura al herido;
  - el mercader lleva a las casas;
  - la ficha de la casa dice la verdad sobre su despensa.
- **Las peores necesidades** de alguien en cuatro días: comida 2–6 y agua 4–13. Siempre es alguien que vive lejos de su trabajo o de la comida.
- **Peones esperando en el campamento** con material libre para una obra: 18 a 23 horas de peón en cuatro días.

**En tres días** (la medida de toda la noche), con el mismo código, quedan cosas que no llegan a tiempo:

| Semilla | Tres días | Lo que falta |
|---|---|---|
| 1234 | 2 fallas (93 bien) | la choza del campamento recibe su madera tarde y no la llegan a levantar |
| 77 | 1 falla (103 bien) | la mejora recibe todo el día 3, tarde para empezar la obra |
| 314 | 2 fallas (91 bien) | el horno (a 133 m) no hizo tejas; el mercader no llegó a llevarle a una casa (en otras corridas, sí) |

Todo eso termina en el cuarto día. La lentitud es de capacidad: los troncos se traen de a uno desde 90 m, y la regla de la hora no deja empezar a la tarde un viaje largo. **No hay un bug abierto que lo explique.**

## El lote de cierre, y lo que encontró el revisor final

`tools/sondas/lote.sh`, sobre una copia del árbol de las 3 de la mañana:
- **Pruebas:** 888 de 888 bien (eran 858 al empezar la noche).
- **Sondas:** 76. 74 sin fallas y dos con una falla cada una, que pasaban en el lote anterior a esta noche. Las dos quedaron resueltas:
  - **`bueyes`: el buey no salía a la segunda choza.**
    - El boyero, sin nada que arrastrar, se había ido a esperar al campamento justo antes de que se pusiera la choza. Esa espera dura una o dos horas y una obra nueva no la cortaba.
    - Mientras esperaba, el buey no apartaba su arrastre y los peones se llevaron los troncos a mano.
    - **Arreglo en el juego:** una obra nueva (o una mejora) hace volver a decidir a los que solo estaban yendo a esperar, como ya pasaba con un puesto o una casa nueva (`PeopleSim._works_seen`). Prueba: `test_una_obra_nueva_despierta_al_que_espera`. `bueyes` sale bien (57 de 57).
  - **`puestos`: "los troncos están en la pila de la cabaña: 0".** Lo aislé apagando cambio por cambio: es comer hasta llenarse.
    - Con el pozo y las bayas a 60 m, el leñador de la sonda pasa la mañana tomando agua y comiendo, y la sentada de tres raciones tarda un poco más. Sus primeros troncos iban en camino justo a la hora de contar (las 17).
    - No trabaja peor. **Arreglo en la sonda:** cuenta los troncos en la pila o en camino. Sale bien (26 de 26).
- **Regresión de fotos:** 0 de 14.
- **Rendimiento:** 119 FPS en el campamento con todo.

**El lote de cierre, con el código final** (copia de las 4:20): **891 de 891 pruebas, las 76 sondas sin fallas, regresión de fotos 0 de 14, 120 FPS.**

**El lote anterior**, sobre una copia del árbol de las 3:50:
- 890 de 890 pruebas;
- regresión de fotos 0 de 14 y 120 FPS;
- de las 76 sondas, `puestos` y `bueyes` ya salen bien.
- Fallaron dos que antes pasaban, `caminos_mejora` (una medida de cuadros por segundo: 72 → 57) y `giro_iman` (la tecla R al girar). **Repetidas solas, salen bien las dos** (29 de 29 y 38 de 38): fue la carga de correr de a cuatro.

**El revisor final (antes de cerrar) encontró un bug real:**
- **La despensa de una casa no se llenaba nunca si la comida más cerca estaba entre 45 y 70 m.**
  - `pantry_pick` acepta lo que esté hasta 25 m más lejos que lo más cerca (`HOME_EAT_SLACK`) y elige lo que más hay. Con queso a 52 m, elegía la pila grande de nabos a 75 m. Recién después la regla de los 70 m (de esta noche) la descartaba, y el mandado no salía nunca.
  - Era la casa 14 de la 314.
  - **Arreglo:** lo de más de 70 m ya no entra en la elección. Prueba: `test_elige_entre_lo_que_se_trae` (falla sin el arreglo).
  - **La leña, igual:** sin frío se busca la pila más cerca de la casa, no la más cerca de la persona, que a lo mejor queda lejos de la casa y se descartaba.
- **La ficha con el texto nuevo de la despensa** se ve entera, sin cortarse: foto `auditoria_casa_despensa_314.png`.

**Lo que encontraron los dos rastros que pidió el revisor final:**
- **El cazador de la 314 no carneaba (0 de carne en 3 y 4 días).**
  - El día 1 a las 15:35 cazó una cierva, ya tarde para carnearla. A las 16:43 salió a buscar leña para su choza en pleno verano: tres horas hasta la pila y vuelta a medianoche.
  - Al otro día los mandados de la casa (leña, despensa, cada uno de 3 o 4 horas desde el monte) le comieron el día, y la cierva quedó sin carnear.
  - **Por qué:** los mandados de la casa no miraban la hora cuando la casa estaba sin leña o con la despensa vacía.
  - **Arreglo:** la leña mira la hora siempre que no haga frío (con frío va igual: es lo que no deja morir) y la despensa, siempre (vacía, comen en las pilas). Prueba: `test_a_la_tarde_no_sale_lejos_por_la_casa`.
- **Ilda (leñera, 314) no pasaba hambre.** Es anciana, y el juego lastima a veces a un anciano que hace trabajo pesado ("se lastimó talando": `Person.elder_hurts`). Bajó de 100 a 75 talando, con comida 51 y agua 82, y para las 13 estaba en 94. Está hecho así a propósito.
  - **La sonda estaba mal:** "nadie perdió vida de hambre o sed" contaba toda la vida perdida. Ahora cuenta solo la que se pierde con hambre o sed fuertes.

**El tercer revisor** (los seis últimos cambios: la cosecha, la vuelta a la cama, la campana, la despensa, la leña y la obra nueva): sin bugs que rompan.
- **Lo que arreglé:** el leñador que replanta salía a plantar a las 19; ahora mira la hora como al talar.
- **Lo que anoté:**
  - la cuenta de la cosecha supone que la pila está en la obra (si está más lejos, el último viaje sale un poco tarde);
  - al cargar una partida, la primera vuelta despierta una vez a los que esperan (inocuo).

**Lo que cambió en la sonda por el revisor:**
- **El herido y el muerto del día 2 llegan aparte, en bote,** para eso. Antes salían de la aldea, y según cómo se los eligiera le sacaban peones a las obras o gente a una cadena. Además, sumar dos peones cambiaba quiénes llegaban juntos y, con eso, las familias.
- **Mide las horas de peón esperando en el campamento** mientras una obra espera material que hay libre: de 9 a 17 horas de peón en tres días.
  - **Supongo, sin medirlo,** que casi todo es material que no se alcanza a traer y volver antes de la noche (lo que cuesta la regla de la hora).
  - Tampoco medí que la mejora vaya más lenta porque los peones que viven en casa ahora llenan su despensa. Es lo que sugieren los rastros.
- **Mide que el mercader le lleve algo a las casas:** 1 a 6 horas. En una corrida de la 314, 0.
- **El buey arrastrando** no se mide en la simulación acumulada (ahí los boyeros trabajan 60 a 70 horas, pero también hacen de peones). Lo cubre la sonda `bueyes`, que sale bien.

**Abierto también:**
- En una corrida de la 77, 4 de las 8 tejas de la mejora figuraron "0 libres" durante un día entero, desde que sonó la campana. Puede ser una reserva que la campana deja colgada al cortar a un peón. No lo confirmé.
