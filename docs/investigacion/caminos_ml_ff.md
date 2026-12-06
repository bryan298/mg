# Caminos en Manor Lords y Farthest Frontier

**Versiones.**
- **Manor Lords (ML):** 0.8.117, rama principal (otoño de 2026).
- **Farthest Frontier (FF):** 1.0 (octubre de 2025) y 1.1.0 (9 de abril de 2026). Lo marcado "post-1.0" es de la 1.1.0.

**Convención.** "(frag.)" = solo lo vi en el fragmento del buscador, porque la página respondió 403 o 405. El wiki oficial de ML no se pudo leer.

## Manor Lords

**Herramienta**
- Con la tecla R se colocan puntos de camino [1 frag.]. Las guías dicen que las curvas se hacen con Ctrl [2 frag.].
- No hay ajuste de ángulos ni modo círculo: un jugador se queja de "50+ clics" para hacer una curva [3].
- Los edificios muestran 4 puntos de conexión [4] y se alinean solos al camino con la casilla "snap to road" [1 frag.].
- Borrar: Alt+clic; el tramo vuelve a ser pasto [4][6 frag.].
- Los puentes se hacen con la misma herramienta (0.8.024) [7 frag.].
- La capa de fertilidad queda visible en modo camino (0.8.097, ago-2026) [5][8].
- **No encontrado:** reglas de cruce (solo hay cruces a 90°, [17]) y el ancho del camino en cifras.

**Costo:** gratis e instantáneo [1 frag.][4].

**Para qué sirve**
- Un edificio funciona sin camino. Excepción: el puesto comercial debe conectarse al Camino del Rey [34 frag.].
- El camino acelera sobre todo a quien lleva carretilla [1 frag.] o buey [4]. **No hay % oficial.** El +25 %/+50 % que circula es una sugerencia de un jugador [9].
- La 0.8.065–0.8.090 arregló que las carretillas iban más lento sobre el camino [11].
- Bueyes con carro:
  - La 0.8.111 restauró su "alta preferencia" por los caminos [12].
  - La 0.8.117 los dejó "menos estrictos" [13].
  - La 0.8.110 apuntaba a atascos logísticos de bueyes [10].
- Jugadores: los animales se desvían hacia el camino aunque la ruta sea más larga; la gente a pie corta por el campo [14].
- Lotes:
  - Subir de nivel exige acceso por camino a ciertos bienes [15 frag.].
  - La comunidad dice que el frente del lote debe tocar el camino [16].
  - Que el lote encaje en el camino falló en la 0.8.050 [17].
- **Sin verificar:** senderos que se gastan al caminar (una sola repost sin fuente; las notas de prensa que aparecen hablan de *Foundation*), tala bajo el camino, y surcos o huellas.

**Aspecto y tipos.** Un solo tipo: sendero de tierra angosto; el Camino del Rey es más ancho. Un hilo de oct-2022, anterior al acceso anticipado (26-abr-2024), dice sin confirmar que se ensancha con lotes y pide caminos anchos [18]. Empedrado no hay; lo piden jugadores [9].

## Farthest Frontier

**Tipos y costos**
- **Dirt Road** (tier 1): cuesta solo mano de obra, mínimo 3 casillas, deseabilidad neutral [19].
- **Cobbled Road:** exige Town Center tier 3 (desde la 0.7.6) [20].
  - Construido directo: 20 de piedra.
  - Como mejora de un Dirt Road: 5 de piedra "por segmento" [19]. No encontré cuánto mide un segmento.
- **Grava no existe.**
- La obra la hacen los constructores, repartida en varias tareas, y despeja los árboles y rocas que haya debajo [20].
- Puentes: sobre agua desde la 1.0 [22]; puente de madera en tier 2 (post-1.0) [21]. Su costo no lo encontré.
- **No encontrado:** tiempo de construcción de caminos (la 1.1.0 lo bajó "en la mayoría de los edificios" [21]), si las casas exigen acceso a camino, y efectos sobre fertilidad o enfermedad.

**Velocidad y efectos**
- El desarrollador (Zantai, ago-2022) dice que el empedrado da "solo ~8 %" más que la tierra [23].
- Un jugador midió ~10 % en la 0.9.7g. En la misma prueba, un camino en plena mejora frenaba más que uno de tierra; lo reportó como bug [24].
- **Tierra contra campo: sin cifra publicada.**
- El empedrado daba deseabilidad, pero se quitó por costo de rendimiento [25]. Un jugador de 2022 dice que los caminos la restaban [31].
- Las carretas prefieren los caminos [19]; los asaltantes, apenas [20].
- Tecnologías [26]:
  - Iron-Rimmed Wheels: +20 % de velocidad a las carretas.
  - Trailblazing: +10 % fuera del camino a recolectores y cazadores.

**Mejora.** Se pinta el empedrado sobre el camino de tierra, o se construye directo [19]. Post-1.0: la Building Management tool mejora caminos en bloque [21].

**Herramienta**
- Tecla N. Se arrastra sobre la rejilla: verde = se puede, rojo = bloqueado [27][28].
- El camino "se curva" para esquivar obstáculos [28].
- Las diagonales en escalera solo las afirma un planificador hecho por fans [29].
- Post-1.0 hay construcción sin rejilla para edificios; no menciona caminos [21].

