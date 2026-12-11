# Fuentes de comida nuevas (10-dic)

Salen de la parte B de la fase 16 de Gemini (`revision_gemini_fase_16.md`). El usuario pidió hacerlas todas.

**Regla:** no facilitar el juego. Cada fuente pide un precio (trabajo, tierra, distancia, riesgo, estación, que se pudra)
y le da al jugador una decisión nueva. Todo número va marcado **PROPUESTO**: los decide el usuario.

**Ritmo:** una por vez, terminada y medida, con su propio cierre y su commit. Nunca las cinco mezcladas.

**El arte:** lo hace Gemini (lote 12, en `docs/CONTRATO_GEMINI.md`) con las imágenes de referencia de
`docs/referencias/prompt_fuentes_comida.md`. Mientras tanto se usan piezas que ya existen, de muestra.

## Orden (por riesgo, no por el ranking de Gemini)

| # | Fuente | Por qué en este orden |
|---|---|---|
| 1 | Secadero de pescado | Un taller más, del tipo de la carbonera; el clima ya existe |
| 2 | ~~Marisqueo~~ | Descartado por el usuario (10-dic): en `reinicio` el mar no tiene marea |
| 3 | Nasas y anguilas | Obra menor del pescador, con desgaste y podredumbre adentro |
| 4 | Huerta del patio | Toca el Decider (una tarea de la casa) |
| 5 | Cerdos en el bosque | Un animal nuevo con su conducta: lo más grande |

## Lo que toca una comida nueva y un edificio nuevo

Sacado de seguir el ahumado y el ahumadero por todo el árbol. Es la lista de control de cada fuente.

**Una comida:**
- `PeopleBalance.FOODS` (sacia, sed, vida, lleno, campamento);
- `FOOD_ICON` en `site_card.gd` e `ITEM_ICON` en `toolbar.gd`;
- `Marketplace.MEAT_FISH` si es carne o pescado;
- `ROT_COLOR` en `camp_view.gd`;
- `almacena` del granero;
- el modelo de su pila (`pila_<comida>.glb`);
- las pruebas de comida (`test_mercado_area`, `test_tanda_reglas`).

**Un edificio:**
- `Sites.BUILDINGS` (pide, trabajo, radio, puestos, oficio, sólido, pilas, armazón);
- `build_menu.gd` (su grupo) y `build_tool.gd` (su tecla);
- `professions_window.gd`;
- `town_hall.gd` (qué nivel lo desbloquea);
- `Crafts` si es taller y `Storage` (sus insumos no se mueven);
- `Decider` (su trabajo) y `SiteStatus` (sus carteles);
- `sites_view.gd` si tiene algo que se mueve;
- los modelos (el edificio y `armazon_<edificio>.glb`);
- `partida_emulada.gd` si el jugador emulado lo pone;
- `sonda_vitrina.gd`.

## Cuándo está lista una fuente

1. Lógica pura con pruebas. Cada prueba falla si se deshace lo que prueba.
2. Una sonda propia con fotos, que **mide a cuántas personas alimenta un trabajador** por estación. Se compara con la
   tabla A.3 de Gemini (bayas 2.8, pesca 4.6–5.4, caza 1.9, nabo o habas 4–5 por labrador). Si da mucho más que lo que ya
   hay, facilita: se ajusta antes de seguir.
3. La suite, las sondas que toca, el revisor independiente, la documentación y el commit.

El jugador emulado no las construye, así que `aldea.sh` no las prueba: lo que vale es la sonda de cada una.

## 1. Secadero de pescado al viento (*hjell*)

- **Qué era:** bastidores de palos al aire en Noruega, Islandia y las Feroe. El pescado se secaba con viento frío,
  sin sal ni leña. La lluvia o el calor lo pudrían en los palos.
- **En Salmar:**
  - un taller abierto de bastidores (no una casa), desde el ayuntamiento nivel 2 como el saladero, cerca del pescador;
  - el trabajador cuelga una tanda de pescado fresco y espera;
  - seca con aire entre 0 y 10 °C y sin lluvia; el viento lo apura;
  - con lluvia fuerte o más de 12 °C la tanda se pierde de a poco;
  - con helada fuerte no avanza.
- **Precio y decisión:** no gasta sal ni leña, pero bloquea el pescado tres días, pierde la sexta parte y apuesta contra
  el tiempo. Es la tercera forma de guardar el pescado (saladero: verano seco y sal; ahumadero: leña; secadero: frío seco).
- **Números (los eligió el usuario el 10-dic, entre variantes medidas con el clima del juego):**

  | | |
  |---|---|
  | Obra | 4 madera, 1 puesto, ayuntamiento nivel 2 |
  | Tanda | 12 pescados frescos → 10 pescados secos |
  | Secado | 48 h entre 0 y 12 °C sin lluvia; +30 % con viento |
  | Daño | −25 % de la tanda por cada 6 h de lluvia (≥ 0.3) o aire > 16 °C |
  | Cuelga | solo con aire ≤ 12 °C y sin lluvia (con calor o lluvia, el secador espera) |
  | `pescado_seco` | sacia 38, sed −6, vida 180 días |

