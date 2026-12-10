# El contrato con Gemini: qué tiene que traer una entrega para entrar al juego

Desde el 10 de diciembre de 2026 los modelos 3D, sus animaciones y las herramientas los hace Gemini en Blender. Las
entrega por lotes en su carpeta temporal (`~/.gemini/antigravity/brain/<sesión>/scratch/lotes_pro/`), con un informe
`.md` y GIF del antes y el después. Este documento dice qué tiene que cumplir cada cosa para que entre **tal cual se ve
en sus GIF** sin romper el juego, y cómo se integra. Se pasa a Gemini junto con cada pedido.

## Cómo se integra un lote (lo hace Claude)

1. **En una rama aparte** (worktree `.claude/worktrees/<lote>`): el juego de `reinicio` no se toca hasta que el lote se vea bien.
2. **Comparar contra lo que hay**, con números:
   - huesos;
   - nombres y duración de las animaciones (¿cambió alguna que ya existía?);
   - un hueso por vértice;
   - nombres de los materiales;
   - nodos que el código busca por nombre.

   Sondas en el scratchpad de la sesión: `glb_dump.gd`, `glb_mesh.gd` y `anim_cmp.gd`, que comparan clave por clave.
3. **Sus escenas en el juego**: una fila en `tools/sondas/sonda_gemini.gd` por cada GIF (los mismos modelos, posiciones,
   giros, animación, fase y herramienta) y la foto al lado de su cuadro (`gifs_*_frames/<escena>/f_NNN.png`).
4. **Las sondas del oficio en el juego de verdad**, la suite entera y el lote de cierre, con un revisor independiente.
5. **Pasar a `reinicio`** y documentar (ALDEANOS, devlog).

Lo aprendido con el lote 2: la palabra "intactas" no alcanza. En el v6, Gemini dijo "19/19 animaciones originales
intactas" y eran las de **su** versión anterior, no las del juego. Siempre se compara clave por clave.

## Aldeanos (`assets/characters/<modelo>_bloques.glb`)

- **El esqueleto**: los 34 huesos Mixamo con sus nombres exactos (`mixamorigHips` … `mixamorigRightHandThumb3`) y la **misma
  pose de reposo**: sombreros, delantal, venda, abrigo, carga al hombro y la mano se cuelgan de los huesos.
- **Un hueso por vértice** (peso 1,0): la gente de lejos se hornea así (`BoneBake`). Con pesos mezclados, de lejos se deforma.
- **Materiales con nombre**: el juego tiñe a cada persona por el nombre del material.
  - `piel…` es la piel;
  - `pelo`, `barba`, `bigote`, `trenza` y `cabello` son el pelo;
  - `tunica`, `vestido`, `camisa` y `falda` son la ropa;
  - lo demás queda como viene (`ojos`, `cinturon`, `hebilla`, `suela`, `cuello_lino`…).
- **A 24 cuadros por segundo** y exportado como en `build_aldeanos_v6.py`:
  - `export_animation_mode="ACTIONS"`, `export_force_sampling=True` y `export_bake_animation=True`;
  - `export_skins=True`, `export_all_influences=False` y `export_yup=True`.
- **Las animaciones que usa el juego, por nombre** (`PeopleView`).
  - Las de siempre: `Walking_4`, `Idle_3`, `Take_2`, `comer`, `talar`, `pescar`, `sacar`, `rastrillar`, `cavar`, `sembrar`,
    `cosechar`, `arrancar`, `sentado` y `duelo`.
  - Las de sus oficios: `Building_6` (construir), `curar`, `mesa_trabajo` (carnear y salar).
  - Las del cuerpo entero:
    - `dormir`, `caido` y `cargado_herido`: el cuerpo va derecho y la animación lo acuesta o lo cuelga;
    - `empujar_carretilla` y `caminar_cargado`: con el mismo paso de `Walking_4`;
    - `calentarse`.
  - Si falta alguna, el juego usa la de antes (`PeopleView.FALLBACK`).
  - **Si cambia una que ya existía, tiene que decirlo.**
