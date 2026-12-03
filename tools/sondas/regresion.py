# Fotos de referencia que avisan solas: guarda las fotos de las sondas como base (chicas,
# 400 × 225) y después compara las nuevas contra esa base, para darse cuenta si un cambio
# tocó algo que no debía. Con Blender, sin otras librerías.
#   guardar:  Blender -b --python tools/sondas/regresion.py -- guardar  <carpeta de fotos> <carpeta base>
#   comparar: Blender -b --python tools/sondas/regresion.py -- comparar <carpeta de fotos> <carpeta base> [umbral %]
# Al comparar, por foto: el % de píxeles que cambiaron de verdad (más de 0,12 en algún canal)
# y REVISAR si pasa el umbral (6 % por defecto: el pasto y el agua se mueven con el viento
# aunque el reloj esté quieto). Deja la imagen de la diferencia junto a cada una que cambió.
import bpy, sys, os
args = sys.argv[sys.argv.index("--") + 1:]
mode, photos, base = args[0], args[1], args[2]
limit = float(args[3]) if len(args) > 3 else 6.0
W, H = 400, 225

def small(path):
    img = bpy.data.images.load(path)
    img.scale(W, H)
    return img

os.makedirs(base, exist_ok=True)
names = sorted(f for f in os.listdir(photos) if f.endswith(".png") and not f.startswith(("hoja", "comp")) and not f.endswith("_dif.png"))
if mode == "guardar":
    for n in names:
        img = small(os.path.join(photos, n))
        img.filepath_raw = os.path.join(base, n); img.file_format = "PNG"; img.save()
    print("REGRESION base guardada: %d fotos en %s" % (len(names), base))
else:
    bad = 0
    for n in names:
        ref = os.path.join(base, n)
        if not os.path.exists(ref):
            print("REGRESION %-28s sin base (nueva)" % n); continue
        a = small(os.path.join(photos, n)); b = bpy.data.images.load(ref)
        pa = list(a.pixels); pb = list(b.pixels)
        changed = 0
        dif = [0.0] * len(pa)
        for i in range(0, len(pa), 4):
            d = max(abs(pa[i] - pb[i]), abs(pa[i + 1] - pb[i + 1]), abs(pa[i + 2] - pb[i + 2]))
            if d > 0.12: changed += 1
            dif[i] = dif[i + 1] = dif[i + 2] = min(d * 3.0, 1.0); dif[i + 3] = 1.0
        pct = 100.0 * changed / (W * H)
        ok = pct <= limit
        if not ok:
            bad += 1
            img = bpy.data.images.new("dif", width=W, height=H); img.pixels = dif
            img.filepath_raw = os.path.join(photos, n.replace(".png", "_dif.png")); img.file_format = "PNG"; img.save()
        print("REGRESION %-28s %5.1f %% cambió  %s" % (n, pct, "OK" if ok else "REVISAR"))
    print("REGRESION %d de %d para revisar (umbral %.0f %%)" % (bad, len(names), limit))
