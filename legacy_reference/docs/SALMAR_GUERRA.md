# Salmar · Regiones, señores rivales y batallas

Diseño del 1 de diciembre. Pedido del usuario: un ejército y batallas como Manor Lords (arqueros, espadachines), señores con IA que manejan su propia aldea en la misma isla y crecen, regiones que se reclaman, y pelear por ellas. La defensa del pueblo, como Farthest Frontier.

## Cómo lo hace Manor Lords (lo que tomamos)

| Manor Lords | En Salmar |
|---|---|
| El mapa se divide en **regiones**. Cada una con sus recursos. | La isla de inicio se parte en 5 a 7 regiones con nombre y un recurso que la distingue (bosque, piedra, salinas, pesca, tierra fértil, hierro). |
| Reclamar una región cuesta **influencia** (1000; 2000 si es de otro señor). | Influencia: nuevo recurso. Se gana subiendo de nivel, encendiendo faros, destruyendo campamentos de Saqueadores y con fiestas. |
| Reclamar la región de otro señor = **guerra**: hay que ganar la batalla en un plazo de días. | Igual: al reclamar, el rival junta su ejército y hay 2 días para la batalla en esa región. Gana quien deja al otro sin tropas en pie o desbandado. |
| El **señor rival** tiene su aldea, crece y reclama regiones; si es agresivo, también las tuyas. | "Los del Segundo Barco": el segundo barco del Éxodo sí llegó, a la otra punta de la isla. Su señor arma una aldea de verdad (mismos edificios), crece, recluta y reclama. |
| **Milicia** (de la población, con el equipo de la armería), **séquito** (élite pagada) y **mercenarios**. | Compañías de lanceros y arqueros (milicia, con equipo del almacén); espadachines del séquito (acero de sal, se pagan con oro); mercenarios de las otras islas (oro). |
| **Batallas**: regimientos en formación cerrada o abierta, mantener o atacar, flanqueo, moral, descargas de arqueros. | Igual, a la escala de Salmar: compañías de 6 a 12, órdenes de mover, formación y postura, moral que baja con bajas y golpes por el flanco o la espalda, desbande. |

**De Farthest Frontier**: la defensa del pueblo (empalizadas, puertas y torres ya existen); las torres pasan a tener arqueros y las incursiones chocan contra ellas.

## Lo que ya hay en Salmar (base para construir)

- **Combate:**
  - armas y armaduras por niveles (`CombatData`: lanza, espada, espada de sal, arco; cuero, cota);
  - reclutamiento por cuartel (6 plazas, la leva las duplica);
  - flechas (`ArrowShooter`) y el estandarte de reunión (G).
- **Rivales:** IA de facciones con riqueza, guarnición, flota y expansión (`IslandAI`, `IslandState`), hoy solo números en otras islas.
- **Lo que falta:** regiones, compañías, formaciones, moral, flanqueo y el choque entre soldados (se superponen). La isla de inicio mide unos 280 × 330 m: no entra otra aldea.

## Fases

1. **Isla más grande, regiones e influencia.** ✔ Hecha el 1 de diciembre (ver el devlog).
   - **Isla:** en partidas nuevas, la isla de inicio crece a unos 600 × 700 m; las guardadas conservan su tamaño.
   - **Regiones:** de 5 a 7 sobre la tierra (Voronoi con semillas separadas), con nombre, recurso destacado y frontera visible en el mapa y el minimapa.
   - **Influencia:** reclamar regiones libres con influencia.
   - **Edificios:** se construye solo en regiones propias.
2. **Ejército en compañías.** ✔ Hecha el 1 de diciembre (ver el devlog). Quedan el rendimiento con muchos soldados (se mide en la fase 3, con un ejército rival) y la descarga sincronizada de arqueros.
   - **Reclutar:** compañías de lanceros, arqueros y espadachines en el cuartel, con su equipo.
   - **Órdenes:** elegir una compañía y moverla en formación cerrada o abierta, con postura de mantener o atacar.
   - **Combate:** moral y desbande, ventaja por flanco y espalda, descargas de arqueros.
   - **Rendimiento:** flechas livianas y LOD para soldados, para que 60 a 100 en el campo no traben.
3. **Señor rival con aldea propia.** ✔ Hecha el 1 de diciembre (ver el devlog).
   - ✔ **Aldea que crece (1 de diciembre):** se funda en la región libre más lejana con tierra pareja, con edificios reales que crecen con su economía; se ve en el mapa, el minimapa y el panel M. La facción de la isla 1 pasa a ser Los Saqueadores (GDD).
   - ✔ **Su gente y sus compañías (1 de diciembre):** aldeanos que caminan y trabajan, compañías de lanceros, arqueros y espadachines que recluta con su cuartel, formadas en su explanada; defienden contra bandidos y lobos y, en guerra, son "enemy_soldiers". El rival viste de granate (Salmar va de glasto).
   - ✔ **Compite por las regiones:** junta influencia, reclama las libres que tocan las suyas (una por cada 12 personas por encima de 10), planta un puesto y crece en ellas; el panel M muestra su influencia.
   - **Aldea:** "Los del Segundo Barco" en su región, con edificios reales que crecen con su economía (la IA de facciones, pasada a esta isla).
   - **Expansión:** recluta compañías y reclama regiones libres.
4. **Guerra por regiones.**
   - **Reclamar:** reclamar una región del rival abre una batalla con plazo, y la IA también reclama las tuyas.
   - **Resultado:** ganar o perder regiones; tregua, tributo o pacto.
   - **Puntaje:** las regiones suman.