- **El golpe** (astillas, el polvo de la obra) lo mide el juego solo en `talar` y `Building_6`
  (`AnimProbe.hit_phase`): después de lo más alto, cuando la mano entra en el 10 % más bajo de su recorrido.

## Herramientas (`assets/props/herramientas/<nombre>_pro.glb`)

- **Orientación en Blender**: el origen en el agarre, el mango por **+Z** y el filo hacia **−Y**. En Godot quedan con el
  mango por +Y y el filo por +Z.
- **Con cada herramienta, la regla de agarre** con que la puso en su render (su `place_tool(origen, eje, filo, escala)`),
  armada con estos vectores del cuerpo:
  - `fwd`: adelante;
  - `right`: su derecha;
  - `up`: arriba del mundo;
  - `hands`: de la mano izquierda a la derecha;
  - `faR`: el antebrazo derecho;
  - `up_h`: arriba, según la altura de las manos.

  El origen va en la mano derecha, en la izquierda o entre las dos, y la escala es relativa a un aldeano a 0,88.
- **Entra como una fila de `ToolGrips.GRIPS`** (`src/people/tool_grips.gd`), y en `PeopleView.pro_tool` el oficio que la usa.
  Las ubica `ToolHold` en cada cuadro, después de la animación.
- **Con qué gestos se pensó:** la fila lleva `anims`, los gestos de Gemini para los que armó la regla. Con otro gesto la
  regla no sirve (la pala con el quieto quedaba en el aire), y va la herramienta de antes. Si Gemini quiere que una
  herramienta se use con otro gesto, tiene que dar la regla para ese gesto.
- Lo que no tiene herramienta de Gemini sigue con la de antes (el mayal).

## Animales (`assets/animals/<nombre>.glb`; lotes 3 y 4)

- **El mismo esqueleto** del animal que reemplaza, con los mismos nombres de huesos: 28 el lobo y el jabalí, 26 el buey,
  27 la cabra y los ciervos, 12 la gallina.
- **Las animaciones por nombre**:
  - `WildlifeView`: `quieto`, `caminar`, `trotar`, `correr`, `acechar`, `atacar`, `grunir`, `aullar`, `olfatear`, `echado`,
    `hozar`, `alerta`, `pastar`, `morir`, `muerto` y `cargado` (el ciervo al hombro del cazador);
  - `OxenView`: `quieto`, `caminar`, `echado`, `echarse`, `levantarse`, `pastar` y `rumiar`;
  - `PensView`: `quieto`, `caminar`, `picotear`, `aletear`, `pastar`, `echada`, `echarse` y `morir`.
  - Si falta una, el juego busca otra parecida o se queda quieto.
- **Los materiales que tiñe el corral**: `Pluma` (la gallina) y `Pelaje` (la cabra), cada animal de un color.

## Edificios (`assets/buildings/salmar/<nombre>.glb`; lotes 5 a 9)

- **La misma planta y el origen en el suelo**: el juego ubica, ocupa el terreno y abre los caminos por el tamaño del de antes.
- **Los nodos con nombre en el mismo lugar**: el código los busca por nombre para prenderlos, apagarlos o moverlos.
  - `Luz`, la ventana de noche;
  - `Puesto` y `Escalera` de la torre;
  - `Hoja_izq`/`Hoja_der` del portón, que giran en su pivote;
  - `Campana`, `Soga` y `Toca`;
  - `Aspas` del molino;
  - `Nivel_*` y `Andamio` de los puestos del mercado;
  - las etapas de la carbonera, la mina, la veta, la tumba (`Fosa`, `Fresca`, `Asentada`) y la fosa común;
  - `Boca` de la guarida.

  La comparación de nombres y posiciones, contra el modelo de antes, se hace antes de pasarlo al juego.
- **Cómo se revisa**: `sonda_modelo` (cada modelo solo, antes y después) y `sonda_vitrina` (la aldea entera).

## Rendimiento: los colores se juntan al importar (10-dic)

