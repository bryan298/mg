class_name IslandGenerator
extends RefCounted
## Genera la isla de Salmar (lógica pura, determinista por semilla, con tests).
##
## La forma:
##   - una costa irregular (ruido sobre la distancia al centro) con playas suaves y
##     algunos tramos de acantilado;
##   - tierra adentro, llanuras onduladas y, en algunas regiones, colinas con crestas;
##   - la colina del faro cerca de la costa, con la cima aplanada para la torre;
##   - el claro del campamento del lado opuesto, llano, para las primeras obras;
##   - debajo del mar, una plataforma que baja hasta el fondo (el agua se ve celeste
##     en la orilla y azul profundo lejos).
## Todo sale de cuatro ruidos con la semilla de la partida: misma semilla, misma isla.

const SIZE: int = 512             ## celdas por lado
const CELL: float = 2.0           ## metros por celda → mundo de 1024 m
const RADIUS: float = 0.40        ## radio de la isla, en fracción del mundo
const FARO_HEIGHT: float = 21.0   ## cima aplanada de la colina del faro
const FARO_TOP: float = 16.0      ## radio de la cima llana
const FARO_SKIRT: float = 80.0    ## radio de las faldas de la colina
const CLEARING_H: float = 3.6     ## altura del claro del campamento
const CLEARING_FLAT: float = 34.0 ## radio llano del claro
const CLEARING_SKIRT: float = 75.0
const SEA_FLOOR: float = -9.0

static func generate(seed: int, size: int = SIZE, cell: float = CELL) -> TerrainData:
	var t := TerrainData.new(size, cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var W := size * cell
	var c := Vector2(W, W) * 0.5
	var R := W * RADIUS

	var coast := _noise(seed, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0035, 3)
	var relief := _noise(seed + 1, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.006, 4)
	var hills := _noise(seed + 2, FastNoiseLite.TYPE_PERLIN, 0.004, 4)
	hills.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var region := _noise(seed + 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0016, 2)
	var cliffs := _noise(seed + 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.006, 2)

	# El faro cerca de la costa; el campamento del lado opuesto, cerca del centro.
	var ang := rng.randf() * TAU
	var faro := c + Vector2(cos(ang), sin(ang)) * R * 0.64
	var camp_ang := ang + PI + rng.randf_range(-0.6, 0.6)
	var camp := c + Vector2(cos(camp_ang), sin(camp_ang)) * R * 0.24

	var n := size + 1
	for iz in n:
		for ix in n:
			var p := Vector2(ix * cell, iz * cell)
			var df := p.distance_to(faro)
			var ds := p.distance_to(camp)
			# Distancia "de costa": 0 en el centro, ~1 en la orilla. El ruido la vuelve
			# irregular (bahías y cabos); cerca del faro y del claro se asegura tierra.
			var d := p.distance_to(c) / R + coast.get_noise_2d(p.x, p.y) * 0.24
			d -= 0.28 * (1.0 - smoothstep(40.0, 170.0, df))
			d -= 0.20 * (1.0 - smoothstep(60.0, 200.0, ds))
			var land := 1.0 - smoothstep(0.72, 0.98, d)

			# Relieve tierra adentro
			var r := relief.get_noise_2d(p.x, p.y)                           # -1 … 1
			var hmask := smoothstep(-0.05, 0.45, region.get_noise_2d(p.x, p.y))
			var hill := hills.get_noise_2d(p.x, p.y) * 0.5 + 0.5             # 0 … 1
			var h := 1.4 + 3.4 * land + r * 4.2 * land + hill * hill * 19.0 * hmask * land

			# La colina del faro, con la cima aplanada
			# Faldas irregulares (el ruido las corre): tramos empinados de roca
			var skirt := FARO_SKIRT * (0.75 + 0.35 * (relief.get_noise_2d(p.x * 3.0, p.y * 3.0) + 1.0) * 0.5)
			var bump := 1.0 - smoothstep(FARO_TOP, skirt, df)
			bump = bump * bump * (3.0 - 2.0 * bump)
			h = lerpf(h, FARO_HEIGHT, bump)

			# El claro del campamento: llano, apenas ondulado
			var flat := 1.0 - smoothstep(CLEARING_FLAT, CLEARING_SKIRT, ds)
			h = lerpf(h, CLEARING_H + r * 0.35, flat)

			# La costa: playa suave o acantilado según el tramo, y el fondo del mar
			var cliff := smoothstep(0.25, 0.55, cliffs.get_noise_2d(p.x, p.y))
			var sea_soft := smoothstep(0.80, 1.12, d)
			var sea_hard := smoothstep(0.90, 0.95, d)
			var sea := lerpf(sea_soft, sea_hard, cliff)
			h = lerpf(h, SEA_FLOOR, sea)
			t.heights[iz * n + ix] = h

	t.spawn = Vector3(camp.x, t.get_height(camp.x, camp.y), camp.y)
	t.landmarks["faro"] = Vector3(faro.x, t.get_height(faro.x, faro.y), faro.y)
	return t

static func _noise(s: int, type: int, freq: float, octaves: int) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = type
	nz.frequency = freq
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = octaves
	return nz
