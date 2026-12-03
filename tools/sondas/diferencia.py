# Diferencia entre dos fotos del mismo encuadre (lo que se movió, claro; lo quieto, negro),
# para ver el viento en una sonda. Con Blender, sin otras librerías.
# Uso: Blender -b --python tools/sondas/diferencia.py -- <salida.png> a.png b.png
import bpy, sys
args = sys.argv[sys.argv.index("--") + 1:]
out, fa, fb = args
a = bpy.data.images.load(fa); b = bpy.data.images.load(fb)
w, h = a.size
pa = list(a.pixels); pb = list(b.pixels)
px = [0.0] * (w * h * 4)
moved = 0
for i in range(0, len(pa), 4):
    d = (abs(pa[i] - pb[i]) + abs(pa[i + 1] - pb[i + 1]) + abs(pa[i + 2] - pb[i + 2])) * 3.0
    d = min(d, 1.0)
    if d > 0.15: moved += 1
    px[i] = px[i + 1] = px[i + 2] = d; px[i + 3] = 1.0
img = bpy.data.images.new("dif", width=w, height=h)
img.pixels = px
img.filepath_raw = out; img.file_format = "PNG"; img.save()
print("MOVIDO %.1f%%" % (100.0 * moved / (w * h)))
