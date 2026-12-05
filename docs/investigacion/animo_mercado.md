# La aprobación y el ánimo, y el mercado que reparte, en Manor Lords y Farthest Frontier

*Investigado el 4 de diciembre de 2026, noche, para las piezas del mercado (10·4b–d) y del ánimo. Versiones: Manor Lords (ML) 0.8.117 y Farthest Frontier (FF) 1.0.x. Las notas de parche de ML se leyeron completas en la API de noticias de Steam; varias wikis bloquean la lectura automática, y lo que sale del extracto del buscador va marcado.*

## La aprobación de Manor Lords

- **El rango:** va de 0 a 100 % y arranca en 50 %. Sube o baja según se cumplan los requisitos de las parcelas.
- **El tiempo:**
  - Separa los "factores recientes" de los "recuerdos": un recuerdo vale la mitad y se olvida en 90 días.
  - La Major Update #5 (dic-2025) hizo que el presente pese mucho más, bajó el olvido de 365 a 90 días y dio 30 días de gracia al empezar.
  - https://wiki.hoodedhorse.com/Manor_Lords/Approval (extracto)
- **De qué sale:** la variedad de comida, la iglesia, la cerveza, los impuestos (restan), los cadáveres sin enterrar (restan; la 0.8.117 arregló que no bajaba) y la ropa desde el nivel 2. Los pesos no están publicados.
- **Los niveles:**

  | Nivel | % | Efecto |
  |---|---|---|
  | Reviled | 0–4 | −3 familias por mes, sin milicia |
  | Despised | 5–19 | −1 familia por mes |
  | Disliked | 20–44 | −20 % de recaudación |
  | Respected | 45–54 | nada |
  | Liked | 55–79 | +1 familia por mes |
  | Admired | 80–94 | +2 familias por mes |
  | Revered | 95–100 | +3 familias por mes |

  - Para que llegue una familia hace falta lugar libre.
  - La aprobación no cambia la velocidad de trabajo.
- **Cómo se ve:** el % arriba. El tooltip separa los últimos 30 días de los recuerdos, y desde 0.8.050 hay un overlay con lo que le falta a cada parcela.
- **Las quejas:** la llegada de familias es "una caja negra", la aprobación cae el día 1 de cada mes y la gente sin techo vuelve como recuerdo.

## La felicidad de Farthest Frontier

- **De qué sale:** comida, salud, techo, deseabilidad, ropa y zapatos, la familia (el duelo pesa y el cementerio ayuda), cerveza, entretenimiento, lujos y espiritualidad. Los pesos no están publicados. https://www.farthestfrontier.com/guide/villagers/happiness
- **Sus consecuencias:**
  - "los desmoralizados rinden menos"; desde 0.8.0 la felicidad alta mejora el trabajo y el combate;
  - los nacimientos piden gente sana y feliz;
  - "unhappy towns will attract less immigrants, or none at all";
  - con la infelicidad al máximo, emigran (y pueden llevarse cosas).
  - No hay umbrales publicados.
  - https://www.farthestfrontier.com/guide/villagers/population
- **Los niveles de las casas** dependen de la deseabilidad (pozo, mercado, curandero, decoración suman; los talleres sucios restan).
- **Las quejas:** en pueblos grandes nunca llega a 100 %, porque cada bebé sin ropa la baja; en 1.0.5 se sacó a los chicos de la cuenta de ropa.

## El mercado de Farthest Frontier

- **El edificio:** el Market es 4x4, con 1 o 2 "grocers" y un radio de 13 casillas (15 la Market Square).
- **Quién reparte:** dentro del radio, los grocers llevan a domicilio comida, leña, agua, jabón, hierbas y lujos. Desde 0.8.0, "Fixed an issue with Grocers not stocking shelters in their work area". https://forums.crateentertainment.com/t/the-state-of-early-access-update-02/122168
- **Fuera del radio**, cada uno abastece su casa y deja lo que está haciendo.
- **Las quejas:**
  - "siempre queda una casa sin comida ni leña";
  - grocers que cruzan el mapa;
  - gente que se congela con leña en el almacén: unos 100 muertos en 0.9.7, y en 1.0 "en su casa llena de leña";
  - la v1.0.3 arregló que alguno no buscaba leña al llegar el frío.
  - https://forums.crateentertainment.com/t/death-by-cold/149646

## El mercado de Manor Lords

- **Quién atiende:** el mercado es un área. Cada familia del almacén o del granero arma un puesto de un bien, y desde 0.8.050 lo llena solo desde su propio almacén.
- **Cómo llega a las casas:** las familias no caminan al mercado; los bienes llegan a la parcela en el reparto del mes, para toda la región.
- **Si no alcanza:**
  - Antes cobraban primero los más cercanos: "houses closer to the Market get their needs fulfilled first".
  - La Update #8 volvió a un orden al azar.
  - Sin mercado no se reparte nada.
- **Las quejas:** las casas lejanas nunca reciben, y quedan puestos vacíos con años de leña en el almacén.

## Lo que se toma para Salmar

**El mercado (10·4b–d):**
- **Cómo reparte:** como Farthest Frontier, con repartidor físico y radio. A quién se le lleva primero va por urgencia (la casa con menos), no por distancia: así no queda una casa olvidada. La leña de una casa vacía va primero.
- **La red de seguridad contra el frío:** con frío y casi sin leña, la casa cubierta va a buscarla igual. Con la casa vacía y nada en camino, también. Nadie espera al mercader con frío ni con hambre.
- **Lo que se ve:** el radio con las casas que cubre (FF no tiene overlay oficial: los jugadores lo dibujan en sus planificadores).
- **Los avisos:** el de lo que le falta al puesto y no hay en las pilas, y más adelante el de la contradicción, "Casa de Ana: sin leña esta noche, y el almacén tiene 140".

**El ánimo (pieza siguiente)**, la propuesta de la investigación:
- **Ánimo por persona**, con el presente que pesa más que el recuerdo.
- **Las bandas:**
  - desesperado (0–19): trabaja −30 % y, si sigue 3 días así, se va, con un aviso de 2 días antes;
  - desanimado (20–39): trabaja −15 %, sin nacimientos ni llegadas;
  - tranquilo (40–59);
  - contento (60–79): trabaja +10 %, hay llegadas;
  - animado (80–100): trabaja +20 %, y las llegadas son más seguidas.
- **Las llegadas** por mar piden el ánimo de la aldea alto, una cama libre y comida.
- **A lo sumo una partida cada 5 días**, y nunca bajar de 6 personas.
- **El tooltip** con los números, el ahora y los recuerdos.
- **Los bebés** no cuentan la ropa.
