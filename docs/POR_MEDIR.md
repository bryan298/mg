# Por medir (la lista de cambios que esperan la próxima corrida)

Regla del usuario (8-dic): no se corre la emulación de semillas por cada cambio. Se anota acá lo que cambió la
simulación y, cuando haya varias cosas, se hace UNA sola corrida (`tools/sondas/aldea.sh 84 muestra:77 muestra:314
muestra:1234 muestra:4242`) y se compara contra la última medición. Después de medir, se vacía la lista (lo medido va al
devlog).

**Última medición:** 9-dic, al cierre de la auditoría número 1 (ver el final de este bloque). Antes: Gente 12/43/37/34 = 126;
38 muertes (17 de frío, 9 de hambre, 11 de sed, 1 de vejez; 14 vigiladas: sed con el pozo a mano o hambre con raciones).
La 77 se derrumba en el tercer invierno. La causa es UN arreglo de la fase 1: lejos de la cámara, lo caminado no gastaba
hambre, sed, calor ni descanso (`lod.acc += delta - _walk_only(…)`); con eso deshecho (variante V1) da 144 y 6 muertes.
Las mediciones de antes (158 y 2 en `e4bd538`; 136 y 5 el 8-dic) estaban hechas con caminar gratis lejos de la cámara.
Con la fase 13 (9-dic, a la tarde): 0/43/43/32 = 118 y 55 muertes (12 vigiladas); la 77 se queda sin comida el día 80.
Con la fase 15, primera tanda (9-dic, a la noche: R-01, R-03, R-04, R-05, R-09 y E-01): 25/49/46/38 = 158 y 31 muertes
(24 de frío, 4 de hambre, 2 de sed, 1 de vejez; 4 vigiladas). La 77 tiene 16: 13 "tiene frío: va a su choza" con calor 0,
de vuelta de trabajar lejos (R-08, decidido después: opción B); sigue con 99 celdas de comer (E-01 no alcanzó: ninguna granja
tiene lugar; segunda tanda, otra granja).
Con toda la fase 15 (9-dic, al cierre de la auditoría número 1: R-02, R-08 opción B, lo de los tres revisores y la otra
granja del jugador emulado): 28/38/48/29 = 143 y 22 muertes (14 de frío, 3 de hambre, 4 de sed, 1 de vejez; 7 vigiladas).
Menos gente que la primera tanda: llegan menos familias (54 contra 59) y nacen menos chicos; es el precio de R-08 (en
helada no se trabaja lejos) y de las granjas de más del jugador emulado, sin separar todavía.
Historia: `e4bd538` 158/2 · `212bae8` (fases 1 a 6) 94/69 · `e110450` (Gemini 7 a 10) 88/58 · fase 13 118/55 · fase 15,
primera tanda 158/31 · cierre de la auditoría 1 143/22. La pausa de
`_far_step` no influye (variante V2: igual que hoy). Detalle en el devlog, 9-dic.

## Pendiente