- **Por qué no los del plan:** con 72 h, 0–10 °C y daño sobre 12 °C daba 8 secos por año. Las tardes de primavera y otoño
  pasan los 12 °C (medias 11 y 9 con ±5 por día) y el invierno dura 7 días. Medido con `tools/sondas/medir_secadero.gd`
  (el clima real, hora por hora, 4 semillas × 3 años, secador ideal que siempre tiene pescado):

  | Estación | Horas que seca | Horas que arruinan | Tandas por año | Secos por año |
  |---|---:|---:|---:|---:|
  | Primavera | 58 % | 14 % | 1,9 | 14,4 |
  | Verano | 8 % | 59 % | 0,5 | 0,8 |
  | Otoño | 61 % | 9 % | 1,8 | 9,0 |
  | Invierno | 45 % | 0 % | 1,3 | 12,0 |
  | **Año** | | | **5,5** | **36,2** |

  36 secos por año son unos 18 días-persona de comida guardada, y unos 33 frescos se pierden por el tiempo. Un pescador
  saca unos 290 frescos por año (tabla A.3 de Gemini): el secadero guarda un octavo de eso. No facilita: es una forma
  de guardar pescado sin sal ni leña, lenta y que apuesta contra la lluvia.
- **Hecho (10-dic):** `src/work/drying.gd` (puro), el edificio, el trabajo en el Decider y PeopleSim, el tiempo por hora
  (`Sites.dry_racks`), el guardado, la ficha, los carteles y la vista (`Pescado_Fresco`/`Pescado_Seco` del modelo).
  Pruebas: `test/unit/test_secadero.gd`. Sonda con fotos: `tools/sondas/sonda_secadero.gd`.
- **Falta:** el modelo y el ícono (lote 12 de Gemini; hasta entonces, el puesto de pescado y el ícono del saladero) y la
  pila del pescado seco en el granero (no tiene lugar libre: el índice de cada pila es su id, así que va al final cuando
  llegue el modelo).

## 2. Marisqueo con la marea (descartado)

**Descartado por el usuario el 10-dic.** Dependía de la marea baja, y en `reinicio` el mar tiene nivel fijo (la
`TideSystem` era de la versión de antes del reinicio). Se pasó a las nasas. Lo de abajo queda como registro.

- **Qué era:** mejillones, lapas y berberechos en las rocas de la bajamar, en las costas frías del Atlántico Norte
  (los concheros medievales). Es trabajo duro, frío y mojado, de poco alimento por kilo, y se agota si se raspa todo.
- **En Salmar:**
  - **Dónde:** un recurso nuevo de `Harvest` (`marisco`) sobre rocas de costa de mar, ni en playa limpia ni en lago.
  - **Quién:** lo juntan los peones marcados, o la choza del mariscador.
  - **Cuándo:** solo con la marea baja (dos ventanas por día) y nunca con temporal.
  - **El costo:** trabajar mojado baja el calor como la lluvia: en otoño e invierno, sin abrigo, resfría.
- **Precio y decisión:**
  - Se pudre en un día: no se guarda para el invierno.
  - El invierno se salva a costa de resfríos (curandera, hierbas).
  - Raspar toda la costa el primer año la deja vacía el segundo.
- **Números PROPUESTOS:**

  | | |
  |---|---|
  | Choza del mariscador | 3 madera, 2 puestos, zona 35 m; un cobertizo con cestas, no una casa |
  | Roca | 3 por recogida, 18 s; 8 a 10 recogidas y tarda 14 a 21 días en volver |
  | Marea baja | 2 ventanas por día de ~4 h |
  | `marisco` | sacia 18, sed +2, vida 1.2 días |

## 3. Nasas y anguilas

- **Qué era:** nasas de mimbre en orillas de agua dulce y en estuarios. La anguila era muy valiosa (el *Domesday
  Book* cuenta cientos de miles por año). Pica sobre todo en otoño, en noches de lluvia.
- **En Salmar:**
  - una obra menor, la nasa, en la orilla de un lago o una desembocadura, que atiende el pescador;
  - se revisa de a poco;
  - si nadie la revisa en 2 días, lo atrapado se pudre adentro;
  - se gasta y pide lino para repararla.
- **Precio y decisión:**
  - Gasta lino, el mismo de la ropa y los arcos.
  - Rinde en otoño, cuando todo compite por el trabajo.
  - Revisarla con lluvia fría moja y enfría.
- **Números PROPUESTOS:**

  | | |
  |---|---|
  | Nasa | 2 madera + 1 lino; ayuntamiento nivel 2; obra menor sin puesto |
  | Quién | el pescador cuya choza la cubre con su zona (22 m); dos no van a la misma |
  | Pique por nasa y día | primavera y verano 0,5; otoño 1,75; ×1,5 con lluvia; invierno 0 (el lago se hiela) |
  | Revisión | con 2 adentro, o con 1 que lleva 36 h; tarda 20 s |
  | Se pudre | lo de adentro, a las 48 h de la primera anguila |
  | Desgaste | se rompe a las 10 revisiones; se repara con 1 lino |
  | `anguila` | sacia 45, vida 2,5 días |

