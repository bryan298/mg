# Salmar: arquitectura del reinicio (desde el 2 de diciembre de 2026)

El juego se reescribe desde cero para que cada sistema nazca probado. El código viejo quedó en `legacy_reference/` (Godot lo ignora) y se consulta puntualmente.

## Reglas
1. **Un módulo a la vez, terminado antes de seguir.** Cada módulo tiene tres cosas:
   - pruebas GUT de su lógica pura en `test/unit/`;
   - una sonda en `tools/sondas/` que lo ejecuta en el motor y saca fotos;
   - la medición de FPS a velocidad ×1.
2. **Lógica pura separada de los nodos.**
   - Lo que decide (fórmulas, reglas, generación) va en clases `RefCounted` o en funciones `static`, sin escena, para poder probarlo.
   - Los nodos solo dibujan y conectan.
3. **Todo en GDScript.** Nada de C++ hasta que una medición lo justifique: el C++ viejo de las necesidades no se podía recompilar y escondía errores.
4. **Determinista por semilla.** El mundo y las decisiones al azar salen de un `RandomNumberGenerator` con semilla, para poder reproducir un bug.
5. **Sin acoplamiento escondido.**
   - Los módulos se hablan por señales (`Events`) o por referencias explícitas registradas en `Game`.
   - Nada de `get_node("/root/Main/...")` desperdigado.
6. **Los gráficos se cuidan desde el primer módulo:** luz, cielo, agua, niebla y profundidad de campo con el estilo diorama de `docs/referencias/`.
7. **Nombres:** archivos en `snake_case`, clases en `PascalCase`, comentarios en castellano.
8. **Las sondas no nombran tipos del juego ni autoloads.**
   - Con `-s`, el script de la sonda se compila antes de que existan `Clock`, `Events` y `Game`.
   - Si nombra un tipo que los usa, esa clase queda rota toda la ejecución.
   - Se usan variables sin tipo y `root.get_node("/root/Game")`.
9. **El jugador emulado crece con el juego:** cada módulo nuevo se suma a la partida emulada (`tools/sondas/partida_emulada.gd`, a portar).

## Estructura
```
src/
  core/      reloj del juego (Clock), bus de eventos (Events), registro (Game)
  world/     generación de la isla (TerrainData, IslandGenerator), mallas del terreno,
             agua, cielo y luz (Atmosphere), vegetación
  camera/    cámara RTS
  main/      escena principal que arma el mundo
  nav/       navegación horneada (después)
  entities/  aldeanos, animales (después)
  ai/        tareas y decisiones (después)
  ui/        interfaz (después)
  cinematics/ inicio y escenas (después)
test/unit/   pruebas GUT del código nuevo
tools/sondas/ sondas del código nuevo (+ hoja.py y recorte.py para juntar fotos)
assets/      modelos, texturas, sonidos y shaders (se conservan)
tools/blender/ pipeline del arte (se conserva)
legacy_reference/ el juego viejo, solo para consultar
```

## Orden de los módulos
1. **Base:** reloj, eventos, registro y pruebas.
2. **Terreno:** isla, mallas por trozos, colisión y shader.
3. **Agua, cielo y luz:** día y noche, niebla y profundidad de campo.
4. **Cámara RTS.**
5. **Vegetación:** árboles, matas, rocas y pasto.
6. **Navegación horneada** y un agente de prueba que rodea lagos y sube colinas.
7. **Aldeano que camina bien** (100 a la vez).
8. **Necesidades** (hambre, sed, frío, energía) en GDScript.
9. **Sistema de tareas** (oficios, acarreo, obras) con prioridades.
10. **Economía y almacenamiento.**
11. **Estaciones e invierno.**
12. **Amenazas** (lobos, saqueadores) y combate.
13. **Interfaz.**
14. **Inicio y cinemáticas.**
15. **Contenido** portado del juego viejo: historia, regiones, rival, barcos, ganado.