- **La tanda de los 21 detalles** (10-dic, ALDEANOS 5.60). Mirar en las 4 aldeas:
  - cuánto baja la pesca con 20 peces por lugar y 2 por día, y si el pescador ayuda como peón mientras se reponen;
  - cuánto se moja a la intemperie (casi nada, por la poca lluvia);
  - si los acopiadores del depósito le sacan gente a la comida;
  - si la reserva para obras deja parado algún taller;
  - **Medido el 10-dic** (4 aldeas de 84 días): 31/29/36/35 = 131 personas y 8 muertes (ayer 133 y 23). Sin la tanda,
    la 314 y la 4242 dan 48 y 35 personas, ninguna muerte. Las 8 son reglas vigiladas rotas: 6 de sed con el pozo a
    mano y 2 de hambre con raciones en las pilas. La búsqueda por partes señala a `wait_help` (el que espera ayuda como
    peón): cambia la historia de la aldea y destapa un caso de la fase 15 (traza de Fermina, 4242, días 24 y 25): con la
    casa a 160 m de la comida en invierno, "volver a tiempo" (abrigarse 1,4) le gana a beber (1,08) con el agua en 5. Corta la
    comida y vuelve sin tomar, y se muere de sed adentro. Falta: que tome y coma lo que tiene a mano antes de volver.
    Nada se mojó (0 avisos) y los acopiadores no trabajaron (0 horas).
  - **Con el arreglo de lo de a mano** (10-dic, ALDEANOS 5.60), contando TODAS las muertes de la sección del registro (el
    conteo de arriba solo contaba las reglas rotas). Antes del arreglo: 131 personas, 15 muertes, 8 reglas rotas. Con el
    arreglo: 127 personas, 18 muertes, 9 reglas rotas. Las de sed con el pozo a mano bajaron de 6 a 2 y las de hambre con
    raciones en las pilas subieron de 2 a 7.
  - **Casi todas salen de UNA casa por aldea:** la "casa del pescador" que el jugador emulado levanta al lado de la choza
    del pescador (`_fisher_house`), en la que termina viviendo una familia recién llegada que no pesca: la choza 13 de la
    77 (217 m del granero) y de la 4242 (204 m), y la 11 de la 314 (96 m). La mediana de las demás es 17 a 25 m. En
    invierno, ir y volver a la comida desde ahí cuesta más calor del que se tiene: muere de sed, de hambre o de frío según
    el azar. **Decidido (usuario, 10-dic, "camino 2"):** es problema del jugador; el jugador emulado ya no la hace
    (`casapesca=aldea` la vuelve a hacer). **Falta medir** las 4 aldeas sin ella, junto con lo próximo que se cambie.
  - **Las casas con patio** (10-dic, lote 0 v2 de Gemini; decisión del usuario): el radio de la choza pasó de 2,4 a 4,5 m
    (PROPUESTO), así entra el patio con cerca. Las casas quedan a 10,8 m entre sí en vez de 6,8, y la cerca a ~1 m del
    camino (el imán, `BuildTool.YARD_GAP`). La puerta sigue donde estaba (`"puerta": 3.1`). El barrio se estira: mirar
    cuánto más se camina a comer, al pozo y al trabajo (las muertes de frío y de sed de ida y vuelta) y si el jugador
    emulado sigue encontrando lugar para las casas (con radio 4,5 en la vitrina entran 23 chozas donde entraban 30).
  - **Los arreglos de la fase 16 de Gemini** (10-dic, la tarde): la reserva de grano del molino y de las gallinas y de
    gavillas de las cabras (FoodReserve), el arco que vuelve a la cabaña (H16-01), salir del fuego a comer o tomar
    apenas hay calor (H16-02), el pan en el mercado (H16-03) y los carteles de los corrales.
  - **Medido el 10-dic a la tarde**, todo junto (sin la casa del pescador, patios, fase 16), 4 aldeas de 84 días:
    - **Gente:** 0/30/32/35 = 97. Antes de los arreglos, en la corrida de Gemini del mismo día, 0/31/32/32 = 95: sin
      retroceso.
    - **La 77** se sigue extinguiendo cuando se le acaba la comida (27 de hambre y 15 de frío). Las otras tres tienen 1,
      2 y 2 muertes.
    - **Pan:** 0/6/21/36 (antes 0/9/12/6). Pero la gente sigue comiéndose el 80–90 % del grano crudo: la reserva solo
      guarda 6 por molino y lo de las gallinas.
    - **La caza:** la cabaña tuvo cazador 10 a 15 días de 84 y nadie esperó por falta de arco. Lo que corta la caza en
      los años 2 y 3 es que el jugador emulado no la atiende (los cupos), no el arco: Gemini se equivocó en la causa,
      aunque el arco atrapado era real.
  - **Las tres decisiones del usuario** (10-dic, la noche): el trigo se siembra el mismo otoño, las cabras comen grano y,
    con molino, el grano es del molino. Mirar: el pan que sale y si alcanza, el hambre de los que ya no comen grano
    crudo (sobre todo si falta leña para la panadería) y si las cabras pasan el invierno.
    - **Medido el 10-dic a la noche:** 0/30/26/35 = 91 personas.
      - La 314 y la 4242 quedan igual. Pan en la 4242: 42 contra 36.
      - La 1234 pierde una familia en casas sin leña en los tres últimos días: la aldea se quedó sin leña, con 990
        raciones a mano. La panadería hizo solo 3 panes más, así que no lo explica. Puede ser que la partida se desvió.
      - **Mirar en la próxima corrida:** la leña al final del año 3 en la 1234.
  - el jugador emulado no mejora graneros ni elige recetas ni apaga lo que guarda un almacén (no lo sabe hacer): esas
    tres cosas solo se prueban en las pruebas y jugando.

