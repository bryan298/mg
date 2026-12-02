# ⚔️ AUDIT LOG — scripts/combat/

> **Última auditoría:** 2026-03-16
> **Archivos auditados:** 4 (~1,067 líneas)
> **Estado:** ✅ Sin issues encontrados

---

## 📁 Archivos Auditados

| Archivo | Líneas | Estado |
|---------|--------|--------|
| AlarmSystem.gd | 334 | ✅ OK |
| CombatData.gd | 207 | ✅ OK |
| ArrowProjectile.gd | 263 | ✅ OK |
| WeaponMeshes.gd | 263 | ✅ OK |

---

## 🔧 Fixes Aplicados

Ninguno — los 4 archivos están limpios.

---

## ✅ Patrones Validados (NO reportar en futuras auditorías)

| Patrón | Ubicación | Razón |
|--------|-----------|-------|
| 3 MeshInstance3D por impacto de flecha | ArrowProjectile | Se auto-destruyen en <1s, solo al impactar |
| Materiales nuevos en cada arma procedural | WeaponMeshes | Solo se crean al spawnear (infrecuente) |
| Arrow safety timer (flight + 2s) | ArrowProjectile | Prevención de flechas huérfanas |
| `alarm_raised`/`alarm_cleared` signals | AlarmSystem | Desacoplamiento correcto con otros sistemas |
| CombatData como class_name estático | CombatData | No necesita instanciarse, todas las funciones son `static` |
| Alarma se resetea al cargar save | AlarmSystem.deserialize | Intencional — se re-evalúa con scan |
| Scan throttled cada 1s | AlarmSystem | Evita escanear amenazas cada frame |

---

## 📏 Reglas para Futuras Auditorías

### NO reportar como issue:
1. **Items en "Patrones Validados"** — decisiones confirmadas
2. **CombatData sin cacheo de lookups** — son const Dictionary, acceso O(1)
3. **WeaponMeshes crea materiales nuevos** — solo al spawnear

### SÍ reportar como issue:
1. **Flechas que no impactan ni se destruyen** — violar el safety timer
2. **Alarma que no se desactiva** — verificar CLEAR_DELAY
3. **Daño que ignora armadura** — verificar `calculate_damage`
4. **Código nuevo** no cubierto por esta auditoría
