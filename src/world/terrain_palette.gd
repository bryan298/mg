class_name TerrainPalette
extends RefCounted
## El color plano de cada triángulo del terreno (puro, con tests). Es lo que da el estilo
## facetado de las referencias de la fase 0: el pasto en manchas oliva, verde claro y
## ocre, la arena cálida con la franja mojada marrón, la roca gris lila en las paredes,
## el suelo oscuro del bosque y el fondo arenoso que se ve a través del agua baja.
## Los colores van en sRGB (como se eligen a ojo); TerrainView los pasa a lineal.

## (revisión 2-dic: con 0.49/0.58/0.27 el prado del campamento era un verde lima parejo;
## las referencias tiran a oliva y amarillo)
const GRASS_LIGHT := Color(0.53, 0.58, 0.27)
const GRASS_OLIVE := Color(0.41, 0.47, 0.21)
const DRY_OCHRE := Color(0.64, 0.56, 0.37)   ## (12-dic: era 0.71/0.57/0.35, manchas ocre de juguete junto a las casas)
const DRY_STRAW := Color(0.63, 0.59, 0.37)   ## (era 0.68/0.62/0.34)
const GRASS_DAMP := Color(0.29, 0.36, 0.18)  ## lo húmedo (12-dic): donde el agua de abajo está cerca, el pasto más oscuro y verde
const DAMP_FROM: float = 0.55                ## agua de abajo (SoilPlanner, 0 … 1) desde donde se oscurece
const DAMP_MAX: float = 0.55                 ## cuánto se acerca al húmedo donde más agua hay
const FOREST_FLOOR := Color(0.25, 0.31, 0.15)
const SAND := Color(0.90, 0.83, 0.66)   ## crema (0.92/0.82/0.60 con sol de mañana tiraba a damasco)
const SAND_WET := Color(0.68, 0.50, 0.36)
const ROCK := Color(0.57, 0.55, 0.59)
const ROCK_DARK := Color(0.47, 0.45, 0.50)
const SEABED_SHALLOW := Color(0.86, 0.80, 0.62)
const SEABED_DEEP := Color(0.32, 0.40, 0.40)
const LAKE_BED := Color(0.33, 0.34, 0.21)        ## fondo del lago, bajo (se ve verde pardo por el agua)
const LAKE_BED_DEEP := Color(0.22, 0.28, 0.21)
const MUD := Color(0.30, 0.22, 0.16)             ## la orilla de barro oscuro del lago (referencia lago_arroyo)

const WET_TOP: float = 0.28       ## por debajo (y sobre el agua) la arena está mojada (con 0.45 las playas planas se llenaban de manchas marrones)
const ROCK_SLOPE: float = 50.0    ## grados: de acá para arriba es pared de roca (fuera de los acantilados)
const SCREE_SLOPE: float = 38.0   ## entre esto y ROCK_SLOPE, pasto mezclado con roca
const CLIFF_ROCK_SLOPE: float = 30.0   ## en la capa de acantilado, la roca empieza antes
const DRY_EDGE: float = 0.47      ## ruido seco de acá para arriba: mancha ocre (borde neto)
const MUD_SLOPE: float = 26.0     ## el barro de la orilla de un lago, solo en lo tendido

## h: altura del centro del triángulo sobre el mar; slope: pendiente en grados;
## forest/cliff: capas (0 … 1); patch y dry: ruido de manchas (−1 … 1); rnd: 0 … 1 propio
## del triángulo. El color es parejo por zona (las manchas siguen al ruido, con bordes
## netos que van por las facetas); el triángulo solo varía un 3 % de luz: lo que se ve
## facetado es la luz del sol sobre cada cara, como en las referencias.
## lake (0 … 1): capa del lago y su orilla; lake_depth: m bajo el agua del lago (negativo
## = sobre el agua). Con lago: fondo verde pardo y un anillo de barro en la orilla.
static func face_color(h: float, slope: float, forest: float, cliff: float, beach_h: float,
		patch: float, dry: float, rnd: float, lake: float = 0.0, lake_depth: float = -99.0, damp: float = 0.0) -> Color:
	var c: Color
	if lake > 0.05 and lake_depth > 0.05:
		c = LAKE_BED.lerp(LAKE_BED_DEEP, smoothstep(0.3, 2.6, lake_depth))
	elif lake > 0.35 and lake_depth > -0.8 and slope < MUD_SLOPE:
		c = MUD.lerp(MUD.lightened(0.12), rnd * 0.6)
	elif h < -0.25:
		c = SEABED_SHALLOW.lerp(SEABED_DEEP, smoothstep(-0.25, -7.0, h))
	elif slope > ROCK_SLOPE or (cliff > 0.5 and slope > CLIFF_ROCK_SLOPE):
		c = ROCK.lerp(ROCK_DARK, rnd * 0.5)
	elif h < WET_TOP and cliff < 0.5:
		c = SAND_WET
	elif h < beach_h and cliff < 0.5:
		c = SAND
	else:
		c = GRASS_OLIVE.lerp(GRASS_LIGHT, smoothstep(-0.35, 0.45, patch))
		c = c.lerp(GRASS_DAMP, smoothstep(DAMP_FROM, 0.9, damp) * DAMP_MAX)   # lo húmedo, más oscuro (12-dic)
		var d := dry + cliff * 0.12 - smoothstep(DAMP_FROM, 0.9, damp) * 0.25   # donde hay agua no se seca
		if d > DRY_EDGE: c = DRY_OCHRE
		elif d > DRY_EDGE - 0.12: c = DRY_STRAW.lerp(c, 0.35)
		if forest > 0.35:
			c = c.lerp(FOREST_FLOOR, smoothstep(0.35, 0.75, forest))
		if slope > SCREE_SLOPE:
			c = c.lerp(ROCK, 0.45)
	var k := 0.97 + rnd * 0.06
	return Color(c.r * k, c.g * k, c.b * k)

## El ruido de las manchas (oliva/claro y seco/ocre). Lo usan el terreno y el pasto: con el
## mismo ruido, cada mata sale del color de la faceta donde nace.
static func noises(seed: int) -> Array:
	return [_noise(seed + 41, 0.012), _noise(seed + 42, 0.0065)]

## El color del suelo en un punto (sRGB), como la faceta que lo cubre.
## `forest_k` 0: el color sin el bosque (lo talado que vuelve a ser pradera, Clearings).
static func ground_color(t: TerrainData, x: float, z: float, nz: Array, beach_h: float, forest_k: float = 1.0) -> Color:
	var h := t.get_height(x, z) - t.sea_level
	return face_color(h, t.slope_deg(x, z), t.layer_at("forest", x, z) * forest_k, t.layer_at("cliff", x, z),
		beach_h, (nz[0] as FastNoiseLite).get_noise_2d(x, z), (nz[1] as FastNoiseLite).get_noise_2d(x, z), 0.5,
		0.0, -99.0, t.layer_at("groundwater", x, z))

static func _noise(s: int, freq: float) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = 3
	return nz