- **El tope de 24 por puesto, el tercio de pesca y los pedreros** (9-dic, ALDEANOS 5.59). Medido el 9-dic a la noche:
  - **Resultado:** 18/48/32/35 = 133 personas y 23 muertes. La 314, la 1234 y la 4242 tienen 1, 0 y 1 muertes. La 77 tiene 21 y se queda sin comida el día 80.
  - **El tope casi no actuó:** solo 2 veces un puesto llegó a 24 en las cuatro semillas. El pescador de la 77 juntó 5 como mucho.
  - **La 77, comparada con y sin cada cambio:**

    | Versión de la 77 | Gente | Muertes | Comida el día 80 |
    |---|---|---|---|
    | Con todo | 18 | 21 | 1,3 días |
    | Sin pedreros | 27 | 11 | 1,1 días |
    | Sin la pesca de invierno reducida | 2 | 38 | 0,1 días |

    Ninguno de los cambios la causa: está al borde del hambre siempre, y cuántos mueren depende del azar del final. El jugador emulado siembra poco ahí: 393 a 479 celdas de comer para unas 30 personas, cuando hacen falta unas 720. Es trabajo del jugador emulado (E-02 a E-06 y la siembra), no de la simulación.
  - **Falta mirar:** los avisos de puesto lleno (no se ven en el registro de la emulación) y si las primeras obras salen con la piedra del pedrero cercano.

- **Calentarse junto al fuego hasta entrar en calor** (8-dic, ALDEANOS 5.55; `PeopleSim.warmed_up`): con fuego en casa
  se queda hasta 85 de calor; con sed o hambre y nada adentro sale con 55. Mirar: Aldonza (77) ya no muere de sed;
  que no suban las muertes de sed o hambre adentro de las casas; cuántos "tiene frío: va a su choza".
