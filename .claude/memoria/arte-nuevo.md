# Arte nuevo: rehacer todo en el estilo de las referencias

Pedido del usuario del 1-dic. Las referencias están en `docs/referencias/`:
- `estilo_plaza_rey.jpg`: el señor arenga a la aldea en la plaza;
- `estilo_aldea_multitud.jpg`: la multitud con niños y ancianos, el mercado y la forja;
- `estilo_personajes_y_animales.jpg`: rey, herrero, aldeana anciana, guardia, perro, oveja, gato, gallina, vaca, caballo, buey con carro y cabra.

## Avance
- **1-dic, primera pieza hecha y en el juego:** el aldeano y la aldeana de bloques.
  - **Script:** `tools/blender/salmar_personaje_bloques.py`.
    - Uso: `-- assets/characters/villager_salmar.glb <salida> [render] [mujer]`.
    - Salen `aldeano_bloques.glb` y `aldeana_bloques.glb`, y con `render` las fotos de estudio `bloques[_mujer]_quieto/caminando.png`.
  - **Método:** opción A. Cada bloque facetado se alinea a su hueso del rig Mixamo con 100 % de peso, así heredan las 7 animaciones. Unos 1.700 triángulos por modelo.
  - **Proporciones:** cabeza ×1,18. Las articulaciones se solapan (`ext`). La mujer lleva el vestido largo con vuelo, para que las piernas queden adentro.
  - **En el juego:**
    - `Villager3D.VILLAGER_MODEL_MALE/FEMALE` apuntan a los de bloques, y `RivalUnit.MODEL_M` también.
    - `VillagerOutfit` reconoce el modelo de bloques (tiene superficie "pelo"): tiñe piel (color liso), pelo y botas, y no le cuelga los tocados viejos.
  - **Verificado:** con `tools/sondas/sonda_aldeanos_cerca.gd`, y el usuario vio las capturas.
- **1-dic, segunda pieza hecha y en el juego:** niños y ancianos.
  - **Variantes del script:** `nino` y `anciano`, que se combinan con `mujer`. Salen `aldeano/aldeana_nino_bloques.glb` y `aldeano/aldeana_anciano_bloques.glb`.
  - **Niño:** cabeza ×1,45 y sin barba; la nena con el pelo suelto y trenzas.
  - **Anciano:** calvo, con barba larga y bastón; la anciana con cofia, chal y bastón.
  - **En el juego:** `Villager3D.model_for(gender, age)` elige el modelo (niño < 14, anciano ≥ 55). `apply_body_scale` lo cambia al cumplir esas edades, y `VillagerOutfit` les pone canas a los de 55 o más.
  - **Verificado:** en el juego (Nerea de niña, Lope a los 66).
- **1-dic, tercera tanda hecha y en el juego:** animales, armaduras, armas y animaciones (detalle en el devlog).
  - **Animales:**
    - `tools/blender/salmar_animales.py` genera `assets/animales/<especie>.glb`: gallina, perro, gato, oveja, cabra, cerdo, vaca, caballo, buey y carro.
    - Animaciones: quieto, caminar, correr, comer, morir, y sentarse (perro y gato).
    - En la aldea con `FarmAnimals` y `FarmAnimal`, según lo construido.
  - **Armaduras:** banderas `cuero`, `cota` y `placas` en `salmar_personaje_bloques.py`. `Villager3D.model_for(gender, age, armor)` elige el modelo. Placas nueva en `CombatData` (séquito).
  - **Armas:** `tools/blender/salmar_armas.py` genera `assets/armas/` (lanza, espada, espada de sal, garrote, escudo con blasón). `WeaponMeshes.attach_blocky` las cuelga de la mano.
  - **Animaciones de la gente:** 6 nuevas (talar, cavar, comer, sentado, tajo, estocada), más las 7 del rig, en los 12 modelos. `VillagerVisual` las elige por estado y arma.
  - **Sondas:** `sonda_animales.gd`, `sonda_animaciones.gd` y `sonda_ejercito.gd` (con armaduras).
