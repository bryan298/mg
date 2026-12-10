# Plan: la comida cruda, lo que guarda cada puesto, el invierno y la piedra (9-dic)

> **Decidido por el usuario (9-dic, a la noche):**
> - **No se cocina:** como Manor Lords, el pescado y la carne se comen como están. La sección A queda descartada.
> - **Se hacen** el tope por puesto, el tercio de pesca en invierno y los pedreros (1 piedra por roca).
> - **En invierno, un tercio del pescado:** cada pesca da 1 en vez de 3 y tarda lo mismo. La primera versión, que tardaba el triple, dejaba al pescador horas al frío.
> - **La leñera queda sin tope:** su meta de leña para el invierno ya la para.
> - **El tope es 24 en todos los puestos:** el mismo `Crafts.FULL` que ya tenían los talleres (también la cantera, el
>   barrero y la mina), la carbonera y los corrales. Este plan decía que no había tope, y era un error: solo les faltaba
>   a los que juntan (leñador, leñera, recolectora, pescador), al cazador, a la salina y al saladero. La granja no tiene.
>   Al llenarse avisa una vez y dice quién lo vacía.
> - Los valores distintos por puesto de la sección B (30, 20, 16) no se usaron: una sola regla para todos.

Pedido del usuario después de jugar su primera partida:
- "no se puede comer un pescado crudo";
- los puestos tienen que tener un tope de lo que guardan, como en Manor Lords;
- en invierno tiene que salir mucho menos pescado;
- falta poner más piedras juntas.

Antes de seguir pidió el plan entero, mirando cómo lo hacen Manor Lords y Farthest Frontier.

## 0. Lo que ya está escrito (sin commitear, con pruebas)

| Qué | Cómo quedó | Decidido por el usuario |
|---|---|---|
| Pesca en invierno | Tarda el triple en picar: sale un tercio (`FISH_WINTER` 3,0; antes 1,35) | "Un tercio" |
| Pedreros | 6 grupos de 5 a 8 rocas, el primero a menos de 150 m del campamento. Solo en partidas nuevas: la vegetación tiene versión y una partida vieja se rearma sin ellos, así no cambia lo cosechado ni caen rocas encima de las obras | "Pedreros de 5 a 8" |
| Tope por puesto | Pescador, recolectora y cazador: con su pila llena (24) dejan de juntar y esperan, diciendo por qué | "24, la pila llena" |

Faltaba cocinar. Se frenó ahí para hacer este plan.

## 1. Cómo lo hacen Manor Lords y Farthest Frontier

| Tema | Manor Lords | Farthest Frontier |
|---|---|---|
| **Comida cruda** | El pescado figura como comida cruda y se come así. La carne también. No hay cocina. | La carne y el pescado crudos se pueden comer, pero dan **intoxicación** (una enfermedad). El ahumadero los conserva: 15 crudos y 1 de leña dan 15 ahumados. |
| **Lo que guarda un puesto** | Cada edificio tiene un depósito chico (oficial: el campamento de caza 36 de comida y 12 de lo demás; la recolectora 50). Lleno, **la familia deja de trabajar** y sale el aviso "Generic Storage Full". | El puesto guarda lo suyo. Lleno, **el que produce lo lleva** al depósito más cercano que lo acepte, y los peones lo mueven entre depósitos. |
| **Quién lo vacía** | La gente del granero (comida) y la del almacén (lo demás) va a buscarlo. | El productor lo lleva al llenarse; los peones mueven entre depósitos. |
| **Dónde se guarda y cuánto dura** | Granero (500 de comida): baja la pudrición del pescado de "alta" a "media". En la choza del pescador se pudre rápido. Almacén: 250. | El sótano (root cellar) conserva mejor la carne y el pescado; el ahumado dura años ahí. Lo crudo se pudre rápido. |
| **Invierno** | No hay bayas. La caza es la comida principal del invierno. Cada casa come el doble en invierno. | La pesca en invierno está en discusión entre jugadores: unos dicen que con el lago helado no se pesca. Una choza da 250 a 350 pescados por año y el lago se agota y se repone. |
| **Piedra** | Afloramientos de piedra en la superficie, para el campamento de piedra, y vetas ricas bajo tierra para la cantera. | Piedras grandes y chicas por el suelo, que se juntan; la cantera infinita llega más adelante. |

