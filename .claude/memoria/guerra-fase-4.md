# Guerra, fase 4: plan (pendiente)

Diseño general en `SALMAR_GUERRA.md`. Las fases 1 a 3 están hechas; esta es la que sigue después del arte nuevo.

## Piezas, de a una
1. **Salmar reclama una región del rival.** Hoy `IslandRegions.claim` lo rechaza con "Reclamar tierras de un señor es la guerra (todavía no)", y cuesta 120.
   - **Al reclamar:** se declara la guerra (`RivalLord.set_war(true)`: sus soldados pasan a `enemy_soldiers`) y se abre una batalla con plazo de 2 días en esa región.
   - **El rival:** marcha sus compañías a defenderla. `RivalUnit` hoy solo vuelve a su explanada: hace falta una orden de ir a un punto.
   - **Quién gana:** el que, al vencer el plazo, deja al otro sin tropas en pie o desbandadas en la región.
   - **El resultado:** si Salmar gana, la región pasa a Salmar; si pierde, recupera la mitad de la influencia.
   - **Pantalla:** un panel de guerra con el plazo.
2. **La IA reclama regiones de Salmar,** con el mismo mecanismo al revés, cuando tiene influencia de sobra (junta 200+ en 70 días) y un ejército más grande.
3. **Tregua o tributo** para cerrar la guerra.
4. **Puntaje:** las regiones suman en `Score`.
5. **Rendimiento:** medir con 60 a 100 soldados en el campo (flechas livianas y LOD).

## Lo que ya existe y sirve
- **Compañías de Salmar (`Army`):** formación, mantener o atacar, flanco con `Army.facing_of`, moral y desbande. La alarma las convoca.
- **Compañías del rival:** en `RivalLord.eco.companies`. Sus soldados son `RivalUnit`, que pelean y avisan sus bajas (`on_unit_died`).
- **Regiones:**
  - `IslandRegions` con `adjacent_to(id, owner)` y `owned_by(owner)`;
  - los puestos del rival en sus regiones (`RivalLord.outposts`).