Gemini pinta cada modelo con muchos tonos (7 de paja, 3 de corteza…), y cada tono es un material: una superficie, un
dibujo más por edificio y por capa de sombra. La granja pasó de 15 a 36; con las casas con patio la aldea grande bajaba a
50 FPS en alta (en esta Mac). Por eso **la importación junta los colores** (`addons/salmar_import`, `src/core/color_merge.gd`):

- Con cada `.glb` de `assets/buildings/` y `assets/roads/`, antes de que Godot genere los niveles de detalle y las mallas
  de sombra, junta en una superficie todo lo de color liso, con el color final en los vértices (sRGB). Quedan aparte lo
  que brilla, lo transparente, lo que tiene textura y los nombres `Luz`, `Vidrio`, `Agua`, `Hielo`, `Farol`, `Fuego` y `Brasa`.
- Los nodos con nombre no se tocan: se junta adentro de cada malla.
- Los edificios juntan solo los materiales iguales salvo el color. Los caminos juntan todo lo mate, con la rugosidad
  promedio (opción `salmar/mate_desde` del panel de importación).
- **Resultado** en la aldea grande, en alta: los dibujos bajan de 8,030 a 3,065 y los FPS suben de 50 a 57. Las fotos salen
  iguales: solo cambia lo que se mueve (gente, humo, pasto).
- **Un modelo nuevo de Gemini no necesita nada:** se copia a la carpeta y se reimporta. Lo que haya que dejar aparte se
  nombra con uno de esos prefijos.
- **Cómo medir**: `sonda_vitrina.gd -- semilla=1234 medir=1 calidad=alta|media|baja`, con la ventana a la vista. La línea
  `FPS` dice `dibuja=false` si macOS no la dibujó, y esas vistas no valen. Al 10-dic, todo puesto: baja 82, media 70 y
  alta 56 FPS.

## Casas con patio (lote 0 v2)

- La choza, la casa y la casa de piedra traen su patio con cerca: 8.8 × 8 m a 9.4 × 8.6 m.
- La choza ocupa un radio de 4.5 m en vez de 2.4 (PROPUESTO, decidido por el usuario), y su `"puerta"` sigue a 3.1 m:
  ahí se entra, se come y se duerme.
- El camino se pega enfrente del patio (`Sites.sides_of`) y el imán deja la cerca a ~1 m del camino (`BuildTool.YARD_GAP`).
- Un patio más grande de Gemini pide subir el radio otra vez. Un patio que cabe no pide nada.

## Caminos (lotes 11 y 11 v2) y las orillas

`src/world/road_dressing.gd` decide qué va en cada tramo hecho (puro, el azar sale del camino), y `RoadsView` lo apoya en
el terreno y lo dibuja por celdas de 64 m (un MultiMesh por modelo y por celda).

- Sobre lo pintado van los módulos 3D de Gemini, hundidos 7 cm para que la gente no se hunda:
  - **tierra**: rodadas, a veces lajas o tablones en el barro;
  - **grava**: la cama, la hilera de piedras, alcantarillas e hitos;
  - **empedrado**: parches A/B, cordón, faroles que se prenden de noche e hitos.
- En los cruces va el poste indicador, y en el empedrado también bolardos.
- La mejora espera con sacos y cubo de grava, o con la pila de adoquines.
- La estaca de lo planeado es la de Gemini, y `piedra_chica_a/b` se reemplazaron.
- **Las orillas** (pedido del usuario): matas, pasto alto, helechos, brezo y flores de la vegetación, con su viento, sus
  estaciones y su nieve, ninguna de bayas. No van en otro camino, en un cruce, adentro de una obra ni de su patio, en un
  campo ni en el agua. Se rehacen cuando se pone o se quita una obra o un campo.
- Todavía no entraron: el shader plano del lote 11 (lo reemplazaron los módulos 3D), los módulos de invierno (la nieve
  ya cae sobre los módulos como sobre las obras) y la cerca de camino.

## Lote 12: las fuentes de comida nuevas (pedido del 10-dic)