- **2-dic, el señor:** variante `senor` (corona, túnica púrpura y oro, capa) en `assets/characters/senor_bloques.glb`. `LordMode` la usa con sus animaciones. Sonda: `tools/sondas/sonda_senor.gd`.
- **2-dic, sombreros de oficio:** `tools/blender/salmar_sombreros_bloques.py` genera `assets/characters/accesorios/*_bloques.glb`. Los usa `VillagerOutfit.BLOCK_HATS` en los modelos de bloques sin armadura. Sonda: `tools/sondas/sonda_sombreros.gd`.
- **2-dic, salvajes:** ciervo, cierva y lobo de bloques en `assets/animales/`. Los usan `Deer3D` y `Wolf3D` (traducen los nombres de animación). El oso y el jabalí no existen como entidades en el juego. Sonda: `tools/sondas/sonda_salvajes.gd`. Para hojas de fotos: `tools/sondas/hoja.py`.
- **2-dic, árboles:** `salmar_arboles.py` (`oak2`, `pine2`, `birch2`, `FACETED`) con copas facetadas color salvia. Mismo contrato de archivos y materiales.
- **2-dic, suelo:** `salmar_suelo.py` (`rock2`, `bush2`, `flowers2`, todo con caras planas). Mismos 14 archivos en `assets/ground/salmar/`. Sonda: `tools/sondas/sonda_suelo.gd`, con cámara propia (`_mirar`).
- **2-dic, caminos y pasto:** `camino.gdshader` empedrado (Voronoi con bisel por normal falsa, borde transparente); `terrain.gdshader` y `grass_blade.gdshader` en oliva suave. Sonda: `tools/sondas/sonda_caminos.gd` (`_sin_lluvia` fija el clima).
- **2-dic, casas:** `salmar_kit.py` con revoque crema (`Adobe`), ventanas con marco y cruz, puertas de tablas, barril panzón, `props_crate`, yunque con forma y pozo de dos hiladas con tejadillo (estaba girado al revés). Sonda: `tools/sondas/sonda_casas.gd`. El campamento (`camp`) sigue con la carpa y la fogata de Kenney (`BuildingVisuals.MODEL_CAMP_*`).
- **2-dic, campamento y capucha:** `camp_tent` y `camp_fire` en el kit (la vela sobre un remo, la fogata con trípode), que usa `BuildingVisuals._make_camp_visual`. La capucha de bloques, escalonada para que no parezca una caja. Sondas: `sonda_campamento.gd` y `sonda_sombreros.gd`.
- **Lo que sigue en personas:**
  - ~~**Encorvar a los ancianos**~~: hecho en el reinicio (`Stoop`: `PeopleView` hornea a los `_anciano` encorvados).
  - **Más animaciones:** pescar, dormir, cargar; el ciclo de los animales salvajes.
  - **El buey que arrastra el carro** caminando (hoy el carro queda quieto junto al leñador).
  - **LOD lejano (2-dic):** los impostores del LOD 2 están APAGADOS en `VillagerManager3D`, así que la gente a más de 60 m desaparece. Las mallas estáticas ya se regeneraron desde los de bloques (`sonda_lod.gd`). Falta que el usuario decida si se encienden.
  - **Variedad:** peinados y barbas con varias formas, no solo colores.

## Qué se ve en las referencias (guía de estilo)
- **Forma:** low-poly facetado "de bloques", con caras planas y biseles suaves. Nada de mallas lisas ni realistas.
- **Personas:**
  - **Proporciones:** algo chibi, con la cabeza grande (~1/4 de la altura) y cúbica.
  - **Cara:** cejas marcadas, ojos chicos, nariz en bloque. Barbas y pelos en bloques.
  - **Cuerpo y ropa:** manos y pies simples. Ropa por piezas: túnica, cinturón, delantal, capa, calzas y botas.
  - **Variedad:** niños (más chicos, cabeza proporcionalmente mayor), ancianos (pelo blanco, algo encorvados, canasta o bastón), herrero con delantal de cuero, guardia con cota de malla, casco y lanza, y el señor (el rey) con corona, capa y túnica púrpura y oro.
- **Animales:** del mismo estilo facetado: perro, gato, oveja, gallina, vaca (manchas), caballo (con riendas), buey con yugo y carro, cabra. También cerdo, ciervo, lobo y jabalí, aunque no salgan en la imagen.
- **Mundo:**
  - **Árboles:** copa poliédrica redonda verde salvia, sobre un tronco marrón simple.
  - **Plazas:** de adoquines de piedra.
  - **Props:** barriles, cajas, pozo de piedra, yunque, puestos de mercado y forja.
- **Paleta:** tierra cálida y apagada: marrones, ocres, verde oliva, gris piedra y crema de los muros.
- **Luz:** cálida y suave, con sensación de diorama.
- **Casas:** entramado con muro crema y techos de teja o paja. **Son las que ya tenemos y le gustan**: se conservan y se pulen (biseles, tejas, ventanas con marco, chimeneas, detalles).

## Inventario a rehacer (todo menos las casas)
1. **Personas:** hombre y mujer adultos, niño y niña, anciano y anciana, el señor, el guardia o soldado (Salmar de glasto, el rival de granate), y oficios con su prenda (herrero, campesino, pescador…). Hoy son el modelo del usuario (`medieval_villager.glb`) re-teñido.
2. **Animales de granja:** gallina, vaca, oveja, cabra, cerdo, caballo, buey con carro, perro y gato.
   - **No existe sistema de ganadería:** no hay ganado, corrales ni establos (buscar en el GDD antes de diseñarlo).
