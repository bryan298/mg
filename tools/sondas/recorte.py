import bpy, sys, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, out, x0, y0, x1, y1, sc = a[0], a[1], int(a[2]), int(a[3]), int(a[4]), int(a[5]), int(a[6])
img = bpy.data.images.load(src); w, h = img.size
p = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
crop = p[h - y1:h - y0, x0:x1]
crop = np.kron(crop, np.ones((sc, sc, 1), dtype=np.float32))
o = bpy.data.images.new("c", crop.shape[1], crop.shape[0], alpha=True); o.pixels[:] = crop.ravel()
o.filepath_raw = out; o.file_format = "PNG"; o.save()