El diseño está en `docs/FUENTES_COMIDA.md` y las imágenes de referencia, en `docs/referencias/prompt_fuentes_comida.md`:
el usuario las genera y se las pasa. **Primero las imágenes, después los modelos.** Mismas reglas que los lotes 5 a 9:
origen en el suelo, frente hacia +Z, los nodos con nombre que se listan acá, y antes y después con `sonda_modelo`.
Los colores lisos se juntan solos al importar (sección de rendimiento); lo que tiene que quedar aparte (vidrio, agua,
lo que brilla) va con esos nombres de material.

Los talleres son lugares de trabajo **abiertos** (sin paredes, puerta ni techo de choza): decisión del usuario, 7-dic.

| Archivo | Qué es | Nodos con nombre (el código los prende y apaga) |
|---|---|---|
| `buildings/salmar/secadero.glb` | bastidores de palos (*hjell*), ~4 × 3 m | `Pescado_Fresco`, `Pescado_Seco` (lo colgado, ocultos si está vacío) |
| `buildings/salmar/armazon_secadero.glb` | la obra: las patas sin los palos largos | — |
| `buildings/salmar/pila_pescado_seco.glb` | atados de pescado seco sobre una tarima | `Nivel_1`, `Nivel_2`, `Nivel_3` como las otras pilas |
| `buildings/salmar/mariscador.glb` | cobertizo de troncos de deriva con techo de turba, cestas | — |
| `buildings/salmar/armazon_mariscador.glb` | su obra | — |
| `ground/salmar/roca_marisco.glb` | roca de costa con mejillones y lapas | `Lleno`, `Raspado` (uno u otro) |
| `buildings/salmar/pila_marisco.glb` | cestas con marisco | `Nivel_1..3` |
| `buildings/salmar/nasa.glb` | nasa cónica de mimbre atada a una estaca | `Sumergida`, `Levantada`, `Rota` |
| `buildings/salmar/pila_anguila.glb` | tina con anguilas | `Nivel_1..3` |
| `buildings/salmar/pila_anguila_ahumada.glb` | anguilas ahumadas colgadas de una vara | `Nivel_1..3` |
| `buildings/salmar/huerta.glb` | dos surcos de ~3 × 1.2 m con cerca baja | `Cerrada`, `Abierta`, `Brotes`, `Creciendo`, `Madura`, `Helada` (una a la vez) |
| `buildings/salmar/casa.glb` y `casa_piedra.glb` | las del lote 0 v2, con un Empty `Huerta` | `Huerta`: donde va `huerta.glb` (posición y giro); los surcos que ya traen, aparte en un nodo `Surcos` para poder ocultarlos |
| `buildings/salmar/porqueriza.glb` | cobertizo bajo de troncos y turba con corral de barro, comedero | `Comedero`, `Puerta` (Empties: dónde come y por dónde salen) |
| `buildings/salmar/armazon_porqueriza.glb` | su obra | — |
| `animals/cerdo.glb` | cerdo medieval peludo, distinto del jabalí (sin colmillos, más redondo), y su cría más chica | contrato de animales (lotes 3 y 4): el esqueleto del jabalí (28 huesos, mismos nombres), las animaciones con los nombres de `WildlifeView` y `PensView` (`quieto`, `caminar`, `trotar`, `hozar`, `echado`, `echarse`, `comer`, `morir`) y el material `Pelaje` para teñir cada uno |

## Lo que va a venir

Gemini siguió trabajando después del mapa de lotes. Al 10-dic, el lote 0 v2 y los lotes 11 entraron (arriba). El lote 12
es un pedido nuevo (arriba). Estos todavía no están en el juego:

- **Lote 10**: el bote, el naufragio, la carretilla, la rastra, la cuna, el jergón, la mortaja, los cultivos y los
  9 árboles. Reemplazan modelos que ya existen, así que se integran como los lotes 5 a 9. Hay que respetar el contrato de
  `FieldsView`/`crop.gdshader` (color en el vértice, sin materiales) y el de `vegetation_view.gd` (los materiales de corteza
  y hojas por nombre).
- **Lote 1**: sin versión nueva todavía.