- **Trazar a Delfina (1234)** en la misma corrida: `EXTRA="quien=Delfina"` (la traza por persona del agente del frío). Murió
  de hambre el día 56 con la despensa 0/12 y 1945 raciones en las pilas, y su último paso era el del molinero ("va a buscar
  grano para moler"). La que nació el día 19 tenía unos 6 años y no podía tener puesto (`Jobs.assign` se lo saca): ver si es
  otra Delfina (llegada) o una falla. En la medición del mercado, su madre Marina murió igual en la misma choza 11.
- **El libro de cuentas en la corrida** (8-dic, ALDEANOS 5.56): que lo que anota cuadre con el registro de la partida
  (muertes por causa, nacimientos, llegadas, los que se fueron) en las cuatro semillas; mirar que `record` no se note en el
  tiempo de cada día.
- **El autoguardado al final del cuadro** (8-dic, `SaveFlow`: `day_changed` con CONNECT_DEFERRED, para que el libro anote el
  día antes de guardar): que la partida emulada siga viendo "autoguardado cada día" y que cargar "auto" no pierda el día.
- **Sin carpas, mantas al raso** (8-dic, docs/AYUNTAMIENTO.md): el abrigo del campamento es 2 (antes la carpa) y ahora
  le pegan la lluvia y el viento; dormir al raso resta 10 de ánimo (`Needs.HOMELESS_MOOD`); los lobos ven a los que
  duermen en el campamento. Mirar: muertes de frío en el primer invierno, el ánimo de los primeros días, mordidas de
  noche en el campamento, cuánto tardan en tener casa todos.
- **El ayuntamiento y los candados** (8-dic): las corridas van con `unlock_all` (Main lo prende en las sondas) hasta que
  el jugador emulado aprenda a hacer y mejorar el ayuntamiento. Medir con candados recién entonces.
- **La fase 1 de Gemini (8-dic), lo que más cambia la medición:** lejos de la cámara el tiempo caminado ahora gasta las
  necesidades (antes no): la gente lejos va a comer, tomar y abrigarse más seguido; esperar más muertes o menos trabajo que
  en la última medición, y eso es la cifra de verdad. Además: la manta al raso no abriga (los sin casa siguen construyendo),
  la leña primero solo con la casa fría que no abriga, el hambre fuerte le gana a la leña, al rescate y a dormir, la
  despensa despierta, el paciente y el refugiado se levantan con hambre o sed. Mirar: muertes de frío de los sin casa,
  cuánto tardan las chozas, muertes de hambre o sed con comida (Delfina).
- **Las fases 2 y 3 de Gemini (8-dic):** lo que no se alcanza ya no se hace desde lejos (`lejos`, `_far_step`) y queda
  de lado más cosas; con cada obra con cerca o demolición los que caminan piden camino de nuevo (`world_changed`).
  Mirar: `stats.lejos`, `muro_deja`, `unreachable_work`, cuánto se piden caminos y el tiempo por cuadro a ×5.
- **Las fases 4 a 6 de Gemini (8-dic):** el hambriento evita las pilas que no alcanza o en guaridas; las reservas de la
  leña y la despensa son completas; el granero no se llena de lo del campamento; los cuerpos en guaridas se entierran de
  día; el rescate se manda hasta 180 m. Mirar: muertes de hambre con comida, el granero en invierno, cuerpos sin enterrar.
- **La ronda de la plaza** (8-dic, `Decider.ring_start`): lugares fijos; al atardecer entran diez adentro en vez de siete.
- **Lo que arregló la revisión de Gemini** (8-dic, SALMAR_DEVLOG): el gruñido del jabalí despierta al que duerme al raso
  (mirar mordidas y colmillazos de noche en el campamento los primeros días); al herido lo llevan a la casa más cerca o a
  su manta (mirar muertes por heridas sin casa).
- **La torre de vigía** (8-dic, Watchtower): si el jugador emulado pone una, cuántas flechas gasta por día, cuántos lobos y
  jabalíes mata, si el vigía baja a comer y a abrigarse en invierno, y si lo cazado le llega al cazador.
- **Las fases 7 a 10 de Gemini** (8-dic, `gemini/arreglos-fases-7-10`): las casas en demolición ya no reciben mudanzas,
  parejas ni botes («una casa, una familia» entre familias volvió atrás: el usuario); `Barrows.near_free` y el boyero/`Oxen.hold`
  respetan depósitos y corrales inalcanzables; el mercado por área ya no tapa `Market.COUNTER` en la malla de navegación;
  `People.add_family` ya no cancela los caminos del resto de la aldea al desembarcar; `PeopleSim.world_changed(areas)`
  conserva los caminos lejanos cuando termina una obra que no es muro; y `Ledger` cuenta materiales en obras/caminos en
  `usado` y despensas/puestos en `hay`. Mirar: llegadas por mar con casas nivel 2–3, cierres de `Ledger`, atención en
  mostradores del mercado por área y tiempo de cuadro (`step_us`) a ×5 con aldeas grandes.
- **La revisión de esas fases** (8-dic): con una obra que no es muro se vuelve a mirar el encierro (otra vez como antes);
  caminos y tumbas inalcanzables vuelven a probarse con cada cambio de la malla (con Gemini nunca); el libro cuenta
  lo entregado a obras al entregarlo y la piedra del camino al quedar puesta (contadores que solo suben); `Homes.plan`
  da las mismas mudanzas que antes de la fase 10; quien vive en una casa que se demuele cuenta como que espera casa
  (para el aviso y los nacimientos). Mirar: el libro en una partida larga con demoliciones, y si caminos y entierros que
  quedaban de lado ahora se retoman.