- **Medido** con `tools/sondas/medir_nasas.gd` (la lluvia real hora por hora, 4 semillas × 3 años, un pescador ideal
  que la revisa en cuanto toca): **19 anguilas por nasa y año** (primavera 2,5, verano 3,7, otoño 12,4, invierno 0,8 de
  lo que quedó del otoño), 1,5 por revisión, 17 por lino. Son unos 11 días-persona por nasa; con tres, unos 33. Un
  pescador saca unos 290 pescados por año: es un agregado chico y de otoño, que pide ir a la orilla de un lago.
- **Los lagos:** todas las semillas medidas los tienen (unos 100 lugares de pesca de lago cada una), pero el más cerca
  queda a 88–182 m del campamento: las nasas piden una choza del pescador junto a un lago.
- **Hecho (10-dic):** `src/work/traps.gd` (puro), la obra (solo pide el centro en seco: la capa del lago se mete
  varios metros tierra adentro y ninguna obra con la regla general entraba en la orilla), el trabajo del pescador
  (`Decider.trap_job_of`, antes que la pila llena o la zona sin peces), el paso `nasa`, el tic por hora
  (`Sites.tend_traps`), el guardado, la ficha y la vista (`Sumergida`/`Rota`). Pruebas: `test/unit/test_nasas.gd`.
  Sonda con fotos: `tools/sondas/sonda_nasa.gd`.
- **Falta:** la receta del ahumadero (4 anguilas + 2 leña → `anguila_ahumada`): agrega una pila a un edificio que ya
  existe, va aparte. El modelo, la pila y el ícono (lote 12 de Gemini; hasta entonces, la estaca del cementerio, la tina
  del pescado fresco y el ícono del pescador). La anguila no entra al granero (no tiene lugar para su pila).

## 4. Huerta del patio (la activa)

- **Qué era:** las parcelas de atrás de las casas campesinas (*tofts*, *crofts*), con coles, puerros, cebollas, guisantes
  y hierbas para el potaje, trabajadas por la familia. Daban frescura y variedad, nunca el cereal.
- **En Salmar:**
  - Se abre desde la ficha de una casa de nivel 2 o 3 (las del lote 0 v2 ya traen los surcos). La choza no.
  - Los adultos de la casa le dedican un rato por día en primavera y verano: una tarea de la casa en el Decider, que les
    quita tiempo de su puesto.
  - Gasta agua de la casa.
  - Da verduras a la despensa de esa casa; en invierno, nada.
- **Precio y decisión:**
  - Le saca horas al oficio de esa familia.
  - Pide un pozo cerca.
  - No resuelve el invierno: sirve para el verano y para la variedad.
- **Descartada en voz alta:** la huerta que produce sola, porque cada casa imprimiría comida gratis.
- **Números PROPUESTOS:**

  | | |
  |---|---|
  | Abrirla | 2 madera + 3 semillas de nabo |
  | Trabajo | ~1.5 h por día de un adulto de la casa, en primavera y verano |
  | Agua | 0.5 por día de la casa |
  | Rinde | ~25 a 35 raciones por año y por casa |
  | `verduras` | sacia 20, sed +4, vida 10 días, helada 0.7 |

## 5. Cerdos en el bosque (montanera) y la matanza de otoño

- **Qué era:**
  - En la Europa atlántica y nórdica, el cerdo engordaba en otoño con bellotas y hayucos del bosque (*pannage*), sin
    comer el grano del pan.
  - En noviembre se mataba casi toda la piara para salar o ahumar; quedaban unas pocas cerdas.
  - El *Domesday Book* medía los bosques por los cerdos que mantenían.
- **En Salmar:**
  - **La porqueriza:** un cobertizo bajo con cerca de troncos y barro, con una zona de bosque como la de la recolectora.
  - **Primavera y verano:** los cerdos hozan en el bosque y nacen crías si hay dos adultos o más.
  - **Otoño:** engordan según los árboles maduros que siguen en pie en su zona.
  - **La matanza:** al cerrar el otoño el jugador elige cuántos matar, dejando al menos 2.
  - **Invierno:** los que quedan comen del comedero; sin comida, se mueren.
  - **Los lobos:** los cerdos en el bosque los atraen.
- **Precio y decisión:**
  - Talar el bosque cerca arruina la montanera.
  - La matanza vuelca mucha carne que se pudre en 3 días si el saladero o el ahumadero no están listos.
  - Matar todo te salva un invierno y te deja sin crías.
- **Números PROPUESTOS:**

  | | |
  |---|---|
  | Porqueriza | 6 madera, 1 puesto, ayuntamiento nivel 2, zona 45 m |
  | Piara | 4 al empezar, tope 8 |
  | Engorde pleno | 15 árboles maduros en la zona |
  | Cerdo carneado | 28 de carne |
  | Invierno | 0.6 nabo o 0.4 grano por día y por cerdo |