3. **Animales salvajes:** ciervo, lobo, oso y jabalí. Hoy son `deer.glb` y `wolf.glb` de abril; `bear.glb` no se usa.
4. **Vegetación:** los árboles (roble, pino, abedul) en copa facetada, las matas, el pasto y las flores. Hoy salen de `tools/blender/salmar_arboles.py` y `salmar_suelo.py`, y el usuario los encuentra feos.
5. **Terreno y props:** colores del terreno, adoquines en la plaza y los caminos, barriles, cajas, carretas, pozo, yunque y mercado.
6. **Otros:** barcos, faro y lo demás del kit, para que haga juego.
7. **Pulir las casas** del kit (`tools/blender/salmar_kit.py`, `assets/buildings/salmar/`).

## Cómo (decidir en la prueba)
- **Pipeline:** propio en Blender por script (`tools/blender/`), sin servicios externos. El estilo de bloques se presta: son piezas rígidas.
- **Opción A: el rig Mixamo de `villager_salmar.glb`.**
  - **Cómo:** cada pieza rígida pesa 100 % a un hueso y hereda sus 7 animaciones (`Idle_3`, `Walking_4`, `Run_5`, `Take_2`, `Building_6`, `Dead_1`, `shot_arrow`).
  - **Ojo:** el rig en reposo está casi arrodillado. Hay que modelar en la pose `Idle_3` y "des-deformar" a reposo, como hace `aldeana_esqueleto.py`.
  - **Límite:** las proporciones chibi chocan con el largo de los huesos (las piernas no se acortan sin tocar el rig).
- **Opción B: rig propio simple, con animaciones por keyframes desde el script.**
  - **Animaciones:** quieto, caminar, correr, trabajar, morir y disparar.
  - **A favor:** control total de las proporciones.
  - **En contra:** hay que mantener los nombres de animación que usa `VillagerVisual.ANIM_*`, o mapearlos.
- **Animales:** siempre rig propio por especie (cuerpo, cuello, cabeza, patas en dos segmentos, cola) con ciclos procedurales: quieto, caminar, comer o picotear, huir y morir.
- **Integración:**
  - mantener los nombres de material de la ropa (`tunica`, `pantalon`, `Cinturon`, `piel`, `barba`…) para que `VillagerOutfit` siga tiñendo por oficio;
  - frente a +Z;
  - escala de unos 1,68 m para el adulto;
  - LOD lejano estático (hoy `aldeano_estatico.glb`).
- **Si lo propio no alcanza la calidad:** packs CC0 del mismo estilo (Quaternius, KayKit). Requiere el permiso del usuario para descargar, con archivo, fuente y tamaño.

## Verificación
- **Mirar de cerca:** con `sonda_aldeanos_cerca.gd` (los 8 del arranque en fila, en un claro, tres ángulos), comparando lado a lado con las referencias.
- **Mostrarle al usuario:** la prueba antes de producir todo.
- **Rendimiento:** medirlo con la aldea llena. Hoy anda a ~100 FPS a 1600×900.

## Medidas del rig actual (si se usa la opción A)
- **Ejes de la cabeza:** en el espacio local de `mixamorigHead` (`Idle_3`), la cara mira a +Z y arriba es +Y. En Blender, exportando Y-up, la cara mira a −Y y arriba es +Z.
- **Cráneo:** el elipsoide de centro (0; −0,0375; 0,17) en Blender y radios (0,182; 0,19; 0,18). El cuello está a −0,125 y los hombros en x ±0,255, a −0,2 de alto.
- **Cómo se midió:** `tools/sondas/medir_cabeza.gd`.

## Antes de entregar un modelo: el contrato (8-dic)
El código lee los modelos por nombre y no avisa si un nombre falta. Quien rehaga un modelo (también otro agente) corre
`python3 tools/contrato_modelo.py --cambiados` y entrega la salida; con alguna FALLA el modelo no está terminado.
Revisa piezas con nombre (Etapa_*, Lleno_N, Tapada, Luz, Rueda, Carga_*, Nivel_*, Capa_*, Hoja_izq…, con su origen y su geometría), materiales (los que el código nombra y
los papeles piel/pelo/ropa de `BoneBake.role_of`), huesos, un hueso por vértice en la gente, animaciones, piso, centro,
planta y triángulos (tope 30 %: más, solo con permiso del usuario). Ese archivo no se toca para que un modelo pase.
