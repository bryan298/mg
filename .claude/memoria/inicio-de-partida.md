# Inicio de partida: cómo es hoy y la idea de Manor Lords

El usuario preguntó el 1-dic: "el inicio del juego ¿cómo es? ¿algo así como Manor Lords?". Hoy NO es como Manor Lords.

## Cómo arranca hoy
1. **Menú principal:** nueva partida (y el Legado de las anteriores).
2. **Mundo:** se genera la isla (la de inicio, al doble en partidas nuevas). El campamento se arma en un claro tierra adentro: una carpa, el fogón y pilas de recursos. 8 personas: 6 hombres y 2 mujeres, una de ellas Nerea, de 9 años.
3. **"El naufragio" (`OpeningScenario.gd`):** el juego se pausa y aparece un pergamino. Se rescata una de tres cajas:
   - **herramientas:** madera, piedra, herramientas y hierro;
   - **comida:** carne ahumada y pan;
   - **semillas:** trigo y huerta.
4. **A los dos días:** el rival avisa con el humo de Los del Segundo Barco.

## Arreglado en la revisión del 1-dic
- **El claro del campamento:** pasó de 6 a 14 m (`TreeManager.CLEAR_RADIUS.camp`). Con 6, un pino quedaba en medio de la carpa, y la cámara del naufragio arrancaba mirando ramas.
- **El texto del naufragio:** decía "llegan a la playa" y el campamento está tierra adentro. Ahora dice que suben de la playa al primer claro.

## Lo que lo separa de Manor Lords (propuesta, sin hacer)
- **Dónde fundar:**
  - **En Manor Lords:** el jugador elige dónde fundar, porque hay regiones con recursos distintos.
  - **Propuesta para Salmar:** que el jugador elija el lugar del campamento dentro de su región de inicio, o entre dos o tres claros, al empezar.
- **Con qué se llega:**
  - **En Manor Lords:** con un buey, una carreta de recursos y unas pocas familias.
  - **Propuesta para Salmar:** una escena del barco partido en el arrecife y un bote o restos en la playa, con las cajas; las familias como hogares (`Bonds`) y no gente suelta.
- **Primeros objetivos:**
  - **En Manor Lords:** una lista de metas (casas, leña, comida, mercado).
  - **Propuesta para Salmar:** `SettlementTiers` tiene metas por nivel, pero falta una lista visible de "primeros pasos".
- **La plaza:** las referencias del usuario muestran al señor arengando en una plaza de adoquines. Una presentación así (el señor, `LordMode`, hablando a los sobrevivientes) podría abrir la partida.
- **Antes de diseñarlo:** leer el GDD (`docs/SALMAR_GDD.txt`, sección del minuto 0) y proponerle al usuario 2 o 3 opciones.
