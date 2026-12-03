# Junta fotos en una hoja en grilla (todas al tamaño de la primera), con Blender y sin otras
# librerías (en esta Mac no hay PIL ni ImageMagick).
# Uso: Blender -b --python tools/sondas/hoja.py -- <salida.png> <columnas> f1.png f2.png ...
import bpy, sys
args = sys.argv[sys.argv.index("--") + 1:]
out, cols, files = args[0], int(args[1]), args[2:]
imgs = [bpy.data.images.load(f) for f in files]
w, h = imgs[0].size
for im in imgs[1:]:   # las referencias y las fotos del juego no miden lo mismo
    if tuple(im.size) != (w, h): im.scale(w, h)
rows = (len(imgs) + cols - 1) // cols
W = w * cols
px = [0.25] * (W * h * rows * 4)
for k, im in enumerate(imgs):
    src = list(im.pixels)
    cx, cy = k % cols, rows - 1 - k // cols
    for y in range(h):
        start = ((cy * h + y) * W + cx * w) * 4
        px[start:start + w * 4] = src[y * w * 4:(y + 1) * w * 4]
sheet = bpy.data.images.new("hoja", width=W, height=h * rows)
sheet.pixels = px
sheet.filepath_raw = out; sheet.file_format = "PNG"; sheet.save()
print("HOJA", out)