Fuentes: foros y guías de 2024–2026 más la wiki oficial de Manor Lords. Están en la respuesta del chat del 9-dic. Ninguno de los dos juegos tiene una cocina de casa: cocinar es diseño propio de Salmar.

## 2. Cómo está hoy Salmar

- **Comida:** todo se come tal cual:
  - galleta, pescado salado, queso, manzanas, bayas, pescado fresco, nabos, habas, carne, ahumados, pan, huevos, leche, grano.
  - Se come de las pilas cercanas, de la despensa de la casa (hasta 12, llenada de pilas a menos de 70 m) o del puesto del mercado.
- **El campamento no tiene fuego:** el 3-dic el usuario eligió arrancar "como Manor Lords, sin fogata". Las mantas están "junto al fuego" solo en los comentarios.
- **Lo que guarda cada puesto:** los talleres, la carbonera y los corrales ya tenían tope (`Crafts.FULL`, 24). Los que juntan, el cazador, la salina y el saladero no tenían: la pila crecía sin límite y solo frenaba la **meta** del edificio, que es opcional, cuenta lo de toda la aldea y viene apagada. (Corregido el 9-dic: la primera versión de este plan decía "sin tope" para todos.)
- **Quién vacía:**
  - **El granero** (despenseros, tope 200, de a 6) y **el almacén** (almaceneros, tope 200) van a buscar a las pilas de los talleres, a hasta 130 m; lo que se pudre, a hasta 80 m. El que produce no deja su puesto: es como Manor Lords.
  - **También sacan de las pilas:** la gente al comer, la despensa al llenarse, el mercader y los peones (lo que llevan a las obras).
- **Pudrición:**
  - **Al aire,** la mitad cada "vida" días: el pescado fresco cada 2 días a 15 °C, el doble de rápido a 25 °C y +60 % con lluvia.
  - **Bajo cero** casi nada.
  - **Granero y despensa:** a la mitad de velocidad.
  - **Conservas:** el ahumado dura 60 días, el salado 160.
- **Invierno:**
  - las bayas no dan;
  - el lago se hiela y el mar no;
  - la caza sigue igual;
  - el hambre no sube en invierno.
- **Piedra:**
  - Las rocas sueltas de las laderas dan 1 piedra cada una.
  - La cantera saca de yacimientos que se agotan.
  - Lo que se pide al principio es poco: ayuntamiento 4, pozo 4, granero 2, almacén 2; después cementerio 17 y niveles del ayuntamiento 4, 8 y 12.

## 3. Lo que recomiendo, todo junto

### A. La comida cruda se cocina en casa, al fuego

- **Qué es crudo:** el **pescado fresco y la carne**. Son los mismos que Farthest Frontier castiga por crudos. Lo demás se come como está:
  - las bayas, las manzanas, los nabos, el queso, la galleta, el pan, los ahumados y el salado;
  - los huevos y la leche: se podrían sumar después si el usuario quiere.
- **Dónde se cocina:** en una **casa con leña**. La gente lleva lo crudo a la despensa, igual que lo demás, y lo come ahí. **Cocinar gasta leña:** un atado cada 10 raciones crudas (PROPUESTO). Es poco al lado de lo que quema una casa en invierno (1,5 a 2 por día), pero ata la pesca y la caza a la leña.
- **Sin casa (en la manta): no come crudo.** Come lo demás. Se respeta "sin fogata" del 3-dic. Si el usuario quiere el fuego del campamento, es un objeto nuevo que gasta leña de una pila del campamento: se puede, pero contradice esa decisión.
- **Lo crudo ya no se come:**
  - de las pilas (la choza del pescador, la cabaña del cazador, el granero);
  - del puesto del mercado;
  - de una despensa sin leña.
- **Lo que hay que cuidar en el código** (las reglas que ya costaron muertes):
  - "¿hay comida?" (`_food_left`, el corte por hambre) no cuenta lo crudo que no se puede cocinar, o cortaría a alguien para mandarlo a una comida que no puede comer;
  - la despensa no se llena de crudo si la casa no tiene leña, porque se pudriría ahí sin poder comerse;
  - el hambre fuerte busca lo que sí puede comer.
