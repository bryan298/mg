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