**Rutas.** El desarrollador dice que el aldeano usa el camino solo si es más rápido [25]. Jugadores de 2022 dicen lo contrario: "siguen caminos exclusivamente" y sin caminos se va más rápido [30]. No hay senderos que se formen al caminar.

## Síntesis: qué combinar y con qué números

**Qué combinar**
1. **Trazar como Manor Lords:** puntos con curvas suaves, encaje a los puntos de conexión de los edificios, capa de fertilidad al trazar y lotes con el frente al camino. El trazado es un plano gratis.
2. **Construir y mejorar como Farthest Frontier:**
   - La obra la hacen trabajadores y despejan el terreno.
   - Mejorar = pintar encima, pagando solo la diferencia y en bloque.
3. **Rutas honestas:** el costo de cada arista es distancia ÷ multiplicador, así el camino se usa solo cuando gana tiempo.
4. **Función real:** carretas y bueyes dependen del camino; el mercado y la mejora de las casas exigen estar conectados.

**Números de arranque** (propuesta mía, no son datos de los juegos)

| Nivel | Peatón | Carreta | Costo cada 10 m |
|---|---|---|---|
| Campo | ×1.0 | ×0.5 | — |
| Tierra | ×1.25 | ×1.0 | 1 jornada |
| Grava | ×1.4 | ×1.2 | 2 de piedra + 1.5 jornadas |
| Empedrado | ×1.6 | ×1.4 | 5 de piedra + 3 jornadas |

Cada nivel debería sumar al menos 15 % y mostrar el porcentaje en la interfaz.

**Trampas que ya vivieron estos juegos**
- **Farthest Frontier:**
  - Un bono chico (~8 %) con desvíos llevó a jugar sin construir caminos.
  - La piedra es escasa.
  - Un camino en obra frenaba más que uno de tierra.
  - La deseabilidad se quitó por rendimiento.
- **Manor Lords:**
  - No hay ajuste de ángulos y hay un solo tipo de camino.
  - El bono no se ve.
  - La preferencia de los bueyes cambió entre parches.
  - Encajar lotes en el camino es frágil.

## Referencias
- [1] https://wiki.hoodedhorse.com/Manor_Lords/Road (403; frag.)
- [2] https://www.sportskeeda.com/esports/how-create-delete-roads-manor-lords (405; frag.)
- [3] https://steamcommunity.com/app/1363080/discussions/0/4358998287111849197
- [4] https://www.gamepressure.com/manor-lords/tips-and-tricks/z011365
- [5] https://patchbot.io/games/manor-lords/articles/1255-major-update-8-wide-valley-cows-cider-advanced-construction-more
- [6] https://www.escapistmagazine.com/how-to-remove-roads-in-manor-lords/ (frag.)
- [7] https://wiki.hoodedhorse.com/Manor_Lords/0.8.024_-_Update_4 (403; frag.)
- [8] https://shazoo.ru/2026/08/05/188362/obnovlenie-manor-lords-vyzvalo-vostorg-sredi-geimerov-blagodaria-indikatoram-plodorodiia-pocvy-pri-prokladke-dorog
- [9] https://steamcommunity.com/app/1363080/discussions/3/4839771730903026686/ (frag.)
- [10] https://patchbot.io/games/manor-lords (listado; notas 0.8.110)
- [11] https://patchbot.io/games/manor-lords/articles/793-major-update-7-technical-overhauls
- [12] https://patchbot.io/games/manor-lords/articles/1586-beta-hotfix-08111
- [13] https://wiki.hoodedhorse.com/Manor_Lords/0.8.117_-_Main (frag.)
- [14] https://steamcommunity.com/app/1363080/discussions/0/6513974610105252731/
- [15] https://www.gamespot.com/articles/manor-lords-upgrade-town-village-guide/1100-6523015/ (frag.)
- [16] https://manor-planner.com/buildings/burgage-plot/
- [17] https://steamcommunity.com/app/1363080/discussions/2/688620866096907044/
- [18] https://steamcommunity.com/app/1363080/discussions/0/3386168507489829201
- [19] https://farthestfrontier.wiki/wiki/Dirt_Road · https://farthestfrontier.wiki/wiki/Cobbled_Road
- [20] https://farthestfrontier.wiki/wiki/Version_History
- [21] https://forums.crateentertainment.com/t/farthest-frontier-v1-1-0/153834
- [22] https://steamcommunity.com/app/1044720/discussions/0/628940008766767359/
- [23] https://steamcommunity.com/app/1044720/discussions/0/3463850618794711415/
- [24] https://forums.crateentertainment.com/t/v-0-9-7g-roads-being-upgraded-to-cobblestone-are-slower-than-dirt/145892
- [25] https://steamcommunity.com/app/1044720/discussions/0/6296618058102575240/
- [26] https://farthestfrontier.wiki/wiki/Technology
- [27] https://www.farthestfrontier.com/about/basics
- [28] https://xboxplay.games/farthest-frontier/how-to-make-roads-in-farthest-frontier-31220
- [29] https://forums.crateentertainment.com/t/wip-farthest-frontier-planner/153890
- [30] https://steamcommunity.com/app/1044720/discussions/0/3368152931574750577/
- [31] https://forums.crateentertainment.com/t/don-t-build-roads/120066
- [34] https://game8.co/games/Manor-Lords/archives/452353 (403; frag.)
