# Arquitectura del Mundo (World Module)

Esta carpeta (`scripts/world/`) contiene el núcleo principal que genera de la nada toda la isla, gestiona sus cambios climáticos, la vegetación interactiva y los mapas de Inteligencia Artificial al iniciar o transcurrir una partida.

## ⚙️ Archivos Principales (La Raíz)

*   **`WorldGenerator3D.gd`**
    *   *El Cerebro.* Utiliza algoritmos de `FastNoiseLite` para generar todo el terreno paso a paso (Base > Costas > Valles > Río > Playas).
    *   Aplica Vertex Colors a los MeshInstances para iluminar biomas enteros sin necesidad de texturas pesadas.
    *   Ejecuta cálculos asíncronos y Flood Fill para detectar cuál es el punto exacto para emplazar la base del jugador.
*   **`NavMeshGenerator.gd`**
    *   *Rutas para la IA.* Una vez que el terreno procedural se ha materializado, este script lee la topografía y crea una malla navegable separando zonas válidas de montañas extremas o agua profunda.
    *   Contiene la lógica iterativa de `invalidate_area()` para "perforar" la malla cada vez que el usuario coloca un edificio en tiempo real y no estorbe el pase.

---

## 🌩️ Carpeta `Atmosfera/`

Alberga los sistemas visuales del cielo y la física climática universal a todas las entidades del juego.

*   **`DayNightCycle3D.gd`**
    *   Controla asimétricamente los fotogramas base (Environment) ajustándolos dependiendo de un Reloj dictaminando si los colores predominantes son azulados (noche) o anaranjados (atardecer).
*   **`WeatherSystem.gd`**
    *   Controlador por partículas GPU (Rain/Snow) que sabe qué estación del año es y utiliza lógica algorítmica y "Seeds" para hacer un clima 100% determinístico sin necesidad de guardarlo persistentemente en megabytes inútiles de variables.

---

## 🪓 Carpeta `resources/`

Contiene a los administradores de recursos *interactuables y cosechables* de la naturaleza. Los obreros y Mineros necesitan a estos gestores.

*   **`TreeManager.gd`**
    *   Renderiza el inmenso bosque de aldeas optimizándolo en un simple Node base usando MultiMesh, en vez de tener miles de Nodos individuales arruinando el procesador.
*   **`RockManager.gd`**
    *   Genera nodos ocultos simulando la existencia de canteras valiosas de hierro puro y grandes menas de piedra.
*   **`BerryPatchManager.gd`**
    *   Spawnea bayas orgánicas iniciales cerca de los valles vírgenes en la primera sesión para que los forrajeros sobrevivan los primeros 10 días básicos.

---

## 🌲 Carpeta `terrain/`

Archivos que proveen el *Eye-Candy* y optimización visual profunda. Ningún archivo interno aporta reglas funcionales pesadas o lógicas económicas, por ende pueden deshabilitarse sin corromper la memoria u objetos del juego en caso de bajada de gráficos.

*   **`grass_decoration.gd`** y **`tree_decoration.gd`**
    *   Se encargan de pintar la estepa (Pasto en detalle superior, y la densidad forestal intangible) por cada Grid procedural activo, consumiendo pocos polígonos.
*   **`beach_decoration.gd`** y **`lake_decoration.gd`**
    *   Renderizan "falsos contornos" visuales utilizando partículas/shaders en los puntos matemáticos exactos en los que el ecosistema marino choca con el borde orgánico de las orillas del World Generator base.
*   **`cloud_decoration.gd`**
    *   Pinta de forma Random Nubes Low-Poly volumétricas e instancia sus traslaciones con un Tween falso sin colisiones de cálculo con nada más.
