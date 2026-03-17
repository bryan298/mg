# 📋 Medieval Village 3D — Cosas por Hacer

## 🔴 Impacto Alto (hacen el juego jugable como demo)

- [ ] **Balance de IA** — Aldeanos no comen/beben suficiente
  - Subir umbral de comer normal de <50% a <60%
  - Subir probabilidad de comer de 50% a 80%
  - Subir umbral de beber normal de <20% a <35%
  - Subir umbral de beber urgente de <10% a <15%
  - Archivo: `scripts/entities/helpers/VillagerDecision.gd`

- [ ] **Fundición** — iron_ore + charcoal → iron_ingot
  - Nuevo edificio: Fundición (smelter)
  - Nuevo recurso: iron_ingot (lingote de hierro)
  - Nuevo job: smelter_worker
  - Solo toma recursos del almacén (storehouse)

- [ ] **Herrería** — iron_ingot + planks → tools
  - Nuevo edificio: Herrería (blacksmith)
  - Nuevo recurso: tools (herramientas)
  - Nuevo job: blacksmith
  - Solo toma recursos del almacén

- [ ] **Requerir herramientas para trabajar**
  - Sin herramientas → 50% eficiencia
  - Con herramientas → 100% eficiencia
  - Herramientas se gastan con el uso (durabilidad)
  - Archivo: `scripts/entities/states/WorkerState.gd`

- [ ] **Progresión de aldea (Niveles 1→2→3)**
  - Nivel 1: camp + chozas + leñador/minero
  - Nivel 2: almacén + granja + pozo → desbloquea aserradero/horno
  - Nivel 3: herrería + cuartel → desbloquea casas de piedra
  - Archivo: nuevo `scripts/systems/VillageProgression.gd`

## 🟡 Impacto Medio (mejoran la experiencia)

- [ ] **Tutorial/Guía en pantalla**
  - Primer mensaje: "Construye una choza para dar refugio"
  - Segundo: "Construye un leñador para obtener madera"
  - Archivo: nuevo `scripts/ui/TutorialSystem.gd`

- [ ] **Panel de recursos mejorado**
  - Mostrar 5+ recursos con iconos
  - Tendencia por recurso (↑↓→)
  - Producción vs consumo por minuto
  - Archivo: `scripts/ui/HUD3D.gd`

- [ ] **Notificaciones más claras**
  - "⚠️ Pedro tiene hambre pero no hay comida"
  - "🪵 Almacén al 80% — construye otro"
  - Archivo: `scripts/ui/HUD3D.gd`, `scripts/autoload/EventLog.gd`

- [ ] **Aldeanos llevan leña a casa para calefacción**
  - Ya existe FetchHomeScript para agua y comida
  - Agregar leña en otoño/invierno → warmth no baje
  - Archivo: `scripts/entities/helpers/VillagerDecision.gd`

- [ ] **Sonidos ambiente básicos**
  - Hacha cortando, martillo, pájaros, grillos
  - Archivo: nuevo `scripts/audio/AmbientSounds.gd`

## 🟢 Impacto Bajo (pulido fino)

- [ ] **Indicadores visuales de necesidades**
  - Icono sobre aldeano: 🍖 hambre, 💧 sed, 💤 cansado
  - Archivo: `scripts/entities/helpers/VillagerVisual.gd`

- [ ] **Velocidad del juego × ajustable**
  - Botones ×1, ×2, ×3, ×5 en la UI
  - Ya existe time_scale, falta UI
  - Archivo: `scripts/ui/HUD3D.gd`

- [ ] **Estadísticas acumuladas**
  - "Día 15 | Población: 12 | Madera: +30/día"
  - Archivo: nuevo `scripts/ui/StatsPanel.gd`

- [ ] **Ganadería**
  - Animales domésticos (ovejas, vacas)
  - Pastoreo, producción de lana/cuero
  - Archivos: nuevos en `scripts/farming/`

- [ ] **Comercio**
  - Mercado para comprar/vender recursos
  - Caravanas, moneda
  - Archivos: nuevos en `scripts/economy/`

## 📊 Cadena de recursos objetivo

```
🪵 Leña ──→ 🪚 Tablas (aserradero)
         └→ 🛢 Carbón (horno) ──┐
                                ├→ 🔩 Lingotes (fundición)
⚙️ Hierro crudo (minero) ──────┘        │
                                         └→ 🔨 Herramientas (herrería)
🪚 Tablas ──────────────────────────────────┘
```
