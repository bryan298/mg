# Gráficos en pausa (1 de diciembre de 2026)

Primer intento de pasto y suelo "al nivel de Manor Lords", guardado para retomarlo.
Godot no carga esta carpeta (`.gdignore`). El juego quedó como estaba antes.

- `GrassField.gd`: pasto denso en baldosas de 8 m que siguen a la cámara; una sola
  malla de matas compartida; la altura y dónde crece las decide el shader con la
  textura de alturas del mundo y una máscara que se despeja al construir. Iba en
  `scripts/world/terrain/` y se creaba en `Main.gd` después de `GroundDetail`.
- `pasto_denso.gdshader`: hojas con viento, color de la pradera, contraluz.
- `salmar_suelo.gdshaderinc`: paleta y ruido compartidos por el terreno y el pasto.

Dónde quedó: con pasto, 74 FPS en la vista media (100 sin pasto) en esta Mac.
Faltaba: verde más oscuro y rico, dos alturas (césped corto + matas altas),
tierra pisada alrededor de edificios y caminos, y el terreno con la misma paleta
(el cambio del terreno se revirtió; la idea está en el include).