- **Lo que no cambia:** el ahumadero y el saladero vuelven el crudo en conserva que se come como está. Es la manera de comer pescado o carne lejos de una casa con fuego, y de guardarlos para el invierno.
- **Alternativa descartada** (la de Farthest Frontier): comer crudo, pero con riesgo de enfermarse. El usuario dijo "no se puede comer crudo".

### B. Cada puesto guarda poco, como Manor Lords

- **Ya hecho para la comida:** el pescador, la recolectora y el cazador paran con 24 en su pila.
  - Manor Lords guarda más: 36 el campamento de caza y 50 la recolectora.
  - Con 24 hace falta antes un granero cerca. Si se queda corto, se sube.
- **Recomiendo extenderlo a todos los puestos que producen,** con el tope en la ficha de cada edificio (`guarda` en `Sites.BUILDINGS`) y no en el tamaño con que se dibuja la pila. Valores PROPUESTOS, para que el usuario decida:
  - leñador (troncos): 30;
  - leñera (leña): 30;
  - cantera (piedra): 20;
  - salina (sal): 16;
  - barrero (arcilla): 16;
  - mina (mineral): 16;
  - lo que sale de los talleres: 24 cada cosa;
  - la granja no, porque la cosecha no espera.
- **Cuando está lleno:** la gente del puesto espera ahí, con el porqué en la ficha y un aviso ("la choza del pescador está llena: falta un granero cerca"). Lo vacían:
  - el granero (comida) y el almacén (lo demás);
  - la despensa, el mercado y los peones que llevan material a las obras.

  Es lo de Manor Lords. Lo de Farthest Frontier (que el productor lo lleve solo) quita el problema que el usuario quiere que exista.
- **La meta sigue como está:** la meta es lo de toda la aldea y el tope es lo de ese edificio. Cualquiera de las dos lo para.

### C. Dónde se guarda

- Se queda como está: granero y despensa conservan el doble, y el frío conserva.
- Más adelante, si el usuario quiere, un **sótano** como el de Farthest Frontier, que conserve todavía mejor lo crudo. No es para ahora.

### D. El invierno

- **Pescado:** un tercio. Ya está hecho.
- **Bayas:** nada, como ya estaba.
- **Caza:** sigue, como en Manor Lords, donde es la comida del invierno. Ahora la carne pide leña para cocinarse.
- **No recomiendo** el "doble de comida en invierno" de Manor Lords: se suma al frío y a la pesca reducida.

### E. La piedra

- **Pedreros:** hechos, solo en las partidas nuevas.
- **Cada roca da 1 piedra.** Un pedrero da 5 a 8, que alcanza para lo del principio (pozo, ayuntamiento, granero = 10). Recomiendo dejarlo en 1: la cantera es para después. Si se queda corto, 2 por roca.
- Tu partida de hoy (semilla 751704, guardada antes) no los va a tener. Una partida nueva, sí.

## 4. Orden de trabajo

1. **A, cocinar:** la regla, lo que se come y dónde, la despensa, el corte por hambre, la leña de cocinar y la ficha de la casa. Pruebas que caen con cada parte deshecha.
2. **B, el tope de todos los puestos:** `guarda` por edificio, lo de comida que ya está y el aviso. Pruebas.
3. **Las sondas del área:** despensa, pesca, caza, granero, mercado, leña, frío y cosecha. Un revisor independiente.
4. **Una corrida de las cuatro aldeas al final**, con todo junto: el jugador emulado tiene que poner granero cerca del pescador, o el tope lo frena.
5. **Documentación:** `docs/ALDEANOS.md` (decisiones), el devlog y `POR_MEDIR.md`. Commit solo si el usuario lo pide.

## 5. Lo que tiene que decidir el usuario

1. **Qué es crudo:** ¿pescado fresco y carne (recomendado), o también huevos?
2. **El que duerme en la manta:** ¿no come crudo (recomendado, respeta "sin fogata"), o se agrega el fuego del campamento con leña?
3. **La leña de cocinar:** ¿un atado cada 10 raciones (recomendado), más o nada?
4. **El tope del resto de los puestos:** ¿los valores de B (recomendado), otros, o solo los de comida?
5. **La piedra por roca:** ¿1 (recomendado) o 2?
