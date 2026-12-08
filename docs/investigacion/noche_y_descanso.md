# La noche y el descanso: cómo lo resuelven Farthest Frontier y Manor Lords (7-dic)

Pedido del usuario: "El gran problema es la noche, ¿cierto? ¿Por qué descansan? Manor Lords y Farthest Frontier no descansan, ¿cierto? Investigá cómo funciona eso para nosotros implementarlo." Lo investigó un agente aparte, con fuentes.

## Lo encontrado

- **Ninguno de los dos tiene sueño.** Lo dicen jugadores en foros y coinciden entre sí; no encontramos una declaración del desarrollador.
  - **Farthest Frontier** no tiene noche: un día pasa en unos 5 segundos y un año dura unos 20 minutos ([Steam](https://steamcommunity.com/app/1044720/discussions/0/3419936083034695788/), [foro de Crate](https://forums.crateentertainment.com/t/day-night-cycle/120354)).
  - **Manor Lords** tiene una noche "cosmética" que se prende en los ajustes, viene apagada, "no tiene efectos" y la gente "sigue trabajando de noche" ([hilo 1](https://steamcommunity.com/app/1363080/discussions/0/4355619963543699926), [hilo 2](https://steamcommunity.com/app/1363080/discussions/0/4355619963543669498)).
  - **Por qué a ellos no les pasa lo nuestro:** los dos cuentan meses y estaciones, no horas. Nadie "llega tarde a la noche".
- **Farthest Frontier sí tiene nuestro problema del viaje.** La gente vuelve a buscar comida o leña, y en invierno muere en el camino.
  - Lo resuelve con el **Refugio Temporal**, que da "un lugar cálido" a quien trabaja en minas o campamentos lejanos ([guía oficial](https://www.farthestfrontier.com/?p=1755)). Hubo errores ahí: [un refugio que no contaba en invierno](https://forums.crateentertainment.com/t/villager-seeking-shelter-far-away/143600).
  - Según un jugador, con hambre van a la comida más cercana (sótano, mercado, refugio) y guardan hasta 10 raciones.
- **Manor Lords:**
  - las familias producen en su propio terreno (huerta, gallinas, taller de nivel 2);
  - el mercado reparte a las casas, primero a las más cercanas ([GamerGuides](https://www.gamerguides.com/manor-lords/guide/basics/buildings/burgage-plots-guide-levels-designs-extensions-and-more), [Steam](https://steamcommunity.com/app/1363080/discussions/0/761807530750078462/)).
- **Against the Storm** probó mandar a la gente a su casa en los descansos y lo revirtió a las tres semanas, por "más microgestión, menos gracia y un miedo constante a ubicar mal las casas". Ahora van al fogón más cercano ([15-jun-2022](https://eremitegames.com/?p=237051), [7-jul-2022](https://eremitegames.com/hubs-update/)).
- **RimWorld** sí tiene sueño: con el descanso en 0 se desploman donde estén, y el suelo rinde el 80 % de una cama ([wiki](https://rimworldwiki.com/wiki/Rest)).

## Por qué nos pasa a nosotros

- El reloj cuenta horas y la hora de noche dura 9 s contra 20 s de día. La gente camina igual por segundo real, pero el hambre y la sed bajan por hora de juego.
- Así, de noche el reloj gasta comida y agua mientras las piernas casi no avanzan: 70 m de noche son 5 horas.
- Además, cada 24 horas se van 10 en dormir, y todos tienen que volver a su cama.

## Las opciones (análisis del agente y mío)

1. **Caminar igual de rápido por hora de juego, de día y de noche.** Es barato y se lleva la trampa de la madrugada. En contra: de noche se los ve ir 2,2 veces más rápido.
2. **La noche solo visual, como Manor Lords** (se trabaja igual; con opción de apagarla). Recupera las 10 horas, se pueden sacar las reglas de "no salir tarde" y las obras lejanas se vuelven posibles. Hay que redefinir el descanso.
3. **Descanso sin cama obligatoria:** con el descanso bajo, duermen un rato donde estén o en la carpa más cercana, rindiendo menos que en cama. El que trabaja lejos no camina para dormir. En invierno, dormir afuera tiene que pesar el calor.
4. **Carpa de obra** (el Refugio Temporal): comida, agua, leña y lugar para dormir junto a la obra lejana.
5. **Que la comida vaya hacia ellos** (el mercado o un carro que llene las casas).
6. **Acortar la noche:** solo un parche.
