# Mundo Procedural

## Archivos Principales

| Archivo | Propósito |
|---------|-----------|
| `world/WorldGenerator3D.gd` | Generador principal (~51KB, el archivo más grande) |
| `world/DayNightCycle3D.gd` | Ciclo día/noche y estaciones |
| `world/WeatherSystem.gd` | Sistema de clima real (lluvia GPUParticles3D, ~17KB) |
| `world/helpers/WorldNoise.gd` | Configuración de capas de ruido |
| `world/helpers/WorldTerrain.gd` | Generación de mesh del terreno |
| `world/helpers/WorldWater.gd` | Ríos meandrosos y lagos orgánicos |
| `world/helpers/WorldVegetation.gd` | Árboles, hierba, rocas (~37KB) |
| `world/helpers/WorldMapFog.gd` | Fog of War (shader + lógica) |
| `world/helpers/WorldAssets.gd` | Carga de modelos GLB |

## Terreno

### Dimensiones
- **Mapa**: 500×500 unidades
- **Chunks**: 4×4 grid = **16 chunks**
- **Resolución por chunk**: 30×30 quads (120×120 total)
- **Altura máxima**: 8.0 unidades (`hill_height`)

### Seed
Cada partida genera un mundo único:
```gdscript
var master_seed = int(Time.get_unix_time_from_system() * 1000) % 2147483647
```

### Capas de Ruido (FastNoiseLite)

| Capa | Propósito | Frecuencia | Octavas |
|------|-----------|------------|---------|
| Height Noise | Forma general (colinas) | 0.005 | 5 |
| Ridge Noise | Crestas montañosas afiladas | 0.009 | 4 |
| Micro Noise | Textura orgánica del suelo | 0.04 | 2 |
| Biome Noise | Distribución de vegetación | 0.003 | 3 |
| Moisture Noise | Color del suelo y humedad | 0.006 | 3 |

### Fórmula de Altura
```gdscript
var h = height_noise.get_noise_2d(x, z) * 0.8
var ridge = 1.0 - abs(ridge_noise.get_noise_2d(x, z))
h += (ridge * ridge * ridge) * 0.7  # Cúbico para picos afilados
h += micro_noise.get_noise_2d(x, z) * 0.12
h = clampf((h + 0.3) * 0.65, 0.0, 1.0)
h = h * h * (3.0 - 2.0 * h)  # Smoothstep
h *= hill_height  # 8.0
```

### Biomas

| Bioma | Condición | Aspecto |
|-------|-----------|---------|
| Highlands | Altura > 72% del máx | Rocoso, suelo gris-marrón |
| Wetland | Moisture > 0.2 + biome bajo | Saturado, colores oscuros |
| Pine Forest | Biome Noise > 0.25 | Coníferas, suelo verde oscuro |
| Forest | Biome Noise > 0.0 | Deciduos, verde medio |
| Meadow | Default | Pasto abierto, verde brillante |

### Sistema de Colores
Se usan **Vertex Colors** en lugar de texturas:
- Meadow: `Color(0.42, 0.62, 0.23)` a `Color(0.52, 0.70, 0.28)`
- Bancos arenosos: `Color(0.62, 0.52, 0.34)` cerca del agua
- Picos rocosos: `Color(0.52, 0.48, 0.40)` en alturas

## Agua

### Ríos Meandrosos
Generados con 4 capas de ruido 1D:
1. **Big Curve**: ±110u (meandros tipo oxbow)
2. **Medium Curve**: ±50u (curvas estándar)
3. **Small Wiggle**: ±20u (desviaciones locales)
4. **Micro Variation**: ±7.5u (jitter de bordes)

Ancho variable entre 0.8 y 4.5 unidades.
3-6 tributarios se ramifican del río principal.

### Lagos Orgánicos (Sistema de Lóbulos)
Los lagos son la **unión de 2-4 elipses superpuestas** con rotaciones aleatorias:
- Búsqueda binaria (12 pasos) para encontrar el borde irregular
- 5-12 nenúfares y rocas de orilla

### Water Grid Cache O(1)
- `PackedByteArray` de 250×250 (resolución 2u/celda)
- `is_water_at(x, z)` = simple lookup en array
- Se usa para: coloreado del suelo, suavizado de terreno, navegación

### Material del Agua
- Color base: `Color(0.14, 0.42, 0.65, 0.90)`
- Emisión: `Color(0.05, 0.18, 0.38)` (visible bajo sombras)
- Roughness: 0.04 (reflejos nítidos)

## Fog of War

### Arquitectura
- **Imagen**: 200×200 pixels (negro=inexplorado, blanco=descubierto)
- **Descubrimiento**: Solo cuando una unidad se mueve > 3 unidades
- **Throttle**: Se calcula cada 0.3 segundos
- **Flush Pattern**: Cambios acumulados, un solo `texture.update()` al GPU

### Shader de Nubes
- Estilo _Farthest Frontier_: FBM de 4 octavas con viento
- 100% opaco en áreas inexploradas
- Fade orgánico en bordes con `smoothstep`
- Plano a Y=15.0 sobre el terreno
- Viento: `TIME * 0.008`

## Ciclo Día/Noche

- **1 día de juego** = 2 minutos reales
- **Estaciones**: Cada 7 días (Spring → Summer → Autumn → Winter)
- Efectos estacionales:
  - Spring: Bonus de producción, regrowth de árboles
  - Summer: Normal, riesgo de sequía (-50%)
  - Autumn: Pico de cosecha
  - Winter: Producción 0, consumo de leña ×2

## Campamento Inicial

El `WorldGenerator3D` busca posición válida para el campamento:
- **120 intentos** de coordenadas aleatorias
- Prefiere terreno plano cerca del centro del mapa
- Distancia mínima de **35.0u** de cualquier agua
- Verifica 8 direcciones × 10 anillos de distancia

## Sistema de Clima (WeatherSystem)

### Arquitectura
- **Nodo**: `Node3D` hijo de Main
- **Señal**: `weather_changed(is_raining: bool)`
- **Lluvia determinística**: Mismo seed + día = mismo resultado (sin `randf()`)
- **GPUParticles3D**: 4000 gotas con `ALPHA_SCISSOR` (60% más rápido que transparencia real)
- **Sigue a la cámara**: El emisor se reposiciona sobre la cámara cada frame

### Probabilidad de Lluvia por Estación
| Estación | Probabilidad |
|----------|-------------|
| Spring | 40% |
| Summer | 15% |
| Autumn | 35% |
| Winter | 10% |

### Mecánica de Lluvia
1. Al cambiar de día, `_plan_rain_for_day()` decide si llueve con hash determinístico
2. Si llueve, elige hora de inicio (4h, 8h, 13h, 18h) y duración según estación
3. La lluvia tiene fade in/out suave (`RAIN_FADE_SPEED = 2.0`)
4. Efectos en ambiente: aumenta niebla, reduce luz ambiental al 65%
5. Salpicaduras en el suelo (150 partículas extra)

### Integración con Agricultura
- `will_rain_today()` → `FarmManager._on_day_changed()` usa esto para humedad
- `is_raining_now()` → Para UI y lógica en tiempo real
- La lluvia da +35 humedad a todas las parcelas

### Serialización
Guarda: `is_raining`, `rain_intensity`, `today_can_rain`, `rain_start_hour`, `rain_end_hour`
